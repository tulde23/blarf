package com.blarf.app.scene

import android.graphics.Bitmap
import android.graphics.Color
import android.opengl.Matrix

// A small scene graph in the shape of iOS's SceneKit, so each filter reads the same on both
// platforms: nodes with a position, scale and Euler angles, carrying a mesh or particles.
// Units are meters; +y is up and +z comes out of the face. Render thread only.

data class Vec3(val x: Float, val y: Float, val z: Float) {
    operator fun plus(o: Vec3) = Vec3(x + o.x, y + o.y, z + o.z)
    operator fun minus(o: Vec3) = Vec3(x - o.x, y - o.y, z - o.z)
    operator fun times(s: Float) = Vec3(x * s, y * s, z * s)

    companion object {
        val ZERO = Vec3(0f, 0f, 0f)
        val ONE = Vec3(1f, 1f, 1f)
    }
}

/** `matrix` (column-major 4×4) applied to a point. */
fun transformPoint(matrix: FloatArray, p: Vec3) = Vec3(
    matrix[0] * p.x + matrix[4] * p.y + matrix[8] * p.z + matrix[12],
    matrix[1] * p.x + matrix[5] * p.y + matrix[9] * p.z + matrix[13],
    matrix[2] * p.x + matrix[6] * p.y + matrix[10] * p.z + matrix[14],
)

/** `matrix` applied to a direction (no translation). */
fun transformDirection(matrix: FloatArray, p: Vec3) = Vec3(
    matrix[0] * p.x + matrix[4] * p.y + matrix[8] * p.z,
    matrix[1] * p.x + matrix[5] * p.y + matrix[9] * p.z,
    matrix[2] * p.x + matrix[6] * p.y + matrix[10] * p.z,
)

/** How a surface looks. [transparency] is SceneKit's: 1 is solid, 0 is invisible. */
class Material(
    var color: Int = Color.WHITE,
    val texture: Bitmap? = null,
    val shiny: Boolean = false,
    val glow: Int? = null,
) {
    var transparency = 1f
    var glowAmount = 1f
    /** Off for emoji and flat tints: the color as it is, whatever the light. */
    var lit = true
    var writesDepth = true
    /** Extra opacity toward the edges, for glass. */
    var rim = 0f
    /** Draws nothing but hides what's behind it. */
    var invisible = false
    /** The picture has see-through parts (an emoji). */
    var cutout = false
}

/** Which copy of the tracked face a node draws. PICTURE is WITH_HOLES with texture coordinates,
 *  so its material's picture is painted on the skin, laid out as camera.FacePicture says. */
enum class FaceMesh { WHOLE, WITH_HOLES, PICTURE }

class Node(
    val mesh: Mesh? = null,
    val material: Material? = null,
    var position: Vec3 = Vec3.ZERO,
) {
    var name: String? = null
    var scale = Vec3.ONE
    /** Turned about x, then y, then z, like SceneKit's eulerAngles. */
    var euler = Vec3.ZERO
    /** The point in the node's own space that `position` places and turns happen around. */
    var pivot = Vec3.ZERO
    var hidden = false
    /** Always turned to face the camera. */
    var billboard = false
    var face: FaceMesh? = null

    val children = mutableListOf<Node>()
    val particles = mutableListOf<ParticleSystem>()

    /** A little motion that never stops, given the seconds since the filter was put on. It sets
     *  the three below, which are added to what `update` sets above. */
    var idle: (Node.(Float) -> Unit)? = null
    var nudge = Vec3.ZERO
    var twist = Vec3.ZERO
    var pulse = 1f

    /** To camera space; filled in by [place]. */
    val world = FloatArray(16)

    fun add(child: Node): Node {
        children += child
        return this
    }

    /** The first node below this one with that name. */
    fun child(name: String): Node? {
        for (c in children) {
            if (c.name == name) return c
            c.child(name)?.let { return it }
        }
        return null
    }

    fun each(visit: (Node) -> Unit) {
        visit(this)
        children.forEach { it.each(visit) }
    }

    /** Every node below with that name. */
    fun each(name: String, visit: (Node) -> Unit) = each { if (it.name == name) visit(it) }

    /** How many particles a second every system on this node makes. */
    fun emit(rate: Float) = particles.forEach { it.birthRate = rate }

    fun place(parent: FloatArray, seconds: Float) {
        idle?.invoke(this, seconds)
        val local = FloatArray(16)
        Matrix.setIdentityM(local, 0)
        Matrix.translateM(local, 0, position.x + nudge.x, position.y + nudge.y, position.z + nudge.z)
        val x = euler.x + twist.x
        val y = euler.y + twist.y
        val z = euler.z + twist.z
        if (z != 0f) Matrix.rotateM(local, 0, degrees(z), 0f, 0f, 1f)
        if (y != 0f) Matrix.rotateM(local, 0, degrees(y), 0f, 1f, 0f)
        if (x != 0f) Matrix.rotateM(local, 0, degrees(x), 1f, 0f, 0f)
        Matrix.scaleM(local, 0, scale.x * pulse, scale.y * pulse, scale.z * pulse)
        if (pivot != Vec3.ZERO) Matrix.translateM(local, 0, -pivot.x, -pivot.y, -pivot.z)
        Matrix.multiplyMM(world, 0, parent, 0, local, 0)
        if (billboard) {
            for (column in 0..2) {
                val length = Matrix.length(world[column * 4], world[column * 4 + 1], world[column * 4 + 2])
                for (row in 0..2) world[column * 4 + row] = if (row == column) length else 0f
            }
        }
        children.forEach { it.place(world, seconds) }
    }

    private fun degrees(radians: Float) = Math.toDegrees(radians.toDouble()).toFloat()
}
