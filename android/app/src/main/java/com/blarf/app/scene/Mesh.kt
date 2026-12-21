package com.blarf.app.scene

import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/** Triangles: 8 floats a vertex (position, normal, texture coordinate). */
class Mesh(val vertices: FloatArray, val indices: ShortArray) {
    /** Set by the renderer once it's on the GPU. */
    var vao = 0
    var buffers = IntArray(2)
}

/** The simple solids the props are made of, laid out like SceneKit's: centered on the origin,
 *  with cylinders, cones and tubes standing along y. */
object Shapes {
    private const val TAU = (2 * PI).toFloat()

    private class Builder {
        val v = ArrayList<Float>()
        val i = ArrayList<Short>()
        val count get() = v.size / 8

        fun vertex(x: Float, y: Float, z: Float, nx: Float, ny: Float, nz: Float, u: Float = 0f, t: Float = 0f): Int {
            val length = kotlin.math.sqrt(nx * nx + ny * ny + nz * nz).coerceAtLeast(1e-9f)
            v += x; v += y; v += z
            v += nx / length; v += ny / length; v += nz / length
            v += u; v += t
            return count - 1
        }

        fun triangle(a: Int, b: Int, c: Int) {
            i += a.toShort(); i += b.toShort(); i += c.toShort()
        }

        fun quad(a: Int, b: Int, c: Int, d: Int) {
            triangle(a, b, c)
            triangle(a, c, d)
        }

        /** A grid of (rows+1)×(columns+1) vertices starting at `first`. */
        fun grid(first: Int, rows: Int, columns: Int) {
            for (r in 0 until rows) for (c in 0 until columns) {
                val a = first + r * (columns + 1) + c
                quad(a, a + 1, a + columns + 2, a + columns + 1)
            }
        }

        fun flat(vararg points: Vec3) {
            val p = points[0]
            val e = points[1] - p
            val f = points[2] - p
            val n = Vec3(e.y * f.z - e.z * f.y, e.z * f.x - e.x * f.z, e.x * f.y - e.y * f.x)
            val ids = points.map { vertex(it.x, it.y, it.z, n.x, n.y, n.z) }
            for (k in 1 until ids.size - 1) triangle(ids[0], ids[k], ids[k + 1])
        }

        fun build() = Mesh(v.toFloatArray(), i.toShortArray())
    }

    /** A shape made by turning a profile (distance from the axis, height, normal) around y. */
    private fun Builder.lathe(profile: List<FloatArray>, around: Int = 32) {
        val first = count
        profile.forEachIndexed { row, (radius, y, nr, ny) ->
            for (k in 0..around) {
                val a = TAU * k / around
                vertex(sin(a) * radius, y, cos(a) * radius, sin(a) * nr, ny, cos(a) * nr,
                    k.toFloat() / around, row.toFloat() / (profile.size - 1))
            }
        }
        grid(first, profile.size - 1, around)
    }

    private fun Builder.disc(radius: Float, y: Float, up: Float, inner: Float = 0f) =
        lathe(listOf(floatArrayOf(inner, y, 0f, up), floatArrayOf(radius, y, 0f, up)))

    fun sphere(radius: Float): Mesh = Builder().apply {
        lathe((0..20).map { r ->
            val a = PI.toFloat() * r / 20
            floatArrayOf(sin(a) * radius, cos(a) * radius, sin(a), cos(a))
        })
    }.build()

    fun cylinder(radius: Float, height: Float): Mesh = Builder().apply {
        val h = height / 2
        lathe(listOf(floatArrayOf(radius, h, 1f, 0f), floatArrayOf(radius, -h, 1f, 0f)))
        disc(radius, h, 1f)
        disc(radius, -h, -1f)
    }.build()

    /** Point up, its middle at the origin. */
    fun cone(radius: Float, height: Float): Mesh = Builder().apply {
        val h = height / 2
        lathe((0..6).map { k ->
            val t = k / 6f
            floatArrayOf(radius * t, h - height * t, height, radius)
        })
        disc(radius, -h, -1f)
    }.build()

    /** A cone with its point cut off, like SceneKit's SCNCone with a top radius: its middle at
     *  the origin, `top` across at +y and `bottom` across at -y. */
    fun frustum(top: Float, bottom: Float, height: Float): Mesh = Builder().apply {
        val h = height / 2
        // The side's normal leans up as much as the side leans in.
        lathe(listOf(floatArrayOf(top, h, height, bottom - top), floatArrayOf(bottom, -h, height, bottom - top)))
        disc(top, h, 1f)
        disc(bottom, -h, -1f)
    }.build()

    /** `height` includes the round caps. */
    fun capsule(radius: Float, height: Float): Mesh = Builder().apply {
        val half = (height / 2 - radius).coerceAtLeast(0f)
        val half1 = (0..8).map { k ->
            val a = PI.toFloat() / 2 * k / 8
            floatArrayOf(sin(a) * radius, half + cos(a) * radius, sin(a), cos(a))
        }
        lathe(half1 + half1.reversed().map { (r, y, nr, ny) -> floatArrayOf(r, -y, nr, -ny) })
    }.build()

