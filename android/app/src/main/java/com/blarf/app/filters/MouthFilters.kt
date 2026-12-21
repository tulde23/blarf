package com.blarf.app.filters

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.core.graphics.createBitmap
import com.blarf.app.camera.Face
import com.blarf.app.scene.Material
import com.blarf.app.scene.Node
import com.blarf.app.scene.ParticleSystem
import com.blarf.app.scene.Shapes
import com.blarf.app.scene.Spawn
import com.blarf.app.scene.Vec3
import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

/** A green, queasy face. Open your mouth and it all comes up: a chunky green stream. */
class PukeyFilter : FaceFilter("pukey", "Pukey", "🤮") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(Parts.faceMesh(Material(rgb(0.45, 0.8, 0.2)).apply {
            lit = false
            transparency = 0.38f
            writesDepth = false
        }))

        val mouth = Node(position = FaceSpot.mouth)
        mouth.name = "mouth"
        colors.forEachIndexed { i, color ->
            val across = i - 1f
            mouth.add(emitter("stream$i", Vec3(across * 0.006f, 0f, 0f), ParticleSystem(
                Parts.dot, size = 0.007f, life = 1.1f, speed = 0.32f, direction = Vec3(across * 0.12f, -0.25f, 1f),
                spread = 8f, gravity = -1.4f, color = color, from = Spawn.Ball(0.005f), fades = false,
            )))
        }
        mouth.add(emitter("chunks", Vec3.ZERO, ParticleSystem(
            chunk, size = 0.011f, life = 1.1f, speed = 0.3f, direction = Vec3(0f, -0.25f, 1f),
            spread = 14f, gravity = -1.4f, spin = true, from = Spawn.Ball(0.006f), fades = false,
        )))
        add(mouth)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val mouth = node.child("mouth") ?: return
        val open = face.mouthOpen
        mouth.position = FaceSpot.mouth.copy(y = FaceSpot.mouth.y - open * 0.02f)  // follow the jaw down
        val rate = if (open > 0.3f) 60 + 140 * open else 0f
        for (i in colors.indices) mouth.child("stream$i")?.emit(rate)
        mouth.child("chunks")?.emit(rate * 0.25f)
    }

    private companion object {
        val colors = listOf(rgb(0.55, 0.78, 0.15), rgb(0.75, 0.8, 0.25), rgb(0.4, 0.62, 0.12))

        /** A lumpy yellow-green blob. */
        val chunk: Bitmap by lazy {
            val image = createBitmap(48, 48)
            val canvas = Canvas(image)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = rgb(0.85, 0.82, 0.3) }
            for ((x, y, r) in listOf(Triple(24f, 24f, 14f), Triple(14f, 20f, 9f), Triple(32f, 30f, 10f), Triple(22f, 34f, 8f))) {
                canvas.drawCircle(x, y, r, paint)
            }
            image
        }
    }
}

/** Flies buzz round your head. Open your mouth and out come the poops. */
class PoopMouthFilter : FaceFilter("poop", "Poop Mouth", "💩") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(emitter("mouth", FaceSpot.mouth, ParticleSystem(
            Emoji.image("💩"), size = 0.022f, life = 1.3f, speed = 0.28f, direction = Vec3(0f, -0.15f, 1f),
            spread = 20f, gravity = -1.1f, spin = true, from = Spawn.Ball(0.006f), fades = false,
        )))

        val orbit = Node(position = Vec3(0f, 0.03f, 0f))
        for (i in 0 until 3) {
            val angle = i / 3f * TURN
            orbit.add(Emoji.sticker("🪰", 0.018f, Vec3(sin(angle) * 0.12f, i * 0.025f - 0.01f, cos(angle) * 0.12f)).apply {
                billboard = true
                bob(0.015f, 0.5f + i * 0.15f)
            })
        }
        orbit.spin(2.5f)
        add(orbit)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val mouth = node.child("mouth") ?: return
        val open = face.mouthOpen
        mouth.position = FaceSpot.mouth.copy(y = FaceSpot.mouth.y - open * 0.02f)
        mouth.emit(if (open > 0.3f) 6 + 14 * open else 0f)
    }
}

/** Bunny teeth and a carrot. Every chomp (open, then shut) bites a piece off; when it's gone, a
 *  new one pops in. */
