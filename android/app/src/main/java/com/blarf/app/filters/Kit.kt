package com.blarf.app.filters

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import androidx.core.content.res.ResourcesCompat
import com.blarf.app.R
import com.blarf.app.scene.FaceMesh
import com.blarf.app.scene.Material
import com.blarf.app.scene.Mesh
import com.blarf.app.scene.Node
import com.blarf.app.scene.ParticleSystem
import com.blarf.app.scene.Shapes
import com.blarf.app.scene.Spawn
import com.blarf.app.scene.Vec3
import kotlin.math.PI
import kotlin.math.cos

// Shared pieces for building filters: hats, whiskers, emoji stickers and particles. The same
// helpers as the iPhone app's Kit.swift.

const val TURN = (2 * PI).toFloat()
const val HALF_TURN = PI.toFloat()
const val QUARTER_TURN = (PI / 2).toFloat()

/** The two sides of a face, for props that come in pairs. */
val SIDES = listOf(-1f, 1f)

/** Rough landmarks in face space. */
object FaceSpot {
    val noseTip = Vec3(0f, -0.008f, 0.073f)
    val mouth = Vec3(0f, -0.044f, 0.056f)
    const val EYE_LINE = 0.027f
    const val TOP_OF_HEAD = 0.105f
}

fun rgb(red: Double, green: Double, blue: Double) =
    Color.rgb((red * 255).toInt(), (green * 255).toInt(), (blue * 255).toInt())

fun grey(white: Double) = rgb(white, white, white)

/** iOS's system colors, which the iPhone filters use. */
object SystemColor {
    val red = Color.rgb(255, 59, 48)
    val blue = Color.rgb(0, 122, 255)
    val green = Color.rgb(52, 199, 89)
    val yellow = Color.rgb(255, 204, 0)
    val pink = Color.rgb(255, 45, 85)
    val teal = Color.rgb(48, 176, 199)
    val purple = Color.rgb(175, 82, 222)
}

object Parts {
    fun material(color: Int, shiny: Boolean = false, glow: Int? = null) = Material(color, shiny = shiny, glow = glow)
    fun textured(image: Bitmap) = Material(texture = image)

    /** An invisible copy of the face that hides whatever is behind it (glasses arms, the far side
     *  of a hat), so props look like they wrap around the head instead of floating on it. */
    fun occluder() = Node(material = Material().apply { invisible = true }).apply { face = FaceMesh.WHOLE }

    /** The face itself with its own material (holes left for the eyes and mouth). `textured` lets
     *  the material paint a picture on it, laid out as camera.FacePicture says. */
    fun faceMesh(material: Material, textured: Boolean = false) =
        Node(material = material).apply { face = if (textured) FaceMesh.PICTURE else FaceMesh.WITH_HOLES }

    fun ball(radius: Float, material: Material, at: Vec3) = Node(Shapes.sphere(radius), material, at)

    /** A cone standing on its base at the origin, point up. */
    fun cone(radius: Float, height: Float, material: Material) =
        Node().add(Node(Shapes.cone(radius, height), material, Vec3(0f, height / 2, 0f)))

    /** A top hat sitting on the origin. */
    fun topHat(color: Int, band: Int): Node {
        val felt = material(color)
        return Node()
            .add(Node(Shapes.cylinder(0.085f, 0.006f), felt))
            .add(Node(Shapes.cylinder(0.055f, 0.08f), felt, Vec3(0f, 0.043f, 0f)))
            .add(Node(Shapes.cylinder(0.0555f, 0.014f), material(band), Vec3(0f, 0.012f, 0f)))
    }

    /** Three whiskers each side of the nose, in a node named "whiskers". */
    fun whiskers(color: Int): Node {
        val group = Node()
        group.name = "whiskers"
        val m = material(color)
        for (side in SIDES) {
            for ((row, tilt) in listOf(-0.18f, 0f, 0.18f).withIndex()) {
                val w = Node(Shapes.cylinder(0.0007f, 0.055f), m, Vec3(side * 0.045f, -0.012f - row * 0.006f, 0.062f))
                w.euler = Vec3(0f, 0f, QUARTER_TURN + side * tilt)
                group.add(w)
            }
        }
        return group
    }

    private fun picture(size: Int = 256, draw: (Canvas, Paint) -> Unit): Bitmap {
        val image = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        draw(Canvas(image), Paint(Paint.ANTI_ALIAS_FLAG))
        return image
    }

    /** Vertical stripes, for wrapping round a cone or a cylinder. */
    fun stripes(colors: List<Int>, count: Int = 8) = picture { canvas, paint ->
        val w = 256f / count
        for (i in 0 until count) {
            paint.color = colors[i % colors.size]
            canvas.drawRect(i * w, 0f, (i + 1) * w, 256f, paint)
        }
    }

    /** Polka dots on a background color. */
    fun dots(background: Int, dot: Int) = picture { canvas, paint ->
        canvas.drawColor(background)
        paint.color = dot
        for (row in 0 until 6) for (col in 0 until 6) {
            canvas.drawCircle(col * 44f + (if (row % 2 == 0) 6 else 28) + 8, row * 44f + 16, 8f, paint)
        }
    }

