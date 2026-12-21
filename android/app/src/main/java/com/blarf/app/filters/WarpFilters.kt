package com.blarf.app.filters

import com.blarf.app.camera.Face
import com.blarf.app.camera.View
import com.blarf.app.scene.Node
import com.blarf.app.scene.Vec3
import com.blarf.app.scene.transformDirection
import com.blarf.app.scene.transformPoint
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.min
import kotlin.math.sin

/**
 * A funhouse-mirror filter: instead of putting props on the face, it bends the picture itself,
 * bulging some spots out (a giant nose) and pinching others in (tiny eyes). `spots` says which
 * spots for this frame, at most four.
 */
open class WarpFilter(id: String, name: String, icon: String, private val spots: (Face) -> List<Spot>) : FaceFilter(id, name, icon, startingAmount = Strength.NORMAL) {
    /** One round spot, in face space like a prop: its size in meters, and a strength above 0 to
     *  bulge (up to about 0.9) or below 0 to pinch. */
    class Spot(val at: Vec3, val radius: Float, val strength: Float)

    override fun bend(face: Face, view: View): Bend.Spots {
        val values = FloatArray(16)
        spots(face).forEachIndexed { slot, spot ->
            val (size, strength) = Strength.tune(spot.radius, spot.strength, amount)
            val (x, y, radius) = onScreen(face, view, spot.at, size)
            values[slot * 4] = x
            values[slot * 4 + 1] = y
            values[slot * 4 + 2] = radius
            values[slot * 4 + 3] = strength
        }
        return Bend.Spots(values)
    }

    companion object {
        /** Where a round spot on the face lands on screen: its center (0...1 from the top-left)
         *  and its radius in screen heights. */
        fun onScreen(face: Face, view: View, at: Vec3, radius: Float): Triple<Float, Float, Float> {
            val center = transformPoint(face.toCamera, at)
            val (x, y) = view.onScreen(center)
            // Measured flat to the screen, so a spot keeps its size when the head turns.
            val (edge, _) = view.onScreen(center + Vec3(radius, 0f, 0f))
            return Triple(x, y, (edge - x) * view.aspect)
        }

        val all = listOf(
            // A huge nose and teeny eyes. The nose grows when you open your mouth.
            WarpFilter("bignose", "Big Nose", "👃") { f ->
                listOf(
                    Spot(f.nose, 0.06f, min(0.9f, 0.72f + f.mouthOpen * 0.3f)),
                    Spot(f.eye(left = true), 0.026f, -0.9f),
                    Spot(f.eye(left = false), 0.026f, -0.9f),
                )
            },
            // Giant eyes and a tiny mouth. Raise your eyebrows for even bigger eyes.
            WarpFilter("bigeyes", "Big Eyes", "🥺") { f ->
                val eyes = min(0.9f, 0.7f + f.browsUp * 0.3f)
                listOf(
                    Spot(f.eye(left = true), 0.036f, eyes),
                    Spot(f.eye(left = false), 0.036f, eyes),
                    Spot(f.mouth, 0.042f, -0.9f),
                )
            },
            // Elephant ears. They flap when you open and close your mouth.
            WarpFilter("bigears", "Big Ears", "👂") { f ->
                listOf(-1f, 1f).map { side ->
                    // An ear the head has turned away isn't there to grow.
                    val turned = transformDirection(f.toCamera, Vec3(side, 0f, 0f)).z
                    val seen = (1 + turned * 4).coerceIn(0f, 1f)
                    Spot(Vec3(side * 0.086f, 0.003f, -0.03f), 0.05f, min(0.9f, 0.7f + f.mouthOpen * 0.2f) * seen)
                }
            },
            // The whole face squished into the middle. Pucker to squish harder.
            WarpFilter("pinchy", "Pinchy", "🤏") { f ->
                listOf(Spot(Vec3(0f, 0f, 0.06f), 0.13f, -(0.7f + f.pucker * 0.5f)))
            },
            BigHeadFilter(),
            // A normal face until you open wide: then a giant mouth.
            WarpFilter("bigmouth", "Big Mouth", "👄") { f ->
                listOf(Spot(f.mouth, 0.06f, min(0.9f, 0.1f + f.mouthOpen * 1.2f)))
            },
            // Stuffed chipmunk cheeks. Puff them out to stuff them fuller.
            WarpFilter("chipmunk", "Chipmunk", "🐿️") { f ->
                val stuffed = min(0.9f, 0.8f + f.puff * 0.1f)
                SIDES.map { side -> Spot(Vec3(side * 0.046f, -0.036f, 0.045f), 0.048f, stuffed) }
            },
            // Round chubby cheeks and a double chin. Puff your cheeks for more.
            WarpFilter("chubby", "Chubby", "🐹") { f ->
                val round = min(0.88f, 0.7f + f.puff * 0.18f)
                listOf(
                    Spot(Vec3(-0.05f, -0.048f, 0.04f), 0.056f, round),
                    Spot(Vec3(0.05f, -0.048f, 0.04f), 0.056f, round),
                    Spot(Vec3(0f, -0.08f, 0.045f), 0.05f, 0.6f),
                )
            },
            // A great big chin. Open your mouth and it gets even bigger.
            WarpFilter("bigchin", "Big Chin", "🗿") { f ->
                listOf(Spot(Vec3(0f, -0.07f, 0.05f), 0.062f, min(0.9f, 0.84f + f.mouthOpen * 0.06f)))
            },
            // Huge nostrils that flare as you breathe. Scrunch your nose to flare them wide.
            WarpFilter("nostrils", "Nostrils", "🐽") { f ->
                val breathe = 0.5f + 0.5f * sin(System.nanoTime() / 1e9 * 3).toFloat()
                val flare = min(0.9f, 0.75f + f.sneer * 0.12f + breathe * 0.06f)
                // Either side of the nose and just under its tip, measured from the nose as it is,
                // like Big Nose, rather than from a fixed spot.
                SIDES.map { side -> Spot(f.nose + Vec3(side * 0.013f, -0.009f, -0.009f), 0.03f, flare) }
            },
        )
    }
}

