package com.blarf.app.scene

import android.graphics.Bitmap
import android.graphics.Color
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.random.Random

/** Where in its node's space a system's particles start. */
sealed interface Spawn {
    data class Ball(val radius: Float) : Spawn
    data class Box(val width: Float, val height: Float, val length: Float) : Spawn
    data class Ring(val radius: Float) : Spawn
}

/**
 * Little pictures that fly out of a node. Once born they live in the camera's space, so a stream
 * trails behind as the head turns. Starts switched off ([birthRate] 0). [gravity] is in meters/s²
 * along the picture's up. [colors] runs evenly through a particle's life.
 */
class ParticleSystem(
    val image: Bitmap,
    private val size: Float,
    private val life: Float = 1.5f,
    private val speed: Float,
    direction: Vec3,
    spread: Float,
    private val gravity: Float,
    private val color: Int = Color.WHITE,
    private val spin: Boolean = false,
    private val from: Spawn = Spawn.Ball(0.01f),
    private val colors: List<Pair<Float, Int>>? = null,
    private val fades: Boolean = true,
) {
    var birthRate = 0f

    private val aim = direction * (1f / sqrt(direction.x * direction.x + direction.y * direction.y + direction.z * direction.z))
    private val spreadCos = cos(spread * PI.toFloat() / 180)

    /** Live particles, 11 floats each: position, velocity, age, lifespan, size, angle, turning speed. */
    private val data = FloatArray(MAX * STRIDE)
    var count = 0
        private set
    private var owed = 0f

    fun step(dt: Float, world: FloatArray, emitting: Boolean) {
        var k = 0
        while (k < count) {
            val o = k * STRIDE
            data[o + AGE] += dt
            if (data[o + AGE] >= data[o + LIFE]) {
                count--
                System.arraycopy(data, count * STRIDE, data, o, STRIDE)
                continue
            }
            move(o, dt)
            k++
        }
        if (!emitting || birthRate <= 0) {
            owed = 0f
            return
        }
        owed += birthRate * dt
        while (owed >= 1) {
            owed--
            if (count < MAX) born(world, Random.nextFloat() * dt)
        }
    }

    private fun move(o: Int, dt: Float) {
        data[o + 4] += gravity * dt
        data[o] += data[o + 3] * dt
        data[o + 1] += data[o + 4] * dt
        data[o + 2] += data[o + 5] * dt
        data[o + ANGLE] += data[o + TURN] * dt
    }

    private fun born(world: FloatArray, age: Float) {
        val o = count++ * STRIDE
        val start = when (from) {
            is Spawn.Ball -> direction(-1f) * from.radius
            is Spawn.Box -> Vec3(wide(from.width / 2), wide(from.height / 2), wide(from.length / 2))
            is Spawn.Ring -> { val a = Random.nextFloat() * 2 * PI.toFloat(); Vec3(cos(a) * from.radius, 0f, sin(a) * from.radius) }
        }
        val p = transformPoint(world, start)
        val d = transformDirection(world, direction(spreadCos))
        val v = vary(speed, 0.3f) / sqrt(d.x * d.x + d.y * d.y + d.z * d.z).coerceAtLeast(1e-6f)
        data[o] = p.x; data[o + 1] = p.y; data[o + 2] = p.z
        data[o + 3] = d.x * v; data[o + 4] = d.y * v; data[o + 5] = d.z * v
        data[o + AGE] = age
        data[o + LIFE] = vary(life, 0.25f)
        data[o + SIZE] = vary(size, 0.4f)
        data[o + ANGLE] = if (spin) wide(PI.toFloat()) else 0f
        data[o + TURN] = if (spin) wide(2 * PI.toFloat()) else 0f
        move(o, age)
    }

    /** A random direction within the spread of `aim` (cosine -1 means any at all). */
    private fun direction(minCos: Float): Vec3 {
        val c = 1 - Random.nextFloat() * (1 - minCos)
        val s = sqrt((1 - c * c).coerceAtLeast(0f))
        val a = Random.nextFloat() * 2 * PI.toFloat()
        // Two directions square to the aim.
        val side = if (kotlin.math.abs(aim.y) < 0.9f) cross(aim, Vec3(0f, 1f, 0f)) else cross(aim, Vec3(1f, 0f, 0f))
        val other = cross(aim, side)
        return aim * c + side * (s * cos(a)) + other * (s * sin(a))
    }

    private fun cross(a: Vec3, b: Vec3): Vec3 {
        val v = Vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
        return v * (1 / sqrt(v.x * v.x + v.y * v.y + v.z * v.z))
    }

    private fun wide(half: Float) = (Random.nextFloat() * 2 - 1) * half
    private fun vary(value: Float, by: Float) = value * (1 + wide(by))

    /** Writes what the renderer draws: position, size, angle, then premultiplied red, green,
     *  blue and alpha. Returns how many. */
    fun write(out: java.nio.FloatBuffer): Int {
        for (k in 0 until count) {
            val o = k * STRIDE
            val t = data[o + AGE] / data[o + LIFE]
            val c = colors?.let { blend(it, t) } ?: color
            var alpha = Color.alpha(c) / 255f
            if (fades) alpha *= if (t < 0.1f) t / 0.1f else if (t > 0.8f) (1 - t) / 0.2f else 1f
            out.put(data[o]).put(data[o + 1]).put(data[o + 2]).put(data[o + SIZE]).put(data[o + ANGLE])
            out.put(Color.red(c) / 255f * alpha).put(Color.green(c) / 255f * alpha).put(Color.blue(c) / 255f * alpha).put(alpha)
        }
        return count
    }

    private fun blend(stops: List<Pair<Float, Int>>, t: Float): Int {
        val next = stops.indexOfFirst { it.first >= t }
        if (next <= 0) return if (next == 0) stops[0].second else stops.last().second
        val (t0, a) = stops[next - 1]
        val (t1, b) = stops[next]
        val f = (t - t0) / (t1 - t0)
        fun mix(x: Int, y: Int) = (x + (y - x) * f).toInt()
        return Color.rgb(mix(Color.red(a), Color.red(b)), mix(Color.green(a), Color.green(b)), mix(Color.blue(a), Color.blue(b)))
    }

    companion object {
        const val MAX = 2500
        /** Floats per particle in [write]. */
        const val DRAWN = 9
        private const val STRIDE = 11
        private const val AGE = 6
        private const val LIFE = 7
        private const val SIZE = 8
        private const val ANGLE = 9
        private const val TURN = 10
    }
}
