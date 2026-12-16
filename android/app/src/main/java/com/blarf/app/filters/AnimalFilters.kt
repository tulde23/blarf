package com.blarf.app.filters

import android.graphics.Color
import com.blarf.app.camera.Face
import com.blarf.app.scene.Material
import com.blarf.app.scene.Node
import com.blarf.app.scene.ParticleSystem
import com.blarf.app.scene.Shapes
import com.blarf.app.scene.Spawn
import com.blarf.app.scene.Vec3
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** Floppy ears, a shiny nose, and a tongue that comes out when the mouth opens. */
class DogFilter : FaceFilter("dog", "Pup", "🐶") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val fur = Parts.material(rgb(0.55, 0.36, 0.20))
        val pink = Parts.material(rgb(1.0, 0.62, 0.72))
        for (side in SIDES) {
            val ear = part(Shapes.sphere(0.035f), fur, Vec3(side * 0.065f, FaceSpot.TOP_OF_HEAD, -0.005f),
                turn = Vec3(0f, 0f, -side * 0.4f), scale = Vec3(0.55f, 1.3f, 0.25f))
            ear.add(part(Shapes.sphere(0.026f), pink, Vec3(0f, -0.003f, 0.012f)))
            add(ear)
        }
        add(part(Shapes.sphere(0.014f), Parts.material(Color.BLACK, shiny = true), FaceSpot.noseTip, scale = Vec3(1.4f, 1f, 0.9f)))

        val tongue = Node(Shapes.capsule(0.014f, 0.05f), Parts.material(rgb(1.0, 0.35, 0.5), shiny = true), FaceSpot.mouth)
        tongue.name = "tongue"
        tongue.pivot = Vec3(0f, 0.025f, 0f)  // hang from its top edge
        tongue.hidden = true
        add(tongue)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val tongue = node.child("tongue") ?: return
        val open = face.mouthOpen
        tongue.hidden = open < 0.2f
        tongue.scale = Vec3(1f, 0.3f + open * 1.3f, 0.35f)
    }
}

/** The title track: open your mouth and a rainbow pours out. */
class BlarfFilter : FaceFilter("blarf", "Blarf", "🌈") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        // Six streams side by side, one to a color, fanning out as they fall.
        val mouth = Node(position = FaceSpot.mouth)
        mouth.name = "mouth"
        bands.forEachIndexed { i, color ->
            val across = i - 2.5f
            mouth.add(emitter("band$i", Vec3(across * 0.005f, 0f, 0f), ParticleSystem(
                Parts.dot, size = 0.009f, life = 1.2f, speed = 0.3f,
                direction = Vec3(across * 0.09f, -0.2f, 1f),  // out of the mouth, a little downward
                spread = 4f, gravity = -1.2f, color = color, fades = false,
            )))
        }
        add(mouth)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val mouth = node.child("mouth") ?: return
        val open = face.mouthOpen
        mouth.position = FaceSpot.mouth.copy(y = FaceSpot.mouth.y - open * 0.02f)  // follow the jaw down
        for (i in bands.indices) mouth.child("band$i")?.emit(if (open > 0.3f) 80 + 170 * open else 0f)
    }

    private companion object {
        val bands = listOf(rgb(1.0, 0.3, 0.43), rgb(1.0, 0.55, 0.26), rgb(1.0, 0.82, 0.25), rgb(0.24, 0.81, 0.57), rgb(0.3, 0.62, 1.0), rgb(0.61, 0.36, 0.9))
    }
}

