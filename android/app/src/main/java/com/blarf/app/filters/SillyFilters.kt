package com.blarf.app.filters

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import com.blarf.app.camera.Face
import com.blarf.app.scene.Material
import com.blarf.app.scene.Node
import com.blarf.app.scene.ParticleSystem
import com.blarf.app.scene.Shapes
import com.blarf.app.scene.Spawn
import com.blarf.app.scene.Vec3
import com.blarf.app.scene.transformDirection
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

/** Giant googly eyes whose pupils slosh around when you move your head, and squint when you blink. */
class GooglyFilter : FaceFilter("googly", "Googly", "👀") {
    // The pupils' springy wobble.
    private val x = FloatArray(2)
    private val y = FloatArray(2)
    private val speedX = FloatArray(2)
    private val speedY = FloatArray(2)
    private var last: Vec3? = null

    override fun make() = Node().apply {
        val white = Parts.material(Color.WHITE, shiny = true)
        val black = Parts.material(grey(0.05), shiny = true)
        val flat = Vec3(QUARTER_TURN, 0f, 0f)
        for (i in 0 until 2) {
            val eye = Node()
            eye.name = "eye$i"
            eye.add(part(Shapes.cylinder(0.022f, 0.004f), white, turn = flat))
            eye.add(part(Shapes.torus(0.022f, 0.0016f), black, turn = flat))
            val pupil = part(Shapes.sphere(0.009f), black, Vec3(0f, 0f, 0.003f), scale = Vec3(1f, 1f, 0.4f))
            pupil.name = "pupil$i"
            eye.add(pupil)
            add(eye)
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        // Which way is down, seen from the face; and how far the head just moved.
        val down = transformDirection(face.fromCamera, Vec3(0f, -1f, 0f))
        val place = Vec3(face.toCamera[12], face.toCamera[13], face.toCamera[14])
        val moved = last?.let { transformDirection(face.fromCamera, place - it) } ?: Vec3.ZERO
        last = place
        val pull = min(1f, 0.25f * steps)
        val drag = 0.8f.pow(steps)
        for (i in 0 until 2) {
            speedX[i] = (speedX[i] + (down.x * REACH - x[i]) * pull - moved.x * 3) * drag
            speedY[i] = (speedY[i] + (down.y * REACH - y[i]) * pull - moved.y * 3) * drag
            x[i] += speedX[i] * steps
            y[i] += speedY[i] * steps
            val length = hypot(x[i], y[i])
            if (length > REACH) {
                x[i] *= REACH / length
                y[i] *= REACH / length
            }
            val eye = node.child("eye$i") ?: continue
            val center = face.eye(left = i == 0)
            eye.position = center + Vec3(0f, 0f, 0.026f)
            eye.scale = Vec3(1f, 1 - face.amount(if (i == 0) "eyeBlinkLeft" else "eyeBlinkRight") * 0.8f, 1f)
            node.child("pupil$i")?.position = Vec3(x[i], y[i], 0.003f)
        }
    }

    private companion object {
        const val REACH = 0.011f
    }
}

/** A bubblegum bubble that grows while you pucker or puff your cheeks, then pops. */
class BubblegumFilter : FaceFilter("bubblegum", "Bubblegum", "🫧") {
    private var size = 0f       // 0 (none) to 1 (about to pop)
    private var popping = 0f    // sixtieths of a second left of the pop's burst
    private var resting = 0f    // a short pause after a pop before the next bubble

