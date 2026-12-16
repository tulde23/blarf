package com.blarf.app.photo

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.PointF
import android.graphics.Rect
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.objectdetector.ObjectDetector
import org.tensorflow.lite.Interpreter
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.channels.FileChannel
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Cats and dogs in a still photo. A pet comes back as a [PhotoFace] like a person's, so every photo
 * filter works on it.
 *
 * Two models, both on the phone: MediaPipe's object detector (pet_finder.tflite) finds each animal,
 * then RTMPose's animal model (pet_points.tflite, see android/licenses) finds its eyes and nose.
 */
object PhotoPets {
    private const val FINDER = "pet_finder.tflite"
    private const val POINTS = "pet_points.tflite"
    private const val SIZE = 256  // the points model's picture, and half its answer's steps
    private const val SURE = 0.7f  // a toy bear scores about 0.6, a real pet above 0.9

    fun find(context: Context, photo: Bitmap): List<PhotoFace> = look(context, photo).ifEmpty {
        // A cat on its back is easier to see with the photo the other way up.
        val over = Bitmap.createBitmap(photo, 0, 0, photo.width, photo.height, Matrix().apply { setRotate(180f) }, false)
        look(context, over).map { it.turnedOver(photo.width, photo.height) }
    }

    private fun look(context: Context, photo: Bitmap): List<PhotoFace> {
        val options = ObjectDetector.ObjectDetectorOptions.builder()
            .setBaseOptions(BaseOptions.builder().setModelAssetPath(FINDER).build())
            .setRunningMode(RunningMode.IMAGE)
            .setScoreThreshold(0.3f)
            .setCategoryAllowlist(listOf("cat", "dog", "bear"))  // big fluffy dogs come back as bears
            .setMaxResults(8)
            .build()
        val animals = ObjectDetector.createFromOptions(context, options).use { finder ->
            // The whole photo, then closer looks at overlapping corners of it, which find a pet
            // that's only part of the photo, such as one being held.
            val w = (photo.width * 0.6f).toInt()
            val h = (photo.height * 0.6f).toInt()
            val corners = listOf(0, photo.height - h).flatMap { y -> listOf(0, photo.width - w).map { x -> Rect(x, y, x + w, y + h) } }
            (listOf(Rect(0, 0, photo.width, photo.height)) + corners).flatMap { part ->
                val picture = Bitmap.createBitmap(photo, part.left, part.top, part.width(), part.height()).copy(Bitmap.Config.ARGB_8888, false)
                finder.detect(BitmapImageBuilder(picture).build()).detections().map { found ->
                    found.boundingBox().apply { offset(part.left.toFloat(), part.top.toFloat()) }
                }
            }
        }
        if (animals.isEmpty()) return emptyList()

        val model = context.assets.openFd(POINTS).use { file ->
            FileInputStream(file.fileDescriptor).channel.use { it.map(FileChannel.MapMode.READ_ONLY, file.startOffset, file.declaredLength) }
        }
        val found = ArrayList<PhotoFace>()
        Interpreter(model, Interpreter.Options().setNumThreads(4)).use { interpreter ->
            for (box in animals) {
                // A square around the animal with a little room, which may run off the photo.
                val side = max(box.width(), box.height()) * 1.25f
                val (left, right, nose) = points(interpreter, photo, box.centerX() - side / 2, box.centerY() - side / 2, side) ?: continue
                val face = face(left, right, nose) ?: continue
                if (found.none { it.sameFace(face) }) found += face
            }
        }
        return found
    }

    /** The eyes and nose of the animal in this square of the photo, in the photo's pixels. */
    private fun points(interpreter: Interpreter, photo: Bitmap, x: Float, y: Float, side: Float): List<PointF>? {
        val small = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888)
        Canvas(small).drawBitmap(photo, Matrix().apply {
            setTranslate(-x, -y)
            postScale(SIZE / side, SIZE / side)
        }, Paint(Paint.FILTER_BITMAP_FLAG))
        val pixels = IntArray(SIZE * SIZE)
        small.getPixels(pixels, 0, SIZE, 0, 0, SIZE, SIZE)
        val input = ByteBuffer.allocateDirect(SIZE * SIZE * 3 * 4).order(ByteOrder.nativeOrder())
        for (p in pixels) {
            input.putFloat(((p shr 16 and 255) - 123.675f) / 58.395f)
            input.putFloat(((p shr 8 and 255) - 116.28f) / 57.12f)
            input.putFloat(((p and 255) - 103.53f) / 57.375f)
        }
        input.rewind()
        // For each of 17 points, how likely it is at each half pixel across and down. The first
        // three are the eyes and the nose.
        val across = Array(1) { Array(17) { FloatArray(SIZE * 2) } }
        val down = Array(1) { Array(17) { FloatArray(SIZE * 2) } }
        val outputs = (0 until interpreter.outputTensorCount).associateWith { if (interpreter.getOutputTensor(it).name().contains("_x")) across else down }
        interpreter.runForMultipleInputsOutputs(arrayOf(input), outputs)
        return (0 until 3).map { k ->
            val ax = across[0][k]
            val ay = down[0][k]
            val bestX = ax.indices.maxBy { ax[it] }
            val bestY = ay.indices.maxBy { ay[it] }
            if (min(ax[bestX], ay[bestY]) < SURE) return null
            PointF(x + bestX / 2f * side / SIZE, y + bestY / 2f * side / SIZE)
        }
    }

    /** A pet's face from its eyes and nose, in image pixels. The same sums as the iPhone's PhotoPets.swift. */
    private fun face(a: PointF, b: PointF, nose: PointF): PhotoFace? {
        var (left, right) = if (a.x <= b.x) a to b else b to a
        val origin = PointF((left.x + right.x) / 2, (left.y + right.y) / 2)
        val apart = hypot(right.x - left.x, right.y - left.y)
        val muzzle = hypot(nose.x - origin.x, nose.y - origin.y)
        // From the side the eyes are close together, so the muzzle says how big the head is.
        val scale = max(apart, muzzle * 0.75f)
        if (scale <= 4 || apart <= 1) return null
        // The nose is below the eyes, whichever way up the pet is lying.
        val below = ((right.x - left.x) * (nose.y - origin.y) - (right.y - left.y) * (nose.x - origin.x)) / apart
        if (below < -0.35f * scale) left = right.also { right = left }
        var angle = atan2(right.y - left.y, right.x - left.x)
        // Two eyes nearly on top of each other don't say much about the head's tilt.
        if (abs(angle) < PI / 2) angle *= min(1f, apart / scale / 0.6f)

        fun unit(p: PointF): PointF {
            val x = (p.x - origin.x) / scale
            val y = (p.y - origin.y) / scale
            return PointF(cos(angle) * x + sin(angle) * y, -sin(angle) * x + cos(angle) * y)
        }
        val tip = unit(nose)
        return PhotoFace(
            origin, angle, scale,
            leftEye = unit(left), rightEye = unit(right),
            nose = tip, mouth = PointF(tip.x * 0.9f, tip.y + 0.35f),
            mouthWidth = 0.7f, mouthOpen = 0f,
            chin = max(1.2f, tip.y + 0.7f), headTop = -1.0f, halfWidth = 1.0f,
        )
    }
}
