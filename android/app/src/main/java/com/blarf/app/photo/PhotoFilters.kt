package com.blarf.app.photo

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PointF
import com.blarf.app.filters.CoolFilter
import com.blarf.app.filters.Emoji
import com.blarf.app.filters.FilterChoice
import com.blarf.app.filters.SIDES
import com.blarf.app.filters.Strength
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * A filter for a photo you already have: a funhouse warp (bulges and pinches), or flat props drawn
 * on every face in face units (see [PhotoFace]). The same set, and the same drawings, as the
 * iPhone's PhotoFilters.swift.
 */
class PhotoFilter(
    val id: String,
    val name: String,
    val icon: String,
    val bumps: ((PhotoFace) -> List<Bump>)? = null,
    val props: (Brush.(PhotoFace) -> Unit)? = null,
) {
    /** A round bulge (strength above 0) or pinch (below 0), in face units. */
    class Bump(val at: PointF, val radius: Float, val strength: Float)
}

object PhotoRender {
    /** The photo with the filters on every face, each with its slider (which only warps use; see
     *  [Strength]). Slow for a big photo: call it off the main thread. */
    fun apply(filters: List<Pair<PhotoFilter, Float>>, photo: Bitmap, faces: List<PhotoFace>): Bitmap {
        val out = photo.copy(Bitmap.Config.ARGB_8888, true)
        // Faces are bent first, so props go on top of the bent face with their own shapes whole.
        for ((filter, amount) in filters) for (face in faces) for (bump in filter.bumps?.invoke(face).orEmpty()) {
            val at = face.onImage(bump.at)
            val (radius, strength) = Strength.tune(bump.radius, bump.strength, amount)
            warp(out, at.x, at.y, radius * face.scale, strength)
        }
        val canvas = Canvas(out)
        for ((filter, _) in filters) for (face in faces) {
            val draw = filter.props ?: continue
            canvas.save()
            canvas.concat(face.transform)
            Brush(canvas).draw(face)
            canvas.restore()
        }
        return out
    }

    /** Bulges or pinches a circle of the picture, smooth to its edge. The same arithmetic as the
     *  live camera's (Shaders.PRESENT). */
    private fun warp(image: Bitmap, cx: Float, cy: Float, radius: Float, strength: Float) {
        val left = max(0, (cx - radius).toInt())
        val top = max(0, (cy - radius).toInt())
        val right = min(image.width, (cx + radius).toInt() + 1)
        val bottom = min(image.height, (cy + radius).toInt() + 1)
        val w = right - left
        val h = bottom - top
        if (w < 2 || h < 2) return
        val source = IntArray(w * h)
        image.getPixels(source, 0, w, left, top, w, h)
        val result = source.copyOf()
        for (y in 0 until h) {
            val dy = y + top + 0.5f - cy
            for (x in 0 until w) {
                val dx = x + left + 0.5f - cx
                val r = sqrt(dx * dx + dy * dy) / radius
                if (r >= 1) continue
                val keep = 1 - strength.coerceIn(-1.5f, 0.9f) * (1 - r) * (1 - r)
                result[y * w + x] = sample(source, w, h, cx + dx * keep - left - 0.5f, cy + dy * keep - top - 0.5f)
            }
        }
        image.setPixels(result, 0, w, left, top, w, h)
    }

    private fun sample(pixels: IntArray, w: Int, h: Int, x: Float, y: Float): Int {
        val px = x.coerceIn(0f, w - 1.001f)
        val py = y.coerceIn(0f, h - 1.001f)
        val x0 = px.toInt()
        val y0 = py.toInt()
        val fx = px - x0
        val fy = py - y0
        val i = y0 * w + x0
        val a = pixels[i]
        val b = pixels[i + 1]
        val c = pixels[i + w]
        val d = pixels[i + w + 1]
        fun mix(shift: Int): Int {
            val upper = (a shr shift and 255) * (1 - fx) + (b shr shift and 255) * fx
            val lower = (c shr shift and 255) * (1 - fx) + (d shr shift and 255) * fx
            return (upper * (1 - fy) + lower * fy + 0.5f).toInt()
        }
        return (255 shl 24) or (mix(16) shl 16) or (mix(8) shl 8) or mix(0)
    }
}

object PhotoCatalog {
    const val STARTING_ID = "bignose"