/** Green skin and wobbly antennae whose tips swell when the eyebrows go up. */
class AlienFilter : FaceFilter("alien", "Alien", "👽") {
    override fun make() = Node().apply {
        add(Parts.faceMesh(Parts.material(rgb(0.35, 0.85, 0.30), glow = rgb(0.04, 0.18, 0.04))))
        val stalk = Parts.material(rgb(0.30, 0.75, 0.25))
        val bulb = Parts.material(rgb(0.85, 1.0, 0.3), shiny = true, glow = rgb(0.5, 0.7, 0.1))
        for (side in SIDES) {
            val antenna = Node(position = Vec3(side * 0.025f, FaceSpot.TOP_OF_HEAD + 0.005f, 0.02f))
            antenna.euler = Vec3(0f, 0f, -side * 0.3f)
            antenna.add(part(Shapes.cylinder(0.0025f, 0.07f), stalk, Vec3(0f, 0.035f, 0f)))
            val tip = part(Shapes.sphere(0.009f), bulb, Vec3(0f, 0.072f, 0f))
            tip.name = "tip"
            antenna.add(tip)
            antenna.idle = { t -> twist = Vec3(0f, 0f, side * 0.25f * wave(t, 0.9f)) }
            add(antenna)
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.each("tip") { it.scale = Vec3.ONE * (1 + face.browsUp * 1.2f) }
    }
}

/** Tall ears (one flopped over until you raise your eyebrows), whiskers, and buck teeth. */
class BunnyFilter : FaceFilter("bunny", "Bunny", "🐰") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val white = Parts.material(grey(0.97))
        val pink = Parts.material(rgb(1.0, 0.65, 0.75))
        for (side in SIDES) {
            val ear = Node(position = Vec3(side * 0.03f, 0.095f, -0.005f))
            ear.name = if (side > 0) "floppy" else "ear"
            ear.euler = Vec3(0f, 0f, -side * 0.18f)
            val outer = part(Shapes.capsule(0.018f, 0.11f), white, Vec3(0f, 0.055f, 0f), scale = Vec3(1f, 1f, 0.35f))
            outer.add(part(Shapes.capsule(0.011f, 0.08f), pink, Vec3(0f, 0f, 0.012f)))
            ear.add(outer)
            add(ear)
        }
        add(Parts.ball(0.009f, pink, FaceSpot.noseTip))
        add(Parts.whiskers(grey(0.25)))

        val teeth = Node(position = Vec3(0f, -0.04f, 0.066f))
        teeth.name = "teeth"
        for (side in SIDES) teeth.add(part(Shapes.box(0.0075f, 0.012f, 0.003f), white, Vec3(side * 0.0042f, 0f, 0f)))
        add(teeth)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val perk = min(1f, face.browsUp * 2)
        node.child("floppy")?.euler = Vec3(0f, 0f, -0.18f - 1.3f * (1 - perk))
        node.child("teeth")?.hidden = face.mouthOpen < 0.12f && face.smile < 0.3f
    }
}

/** Pointy ears that flatten when you frown, a pink nose, and whiskers that twitch when you smile. */
class KittyFilter : FaceFilter("kitty", "Kitty", "🐱") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val fur = Parts.material(rgb(1.0, 0.6, 0.25))
        val pink = Parts.material(rgb(1.0, 0.62, 0.72))
        for (side in SIDES) {
            val ear = Node(position = Vec3(side * 0.05f, 0.088f, -0.005f))
            ear.name = "ear"
            ear.euler = Vec3(0f, 0f, -side * 0.3f)
            ear.add(part(Shapes.pyramid(0.045f, 0.05f, 0.012f), fur))
            ear.add(part(Shapes.pyramid(0.028f, 0.032f, 0.006f), pink, Vec3(0f, 0.003f, 0.005f)))
            add(ear)
        }
        add(part(Shapes.sphere(0.008f), pink, FaceSpot.noseTip.copy(z = FaceSpot.noseTip.z + 0.002f), scale = Vec3(1.3f, 0.9f, 0.8f)))
        add(Parts.whiskers(grey(0.15)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val grumpy = face.browsDown
        node.each("ear") { it.euler = it.euler.copy(x = -grumpy * 0.9f) }
        node.child("whiskers")?.position = Vec3(0f, face.smile * 0.006f, 0f)
    }
}

