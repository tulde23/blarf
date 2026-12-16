package com.blarf.app.filters

import android.graphics.Color
import com.blarf.app.camera.Face
import com.blarf.app.scene.Material
import com.blarf.app.scene.Node
import com.blarf.app.scene.Shapes
import com.blarf.app.scene.Vec3
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

// New hair, or none. The wigs sit a little outside the head, and the face hides the part of them
// that's behind it, which leaves a hairline across the forehead. The person's own hair still shows
// wherever it's bigger than the wig. The same filters as the iPhone's HairFilters.swift.

/** The top and back of a head, from the hairline back. */
private fun scalp(material: Material, size: Float = 1f) =
    part(Shapes.sphere(0.1f), material, Vec3(0f, 0.068f, -0.048f), scale = Vec3(0.88f, 0.94f, 0.86f) * size)

/** A bare head in the person's own skin color, in a node named "skin". */
private fun bareHead(): Node {
    val skin = Material(shiny = true)
    return scalp(skin).apply {
        name = "skin"
        position += Vec3(0f, -0.004f, 0.007f)  // down over the temples, where short hair starts
        // And a forehead, just in front of the real one, over any hair that falls across it.
        add(part(Shapes.sphere(0.1f), skin, Vec3(0f, 0.016f, 0.015f), scale = Vec3(1f, 0.86f, 1f)))
    }
}

private fun Node.matchSkin(face: Face) {
    child("skin")?.material?.color = face.skin
}

/** A point on the scalp: `across` turns from the middle to the side, `back` from the hairline to
 *  the back of the head. Both in radians. */
private fun onScalp(across: Float, back: Float, out: Float = 0f): Vec3 {
    val x = sin(across)
    val y = cos(across) * sin(back)
    val z = cos(across) * cos(back)
    return Vec3(x * (0.088f + out), 0.068f + y * (0.094f + out), -0.048f + z * (0.086f + out))
}

/** No hair at all. Raise your eyebrows and it gleams. */
class BaldFilter : FaceFilter("bald", "Baldy", "🥚") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(bareHead())
        add(emitter("gleam", Vec3(0.04f, 0.145f, 0.02f),
            emojis("✨", size = 0.022f, life = 0.6f, speed = 0.03f, direction = Vec3(0f, 1f, 0.3f), spread = 60f, gravity = 0f)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.matchSkin(face)
        node.child("gleam")?.emit(if (face.browsUp > 0.35f) 9f else 0.6f)
    }
}

/** A great big afro with a comb in it. Open your mouth: bigger. */
class AfroFilter : FaceFilter("afro", "Afro", "🕺") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val hair = Node(position = Vec3(0f, 0.09f, -0.062f))
        hair.name = "hair"
        val browns = listOf(rgb(0.17, 0.1, 0.07), rgb(0.22, 0.13, 0.09), rgb(0.13, 0.08, 0.06)).map { Parts.material(it) }
        hair.add(part(Shapes.sphere(0.1f), browns[2], Vec3(0f, 0.012f, 0f), scale = Vec3(1.18f, 1.12f, 0.95f)))
        // Curls all over it, evenly spread: each a golden angle round from the last.
        for (k in 0 until 90) {
            val y = 1 - 1.55f * k / 89
            val ring = kotlin.math.sqrt(1 - y * y)
            val turn = k * 2.39996f
            val at = Vec3(cos(turn) * ring * 0.118f, 0.012f + y * 0.112f, sin(turn) * ring * 0.09f)
            hair.add(Parts.ball(0.021f + 0.004f * (k % 3), browns[k % 3], at))
        }
        val comb = Node(position = Vec3(0.075f, 0.11f, 0.045f))
        comb.euler = Vec3(0f, 0f, -0.6f)
        val pink = Parts.material(rgb(1.0, 0.3, 0.6), shiny = true)
        comb.add(part(Shapes.box(0.05f, 0.016f, 0.006f), pink, Vec3(0f, 0.02f, 0f)))
        for (k in -2..2) comb.add(part(Shapes.box(0.004f, 0.04f, 0.004f), pink, Vec3(k * 0.011f, -0.006f, 0f)))
        hair.add(comb)
        add(hair)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("hair")?.let {
            it.scale = Vec3.ONE * (1 + face.mouthOpen * 0.45f)
            it.position = Vec3(0f, 0.09f + face.mouthOpen * 0.045f, -0.062f - face.mouthOpen * 0.03f)  // up, not over the eyes
        }
    }
}