    override fun make() = Node().apply {
        add(Parts.occluder())
        val pink = rgb(1.0, 0.45, 0.72)
        val bubble = Parts.ball(RADIUS, Parts.material(pink, shiny = true).apply { transparency = 0.88f }, FaceSpot.mouth)
        bubble.name = "bubble"
        bubble.hidden = true
        add(bubble)
        add(emitter("pop", FaceSpot.mouth + Vec3(0f, 0f, 0.04f),
            ParticleSystem(Parts.dot, 0.008f, 0.6f, 0.3f, Vec3(0f, 0f, 1f), 180f, -0.4f, color = pink),
            ParticleSystem(Emoji.word("POP!", Color.WHITE, rgb(0.9, 0.2, 0.5)), 0.05f, 0.6f, 0.05f, Vec3(0f, 1f, 0.5f), 20f, 0f)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val blowing = max(face.pucker, face.puff) > 0.35f
        if (resting > 0) resting -= steps
        else if (blowing) size += 0.011f * steps
        else size = max(0f, size - 0.03f * steps)

        val pop = node.child("pop")
        if (size >= 1) {
            size = 0f
            popping = 4f
            resting = 30f
            pop?.particles?.first()?.birthRate = 2500f
            pop?.particles?.last()?.birthRate = 40f
        } else if (popping > 0) {
            popping -= steps
            if (popping <= 0) pop?.emit(0f)
        }

        val bubble = node.child("bubble") ?: return
        bubble.hidden = size < 0.03f
        val s = 0.15f + size * 0.85f
        bubble.scale = Vec3.ONE * s
        // It sits in front of the lips, growing outward.
        bubble.position = FaceSpot.mouth + Vec3(0f, 0f, 0.006f + RADIUS * s)
    }

    private companion object {
        const val RADIUS = 0.045f
    }
}

/** Pixel sunglasses that drop out of the air onto your eyes. Raise your eyebrows and they fly up
 *  above your head; raise them again and they drop back down. */
class CoolFilter : FaceFilter("cool", "Cool", "😎") {
    private var on = true
    private var armed = true  // eyebrows came back down since the last switch
    private var drop = 0f     // 0 up above the head, 1 on the eyes

    override fun make() = Node().apply {
        on = true
        drop = 0f
        val shades = Emoji.sticker(pixelShades, 0.14f, Vec3(0f, PARKED, 0.08f))
        shades.name = "shades"
        add(shades)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        if (armed && face.browsUp > 0.5f) {
            on = !on
            armed = false
        } else if (face.browsUp < 0.25f) {
            armed = true
        }
        // Falls fast with a little settle; rises a bit slower.
        drop += ((if (on) 1f else 0f) - drop) * (1 - (if (on) 0.78f else 0.88f).pow(steps))
        node.child("shades")?.position = Vec3(0f, PARKED + (FaceSpot.EYE_LINE - PARKED) * drop, 0.075f)
    }

    companion object {
        private const val PARKED = 0.16f

        /** Blocky black sunglasses with white glints. X is black, W is white. */
        val rows = listOf(
            "XXXXXXXXXXXXXXXXXXXXXXXXXX",
            "..XWWXXXXXX..XWWXXXXXX....",
            "..XXWWXXXXX..XXWWXXXXX....",
            "..XXXXXXXXX..XXXXXXXXX....",
            "...XXXXXXX....XXXXXXX.....",
        )

        private val pixelShades: Bitmap by lazy {
            val cell = 12
            val side = cell * 26
            val image = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(image)
            val paint = Paint()
            val top = (side - cell * rows.size) / 2f
            rows.forEachIndexed { r, row ->
                row.forEachIndexed { c, ch ->
                    if (ch != '.') {
                        paint.color = if (ch == 'W') Color.WHITE else Color.BLACK
                        val x = c * cell + cell * 1.5f
                        canvas.drawRect(x, top + r * cell, x + cell, top + (r + 1) * cell, paint)
                    }
                }
            }
            image
        }
    }
}

/** Angry eyebrows. Frown or puff your cheeks and you go red, with steam out of your ears. */
class SteamyFilter : FaceFilter("steamy", "Steamy", "😤") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val blush = Material(rgb(1.0, 0.1, 0.1)).apply {
            lit = false
            transparency = 0f
            writesDepth = false
        }
        add(Parts.faceMesh(blush).apply { name = "red" })
        val brow = Parts.material(rgb(0.18, 0.1, 0.06))
        for (side in SIDES) {
            val b = part(Shapes.box(0.036f, 0.008f, 0.006f), brow, Vec3(side * 0.032f, 0.05f, 0.068f))
            b.name = if (side < 0) "browL" else "browR"
            add(b)
            add(emitter("steam", Vec3(side * 0.075f, 0.005f, -0.01f),
                ParticleSystem(Parts.dot, 0.025f, 1.2f, 0.12f, Vec3(side * 0.6f, 1f, 0f), 15f, 0.05f, color = Color.argb(204, 255, 255, 255))))
        }
        add(Emoji.sticker("💢", 0.03f, Vec3(0.05f, 0.075f, 0.07f)).apply { name = "anger" })
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val mad = min(1f, max(face.browsDown, face.puff) * 1.3f)
        node.child("red")?.material?.transparency = mad * 0.5f
        node.child("browL")?.euler = Vec3(0f, 0f, -(0.2f + mad * 0.45f))
        node.child("browR")?.euler = Vec3(0f, 0f, 0.2f + mad * 0.45f)
        node.each("steam") { it.emit(if (mad > 0.45f) 30f else 0f) }
        node.child("anger")?.scale = Vec3.ONE * max(0.001f, mad * 1.2f)
    }
}

/** A pale ghost face with little ghosts circling your head. Open wide for a BOO! */
class BooFilter : FaceFilter("boo", "Boo", "👻") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(Parts.faceMesh(Material(rgb(0.93, 0.95, 1.0)).apply {
            lit = false
            transparency = 0.62f
            writesDepth = false
        }))
        val orbit = Node(position = Vec3(0f, 0.05f, -0.02f))
        for (i in 0 until 3) {
            val angle = i / 3f * TURN
            orbit.add(Emoji.sticker("👻", 0.04f, Vec3(sin(angle) * 0.13f, i * 0.02f, cos(angle) * 0.13f)).apply {
                billboard = true
                bob(0.012f, 1.4f + i * 0.3f)
            })
        }
        orbit.spin(6f)
        add(orbit)
        add(Emoji.sticker(Emoji.word("BOO!", Color.WHITE, rgb(0.35, 0.2, 0.6)), 0.12f, FaceSpot.mouth + Vec3(0f, -0.035f, 0.04f)).apply {
            name = "boo"
            scale = Vec3.ONE * 0.001f
        })
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("boo")?.scale = Vec3.ONE * ((face.mouthOpen - 0.25f) * 2.2f).coerceIn(0.001f, 1f)
    }
}