    /** A soft round dot, for particles. */
    val dot = picture(32) { canvas, paint ->
        paint.color = Color.WHITE
        canvas.drawCircle(16f, 16f, 14f, paint)
    }

    /** Navy with little yellow stars. */
    val stars by lazy {
        picture { canvas, paint ->
            canvas.drawColor(rgb(0.16, 0.15, 0.45))
            paint.color = rgb(1.0, 0.85, 0.2)
            paint.textSize = 30f
            for ((x, y) in listOf(20 to 20, 120 to 40, 200 to 10, 60 to 110, 170 to 120, 30 to 190, 110 to 200, 210 to 190)) {
                canvas.drawText("★", x.toFloat(), y + 28f, paint)
            }
        }
    }
}

/** Emoji as pictures: flat stickers on the face, or particles. */
object Emoji {
    private val images = HashMap<String, Bitmap>()
    private lateinit var chunky: Typeface

    /** Loads the font the words are drawn in. Call once, before any filter is put on. */
    fun prepare(context: Context) {
        val font = ResourcesCompat.getFont(context, R.font.fredoka) ?: Typeface.DEFAULT_BOLD
        chunky = Typeface.create(font, 700, false)
    }

    /** An older phone's font may not have the newest emoji: what to use there instead. */
    private val standIns = mapOf("🫧" to "⚪", "🫠" to "🙃", "🪰" to "🐝")

    /** `text`, or its stand-in on a phone that can't draw it. */
    fun known(text: String): String =
        standIns[text]?.takeUnless { Paint().hasGlyph(text) } ?: text

    @Synchronized
    fun image(text: String): Bitmap = images.getOrPut(text) {
        val size = 160
        val image = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = size * 0.8f
            textAlign = Paint.Align.CENTER
        }
        val metrics = paint.fontMetrics
        Canvas(image).drawText(known(text), size / 2f, size / 2f - (metrics.ascent + metrics.descent) / 2, paint)
        image
    }

    /** A chunky outlined word ("BOO!", "POW!"), in the middle of a square, so it works as a
     *  particle as well as a sticker. */
    @Synchronized
    fun word(text: String, fill: Int, outline: Int): Bitmap = images.getOrPut("word $text") {
        val size = 320
        val image = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(image)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = chunky
            textSize = size * 0.34f
            textAlign = Paint.Align.CENTER
            strokeJoin = Paint.Join.ROUND
            strokeWidth = size * 0.05f
        }
        // A long word is shrunk to fit across, outline and all.
        val wide = paint.measureText(text) + paint.strokeWidth
        if (wide > size * 0.94f) {
            val shrink = size * 0.94f / wide
            paint.textSize *= shrink
            paint.strokeWidth *= shrink
        }
        val y = size / 2f - (paint.fontMetrics.ascent + paint.fontMetrics.descent) / 2
        paint.style = Paint.Style.STROKE
        paint.color = outline
        canvas.drawText(text, size / 2f, y, paint)
        paint.style = Paint.Style.FILL
        paint.color = fill
        canvas.drawText(text, size / 2f, y, paint)
        image
    }

    /** Any square picture as a flat sticker `width` meters across, facing out of the face. */
    fun sticker(image: Bitmap, width: Float, at: Vec3): Node {
        val material = Material(texture = image).apply {
            lit = false
            cutout = true
        }
        return Node(Shapes.square(width), material, at)
    }

    fun sticker(text: String, width: Float, at: Vec3) = sticker(image(text), width, at)
}

/** An empty node that carries particle systems. */
fun emitter(name: String, at: Vec3, vararg systems: ParticleSystem): Node {
    val node = Node(position = at)
    node.name = name
    node.particles += systems
    return node
}

/** A stream of one emoji. */
fun emojis(
    text: String, size: Float, life: Float, speed: Float, direction: Vec3, spread: Float, gravity: Float,
    spin: Boolean = false, from: Spawn = Spawn.Ball(0.01f),
) = ParticleSystem(Emoji.image(text), size, life, speed, direction, spread, gravity, spin = spin, from = from)

/** Spins forever about y, one turn every `seconds`. */
fun Node.spin(seconds: Float) {
    idle = { t -> twist = Vec3(0f, t / seconds * TURN, 0f) }
}

/** Bobs up and down forever. */
fun Node.bob(by: Float, seconds: Float) {
    idle = { t -> nudge = Vec3(0f, by * wave(t, seconds), 0f) }
}

/** 0 to 1 and back every `seconds`, easing at both ends. */
fun wave(t: Float, seconds: Float) = (1 - cos(t / seconds * TURN)) / 2

/** A node with a mesh, a place and a turn, in one go. */
fun part(mesh: Mesh, material: Material, at: Vec3 = Vec3.ZERO, turn: Vec3 = Vec3.ZERO, scale: Vec3 = Vec3.ONE) =
    Node(mesh, material, at).apply {
        euler = turn
        this.scale = scale
    }