/** A shaved head with a row of neon spikes that stand up tall when you raise your eyebrows. */
class MohawkFilter : FaceFilter("mohawk", "Mohawk", "🤘") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        add(bareHead())
        val colors = listOf(rgb(1.0, 0.2, 0.6), rgb(0.85, 0.25, 0.85), rgb(0.6, 0.35, 0.95), rgb(0.3, 0.5, 1.0))
        for (k in 0 until 9) {
            val back = 0.62f + k * 0.2f
            val spike = Node(position = onScalp(0f, back, out = -0.01f) + Vec3(0f, 0.002f, max(0f, cos(back)) * 0.018f))  // in front, out of the forehead
            spike.name = "spike"
            spike.euler = Vec3(QUARTER_TURN - back, 0f, 0f)  // straight out of the head
            val color = Parts.material(colors[k % colors.size], shiny = true)
            spike.add(Parts.cone(0.021f, 0.05f + min(k, 5) * 0.013f, color))  // taller behind, so each shows
            add(spike)
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.matchSkin(face)
        node.each("spike") { it.scale = Vec3(1f, 0.8f + face.browsUp * 0.9f, 1f) }
    }
}

/** Red braids with bows. Open your mouth and they fly up. */
class PigtailsFilter : FaceFilter("pigtails", "Pigtails", "🎀") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val red = Parts.material(rgb(0.86, 0.33, 0.1))
        val dark = Parts.material(rgb(0.72, 0.25, 0.07))
        val blue = Parts.material(rgb(0.3, 0.62, 1.0), shiny = true)
        add(scalp(red, size = 1.07f))
        // A fringe, parted in the middle.
        for (side in SIDES) for (k in 0 until 4) {
            val lock = part(Shapes.capsule(0.012f, 0.062f), if (k % 2 == 0) red else dark,
                Vec3(side * (0.017f + k * 0.0165f), 0.106f - k * 0.0075f, 0.038f - k * 0.0095f), turn = Vec3(-0.35f, 0f, side * (1.0f - k * 0.13f)))
            add(lock)
        }
        for (side in SIDES) {
            val braid = Node(position = Vec3(side * 0.087f, 0.05f, -0.03f))
            braid.name = if (side < 0) "left" else "right"
            for (k in 0 until 7) {
                braid.add(part(Shapes.sphere(0.0175f - k * 0.0008f), if (k % 2 == 0) red else dark,
                    Vec3(side * (0.014f + k * 0.003f), -0.006f - k * 0.0215f, 0f), scale = Vec3(1.05f, 0.85f, 0.9f)))
            }
            val end = Vec3(side * 0.035f, -0.158f, 0f)
            for (wing in SIDES) braid.add(part(Shapes.sphere(0.013f), blue, end + Vec3(wing * 0.014f, 0f, 0.008f), turn = Vec3(0f, 0f, wing * 0.4f), scale = Vec3(1.2f, 0.75f, 0.5f)))
            braid.add(Parts.ball(0.006f, blue, end + Vec3(0f, 0f, 0.012f)))
            braid.add(part(Shapes.cone(0.012f, 0.03f), red, end + Vec3(0f, -0.016f, 0f)))
            add(braid)
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        for (side in SIDES) node.child(if (side < 0) "left" else "right")?.euler = Vec3(0f, 0f, side * (0.12f + face.mouthOpen * 2.0f))
    }
}

