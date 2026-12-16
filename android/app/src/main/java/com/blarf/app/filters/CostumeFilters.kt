package com.blarf.app.filters

import android.graphics.Bitmap
import android.graphics.Color
import com.blarf.app.camera.Face
import com.blarf.app.scene.Node
import com.blarf.app.scene.ParticleSystem
import com.blarf.app.scene.Shapes
import com.blarf.app.scene.Spawn
import com.blarf.app.scene.Vec3
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sign
import kotlin.math.sin

private val rainbow = listOf(
    rgb(1.0, 0.3, 0.43), rgb(1.0, 0.55, 0.26), rgb(1.0, 0.82, 0.25),
    rgb(0.24, 0.81, 0.57), rgb(0.3, 0.62, 1.0), rgb(0.61, 0.36, 0.9),
)
private val gold = rgb(1.0, 0.8, 0.2)

/** Heart-shaped pink sunglasses. */
class HeartShadesFilter : FaceFilter("hearts", "Hearts", "😍") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val frame = Parts.material(rgb(1.0, 0.2, 0.6), shiny = true)
        val lens = Parts.material(rgb(0.9, 0.1, 0.45), shiny = true).apply { transparency = 0.8f }
        for (side in SIDES) {
            add(part(Shapes.cutOut(heart(0.00045f), 0.0018f), lens, Vec3(side * 0.031f, FaceSpot.EYE_LINE, 0.062f)))
            add(part(Shapes.box(0.003f, 0.004f, 0.09f), frame, Vec3(side * 0.07f, FaceSpot.EYE_LINE + 0.006f, 0.018f)))
        }
        add(part(Shapes.box(0.018f, 0.004f, 0.003f), frame, Vec3(0f, FaceSpot.EYE_LINE + 0.006f, 0.063f)))
    }

    /** A heart 100 units wide, point down, counterclockwise from the point. */
    private fun heart(scale: Float): List<Pair<Float, Float>> {
        fun curve(t: Float, a: Float, b: Float, c: Float, d: Float): Float {
            val s = 1 - t
            return s * s * s * a + 3 * s * s * t * b + 3 * s * t * t * c + t * t * t * d
        }
        val right = (0 until 14).map { k -> val t = k / 14f; curve(t, 0f, 20f, 50f, 50f) to curve(t, -45f, -25f, -10f, 15f) } +
            (0 until 14).map { k -> val a = k / 14f * HALF_TURN; 25 + cos(a) * 25 to 15 + sin(a) * 25 }
        val left = listOf(0f to 15f) + right.drop(1).reversed().map { (x, y) -> -x to y }
        return (right + left).map { (x, y) -> x * scale to y * scale }
    }
}

/** A rainbow wig and a red nose that honks bigger when you open your mouth. */
class ClownFilter : FaceFilter("clown", "Clown", "🤡") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val nose = Parts.ball(0.018f, Parts.material(Color.RED, shiny = true), Vec3(0f, FaceSpot.noseTip.y, 0.08f))
        nose.name = "nose"
        add(nose)
        for (i in 0 until 13) {
            val angle = HALF_TURN * (0.08f + 0.84f * i / 12)
            add(Parts.ball(0.03f, Parts.material(rainbow[i % rainbow.size]),
                Vec3(cos(angle) * 0.095f, sin(angle) * 0.075f + 0.045f, -0.015f)))
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("nose")?.scale = Vec3.ONE * (1 + face.mouthOpen * 0.8f)
    }
}

/** Top hat, curly mustache that lifts when you smile, and a monocle that drops when you're
 *  surprised. */