    private fun bump(at: PointF, radius: Float, strength: Float) = PhotoFilter.Bump(at, radius, strength)
    private fun warp(id: String, name: String, icon: String, bumps: (PhotoFace) -> List<PhotoFilter.Bump>) =
        PhotoFilter(id, name, icon, bumps = bumps)

    private fun props(id: String, name: String, icon: String, draw: Brush.(PhotoFace) -> Unit) =
        PhotoFilter(id, name, icon, props = draw)

    val all = listOf(
        PhotoFilter("plain", "Plain", "🙂"),
        props("blarf", "Blarf", "🌈", Brush::blarf),
        props("dog", "Pup", "🐶", Brush::pup),
        props("bunny", "Bunny", "🐰", Brush::bunny),
        props("kitty", "Kitty", "🐱", Brush::kitty),
        props("piggy", "Piggy", "🐷", Brush::piggy),
        warp("bignose", "Big Nose", "👃") { f ->
            listOf(bump(f.nose, 1.0f, 0.75f), bump(f.leftEye, 0.45f, -0.8f), bump(f.rightEye, 0.45f, -0.8f))
        },
        warp("bigeyes", "Big Eyes", "🥺") { f ->
            listOf(bump(f.leftEye, 0.6f, 0.75f), bump(f.rightEye, 0.6f, 0.75f), bump(f.mouth, 0.65f, -0.8f))
        },
        warp("bigears", "Big Ears", "👂") { f ->
            SIDES.map { side ->
                // An ear the head has turned away isn't there to grow.
                val seen = (1.4f - side * f.nose.x * 4).coerceIn(0f, 1f)
                bump(PointF(side * (f.halfWidth + 0.15f), 0.35f), 0.75f, 0.75f * seen)
            }
        },
        warp("pinchy", "Pinchy", "🤏") { listOf(bump(PointF(0f, 0.6f), 2.1f, -0.75f)) },
        warp("bighead", "Big Head", "🤯") { listOf(bump(PointF(0f, 0.3f), 2.3f, 0.6f)) },
        warp("bigmouth", "Big Mouth", "👄") { f -> listOf(bump(f.mouth, 0.95f, 0.8f)) },
        props("clown", "Clown", "🤡", Brush::clown),
        props("hearts", "Hearts", "😍", Brush::hearts),
        props("cool", "Cool", "😎", Brush::cool),
        props("royal", "Royal", "👑", Brush::royal),
        props("party", "Party", "🥳", Brush::party),
        props("devil", "Devil", "😈", Brush::devil),
        props("angel", "Angel", "😇", Brush::angel),
        props("unicorn", "Unicorn", "🦄", Brush::unicorn),
        props("alien", "Alien", "👽", Brush::alien),
        props("hero", "Hero", "🦸", Brush::hero),
        props("love", "Love", "💕", Brush::love),
    )

    val choices = all.map { FilterChoice(it.id, it.name, Emoji.known(it.icon)) }

    fun filter(id: String) = all.firstOrNull { it.id == id } ?: all[0]
}

