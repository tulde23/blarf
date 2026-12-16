package com.blarf.app.camera

import android.content.Context
import android.graphics.Bitmap
import com.blarf.app.scene.Vec3
import com.blarf.app.scene.transformDirection
import com.blarf.app.scene.transformPoint
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.components.containers.NormalizedLandmark
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.facelandmarker.FaceLandmarker
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** The standard face MediaPipe fits to everyone: its points (meters) and triangles. Made from
 *  MediaPipe's canonical_face_model.obj. */
class FaceModel(context: Context) {
    val points: FloatArray
    /** Triangles of the skin, and those that cover the eyes and mouth. */
    val skin: ShortArray
    val holes: ShortArray

    /** MediaPipe's face stops partway up the forehead. These extra rows of points carry it on over
     *  the curve of the head to the hairline, so face paint covers the whole forehead: for each,
     *  the edge point it grows from and how far, in meters. They come after the tracked points. */
    val extra: List<Pair<Int, Vec3>>
    val forehead: ShortArray

    init {
        val bytes = context.assets.open("face_mesh.bin").use { it.readBytes() }
        val data = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        val count = data.int
        val skinCount = data.int
        val holeCount = data.int
        points = FloatArray(count * 3) { data.float }
        skin = ShortArray(skinCount * 3) { data.short }
        holes = ShortArray(holeCount * 3) { data.short }

        val low = points[EDGE.first() * 3 + 1]
        val high = points[EDGE[EDGE.size / 2] * 3 + 1]
        extra = ROWS.flatMap { (up, back, inward) ->
            EDGE.map { id ->
                // All of it in the middle, easing to nothing at the temples.
                val share = ((points[id * 3 + 1] - low) / (high - low)).coerceIn(0f, 1f)
                id to Vec3(-points[id * 3] * inward * share, up * share, -back * share)
            }
        }
        val triangles = ArrayList<Short>()
        for (row in ROWS.indices) for (k in 0 until EDGE.size - 1) {
            fun id(r: Int, at: Int) = if (r < 0) EDGE[at] else count + r * EDGE.size + at
            val (a, b) = id(row - 1, k) to id(row - 1, k + 1)
            val (c, d) = id(row, k) to id(row, k + 1)
            for (i in listOf(a, b, d, a, d, c)) triangles += i.toShort()
        }
        forehead = triangles.toShortArray()
    }

    private companion object {
        /** The top edge of the tracked face, from one temple over the forehead to the other. */
        val EDGE = intArrayOf(127, 162, 21, 54, 103, 67, 109, 10, 338, 297, 332, 284, 251, 389, 356)

        /** Up, back, and in toward the middle (a share of the width), from the edge. */
        val ROWS = listOf(Triple(0.013f, 0.005f, 0.02f), Triple(0.025f, 0.013f, 0.06f), Triple(0.034f, 0.023f, 0.12f))
    }
}

/** Finds a face, its place in space and its expression, with MediaPipe, all on the phone. */
class FaceTracker(context: Context, private val model: FaceModel) {
    private val landmarker = FaceLandmarker.createFromOptions(
        context,
        FaceLandmarker.FaceLandmarkerOptions.builder()
            .setBaseOptions(BaseOptions.builder().setModelAssetPath(MODEL).build())
            .setRunningMode(RunningMode.VIDEO)
            .setNumFaces(1)
            .setOutputFaceBlendshapes(true)
            .setOutputFacialTransformationMatrixes(true)
            .build(),
    )

    /** The face in an upright, mirrored picture, or null. Times must keep going up. */
    fun find(picture: Bitmap, milliseconds: Long): Face? {
        val result = landmarker.detectForVideo(BitmapImageBuilder(picture).build(), milliseconds)
        val marks = result.faceLandmarks().firstOrNull() ?: return null
        val matrix = result.facialTransformationMatrixes().orElse(null)?.firstOrNull() ?: return null
        val shapes = result.faceBlendshapes().orElse(null)?.firstOrNull().orEmpty()
            .associate { it.categoryName() to it.score() }
        val toCamera = matrix.copyOf()
        for (k in 12..14) toCamera[k] /= 100f  // MediaPipe works in centimeters
        return Face(toCamera, place(marks, toCamera, picture.width.toFloat() / picture.height), shapes)
    }

    fun close() = landmarker.close()

    /** Each mesh point on the line from the camera through its place in the picture, as far away
     *  as the standard face puts it. */
    private fun place(marks: List<NormalizedLandmark>, toCamera: FloatArray, aspect: Float): FloatArray {
        val tracked = model.points.size / 3
        val out = FloatArray((tracked + model.extra.size) * 3)
        for (i in 0 until tracked) {
            val standard = Vec3(model.points[i * 3], model.points[i * 3 + 1], model.points[i * 3 + 2])
            val depth = -transformPoint(toCamera, standard).z
            out[i * 3] = (2 * marks[i].x() - 1) * depth * aspect / Lens.focal
            out[i * 3 + 1] = (1 - 2 * marks[i].y()) * depth / Lens.focal
            out[i * 3 + 2] = -depth
        }
        model.extra.forEachIndexed { k, (from, move) ->
            val turned = transformDirection(toCamera, move)
            val i = (tracked + k) * 3
            out[i] = out[from * 3] + turned.x
            out[i + 1] = out[from * 3 + 1] + turned.y
            out[i + 2] = out[from * 3 + 2] + turned.z
        }
        return out
    }

    companion object {
        const val MODEL = "face_landmarker.task"
    }
}