class FancyFilter : FaceFilter("fancy", "Fancy", "🎩") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(Parts.topHat(grey(0.08), band = rgb(0.8, 0.1, 0.2)).apply {
            position = Vec3(0f, 0.108f, -0.008f)
            euler = Vec3(0f, 0f, 0.12f)
        })
        val brown = Parts.material(rgb(0.25, 0.15, 0.08))
        val stache = Node(position = Vec3(0f, -0.028f, 0.07f))
        stache.name = "stache"
        for (side in SIDES) {
            stache.add(part(Shapes.capsule(0.006f, 0.045f), brown, Vec3(side * 0.018f, 0f, 0f), turn = Vec3(0f, 0f, side * (QUARTER_TURN - 0.3f))))
            stache.add(part(Shapes.torus(0.007f, 0.0035f), brown, Vec3(side * 0.04f, 0.007f, 0f), turn = Vec3(QUARTER_TURN, 0f, 0f)))
        }
        add(stache)

        val monocle = Node()
        monocle.name = "monocle"
        val flat = Vec3(QUARTER_TURN, 0f, 0f)
        monocle.add(part(Shapes.torus(0.018f, 0.0018f), Parts.material(gold, shiny = true), turn = flat))
        val glass = Parts.material(rgb(0.8, 0.9, 1.0), shiny = true).apply { transparency = 0.3f }
        monocle.add(part(Shapes.cylinder(0.017f, 0.001f), glass, turn = flat))
        monocle.add(part(Shapes.cylinder(0.0007f, 0.07f), Parts.material(gold), Vec3(0.012f, -0.05f, -0.005f)))
        add(monocle)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("stache")?.position = Vec3(0f, -0.028f + face.smile * 0.006f, 0.07f)
        val eye = face.eye(left = false)
        node.child("monocle")?.position = Vec3(eye.x, eye.y - face.browsUp * 0.05f, eye.z + 0.022f)
    }
}

/** Polka-dot bandana, gold earring, and an eye patch that flips up when you raise your eyebrows. */
class PirateFilter : FaceFilter("pirate", "Pirate", "🏴‍☠️") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val cloth = Parts.textured(dots)
        add(part(Shapes.sphere(0.092f), cloth, Vec3(0f, 0.088f, -0.012f), scale = Vec3(1f, 0.55f, 1f)))
        for (tilt in listOf(-0.5f, 0.4f)) {
            add(part(Shapes.capsule(0.009f, 0.05f), cloth, Vec3(-0.07f, 0.06f, -0.06f), turn = Vec3(0f, 0f, tilt)))
        }
        val black = Parts.material(grey(0.05))
        val hinge = Node()  // at the top edge of the patch, so it flips up
        hinge.name = "patch"
        hinge.add(part(Shapes.cylinder(0.02f, 0.003f), black, Vec3(0f, -0.02f, 0f), turn = Vec3(QUARTER_TURN, 0f, 0f)))
        add(hinge)
        add(part(Shapes.box(0.15f, 0.004f, 0.002f), black, Vec3(0.01f, 0.055f, 0.058f), turn = Vec3(0f, 0f, -0.35f)))
        add(part(Shapes.torus(0.011f, 0.002f), Parts.material(gold, shiny = true), Vec3(-0.077f, -0.03f, -0.005f), turn = Vec3(0f, 0f, QUARTER_TURN)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val hinge = node.child("patch") ?: return
        val eye = face.eye(left = true)
        hinge.position = Vec3(eye.x, eye.y + 0.02f, eye.z + 0.02f)
        hinge.euler = Vec3(-min(1f, face.browsUp * 1.5f) * 1.6f, 0f, 0f)
    }

    private companion object {
        val dots: Bitmap by lazy { Parts.dots(rgb(0.85, 0.1, 0.15), Color.WHITE) }
    }
}

/** A gold crown with gems, sparkling more the more you smile. */
class RoyalFilter : FaceFilter("royal", "Royal", "👑") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val metal = Parts.material(gold, shiny = true, glow = rgb(0.3, 0.2, 0.0))
        val crown = Node(position = Vec3(0f, 0.112f, -0.012f))
        crown.euler = Vec3(-0.15f, 0f, 0f)
        crown.add(part(Shapes.tube(0.064f, 0.068f, 0.022f), metal))
        for (i in 0 until 8) {
            val angle = i / 8f * TURN
            crown.add(part(Shapes.pyramid(0.018f, 0.03f, 0.005f), metal,
                Vec3(sin(angle) * 0.066f, 0.011f, cos(angle) * 0.066f), turn = Vec3(0f, angle, 0f)))
        }
        val gems = listOf(SystemColor.red, SystemColor.blue, SystemColor.green, SystemColor.blue, SystemColor.red)
        for ((i, color) in gems.withIndex()) {
            val angle = (i - 2) * 0.3f
            crown.add(Parts.ball(0.005f, Parts.material(color, shiny = true), Vec3(sin(angle) * 0.069f, 0f, cos(angle) * 0.069f)))
        }
        add(crown)
        add(emitter("sparkles", Vec3(0f, 0.13f, 0f),
            emojis("✨", 0.012f, 1.2f, 0.04f, Vec3(0f, 1f, 0f), 90f, 0.02f, spin = true, from = Spawn.Box(0.14f, 0.02f, 0.1f))))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("sparkles")?.emit(4 + 40 * face.smile)
    }
}