/** A bobblehead: it wobbles on a spring when you move. Puff your cheeks to blow it up even bigger. */
class BigHeadFilter : WarpFilter("bighead", "Big Head", "🤯", { f ->
    listOf(Spot(Vec3(0f, 0.02f, 0.06f), 0.14f, min(0.85f, 0.55f + f.puff * 0.35f)))
}) {
    // The bulge's middle on screen, chasing the head's on a spring. Render thread only.
    private var at: Pair<Float, Float>? = null
    private var speedX = 0f
    private var speedY = 0f
    private var last = 0L

    override fun bend(face: Face, view: View): Bend.Spots {
        val bend = super.bend(face, view)
        val v = bend.values
        val now = System.nanoTime()
        val dt = ((now - last) / 1e9).coerceIn(0.0, 0.05).toFloat()
        last = now
        val (targetX, targetY) = v[0] to v[1]
        var (x, y) = at ?: (targetX to targetY)
        if (dt > 0) {
            // Springy, and only a little damped, so it overshoots and wobbles before settling.
            speedX += ((targetX - x) * 260 - speedX * 7) * dt
            speedY += ((targetY - y) * 260 - speedY * 7) * dt
            x += speedX * dt
            y += speedY * dt
        }
        // Never so far behind that the face slips out of the bulge.
        val behind = hypot(x - targetX, y - targetY)
        val most = v[2] * 0.35f
        if (behind > most) {
            x = targetX + (x - targetX) * most / behind
            y = targetY + (y - targetY) * most / behind
        }
        at = x to y
        v[0] = x
        v[1] = y
        return bend
    }
}

/**
 * Drag your face on the screen and it stretches like putty. Each drag is pinned to the face, so a
 * pulled-out nose stays pulled out as you move. Reset snaps it back.
 *
 * Fingers arrive on the main thread; the rest happens on the render thread, where long drags are
 * chopped into short strokes (the smear looks right only for short ones).
 */
class SquishyFilter : FaceFilter("squishy", "Squishy", "🫠") {
    private class Stroke(val from: Vec3, var to: Vec3)

    // Guarded by `this`. The finger is 0...1 from the screen's top-left.
    private var finger: Pair<Float, Float>? = null
    private var fingerIsNew = false
    private var resetAsked = false

    // Render thread only.
    private val strokes = ArrayList<Stroke>()
    private var current: Stroke? = null

    @Synchronized
    fun fingerDown(x: Float, y: Float) {
        finger = Pair(x, y)
        fingerIsNew = true
    }

    @Synchronized
    fun fingerMoved(x: Float, y: Float) {
        finger = Pair(x, y)
    }

    @Synchronized
    fun fingerUp() {
        finger = null
    }

    @Synchronized
    fun reset() {
        resetAsked = true
    }

    override fun make(): Node = Node()

    override fun bend(face: Face, view: View): Bend {
        val touch: Pair<Float, Float>?
        val isNew: Boolean
        synchronized(this) {
            touch = finger
            isNew = fingerIsNew
            fingerIsNew = false
            if (resetAsked) {
                resetAsked = false
                strokes.clear()
                current = null
            }
        }

        val point = touch?.let { onFace(it, face, view) }
        val stroke = current
        if (point == null) {
            stroke?.let(::keep)
            current = null
        } else if (isNew || stroke == null) {
            stroke?.let(::keep)
            current = Stroke(point, point)
        } else {
            stroke.to = point
            if (length(stroke) > RADIUS * 0.6f) {
                keep(stroke)
                current = Stroke(point, point)
            }
        }

        val at = FloatArray(SLOTS * 4)
        val move = FloatArray(SLOTS * 4)
        (strokes + listOfNotNull(current)).takeLast(SLOTS).forEachIndexed { slot, s ->
            val (x, y, radius) = WarpFilter.onScreen(face, view, s.to, RADIUS)
            val (fromX, fromY) = view.onScreen(transformPoint(face.toCamera, s.from))
            at[slot * 4] = x
            at[slot * 4 + 1] = y
            at[slot * 4 + 2] = radius
            at[slot * 4 + 3] = 1f
            move[slot * 4] = x - fromX
            move[slot * 4 + 1] = y - fromY
        }
        return Bend.Smears(at, move)
    }

    private fun keep(stroke: Stroke) {
        if (length(stroke) < 0.001f) return
        strokes += stroke
        while (strokes.size > SLOTS) strokes.removeAt(0)
    }

    private fun length(s: Stroke) = hypot(s.to.x - s.from.x, s.to.y - s.from.y)

    /** Where a point on the screen lands on the face, taken as a flat plane just in front of the
     *  cheeks. */
    private fun onFace(touch: Pair<Float, Float>, face: Face, view: View): Vec3? {
        val start = transformPoint(face.fromCamera, Vec3.ZERO)
        val ray = transformDirection(face.fromCamera, view.ray(touch.first, touch.second))
        if (abs(ray.z) < 1e-6f) return null
        val t = (PLANE - start.z) / ray.z
        return if (t > 0) start + ray * t else null
    }

    private companion object {
        /** How many strokes stay on the face; the oldest springs back when there are more. */
        const val SLOTS = 12

        /** The finger's reach on the face, in meters. */
        const val RADIUS = 0.035f
        const val PLANE = 0.05f
    }
}
