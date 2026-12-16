package com.blarf.app.photo

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import android.graphics.PointF
import android.util.Log
import com.blarf.app.camera.FaceTracker
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.facelandmarker.FaceLandmarker
import kotlin.math.atan2
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min

/**
 * One face found in a still photo: a person's, or a pet's (see [PhotoPets]).
 *
 * Photo filters draw in "face units": the origin halfway between the eyes, x toward the picture's
 * right-hand eye, y down the face, and 1 unit = the distance between the eyes. So a prop drawn at
 * (0, -1.6) sits on top of the head however big, small or tilted the face is.
 */
class PhotoFace(
    /** Halfway between the eyes, in image pixels. */
    val origin: PointF,
    /** The face's tilt, radians, clockwise in the image. */
    val angle: Float,
    /** Pixels per face unit: the distance between the eyes. */
    val scale: Float,
    // Landmarks, in face units.
    val leftEye: PointF,
    val rightEye: PointF,
    val nose: PointF,
    val mouth: PointF,
    val mouthWidth: Float,
    /** 0 closed to 1 wide open. */
    val mouthOpen: Float,
    /** The bottom of the chin, and an estimate of the top of the head. */
    val chin: Float,
    val headTop: Float,
    /** Half the face's width at the cheeks. */
    val halfWidth: Float,
) {
    /** Face units to image pixels. */
    val transform
        get() = Matrix().apply {
            setScale(scale, scale)
            postRotate(Math.toDegrees(angle.toDouble()).toFloat())
            postTranslate(origin.x, origin.y)
        }

    /** Whether the other one is the same face, found again. */
    fun sameFace(other: PhotoFace) = hypot(origin.x - other.origin.x, origin.y - other.origin.y) < max(scale, other.scale)

    /** The same face once its photo, this big, has been turned the other way up. */
    fun turnedOver(width: Int, height: Int) = PhotoFace(
        PointF(width - origin.x, height - origin.y), angle + Math.PI.toFloat(), scale,
        leftEye, rightEye, nose, mouth, mouthWidth, mouthOpen, chin, headTop, halfWidth,
    )

    fun onImage(p: PointF): PointF {
        val at = floatArrayOf(p.x, p.y)
        transform.mapPoints(at)
        return PointF(at[0], at[1])
    }
}

object PhotoFaces {
    /** Every person's and pet's face in an upright photo, biggest first. Slow: call it off the main thread. */
    fun find(context: Context, photo: Bitmap): List<PhotoFace> {
        val pets = try {
            PhotoPets.find(context, photo)
        } catch (e: RuntimeException) {
            Log.e("Blarf", "Couldn't look for pets", e)
            emptyList()
        }
        // A furry face can pass for a person's too; what finds pets knows better.
        val people = people(context, photo).filter { person -> pets.none { it.sameFace(person) } }
        return (people + pets).sortedByDescending { it.scale }
    }

    private fun people(context: Context, photo: Bitmap): List<PhotoFace> {
        val options = FaceLandmarker.FaceLandmarkerOptions.builder()
            .setBaseOptions(BaseOptions.builder().setModelAssetPath(FaceTracker.MODEL).build())
            .setRunningMode(RunningMode.IMAGE)
            .setNumFaces(10)
            .build()
        val found = ArrayList<PhotoFace>()
        FaceLandmarker.createFromOptions(context, options).use { landmarker ->
            // The face finder is made for selfies and misses small faces, so after the whole
            // photo it also gets overlapping closer looks.
            for (tile in tiles(photo.width, photo.height)) {
                val (x, y, w, h) = tile
                val part = Bitmap.createBitmap(photo, x, y, w, h).copy(Bitmap.Config.ARGB_8888, false)
                for (marks in landmarker.detect(BitmapImageBuilder(part).build()).faceLandmarks()) {
                    val face = face { i -> PointF(marks[i].x() * w + x, marks[i].y() * h + y) } ?: continue
                    if (found.none { it.sameFace(face) }) found += face
                }
            }
        }
        return found
    }

    private fun tiles(width: Int, height: Int): List<IntArray> {
        val all = mutableListOf(intArrayOf(0, 0, width, height))
        for (part in listOf(0.6f, 0.36f)) {
            val w = (width * part).toInt()
            val h = (height * part).toInt()
            if (min(w, h) < 200) break
            val steps = if (part > 0.5f) 1 else 3
            for (row in 0..steps) for (column in 0..steps) {
                all += intArrayOf((width - w) * column / steps, (height - h) * row / steps, w, h)
            }
        }
        return all
    }

    /** Works out one face from MediaPipe's numbered points, in image pixels. */
    private fun face(at: (Int) -> PointF): PhotoFace? {
        fun middle(vararg ids: Int) = PointF(ids.map { at(it).x }.average().toFloat(), ids.map { at(it).y }.average().toFloat())
        val a = middle(33, 133, 159, 145)
        val b = middle(263, 362, 386, 374)
        val (left, right) = if (a.x <= b.x) a to b else b to a
        val dx = right.x - left.x
        val dy = right.y - left.y
        val scale = hypot(dx, dy)
        if (scale < 4) return null
        val origin = PointF((left.x + right.x) / 2, (left.y + right.y) / 2)
        val angle = atan2(dy, dx)
        fun unit(p: PointF): PointF {
            val x = (p.x - origin.x) / scale
            val y = (p.y - origin.y) / scale
            val c = kotlin.math.cos(angle)
            val s = kotlin.math.sin(angle)
            return PointF(c * x + s * y, -s * x + c * y)
        }

        val corners = Pair(unit(at(61)), unit(at(291)))
        val mouthWidth = max(0.5f, corners.second.x - corners.first.x)
        val gap = unit(at(14)).y - unit(at(13)).y
        val chin = max(1.4f, unit(at(152)).y)
        return PhotoFace(
            origin, angle, scale,
            leftEye = unit(left), rightEye = unit(right),
            nose = unit(at(1)), mouth = unit(middle(13, 14)),
            mouthWidth = mouthWidth,
            mouthOpen = (gap / mouthWidth * 2.5f).coerceIn(0f, 1f),
            chin = chin, headTop = -chin * 0.95f,
            halfWidth = max(0.8f, (unit(at(454)).x - unit(at(234)).x) / 2),
        )
    }
}

private operator fun IntArray.component4() = this[3]