class CarrotFilter : FaceFilter("carrot", "Carrot", "🥕") {
    // Render thread only.
    private var eaten = 0
    private var wasOpen = false
    private var clock = 0f
    private var crumbsUntil = 0f

    override fun make() = Node().apply {
        add(Parts.occluder())
        val tooth = Parts.material(grey(0.98), shiny = true)
        for (side in SIDES) {
            add(part(Shapes.box(0.0062f, 0.0095f, 0.002f), tooth, Vec3(side * 0.0034f, FaceSpot.mouth.y - 0.003f, FaceSpot.mouth.z + 0.004f)))
        }

        // The carrot sticks out of the corner of the mouth, thin end in the mouth.
        val mouth = Node(position = Vec3(0.006f, FaceSpot.mouth.y, FaceSpot.mouth.z))
        mouth.name = "mouth"
        val carrot = Node()
        // Its +y runs out of the mouth: mostly sideways, a bit down and toward the camera. Tipped
        // toward the camera about x, then swung round about z.
        val out = OUT * (1 / sqrt(OUT.x * OUT.x + OUT.y * OUT.y + OUT.z * OUT.z))
        carrot.euler = Vec3(asin(out.z), 0f, atan2(-out.x, out.y))
        val stick = Node()
        stick.name = "stick"
        stick.add(part(Shapes.frustum(0.0085f, 0.0035f, 1f), Parts.material(rgb(1.0, 0.5, 0.1)), Vec3(0f, 0.5f, 0f)))
        carrot.add(stick)
        val leaves = Node()
        leaves.name = "leaves"
        val leaf = Parts.material(rgb(0.25, 0.7, 0.2))
        for ((k, tilt) in listOf(-0.45f, 0f, 0.45f).withIndex()) {
            leaves.add(Parts.cone(0.003f, if (k == 1) 0.03f else 0.024f, leaf).apply { euler = Vec3(0f, 0f, tilt) })
        }
        carrot.add(leaves)
        mouth.add(carrot)

        mouth.add(emitter("crumbs", Vec3.ZERO, ParticleSystem(
            Parts.dot, size = 0.004f, life = 0.7f, speed = 0.15f, direction = Vec3(0f, 0.3f, 1f), spread = 70f,
            gravity = -0.9f, color = rgb(1.0, 0.55, 0.15), from = Spawn.Ball(0.006f),
        )))
        add(mouth)
        eaten = 0
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val mouth = node.child("mouth") ?: return
        val open = face.mouthOpen
        mouth.position = Vec3(0.006f, FaceSpot.mouth.y - open * 0.012f, FaceSpot.mouth.z)
        clock += steps / 60
        if (open > 0.35f) {
            wasOpen = true
        } else if (wasOpen && open < 0.15f) {
            wasOpen = false
            eaten += 1
            if (eaten > BITES) eaten = 0  // a fresh carrot
            crumbsUntil = clock + 0.18f
        }
        mouth.child("crumbs")?.emit(if (clock < crumbsUntil && eaten > 0) 400f else 0f)
        val length = FULL_LENGTH * (1 - eaten.toFloat() / (BITES + 1))
        node.child("stick")?.scale = Vec3(1f, length, 1f)
        node.child("leaves")?.position = Vec3(0f, length, 0f)
    }

    private companion object {
        const val BITES = 5
        const val FULL_LENGTH = 0.075f
        val OUT = Vec3(0.8f, -0.35f, 0.5f)
    }
}

/** Your own lips, made thin or huge by the slider (a funhouse warp, like Big Ears). Pucker up to
 *  blow kisses. */
class LipsFilter : WarpFilter("lips", "Lips", "💋", { f ->
    // Measured from the lips themselves, so the bottom one goes down with the jaw.
    listOf(
        Spot(f.lip(upper = true) + Vec3(0f, 0.008f, 0.006f), 0.029f, 0.82f),
        Spot(f.lip(upper = false) + Vec3(0f, -0.008f, 0.004f), 0.031f, 0.82f),
    )
}) {
    override fun make() = Node().apply {
        add(emitter("kisses", FaceSpot.mouth + Vec3(0f, 0f, 0.01f),
            emojis("💋", 0.013f, 1.4f, 0.14f, Vec3(0f, 0.5f, 1f), 25f, 0.05f, from = Spawn.Ball(0.004f))))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("kisses")?.emit(if (face.pucker > 0.45f) 4f else 0f)
    }
}
