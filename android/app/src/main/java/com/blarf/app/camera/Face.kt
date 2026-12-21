package com.blarf.app.camera

import android.graphics.Color
import android.opengl.Matrix
import com.blarf.app.scene.Vec3
import com.blarf.app.scene.transformPoint
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.tan

/** The lens MediaPipe assumes when it works out where a face is in space; drawing must match. */
object Lens {
    private const val FIELD_OF_VIEW = 63.0  // degrees, top to bottom
    const val NEAR = 0.01f
    const val FAR = 10f
    val focal = (1 / tan(FIELD_OF_VIEW * PI / 360)).toFloat()
}

/**
 * One tracked face in one camera picture. The picture is mirrored first, like a selfie, so +x is
 * toward the right of the screen and "left" and "right" are as they'd be for the person you see
 * there.
 *
 * Face space is meters, with the origin in the middle of the head, +y up and +z out through the
 * nose: the same as ARKit's on the iPhone, near enough, so the filters use the same numbers.
 */
class Face(
    /** Face space to camera space (x right, y up, looking down -z), column-major. */
    val toCamera: FloatArray,
    /** Every point of the face mesh in camera space, right over its place in the picture. */
    val points: FloatArray,
    val expressions: Map<String, Float>,
    /** The skin's color in this picture. */
    val skin: Int = Color.rgb(224, 178, 150),
    /** The eyebrows' color, for hair that matches. */
    val hair: Int = Color.rgb(70, 46, 32),
) {
    val fromCamera = FloatArray(16).also { Matrix.invertM(it, 0, toCamera, 0) }

    /** One expression, 0 (neutral) to 1 (fully), by its ARKit name, such as "jawOpen". */
    fun amount(name: String) = expressions[name] ?: 0f

    val mouthOpen get() = amount("jawOpen")
    val smile get() = (amount("mouthSmileLeft") + amount("mouthSmileRight")) / 2

    /** Both eyes shut (the less-closed eye decides). */
    val eyesClosed get() = min(amount("eyeBlinkLeft"), amount("eyeBlinkRight"))
    val browsUp get() = amount("browInnerUp")

    /** MediaPipe reads a frown more weakly than ARKit does. */
    val browsDown get() = min(1f, (amount("browDownLeft") + amount("browDownRight")) / 2 * 1.5f)
    val pucker get() = amount("mouthPucker")

    /** MediaPipe hardly ever reports puffed cheeks, so puckering up counts as well. */
    val puff get() = max(amount("cheekPuff"), pucker * 0.8f)
    val sneer get() = (amount("noseSneerLeft") + amount("noseSneerRight")) / 2

    /** Where the eyes point: right and up, each about -1 to 1. */
    val look: Pair<Float, Float>
        get() {
            val right = amount("eyeLookOutLeft") + amount("eyeLookInRight")
            val left = amount("eyeLookInLeft") + amount("eyeLookOutRight")
            val up = amount("eyeLookUpLeft") + amount("eyeLookUpRight")
            val down = amount("eyeLookDownLeft") + amount("eyeLookDownRight")
            return Pair((right - left) / 2, (up - down) / 2)
        }

    /** The middle of an eyeball, in face space. */
    fun eye(left: Boolean): Vec3 {
        val surface = middle(if (left) LEFT_EYE else RIGHT_EYE)
        return surface.copy(z = surface.z - 0.012f)
    }

    /** The tip of the nose and the middle of the lips as they are right now, in face space. */
    val nose get() = middle(NOSE)
    val mouth get() = middle(LIPS)

    /** The middle of the inside edge of the top or bottom lip, in face space. The bottom one goes
     *  down with the jaw. */
    fun lip(upper: Boolean) = middle(if (upper) UPPER_LIP else LOWER_LIP)

    private fun middle(ids: IntArray): Vec3 {
        var sum = Vec3.ZERO
        for (i in ids) sum += Vec3(points[i * 3], points[i * 3 + 1], points[i * 3 + 2])
        return transformPoint(fromCamera, sum * (1f / ids.size))
    }

    private companion object {
        val RIGHT_EYE = intArrayOf(33, 133, 159, 145)
        val LEFT_EYE = intArrayOf(263, 362, 386, 374)
        val NOSE = intArrayOf(1)
        val LIPS = intArrayOf(13, 14)
        val UPPER_LIP = intArrayOf(13)
        val LOWER_LIP = intArrayOf(14)
    }
}

/**
 * Where each point of the face lands in a square picture painted on it (see Parts.faceMesh): the
 * face seen from the front, 0.2 m wide and 0.24 m tall, centred 1 cm above the nose. So the eyes
 * are near (0.34, 0.43) and (0.66, 0.43), the nose tip near (0.5, 0.56) and the mouth at
 * (0.5, 0.74), from the top-left: the same layout as the iPhone's, so one picture suits both.
 */
object FacePicture {
    /** Where (0.5, 0.74) is in face space: every face is moved so its mouth lands there exactly. */
    private const val MOUTH_LEVEL = 0.01f - 0.24f * 0.24f

    /** The inside edge of the lips, all the way round: the mouth's hole. */
    private val MOUTH_HOLE = intArrayOf(78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308, 324, 318, 402, 317, 14, 87, 178, 88, 95)

    /** Every point's place in the picture, two numbers each, worked out from this face as it is
     *  now. Kept from the first frame, they make a painted picture stay on the same bit of skin as
     *  the face moves and talks. */
    fun spots(face: Face): FloatArray {
        val p = face.points
        fun inFace(i: Int) = transformPoint(face.fromCamera, Vec3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]))
        // Faces differ, so line the picture up on this one's real mouth.
        var mouth = Vec3.ZERO
        for (i in MOUTH_HOLE) mouth += inFace(i)
        mouth *= 1f / MOUTH_HOLE.size
        val shiftX = -mouth.x
        val shiftY = MOUTH_LEVEL - mouth.y
        val out = FloatArray(p.size / 3 * 2)
        for (i in 0 until p.size / 3) {
            val at = inFace(i)
            out[i * 2] = 0.5f + (at.x + shiftX) / 0.2f
            out[i * 2 + 1] = 0.5f - (at.y + shiftY - 0.01f) / 0.24f
        }
        return out
    }
}

/** The camera picture as it lands on a screen it has to fill: the lens plus the crop. */
class View(imageAspect: Float, val aspect: Float) {
    /** How much of the picture's width and height shows; the rest is cropped off evenly. */
    val shownWidth = min(1f, aspect / imageAspect)
    val shownHeight = min(1f, imageAspect / aspect)

    val projection = FloatArray(16).also {
        it[0] = Lens.focal / imageAspect / shownWidth
        it[5] = Lens.focal / shownHeight
        it[10] = (Lens.FAR + Lens.NEAR) / (Lens.NEAR - Lens.FAR)
        it[11] = -1f
        it[14] = 2 * Lens.FAR * Lens.NEAR / (Lens.NEAR - Lens.FAR)
    }

    /** Where a camera-space point lands on screen: 0...1 from the top-left corner. */
    fun onScreen(p: Vec3): Pair<Float, Float> {
        val depth = max(1e-4f, -p.z)
        return Pair((projection[0] * p.x / depth + 1) / 2, (1 - projection[5] * p.y / depth) / 2)
    }

    /** The direction from the camera through a point on screen. */
    fun ray(x: Float, y: Float) = Vec3((2 * x - 1) / projection[0], (1 - 2 * y) / projection[5], -1f)
}