/** A pink snout that puffs up with your cheeks, and floppy pig ears. */
class PiggyFilter : FaceFilter("piggy", "Piggy", "🐷") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val pink = Parts.material(rgb(1.0, 0.62, 0.72), shiny = true)
        val dark = Parts.material(rgb(0.75, 0.3, 0.42))
        // The cylinder's axis turns to point out of the face, so its front is local +y.
        val snout = part(Shapes.cylinder(0.02f, 0.022f), pink, Vec3(0f, -0.01f, 0.07f), turn = Vec3(QUARTER_TURN, 0f, 0f))
        snout.name = "snout"
        for (side in SIDES) {
            snout.add(part(Shapes.sphere(0.0045f), dark, Vec3(side * 0.007f, 0.011f, 0f), scale = Vec3(0.8f, 0.4f, 1.3f)))
        }
        add(snout)
        for (side in SIDES) {
            add(part(Shapes.pyramid(0.04f, 0.045f, 0.01f), pink, Vec3(side * 0.06f, 0.088f, 0f), turn = Vec3(0.5f, 0f, -side * 0.5f)))
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val s = 1 + face.puff * 0.6f + face.sneer * 0.3f
        node.child("snout")?.scale = Vec3(s, 1f, s)
    }
}

/** Green skin, bug eyes on top that look where you look, a tongue that shoots out, and a fly. */
class FroggyFilter : FaceFilter("froggy", "Froggy", "🐸") {
    override fun make() = Node().apply {
        add(Parts.faceMesh(Parts.material(rgb(0.45, 0.8, 0.3))))
        val green = Parts.material(rgb(0.4, 0.75, 0.28))
        val white = Parts.material(Color.WHITE, shiny = true)
        val black = Parts.material(Color.BLACK, shiny = true)
        for (side in SIDES) {
            val bump = Parts.ball(0.026f, green, Vec3(side * 0.036f, 0.078f, 0.03f))
            val eyeball = Parts.ball(0.022f, white, Vec3(0f, 0.006f, 0.008f))
            val pupil = Parts.ball(0.01f, black, Vec3(0f, 0f, 0.018f))
            pupil.name = "pupil"
            eyeball.add(pupil)
            bump.add(eyeball)
            add(bump)
        }
        val tongue = Node(Shapes.capsule(0.008f, 0.1f), Parts.material(rgb(1.0, 0.3, 0.4), shiny = true), FaceSpot.mouth)
        tongue.name = "tongue"
        tongue.pivot = Vec3(0f, -0.05f, 0f)  // grow from its base
        tongue.euler = Vec3(QUARTER_TURN, 0f, 0f)  // and point it at the camera
        tongue.hidden = true
        add(tongue)

        val orbit = Node(position = Vec3(0f, 0.03f, 0f))
        orbit.add(Emoji.sticker("🪰", 0.025f, Vec3(0.12f, 0f, 0f)).apply { billboard = true })
        orbit.spin(3f)
        add(orbit)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val (x, y) = face.look
        val length = max(0.001f, hypot(x, y))
        val reach = min(length * 1.5f, 1f) * 0.008f
        node.each("pupil") { it.position = Vec3(x / length * reach, y / length * reach, 0.018f) }
        val open = face.mouthOpen
        node.child("tongue")?.let {
            it.hidden = open < 0.35f
            it.scale = Vec3(1f, 0.4f + open * 1.6f, 1f)
        }
    }
}