    /** Lying flat, around y. */
    fun torus(ring: Float, pipe: Float): Mesh = Builder().apply {
        lathe((0..14).map { k ->
            val a = TAU * k / 14
            floatArrayOf(ring + cos(a) * pipe, sin(a) * pipe, cos(a), sin(a))
        }, around = 40)
    }.build()

    fun tube(inner: Float, outer: Float, height: Float): Mesh = Builder().apply {
        val h = height / 2
        lathe(listOf(floatArrayOf(outer, h, 1f, 0f), floatArrayOf(outer, -h, 1f, 0f)), 40)
        lathe(listOf(floatArrayOf(inner, h, -1f, 0f), floatArrayOf(inner, -h, -1f, 0f)), 40)
        disc(outer, h, 1f, inner)
        disc(outer, -h, -1f, inner)
    }.build()

    fun box(width: Float, height: Float, length: Float): Mesh = Builder().apply {
        val x = width / 2
        val y = height / 2
        val z = length / 2
        flat(Vec3(-x, -y, z), Vec3(x, -y, z), Vec3(x, y, z), Vec3(-x, y, z))
        flat(Vec3(x, -y, -z), Vec3(-x, -y, -z), Vec3(-x, y, -z), Vec3(x, y, -z))
        flat(Vec3(x, -y, z), Vec3(x, -y, -z), Vec3(x, y, -z), Vec3(x, y, z))
        flat(Vec3(-x, -y, -z), Vec3(-x, -y, z), Vec3(-x, y, z), Vec3(-x, y, -z))
        flat(Vec3(-x, y, z), Vec3(x, y, z), Vec3(x, y, -z), Vec3(-x, y, -z))
        flat(Vec3(-x, -y, -z), Vec3(x, -y, -z), Vec3(x, -y, z), Vec3(-x, -y, z))
    }.build()

    /** Standing on the origin, point up. */
    fun pyramid(width: Float, height: Float, length: Float): Mesh = Builder().apply {
        val x = width / 2
        val z = length / 2
        val tip = Vec3(0f, height, 0f)
        val a = Vec3(-x, 0f, z)
        val b = Vec3(x, 0f, z)
        val c = Vec3(x, 0f, -z)
        val d = Vec3(-x, 0f, -z)
        flat(a, b, tip)
        flat(b, c, tip)
        flat(c, d, tip)
        flat(d, a, tip)
        flat(d, c, b, a)
    }.build()

    /** A square picture facing +z. */
    fun square(width: Float): Mesh = Builder().apply {
        val h = width / 2
        quad(vertex(-h, -h, 0f, 0f, 0f, 1f, 0f, 1f), vertex(h, -h, 0f, 0f, 0f, 1f, 1f, 1f),
            vertex(h, h, 0f, 0f, 0f, 1f, 1f, 0f), vertex(-h, h, 0f, 0f, 0f, 1f, 0f, 0f))
    }.build()

    /** A flat outline given thickness along z. Every point of the outline must be visible from
     *  (0, 0). With a `hole` (same number of points, matching up), only the ring between. */
    fun cutOut(outline: List<Pair<Float, Float>>, depth: Float, hole: List<Pair<Float, Float>>? = null): Mesh = Builder().apply {
        val z = depth / 2
        val n = outline.size
        for (side in listOf(z, -z)) {
            val facing = if (side > 0) 1f else -1f
            val outer = outline.map { vertex(it.first, it.second, side, 0f, 0f, facing) }
            if (hole == null) {
                val middle = vertex(0f, 0f, side, 0f, 0f, facing)
                for (k in 0 until n) triangle(middle, outer[k], outer[(k + 1) % n])
            } else {
                val inner = hole.map { vertex(it.first, it.second, side, 0f, 0f, facing) }
                for (k in 0 until n) quad(outer[k], outer[(k + 1) % n], inner[(k + 1) % n], inner[k])
            }
        }
        fun wall(edge: List<Pair<Float, Float>>, outward: Float) {
            for (k in 0 until n) {
                val (ax, ay) = edge[k]
                val (bx, by) = edge[(k + 1) % n]
                if (hypot(bx - ax, by - ay) < 1e-7f) continue
                val nx = (by - ay) * outward
                val ny = -(bx - ax) * outward
                quad(vertex(ax, ay, z, nx, ny, 0f), vertex(bx, by, z, nx, ny, 0f),
                    vertex(bx, by, -z, nx, ny, 0f), vertex(ax, ay, -z, nx, ny, 0f))
            }
        }
        wall(outline, 1f)
        hole?.let { wall(it, -1f) }
    }.build()
}