/** Draws flat props in face units. */
class Brush(private val canvas: Canvas) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        strokeJoin = Paint.Join.ROUND
        strokeCap = Paint.Cap.ROUND
    }

    // Drawing helpers.

    private fun color(hex: Int, alpha: Float = 1f) = Color.argb((alpha * 255).toInt(), hex shr 16 and 255, hex shr 8 and 255, hex and 255)
    private fun white(alpha: Float) = color(0xFFFFFF, alpha)

    private fun fill(path: Path, color: Int, outline: Boolean = true) {
        paint.style = Paint.Style.FILL
        paint.color = color
        canvas.drawPath(path, paint)
        if (outline) stroke(path, INK, LINE)
    }

    private fun stroke(path: Path, color: Int, width: Float) {
        paint.style = Paint.Style.STROKE
        paint.color = color
        paint.strokeWidth = width
        canvas.drawPath(path, paint)
    }

    private fun oval(x: Float, y: Float, w: Float, h: Float, turn: Float = 0f) = Path().apply {
        addOval(-w / 2, -h / 2, w / 2, h / 2, Path.Direction.CW)
        transform(Matrix().apply {
            setRotate(Math.toDegrees(turn.toDouble()).toFloat())
            postTranslate(x, y)
        })
    }

    private fun oval(at: PointF, w: Float, h: Float) = oval(at.x, at.y, w, h)

    private fun polygon(vararg points: Pair<Float, Float>) = Path().apply {
        moveTo(points[0].first, points[0].second)
        points.drop(1).forEach { (x, y) -> lineTo(x, y) }
        close()
    }

    private fun line(x0: Float, y0: Float, x1: Float, y1: Float) = Path().apply {
        moveTo(x0, y0)
        lineTo(x1, y1)
    }

    private fun heart(x: Float, y: Float, size: Float) = Path().apply {
        val s = size / 2
        moveTo(x, y + s * 0.95f)
        cubicTo(x - s * 1.5f, y - s * 0.05f, x - s * 0.7f, y - s * 1.3f, x, y - s * 0.45f)
        cubicTo(x + s * 0.7f, y - s * 1.3f, x + s * 1.5f, y - s * 0.05f, x, y + s * 0.95f)
        close()
    }

    private fun star(x: Float, y: Float, r: Float) = polygon(*Array(10) { i ->
        val a = (i * PI / 5 - PI / 2).toFloat()
        val length = if (i % 2 == 0) r else r * 0.45f
        x + cos(a) * length to y + sin(a) * length
    })

    private fun whiskers(nose: PointF) {
        for (side in SIDES) for (row in 0 until 3) {
            val y = nose.y + 0.12f + row * 0.1f
            stroke(line(nose.x + side * 0.3f, y, nose.x + side * 1.0f, y + (row - 1) * 0.12f), INK, 0.035f)
        }
    }

    // The props.

    fun blarf(f: PhotoFace) {
        if (f.mouthOpen < 0.3f) fill(oval(f.mouth.x, f.mouth.y, f.mouthWidth * 0.55f, 0.5f), color(0x5A1F2E))
        RAINBOW.forEachIndexed { i, c ->
            stroke(Path().apply {
                moveTo(f.mouth.x + 0.05f, f.mouth.y - 0.15f + i * 0.075f)
                cubicTo(1.4f, f.mouth.y - 0.3f + i * 0.07f, 2.4f - i * 0.1f, f.mouth.y + 1.0f, 2.7f - i * 0.12f, f.mouth.y + 3.4f)
            }, color(c), 0.09f)
        }
        fill(star(1.6f, f.mouth.y - 0.5f, 0.14f), Color.WHITE, outline = false)
        fill(star(2.6f, f.mouth.y + 0.6f, 0.1f), Color.WHITE, outline = false)
    }

    fun pup(f: PhotoFace) {
        for (side in SIDES) {
            val x = side * (f.halfWidth + 0.05f)
            val y = f.headTop * 0.42f
            fill(oval(x, y, 0.75f, 1.55f, side * 0.35f), color(0x8C5A33))
            fill(oval(x - side * 0.03f, y + 0.05f, 0.38f, 1.05f, side * 0.35f), color(0xFFA3B8), outline = false)
        }
        if (f.mouthOpen > 0.15f) {
            fill(oval(f.mouth.x, f.mouth.y + 0.35f, 0.38f, 0.62f), color(0xFF5C86))
            stroke(line(f.mouth.x, f.mouth.y + 0.15f, f.mouth.x, f.mouth.y + 0.5f), color(0xD63C66), 0.035f)
        }
        fill(oval(f.nose, 0.55f, 0.38f), color(0x1A1A1A))
        fill(oval(f.nose.x - 0.1f, f.nose.y - 0.07f, 0.16f, 0.08f), white(0.6f), outline = false)
    }

    fun bunny(f: PhotoFace) {
        for (side in SIDES) {
            val y = f.headTop - 0.65f
            fill(oval(side * 0.45f, y, 0.55f, 1.9f, side * 0.15f), Color.WHITE)
            fill(oval(side * 0.45f, y + 0.05f, 0.28f, 1.4f, side * 0.15f), color(0xFFB3C7), outline = false)
        }
        whiskers(f.nose)
        fill(oval(f.nose, 0.24f, 0.16f), color(0xFF7EB6))
        for (side in SIDES) {
            val x = f.mouth.x + if (side < 0) -0.17f else 0.01f
            val y = f.mouth.y - 0.04f
            fill(Path().apply { addRoundRect(x, y, x + 0.16f, y + 0.26f, 0.04f, 0.04f, Path.Direction.CW) }, Color.WHITE)
        }
    }

    fun kitty(f: PhotoFace) {
        val base = f.headTop + 0.2f
        for (side in SIDES) {
            fill(polygon(side * 0.35f to base, side * 1.15f to base + 0.15f, side * 0.95f to base - 0.85f), color(0xFF9F43))
            fill(polygon(side * 0.52f to base, side * 0.98f to base + 0.08f, side * 0.88f to base - 0.5f), color(0xFFB3C7), outline = false)
        }
        whiskers(f.nose)
        fill(polygon(f.nose.x - 0.14f to f.nose.y - 0.06f, f.nose.x + 0.14f to f.nose.y - 0.06f, f.nose.x to f.nose.y + 0.1f), color(0xFF7EB6))
    }

    fun piggy(f: PhotoFace) {
        val base = f.headTop + 0.35f
        for (side in SIDES) {
            fill(polygon(side * 0.55f to base, side * 1.15f to base + 0.2f, side * 1.15f to base - 0.55f), color(0xFF9FBF))
        }
        val y = f.nose.y + 0.02f
        fill(oval(f.nose.x, y, 0.75f, 0.55f), color(0xFF9FBF))
        for (side in SIDES) fill(oval(f.nose.x + side * 0.15f, y, 0.13f, 0.22f), color(0x8A2F4F), outline = false)
    }

    fun clown(f: PhotoFace) {
        // A curly puff over each ear.
        val curls = listOf(0.05f to -0.45f, 0.5f to -0.15f, 0f to 0.05f, 0.55f to 0.35f, 0.15f to 0.5f)
        for (side in SIDES) curls.forEachIndexed { k, (dx, dy) ->
            fill(oval(side * (f.halfWidth + 0.05f + dx), f.headTop * 0.42f + dy, 0.62f, 0.62f), color(RAINBOW[k % RAINBOW.size]))
        }
        fill(oval(f.nose, 0.6f, 0.6f), color(0xE8202A))
        fill(oval(f.nose.x - 0.12f, f.nose.y - 0.13f, 0.16f, 0.1f), white(0.7f), outline = false)
    }

    fun hearts(f: PhotoFace) {
        for (side in SIDES) stroke(line(side * 0.85f, -0.05f, side * (f.halfWidth + 0.1f), -0.15f), INK, 0.07f)
        stroke(Path().apply {
            moveTo(-0.2f, -0.05f)
            quadTo(0f, -0.2f, 0.2f, -0.05f)
        }, INK, 0.07f)
        for (eye in listOf(f.leftEye, f.rightEye)) {
            fill(heart(eye.x, eye.y + 0.05f, 0.85f), color(0xFF4D8D, 0.93f))
            fill(oval(eye.x - 0.15f, eye.y - 0.1f, 0.15f, 0.08f, -0.5f), white(0.6f), outline = false)
        }
    }

    fun cool(f: PhotoFace) {
        val cell = 0.1f
        paint.style = Paint.Style.FILL
        CoolFilter.rows.forEachIndexed { r, row ->
            row.forEachIndexed { c, ch ->
                if (ch != '.') {
                    paint.color = if (ch == 'W') Color.WHITE else Color.BLACK
                    val x = -1.1f + c * cell
                    val y = -0.22f + r * cell
                    canvas.drawRect(x, y, x + cell + 0.002f, y + cell + 0.002f, paint)
                }
            }
        }
    }

    fun royal(f: PhotoFace) {
        val base = f.headTop + 0.35f
        val h = 0.8f
        val w = 1.7f
        val points = mutableListOf(-w / 2 to base)
        for (k in 0..4) {
            val x = -w / 2 + k * w / 4
            points += x to base - h
            if (k < 4) points += x + w / 8 to base - h * 0.45f
        }
        points += w / 2 to base
        fill(polygon(*points.toTypedArray()), color(0xFFCF33))
        listOf(0xFF4D6D, 0x4D9FFF, 0x3CCF91).forEachIndexed { k, c -> fill(oval((k - 1) * 0.5f, base - 0.2f, 0.18f, 0.18f), color(c)) }
        for (k in 0..4) fill(oval(-w / 2 + k * w / 4, base - h, 0.14f, 0.14f), Color.WHITE)
    }

    fun party(f: PhotoFace) {
        canvas.save()
        canvas.translate(0.3f, f.headTop + 0.35f)
        canvas.rotate(17f)
        val cone = polygon(-0.6f to 0f, 0.6f to 0f, 0f to -1.7f)
        fill(cone, color(0xFF7EB6), outline = false)
        canvas.save()
        canvas.clipPath(cone)
        for (k in 0 until 4) stroke(line(-1f, -0.2f - k * 0.42f, 1f, 0.1f - k * 0.42f), color(0xFFD23F), 0.14f)
        canvas.restore()
        stroke(cone, INK, LINE)
        fill(oval(0f, -1.75f, 0.35f, 0.35f), color(0x4D9FFF))
        canvas.restore()
        listOf(-1.6f to -0.6f, 1.7f to -0.2f, -1.4f to 0.9f, 1.6f to 1.2f, -0.9f to -2.2f, 1.3f to -1.9f).forEachIndexed { k, (x, y) ->
            val piece = Path().apply {
                addRect(-0.07f, -0.04f, 0.07f, 0.04f, Path.Direction.CW)
                transform(Matrix().apply {
                    setRotate(k * 40f)
                    postTranslate(x, y)
                })
            }
            fill(piece, color(RAINBOW[k % RAINBOW.size]), outline = false)
        }
    }

    fun devil(f: PhotoFace) {
        val base = f.headTop + 0.4f
        for (side in SIDES) {
            fill(Path().apply {
                moveTo(side * 0.35f, base)
                quadTo(side * 0.35f, base - 0.55f, side * 0.95f, base - 0.85f)
                quadTo(side * 0.8f, base - 0.4f, side * 0.8f, base)
                close()
            }, color(0xE0262B))
        }
    }

    fun angel(f: PhotoFace) {
        val halo = oval(0f, f.headTop - 0.3f, 1.6f, 0.42f)
        stroke(halo, color(0xFFE680, 0.45f), 0.3f)
        stroke(halo, color(0xFFCF33), 0.13f)
    }

    fun unicorn(f: PhotoFace) {
        val base = f.headTop + 0.4f
        val horn = polygon(-0.27f to base, 0.27f to base, 0f to base - 1.45f)
        fill(horn, color(0xFFF3C4), outline = false)
        canvas.save()
        canvas.clipPath(horn)
        for (k in 0 until 5) stroke(line(-0.4f, base - 0.05f - k * 0.3f, 0.4f, base - 0.25f - k * 0.3f), color(0xF2B53A), 0.06f)
        canvas.restore()
        stroke(horn, INK, LINE)
        for (side in SIDES) fill(oval(side * 0.72f, f.nose.y + 0.05f, 0.42f, 0.22f), color(0xFF7EB6, 0.45f), outline = false)
        fill(star(-1.2f, f.headTop + 0.1f, 0.15f), color(0xFFD23F))
        fill(star(1.25f, f.headTop - 0.2f, 0.12f), color(0xFF7EB6))
    }

    fun alien(f: PhotoFace) {
        val base = f.headTop + 0.35f
        for (side in SIDES) {
            stroke(Path().apply {
                moveTo(side * 0.35f, base)
                cubicTo(side * 0.1f, base - 0.6f, side * 0.9f, base - 0.7f, side * 0.75f, f.headTop - 1.0f)
            }, INK, 0.07f)
            fill(oval(side * 0.75f, f.headTop - 1.0f, 0.38f, 0.38f), color(0xC6FF4D))
        }
    }

    fun hero(f: PhotoFace) {
        val half = f.halfWidth - 0.05f
        fill(Path().apply {
            addRoundRect(-half, -0.32f, half, 0.3f, 0.3f, 0.3f, Path.Direction.CW)
            addPath(oval(f.leftEye, 0.42f, 0.28f))
            addPath(oval(f.rightEye, 0.42f, 0.28f))
            fillType = Path.FillType.EVEN_ODD
        }, color(0xD91A26))
        fill(polygon(0.08f to -1.15f, -0.18f to -0.72f, 0f to -0.72f, -0.08f to -0.42f, 0.2f to -0.85f, 0.02f to -0.85f), color(0xFFD23F))
    }

    fun love(f: PhotoFace) {
        for (side in SIDES) fill(heart(side * 0.75f, f.nose.y + 0.05f, 0.45f), color(0xFF5C9D))
        fill(heart(-1.5f, -1.2f, 0.5f), color(0xFF7EB6))
        fill(heart(1.6f, -0.6f, 0.4f), color(0xFF7EB6))
        fill(heart(1.3f, -1.9f, 0.3f), color(0xFF7EB6))
        fill(heart(-1.7f, 0.2f, 0.3f), color(0xFF7EB6))
    }

    private companion object {
        val INK = Color.rgb(0x2A, 0x18, 0x46)
        const val LINE = 0.06f
        val RAINBOW = listOf(0xFF4D6D, 0xFF8C42, 0xFFD23F, 0x3CCF91, 0x4D9FFF, 0x9B5DE5)
    }
}