/** Big fish lips that pucker, and bubbles when you puff your cheeks or pucker up. */
class FishyFilter : FaceFilter("fishy", "Fishy", "🐠") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val lips = part(Shapes.torus(0.016f, 0.007f), Parts.material(rgb(1.0, 0.35, 0.55), shiny = true),
            FaceSpot.mouth + Vec3(0f, 0f, 0.004f), turn = Vec3(QUARTER_TURN, 0f, 0f))
        lips.name = "lips"
        add(lips)
        val fin = Parts.material(rgb(1.0, 0.55, 0.2)).apply { transparency = 0.85f }
        for (side in SIDES) {
            add(part(Shapes.pyramid(0.03f, 0.04f, 0.004f), fin, Vec3(side * 0.078f, -0.01f, 0f), turn = Vec3(0f, 0f, -side * 1.3f)))
        }
        add(emitter("bubbles", FaceSpot.mouth, emojis("🫧", 0.02f, 2.5f, 0.08f, Vec3(0f, 0.5f, 1f), 30f, 0.12f)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val blow = max(face.puff, face.pucker)
        node.child("lips")?.scale = Vec3.ONE * (1 + face.pucker * 0.6f)
        node.child("bubbles")?.emit(if (blow > 0.3f) 14f else 0f)
    }
}

/** Antlers, fuzzy ears, and a glowing red nose that pulses, brighter when you open your mouth. */
class ReindeerFilter : FaceFilter("reindeer", "Reindeer", "🦌") {
    private var seconds = 0f

    override fun make() = Node().apply {
        add(Parts.occluder())
        val antler = Parts.material(rgb(0.55, 0.38, 0.22))
        val fur = Parts.material(rgb(0.6, 0.4, 0.25))
        for (side in SIDES) {
            val base = Node(position = Vec3(side * 0.045f, 0.095f, 0f))
            base.euler = Vec3(0f, 0f, -side * 0.35f)
            base.add(part(Shapes.cylinder(0.004f, 0.07f), antler, Vec3(0f, 0.035f, 0f)))
            for ((height, tilt, length) in listOf(Triple(0.03f, 0.9f, 0.03f), Triple(0.055f, 0.7f, 0.025f))) {
                base.add(part(Shapes.cylinder(0.0035f, length), antler,
                    Vec3(side * length * 0.4f, height + length * 0.3f, 0f), turn = Vec3(0f, 0f, -side * tilt)))
            }
            add(base)
            add(part(Shapes.sphere(0.02f), fur, Vec3(side * 0.075f, 0.06f, -0.01f),
                turn = Vec3(0f, 0f, -side * 0.9f), scale = Vec3(0.5f, 1f, 0.3f)))
        }
        val nose = Parts.ball(0.016f, Parts.material(Color.RED, shiny = true, glow = Color.RED), FaceSpot.noseTip + Vec3(0f, 0f, 0.004f))
        nose.name = "nose"
        add(nose)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        seconds += steps / 60
        val pulse = 0.5f + 0.5f * sin(seconds * 4)
        node.child("nose")?.material?.glowAmount = 0.2f + pulse * 0.5f + face.mouthOpen
    }
}

/** Dragon horns, and fire when you open your mouth. */
class DragonFilter : FaceFilter("dragon", "Dragon", "🐲") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val horn = Parts.material(rgb(0.95, 0.85, 0.55), shiny = true)
        val scale = Parts.material(rgb(0.2, 0.65, 0.35), shiny = true)
        for (side in SIDES) {
            val base = Node(position = Vec3(side * 0.05f, 0.09f, 0f))
            base.euler = Vec3(-0.5f, 0f, -side * 0.3f)
            base.add(Parts.cone(0.012f, 0.06f, horn))
            add(base)
        }
        for (i in 0 until 5) {  // spikes down the middle of the head
            val angle = 0.35f + i * 0.3f
            val spike = Node(position = Vec3(0f, sin(angle) * 0.1f + 0.01f, cos(angle) * 0.09f - 0.02f))
            spike.euler = Vec3((PI / 2).toFloat() - angle, 0f, 0f)
            spike.add(Parts.cone(0.008f, 0.02f, scale))
            add(spike)
        }
        add(emitter("fire", FaceSpot.mouth, ParticleSystem(
            Parts.dot, size = 0.013f, life = 0.9f, speed = 0.4f, direction = Vec3(0f, -0.1f, 1f), spread = 15f, gravity = 0.3f,
            colors = listOf(0f to Color.WHITE, 0.1f to Color.YELLOW, 0.35f to rgb(1.0, 0.5, 0.0), 0.65f to Color.RED, 1f to grey(0.3)),
        )))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val open = face.mouthOpen
        node.child("fire")?.emit(if (open > 0.3f) 400 + 800 * open else 0f)
    }
}