/** Shiny metal skin, bolts, and an antenna bulb that lights up when you blink. */
class RobotFilter : FaceFilter("robot", "Robot", "🤖") {
    override fun make() = Node().apply {
        add(Parts.faceMesh(Parts.material(rgb(0.72, 0.76, 0.82), shiny = true)))
        val steel = Parts.material(grey(0.45), shiny = true)
        for (side in SIDES) {
            add(part(Shapes.cylinder(0.009f, 0.03f), steel, Vec3(side * 0.078f, 0.01f, -0.005f), turn = Vec3(0f, 0f, QUARTER_TURN)))
        }
        add(part(Shapes.cylinder(0.0025f, 0.05f), steel, Vec3(0f, 0.13f, 0f)))
        val bulb = Parts.ball(0.01f, Parts.material(Color.RED, shiny = true, glow = Color.RED), Vec3(0f, 0.16f, 0f))
        bulb.name = "bulb"
        add(bulb)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("bulb")?.material?.glowAmount = 0.15f + face.eyesClosed * 2
    }
}

/** A red hero mask and a lightning bolt. Open your mouth for POW! */
class HeroFilter : FaceFilter("hero", "Hero", "🦸") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        // Two halves, each turned back a little so the mask follows the curve of the face.
        val red = Parts.material(rgb(0.85, 0.1, 0.15), shiny = true)
        val outline = ring(0.033f, 0.018f, 4f)
        val hole = ring(0.015f, 0.009f, 2f)
        for (side in SIDES) {
            add(part(Shapes.cutOut(outline, 0.003f, hole), red, Vec3(side * 0.032f, FaceSpot.EYE_LINE, 0.054f), turn = Vec3(0f, side * 0.38f, 0f)))
        }
        add(Emoji.sticker("⚡", 0.035f, Vec3(0f, 0.075f, 0.075f)))

        val pow = Emoji.word("POW!", fill = rgb(1.0, 0.85, 0.1), outline = rgb(0.85, 0.1, 0.15))
        val zap = Emoji.word("ZAP!", fill = rgb(0.3, 0.8, 1.0), outline = rgb(0.1, 0.15, 0.5))
        add(emitter("pow", FaceSpot.mouth,
            ParticleSystem(pow, 0.06f, 0.9f, 0.25f, Vec3(0f, 0.4f, 1f), 60f, 0f),
            ParticleSystem(zap, 0.06f, 0.9f, 0.25f, Vec3(0f, 0.4f, 1f), 60f, 0f),
            emojis("💥", 0.04f, 0.7f, 0.3f, Vec3(0f, 0.3f, 1f), 70f, 0f)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("pow")?.emit(if (face.mouthOpen > 0.4f) 5f else 0f)
    }

    /** An oval (`squareness` 2) or a rounded rectangle (higher), counterclockwise. */
    private fun ring(halfWidth: Float, halfHeight: Float, squareness: Float) = (0 until 40).map { k ->
        val a = k / 40f * TURN
        fun bulge(v: Float) = sign(v) * abs(v).pow(2 / squareness)
        bulge(cos(a)) * halfWidth to bulge(sin(a)) * halfHeight
    }
}