/** A haircut done with a mixing bowl. Raise your eyebrows: up it goes, like a lid. */
class BowlCutFilter : FaceFilter("bowlcut", "Bowl Cut", "🥣") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val lid = Node()
        lid.name = "lid"
        val brown = Parts.material(rgb(0.36, 0.2, 0.1))
        val dark = Parts.material(rgb(0.29, 0.155, 0.075))
        lid.add(scalp(brown))
        // Straight locks all round, cut off level above the eyebrows, with the face left clear.
        for (k in 0 until 25) {
            val a = -2.05f + 4.1f * k / 24
            val x = sin(a) * 0.094f
            val z = -0.035f + cos(a) * 0.1f
            lid.add(part(Shapes.box(0.018f, 0.06f, 0.012f), if (k % 2 == 0) brown else dark, Vec3(x, 0.083f, z), turn = Vec3(0f, a, 0f)))
        }
        lid.add(part(Shapes.sphere(0.1f), brown, Vec3(0f, 0.108f, -0.035f), scale = Vec3(1.0f, 0.66f, 1.06f)))
        add(lid)
    }

    override fun update(node: Node, face: Face, steps: Float) {
        val lift = face.browsUp
        node.child("lid")?.let {
            it.position = Vec3(0f, lift * 0.05f, -lift * 0.01f)
            it.euler = Vec3(-lift * 0.25f, 0f, 0f)
        }
    }
}

/** Golden fairy-tale hair, down past the bottom of the picture. Smile: flowers. */
class LongLocksFilter : FaceFilter("locks", "Long Locks", "👸") {
    override fun make() = Node().apply {
        add(Parts.occluder())
        val golds = listOf(rgb(0.98, 0.78, 0.3), rgb(0.93, 0.69, 0.22), rgb(1.0, 0.84, 0.42)).map { Parts.material(it) }
        add(scalp(golds[0], size = 1.08f))
        for (side in SIDES) {
            // Wavy locks from the temples down, each a chain of strands leaning left, then right, all together.
            for (k in 0 until 12) {
                val lock = Vec3(side * (0.079f + k % 4 * 0.0105f), 0.075f - k % 3 * 0.006f, 0.008f - k * 0.005f)
                for (j in 0 until 6) {
                    val lean = if (j % 2 == 0) 0.17f else -0.17f
                    add(part(Shapes.capsule(0.0115f, 0.072f), golds[k % 3], lock + Vec3(side * j * 0.002f, -0.02f - j * 0.046f, 0f), turn = Vec3(0f, 0f, lean)))
                }
            }
            // Swept across the forehead from the part.
            for (k in 0 until 4) {
                add(part(Shapes.capsule(0.0125f, 0.075f), golds[(k + 1) % 3],
                    Vec3(side * (0.026f + k * 0.0135f), 0.112f - k * 0.0105f, 0.037f - k * 0.0085f), turn = Vec3(-0.3f, 0f, side * (1.02f - k * 0.2f))))
            }
            add(Emoji.sticker("🌸", 0.03f, Vec3(side * 0.07f, 0.115f, 0.032f)))
        }
        add(emitter("flowers", Vec3(0f, 0.17f, 0f),
            emojis("🌼", size = 0.018f, life = 2f, speed = 0.05f, direction = Vec3(0f, 1f, 0.2f), spread = 80f, gravity = -0.12f, spin = true)))
    }

    override fun update(node: Node, face: Face, steps: Float) {
        node.child("flowers")?.emit(if (face.smile > 0.3f) 12f * face.smile else 0f)
    }
}

/** Hair in the color of the person's own eyebrows: two shades, so strands show. */
private class OwnHair {
    private val light = Material()
    private val dark = Material()
    fun strand(k: Int) = if (k % 2 == 0) light else dark

    fun match(face: Face) {
        fun shade(by: Float) = Color.rgb((Color.red(face.hair) * by).toInt(), (Color.green(face.hair) * by).toInt(), (Color.blue(face.hair) * by).toInt())
        light.color = shade(0.95f)
        dark.color = shade(0.7f)
    }
}

/**
 * Eyebrows like caterpillars. The slider takes them from bushy, to joined in the middle, to
 * enormous. Raise them and they wriggle.
 */
class UnibrowFilter : FaceFilter("unibrow", "Unibrow", "🐛", startingAmount = 0.5f) {
    private val hair = OwnHair()
    private var wriggle = 0f