/** Heart cheeks, and hearts floating up when you smile. */
class LoveFilter : FaceFilter("love", "Love", "💕") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        for (side in SIDES) {
            add(Emoji.sticker("💗", 0.025f, Vec3(side * 0.05f, -0.015f, 0.06f)).apply {
                euler = Vec3(0f, 0f, side * 0.25f)
                idle = { t -> pulse = 1 + 0.25f * wave(t, 0.8f) }
            })
        }
        val cloud = Spawn.Box(0.18f, 0.1f, 0.02f)
        add(emitter("hearts", Vec3(0f, 0.04f, 0.02f),
            emojis("💖", 0.02f, 2.2f, 0.06f, Vec3(0f, 1f, 0.2f), 40f, 0.04f, from = cloud),
            emojis("💕", 0.018f, 2.2f, 0.05f, Vec3(0f, 1f, 0.2f), 40f, 0.04f, from = cloud)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("hearts")?.emit(1 + 20 * face.smile)
    }
}

/** A striped party hat, and confetti when you open your mouth. */
class PartyFilter : FaceFilter("party", "Party", "🥳") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val hat = Parts.cone(0.045f, 0.1f, Parts.textured(stripes))
        hat.position = Vec3(0.03f, 0.105f, 0f)
        hat.euler = Vec3(0f, 0f, -0.35f)
        hat.add(Parts.ball(0.012f, Parts.material(SystemColor.yellow), Vec3(0f, 0.1f, 0f)))
        add(hat)
        add(emitter("confetti", FaceSpot.mouth,
            emojis("🎉", 0.016f, 1.6f, 0.35f, Vec3(0f, 0.7f, 1f), 45f, -0.6f, spin = true),
            emojis("🎊", 0.016f, 1.6f, 0.3f, Vec3(0f, 0.7f, 1f), 50f, -0.6f, spin = true)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("confetti")?.emit(if (face.mouthOpen > 0.35f) 40f else 0f)
    }

    private companion object {
        val stripes by lazy { Parts.stripes(listOf(SystemColor.pink, SystemColor.yellow, SystemColor.teal, SystemColor.purple)) }
    }
}

/** A droopy nightcap, and Z's when you close your eyes or yawn. */
class SleepyFilter : FaceFilter("sleepy", "Sleepy", "😴") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val cap = Parts.cone(0.075f, 0.14f, Parts.textured(stripes))
        cap.position = Vec3(0f, 0.085f, -0.01f)
        cap.euler = Vec3(0f, 0f, -0.7f)
        cap.add(Parts.ball(0.016f, Parts.material(Color.WHITE), Vec3(0f, 0.14f, 0f)))
        add(cap)
        add(emitter("zzz", Vec3(-0.06f, 0.08f, 0.03f), emojis("💤", 0.03f, 2.5f, 0.05f, Vec3(-0.5f, 1f, 0f), 20f, 0.03f)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("zzz")?.emit(if (face.eyesClosed > 0.55f || face.mouthOpen > 0.55f) 3f else 0f)
    }

    private companion object {
        val stripes by lazy { Parts.stripes(listOf(rgb(0.3, 0.45, 0.95), Color.WHITE), count = 6) }
    }
}