/** A glass space helmet, stars drifting behind you, and rockets when you open your mouth. */
class AstronautFilter : FaceFilter("astronaut", "Astronaut", "🚀") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val glass = Parts.material(rgb(0.8, 0.9, 1.0), shiny = true).apply {
            transparency = 0.1f
            rim = 0.55f
            writesDepth = false
        }
        add(Parts.ball(0.16f, glass, Vec3(0f, 0.01f, 0f)))
        val white = Parts.material(grey(0.95))
        add(part(Shapes.torus(0.11f, 0.02f), white, Vec3(0f, -0.135f, 0f)))
        add(part(Shapes.cylinder(0.003f, 0.04f), white, Vec3(0.06f, 0.18f, 0f)))
        add(Parts.ball(0.009f, Parts.material(SystemColor.red, glow = SystemColor.red), Vec3(0.06f, 0.2f, 0f)))

        val sky = Spawn.Box(0.45f, 0.35f, 0.02f)
        val stars = emitter("stars", Vec3(0f, 0.02f, -0.15f),
            emojis("✨", 0.025f, 3f, 0.01f, Vec3(0f, 1f, 0f), 180f, 0f, from = sky),
            emojis("⭐", 0.02f, 3f, 0.01f, Vec3(0f, 1f, 0f), 180f, 0f, from = sky))
        stars.emit(4f)
        add(stars)
        add(emitter("rockets", FaceSpot.mouth, emojis("🚀", 0.035f, 1.4f, 0.22f, Vec3(0.4f, 1f, 0.6f), 25f, 0f)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("rockets")?.emit(if (face.mouthOpen > 0.4f) 4f else 0f)
    }
}

/** A starry wizard hat with a sparkling tip, and a long beard that moves with your jaw. Open your
 *  mouth to cast a spell. */
class WizardFilter : FaceFilter("wizard", "Wizard", "🧙") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val starry = Parts.textured(Parts.stars)
        val hat = Node(position = Vec3(0f, 0.085f, -0.01f))
        hat.euler = Vec3(0f, 0f, -0.15f)
        hat.add(part(Shapes.cylinder(0.11f, 0.005f), starry))
        hat.add(Parts.cone(0.068f, 0.17f, starry))
        hat.add(emitter("tip", Vec3(0f, 0.17f, 0f), emojis("✨", 0.018f, 1.2f, 0.04f, Vec3(0f, 1f, 0f), 90f, -0.03f)).apply { emit(6f) })
        add(hat)
        child("tip")?.emit(6f)

        // The beard hangs from the chin, pointing down, and drops when the jaw opens.
        val white = Parts.material(grey(0.97), glow = grey(0.25))
        val beard = Parts.cone(0.055f, 0.12f, white)
        beard.euler = Vec3(0f, 0f, HALF_TURN)
        beard.name = "beard"
        beard.position = Vec3(0f, -0.07f, 0.035f)
        add(beard)
        for (side in SIDES) {
            add(part(Shapes.sphere(0.012f), white, Vec3(side * 0.017f, -0.03f, 0.068f),
                turn = Vec3(0f, 0f, side * -0.3f), scale = Vec3(1.6f, 0.7f, 0.8f)))
        }
        add(emitter("spell", FaceSpot.mouth,
            emojis("✨", 0.025f, 1.3f, 0.2f, Vec3(0f, 0.3f, 1f), 35f, 0f, spin = true),
            emojis("🌟", 0.022f, 1.3f, 0.18f, Vec3(0f, 0.3f, 1f), 35f, 0f, spin = true)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("beard")?.position = Vec3(0f, -0.07f - face.mouthOpen * 0.03f, 0.035f)
        node.child("spell")?.emit(if (face.mouthOpen > 0.35f) 18f else 0f)
    }
}

/** Little red horns, a red glow, and fire off the horns when you frown. */
class DevilFilter : FaceFilter("devil", "Devil", "😈") {
    private val tint = Parts.material(rgb(0.9, 0.05, 0.1)).apply { transparency = 0.3f }