    override fun make() = Node().apply {
        repeat(STRANDS * 2 + 1) { k -> add(Node(Shapes.sphere(1f), hair.strand(k))) }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        hair.match(face)
        wriggle += steps * 0.25f
        val size = 0.0032f + amount * amount * 0.0145f
        val inner = 0.013f * (1 - amount * 2).coerceAtLeast(0f)  // joined from halfway
        node.children.forEachIndexed { k, strand ->
            val along = (k - STRANDS).toFloat() / STRANDS  // -1 at one end, 1 at the other
            val side = if (along < 0) -1f else 1f
            val out = abs(along)
            val eye = face.eye(left = along >= 0)
            val x = side * (inner + (abs(eye.x) + 0.024f - inner) * out)
            val y = eye.y + RISE + 0.005f * sin(out * 2.6f) - 0.004f * out * out + size * 0.35f +
                sin(wriggle + k * 0.9f) * 0.0045f * face.browsUp
            val thin = 1 - 0.55f * out * out
            strand.position = Vec3(x, y, 0.0635f - x * x * 6.5f)
            strand.scale = Vec3(0.0042f + size * 0.25f, size * thin, 0.004f + size * 0.3f)
            strand.euler = Vec3(0f, 0f, -side * (0.35f + 0.75f * out) + (if (k % 2 == 0) 0.12f else -0.12f))
        }
        // The one in the middle is there only once they've joined.
        node.children[STRANDS].hidden = inner > 0.004f
    }

    private companion object {
        const val STRANDS = 13  // each side
        const val RISE = 0.021f  // from the eye up to the eyebrow
    }
}

/** A beard and mustache, from short to wizard length with the slider. It wags when you talk. */
class BeardFilter : FaceFilter("beard", "Beard", "🧔", startingAmount = 0.35f) {
    private val hair = OwnHair()

    override fun make() = Node().apply {
        add(Parts.occluder())
        val beard = Node()
        beard.name = "beard"
        for (row in 0 until 3) for (k in -7..7) {
            val strand = Node(Shapes.sphere(1f), hair.strand(k + row + 8))
            strand.name = "$row $k"
            beard.add(strand)
        }
        add(beard)
        for (side in SIDES) for (k in 0 until 3) {
            add(part(Shapes.sphere(1f), hair.strand(k), Vec3(side * (0.009f + k * 0.0095f), -0.0275f - k * k * 0.0022f, 0.071f - k * 0.005f),
                turn = Vec3(0f, 0f, side * (1.25f - k * 0.3f)), scale = Vec3(0.0062f, 0.0125f, 0.006f)))
        }
    }

    override fun update(node: Node, face: Face, steps: Float) {
        hair.match(face)
        val long = 0.016f + amount * amount * 0.2f
        val beard = node.child("beard") ?: return
        beard.position = Vec3(0f, -0.024f * face.mouthOpen, -0.004f * face.mouthOpen)
        beard.children.forEachIndexed { i, strand ->
            val row = i / 15  // 0 at the back
            val u = (i % 15 - 7) / 7f
            val around = u * 1.3f
            val middle = cos(around)
            // Along the jaw from ear to ear, longest in the middle and drawn in toward the tip. The
            // front row stays short, so the chin is always covered.
            val length = (0.014f + (if (row == 2) min(long, 0.03f) else long) * (0.25f + 0.75f * middle * middle)) * (1 - row * 0.16f)
            strand.position = Vec3(
                sin(around) * 0.0665f * (1 - (if (row == 2) 0f else 0.3f) * amount * middle), -0.062f + (1 - middle) * 0.07f + min(0.009f, length * 0.25f) - length + row * 0.003f,
                -0.014f + middle * (0.058f + row * 0.004f),
            )
            strand.scale = Vec3(0.0095f, length, 0.0095f)
            strand.euler = Vec3(0f, 0f, -u * (0.1f + amount * 0.25f) + (if (i % 2 == 0) 0.05f else -0.05f))
        }
    }
}