/** A pearly horn, rosy cheeks, and sparkles that pour off the horn when you smile. */
class UnicornFilter : FaceFilter("unicorn", "Unicorn", "🦄") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val horn = Node(position = Vec3(0f, 0.1f, 0.05f))
        horn.euler = Vec3(0.35f, 0f, 0f)
        horn.add(Parts.cone(0.011f, 0.075f, Parts.material(rgb(1.0, 0.93, 0.97), shiny = true, glow = rgb(0.25, 0.15, 0.25))))
        val gold = Parts.material(rgb(1.0, 0.8, 0.3), shiny = true)
        for (i in 0 until 4) {
            val height = 0.012f + i * 0.015f
            horn.add(part(Shapes.torus(0.011f * (1 - height / 0.075f), 0.0012f), gold, Vec3(0f, height, 0f)))
        }
        horn.add(emitter("sparkles", Vec3(0f, 0.075f, 0f),
            emojis("✨", 0.012f, 1.4f, 0.08f, Vec3(0f, 1f, 0.3f), 60f, -0.05f, spin = true),
            emojis("⭐", 0.008f, 1.4f, 0.06f, Vec3(0f, 1f, 0.3f), 70f, -0.05f, spin = true)))
        add(horn)
        val blush = Parts.material(rgb(1.0, 0.45, 0.65)).apply { transparency = 0.45f }
        for (side in SIDES) {
            add(part(Shapes.sphere(0.013f), blush, Vec3(side * 0.045f, -0.015f, 0.055f), scale = Vec3(1.2f, 0.8f, 0.3f)))
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("sparkles")?.emit(3 + 50 * face.smile)
    }
}

/** Your face in the middle of a sunflower, with a bee buzzing round. Smile and the petals open
 *  up and butterflies come out. */
class FlowerFilter : FaceFilter("flower", "Flower", "🌻") {
    private class Layer(val color: Int, val count: Int, val reach: Float)

    override fun make() = Node().apply {
        add(Parts.occluder())
        val petals = Node(position = Vec3(0f, 0.005f, -0.02f))
        petals.name = "petals"
        val layers = listOf(Layer(rgb(1.0, 0.6, 0.1), 12, 0.112f), Layer(rgb(1.0, 0.82, 0.15), 14, 0.1f))
        for ((n, layer) in layers.withIndex()) {
            val m: Material = Parts.material(layer.color)
            for (i in 0 until layer.count) {
                val pivot = Node()
                pivot.euler = Vec3(0f, 0f, (i + n * 0.5f) / layer.count * TURN)
                pivot.add(part(Shapes.sphere(0.03f), m, Vec3(0f, layer.reach, n * 0.004f), scale = Vec3(0.42f, 1f, 0.12f)))
                petals.add(pivot)
            }
        }
        petals.idle = { t -> twist = Vec3(0f, 0f, 0.12f * wave(t, 3.2f)) }
        add(petals)

        val orbit = Node(position = Vec3(0f, 0.03f, -0.02f))
        orbit.add(Emoji.sticker("🐝", 0.035f, Vec3(0.15f, 0f, 0f)).apply {
            billboard = true
            bob(0.015f, 0.6f)
        })
        orbit.spin(4f)
        add(orbit)
        add(emitter("butterflies", Vec3.ZERO,
            emojis("🦋", 0.03f, 2.5f, 0.06f, Vec3(0f, 1f, 0.3f), 70f, 0.02f, from = Spawn.Box(0.2f, 0.16f, 0.02f))))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val open = 1 + face.smile * 0.18f
        node.child("petals")?.scale = Vec3(open, open * 1.15f, 1f)  // faces are taller than wide
        node.child("butterflies")?.emit(if (face.smile > 0.4f) 3f else 0f)
    }
}