    override fun make() = Node().apply {
        add(Parts.occluder())
        add(Parts.faceMesh(tint))
        val red = Parts.material(rgb(0.85, 0.05, 0.1), shiny = true)
        for (side in SIDES) {
            val horn = Node(position = Vec3(side * 0.038f, 0.095f, 0.035f))
            horn.euler = Vec3(0.2f, 0f, -side * 0.45f)
            horn.add(Parts.cone(0.01f, 0.04f, red))
            horn.add(emitter("fire", Vec3(0f, 0.04f, 0f), emojis("🔥", 0.014f, 0.8f, 0.06f, Vec3(0f, 1f, 0f), 25f, 0.15f)))
            add(horn)
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val angry = face.browsDown
        tint.transparency = 0.2f + angry * 0.45f
        node.each("fire") { it.emit(if (angry > 0.3f) 30f else 0f) }
    }
}

/** A floating halo, flapping wings, and sparkles when you smile. */
class AngelFilter : FaceFilter("angel", "Angel", "😇") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val halo = part(Shapes.torus(0.055f, 0.006f), Parts.material(rgb(1.0, 0.88, 0.4), shiny = true, glow = rgb(0.5, 0.4, 0.15)), Vec3(0f, 0.15f, -0.005f))
        halo.bob(0.008f, 1.6f)
        add(halo)
        val feathers = Parts.material(Color.WHITE)
        for (side in SIDES) {
            val hinge = Node(position = Vec3(side * 0.06f, 0f, -0.06f))
            hinge.add(part(Shapes.sphere(0.05f), feathers, Vec3(side * 0.045f, 0.015f, 0f),
                turn = Vec3(0f, 0f, side * 0.5f), scale = Vec3(1f, 0.55f, 0.15f)))
            hinge.idle = { t -> twist = Vec3(0f, side * 0.5f * wave(t, 0.7f), 0f) }
            add(hinge)
        }
        add(emitter("sparkles", Vec3(0f, 0.15f, 0f),
            emojis("✨", 0.01f, 1.2f, 0.03f, Vec3(0f, -1f, 0f), 60f, -0.03f, spin = true, from = Spawn.Ring(0.055f))))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("sparkles")?.emit(2 + 40 * face.smile)
    }
}

private fun snow() = emitter("snow", Vec3(0f, 0.25f, 0.05f),
    emojis("❄️", 0.012f, 4f, 0.02f, Vec3(0f, -1f, 0f), 30f, -0.06f, spin = true, from = Spawn.Box(0.4f, 0.01f, 0.2f))).apply { emit(25f) }

/** Carrot nose, top hat, and snow falling. */
class SnowyFilter : FaceFilter("snowy", "Snowy", "⛄") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(Parts.cone(0.008f, 0.05f, Parts.material(rgb(1.0, 0.5, 0.1))).apply {
            position = FaceSpot.noseTip - Vec3(0f, 0f, 0.004f)
            euler = Vec3(QUARTER_TURN, 0f, 0f)
        })
        add(Parts.topHat(grey(0.08), band = rgb(0.1, 0.55, 0.3)).apply {
            position = Vec3(0f, 0.108f, -0.008f)
            euler = Vec3(0f, 0f, -0.1f)
        })
        add(snow())
    }
}

/** A floppy holiday hat, a fluffy white beard that moves with your jaw, and snow. */
class HolidayFilter : FaceFilter("holiday", "Holiday", "🎅") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val fluff = Parts.material(Color.WHITE)
        val hat = Node(position = Vec3(0f, 0.098f, -0.01f))
        hat.euler = Vec3(0f, 0f, -0.35f)
        hat.add(Parts.cone(0.075f, 0.14f, Parts.material(rgb(0.85, 0.1, 0.15))))
        hat.add(part(Shapes.torus(0.075f, 0.013f), fluff))
        hat.add(Parts.ball(0.016f, fluff, Vec3(0f, 0.14f, 0f)))
        add(hat)

        val beard = Node()
        beard.name = "beard"
        for (i in 0 until 8) {
            val angle = HALF_TURN * (1.1f + 0.8f * i / 7)
            beard.add(Parts.ball(0.018f, fluff, Vec3(cos(angle) * 0.06f, sin(angle) * 0.06f - 0.045f, 0.045f)))
        }
        for (i in 0 until 4) {
            val angle = HALF_TURN * (1.25f + 0.5f * i / 3)
            beard.add(Parts.ball(0.016f, fluff, Vec3(cos(angle) * 0.03f, sin(angle) * 0.04f - 0.075f, 0.055f)))
        }
        add(beard)
        for (side in SIDES) {
            add(part(Shapes.capsule(0.008f, 0.04f), fluff, Vec3(side * 0.016f, -0.027f, 0.07f), turn = Vec3(0f, 0f, side * (QUARTER_TURN - 0.25f))))
        }
        add(snow())
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("beard")?.position = Vec3(0f, -face.mouthOpen * 0.02f, 0f)
    }
}
