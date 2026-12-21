package com.blarf.app.camera

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.opengl.GLES30.*
import android.opengl.GLUtils
import com.blarf.app.filters.Bend
import com.blarf.app.scene.FaceMesh
import com.blarf.app.scene.Material
import com.blarf.app.scene.Mesh
import com.blarf.app.scene.Node
import com.blarf.app.scene.ParticleSystem
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import kotlin.math.sqrt

/** Everything that talks to OpenGL ES 3. Make one per GL context, on its thread. */
class Gpu(private val model: FaceModel) {
    private class Program(vertex: String, fragment: String) {
        val id = glCreateProgram()
        private val places = HashMap<String, Int>()

        init {
            for ((type, source) in listOf(GL_VERTEX_SHADER to vertex, GL_FRAGMENT_SHADER to fragment)) {
                val shader = glCreateShader(type)
                glShaderSource(shader, source)
                glCompileShader(shader)
                val ok = IntArray(1)
                glGetShaderiv(shader, GL_COMPILE_STATUS, ok, 0)
                check(ok[0] != 0) { "Shader: ${glGetShaderInfoLog(shader)}" }
                glAttachShader(id, shader)
            }
            glLinkProgram(id)
            val ok = IntArray(1)
            glGetProgramiv(id, GL_LINK_STATUS, ok, 0)
            check(ok[0] != 0) { "Program: ${glGetProgramInfoLog(id)}" }
        }

        fun place(name: String) = places.getOrPut(name) { glGetUniformLocation(id, name) }
        fun set(name: String, value: Int) = glUniform1i(place(name), value)
        fun set(name: String, value: Boolean) = glUniform1i(place(name), if (value) 1 else 0)
        fun set(name: String, value: Float) = glUniform1f(place(name), value)
        fun matrix(name: String, value: FloatArray) = glUniformMatrix4fv(place(name), 1, false, value, 0)
    }

    private val camera = Program(Shaders.SCREEN_VERTEX, Shaders.CAMERA)
    private val prop = Program(Shaders.PROP_VERTEX, Shaders.PROP)
    private val particle = Program(Shaders.PARTICLE_VERTEX, Shaders.PARTICLE)
    private val present = Program(Shaders.SCREEN_VERTEX, Shaders.PRESENT)

    private val textures = HashMap<Bitmap, Int>()
    private val cameraTexture = texture()
    private var cameraSize = Pair(0, 0)
    private val noArrays = one { glGenVertexArrays(1, it, 0) }

    // The tracked face, re-sent for every frame.
    private val faceArrays = IntArray(2)
    private val paint = model.skin + model.forehead
    private val solid = model.skin + model.holes  // not the forehead: it would hide hats and ears
    private val faceVertices = one { glGenBuffers(1, it, 0) }
    private val faceData: FloatBuffer = floats((model.points.size / 3 + model.extra.size) * 8)

    // Where each face point lands in a picture painted on the face (FacePicture), for the painted
    // face node it was worked out for: from that node's first frame, so the picture stays put on
    // the skin. Made again for a new node or a new face.
    private var picture: FloatArray? = null
    private var pictureFor: Node? = null

    private val particleArrays = one { glGenVertexArrays(1, it, 0) }
    private val particleBuffer = one { glGenBuffers(1, it, 0) }
    private val particleData: FloatBuffer = floats(ParticleSystem.MAX * ParticleSystem.DRAWN)

    // The scene is drawn smoothed (4 samples a pixel), then copied to a plain texture to bend.
    private var width = 0
    private var height = 0
    private var smooth = 0
    private val smoothParts = IntArray(2)
    private var flat = 0
    private var flatTexture = 0
    private var bends = emptyList<Bend>()

    init {
        glGenVertexArrays(2, faceArrays, 0)
        for ((k, triangles) in listOf(solid, paint).withIndex()) {
            glBindVertexArray(faceArrays[k])
            glBindBuffer(GL_ARRAY_BUFFER, faceVertices)
            vertexLayout()
            glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, one { glGenBuffers(1, it, 0) })
            glBufferData(GL_ELEMENT_ARRAY_BUFFER, triangles.size * 2, shorts(triangles), GL_STATIC_DRAW)
        }
        glBindVertexArray(particleArrays)
        glBindBuffer(GL_ARRAY_BUFFER, particleBuffer)
        for ((slot, size, from) in listOf(Triple(0, 4, 0), Triple(1, 1, 4), Triple(2, 4, 5))) {
            glEnableVertexAttribArray(slot)
            glVertexAttribPointer(slot, size, GL_FLOAT, false, ParticleSystem.DRAWN * 4, from * 4)
            glVertexAttribDivisor(slot, 1)
        }
        glBindVertexArray(0)
    }

    fun resize(w: Int, h: Int) {
        if (w == width && h == height) return
        if (width > 0) {
            glDeleteFramebuffers(2, intArrayOf(smooth, flat), 0)
            glDeleteRenderbuffers(2, smoothParts, 0)
            glDeleteTextures(1, intArrayOf(flatTexture), 0)
        }
        width = w
        height = h
        smooth = one { glGenFramebuffers(1, it, 0) }
        glGenRenderbuffers(2, smoothParts, 0)
        glBindFramebuffer(GL_FRAMEBUFFER, smooth)
        for ((part, format, slot) in listOf(
            Triple(smoothParts[0], GL_RGBA8, GL_COLOR_ATTACHMENT0),
            Triple(smoothParts[1], GL_DEPTH_COMPONENT24, GL_DEPTH_ATTACHMENT),
        )) {
            glBindRenderbuffer(GL_RENDERBUFFER, part)
            glRenderbufferStorageMultisample(GL_RENDERBUFFER, 4, format, w, h)
            glFramebufferRenderbuffer(GL_FRAMEBUFFER, slot, GL_RENDERBUFFER, part)
        }
        check(glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE) { "No framebuffer" }
        flat = one { glGenFramebuffers(1, it, 0) }
        flatTexture = texture()
        glTexStorage2D(GL_TEXTURE_2D, 1, GL_RGBA8, w, h)
        glBindFramebuffer(GL_FRAMEBUFFER, flat)
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, flatTexture, 0)
    }

    /** Takes a new camera picture (upright, not yet mirrored). */
    fun show(picture: Bitmap) {
        glBindTexture(GL_TEXTURE_2D, cameraTexture)
        if (cameraSize == Pair(picture.width, picture.height)) {
            GLUtils.texSubImage2D(GL_TEXTURE_2D, 0, 0, 0, picture)
        } else {
            GLUtils.texImage2D(GL_TEXTURE_2D, 0, picture, 0)
            cameraSize = Pair(picture.width, picture.height)
        }
    }

    /** Draws one picture into framebuffer `target`. `props` must already be placed. */
    fun draw(view: View?, props: List<Node>, face: Face?, particles: List<ParticleSystem>, bends: List<Bend>, target: Int) {
        glBindFramebuffer(GL_FRAMEBUFFER, smooth)
        glViewport(0, 0, width, height)
        glColorMask(true, true, true, true)
        glDepthMask(true)
        glClearColor(0f, 0f, 0f, 1f)
        glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT)
        if (view != null) {
            glDisable(GL_DEPTH_TEST)
            glDisable(GL_BLEND)
            glUseProgram(camera.id)
            glBindVertexArray(noArrays)
            glBindTexture(GL_TEXTURE_2D, cameraTexture)
            glUniform2f(camera.place("shown"), view.shownWidth, view.shownHeight)
            glDrawArrays(GL_TRIANGLE_STRIP, 0, 4)

            glEnable(GL_DEPTH_TEST)
            glDepthFunc(GL_LEQUAL)
            if (face == null) pictureFor = null
            if (face != null) drawProps(view, props, face)
            drawParticles(view, particles)
        }

        glBindFramebuffer(GL_READ_FRAMEBUFFER, smooth)
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, flat)
        glBlitFramebuffer(0, 0, width, height, 0, 0, width, height, GL_COLOR_BUFFER_BIT, GL_NEAREST)

        this.bends = bends
        present(target, width, height)
    }

    /** Draws the finished picture, bent, into framebuffer `target`. After [draw] it can be used
     *  again for a picture of another size, such as a video's. */
    fun present(target: Int, w: Int, h: Int) {
        glBindFramebuffer(GL_FRAMEBUFFER, target)
        glViewport(0, 0, w, h)
        glDisable(GL_DEPTH_TEST)
        glDisable(GL_BLEND)
        glUseProgram(present.id)
        glBindVertexArray(noArrays)
        glBindTexture(GL_TEXTURE_2D, flatTexture)
        present.set("aspect", width.toFloat() / height)
        val spots = bends.filterIsInstance<Bend.Spots>().take(Shaders.SPOTS / 4)
        present.set("spotCount", spots.size * 4)
        spots.forEachIndexed { k, bend -> glUniform4fv(present.place("spots[${k * 4}]"), 4, bend.values, 0) }
        val smears = bends.firstNotNullOfOrNull { it as? Bend.Smears }
        present.set("smeared", smears != null)
        if (smears != null) {
            glUniform4fv(present.place("at"), 12, smears.at, 0)
            glUniform4fv(present.place("moved"), 12, smears.move, 0)
        }
        glDrawArrays(GL_TRIANGLE_STRIP, 0, 4)
    }

    /** What was just drawn into the bound framebuffer. */
    fun read(): Bitmap {
        val pixels = ByteBuffer.allocateDirect(width * height * 4).order(ByteOrder.nativeOrder())
        glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, pixels)
        val upsideDown = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        upsideDown.copyPixelsFromBuffer(pixels)
        val flip = Matrix().apply { setScale(1f, -1f) }
        return Bitmap.createBitmap(upsideDown, 0, 0, width, height, flip, false).also { upsideDown.recycle() }
    }

    /** Frees a filter's meshes when it's taken off. */
    fun forget(props: Node) = props.each { node ->
        node.mesh?.takeIf { it.vao != 0 }?.let {
            glDeleteVertexArrays(1, intArrayOf(it.vao), 0)
            glDeleteBuffers(2, it.buffers, 0)
            it.vao = 0
        }
    }

    private fun drawProps(view: View, props: List<Node>, face: Face) {
        val shown = ArrayList<Node>()
        fun collect(node: Node) {
            if (node.hidden) return
            if ((node.mesh != null || node.face != null) && node.material != null) shown += node
            node.children.forEach(::collect)
        }
        props.forEach(::collect)
        val painted = shown.firstOrNull { it.face == FaceMesh.PICTURE }
        if (painted !== pictureFor) {
            pictureFor = painted
            picture = painted?.let { FacePicture.spots(face) }
        }
        sendFace(face)

        glUseProgram(prop.id)
        prop.matrix("projection", view.projection)
        glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
        // Hiders first, then solid things, then see-through ones from the back to the front.
        val (clear, solid) = shown.partition { seeThrough(it.material!!) }
        for (node in solid.sortedBy { if (it.material!!.invisible) 0 else 1 }) drawProp(node)
        for (node in clear.sortedBy { if (it.face != null) Float.NEGATIVE_INFINITY else it.world[14] }) drawProp(node)
        glColorMask(true, true, true, true)
    }

    private fun seeThrough(m: Material) = !m.invisible && (m.transparency < 1 || m.cutout)

    private fun drawProp(node: Node) {
        val m = node.material!!
        val clear = seeThrough(m)
        if (m.transparency <= 0f && m.rim == 0f) return
        glColorMask(!m.invisible, !m.invisible, !m.invisible, !m.invisible)
        glDepthMask(m.writesDepth && !m.cutout)
        if (clear) glEnable(GL_BLEND) else glDisable(GL_BLEND)
        prop.set("textured", m.texture != null)
        m.texture?.let { glBindTexture(GL_TEXTURE_2D, upload(it)) }
        prop.set("cutout", m.cutout)
        prop.set("lit", m.lit)
        prop.set("oneSided", clear && node.face == null)
        prop.set("opacity", m.transparency)
        prop.set("rim", m.rim)
        prop.set("shine", if (m.shiny) 0.75f else 0.05f)
        prop.set("gloss", if (m.shiny) 60f else 8f)
        color("tint", m.color, 1f)
        color("glow", m.glow ?: Color.BLACK, m.glowAmount)
        if (node.face != null) {
            // The face's points are in camera space already.
            prop.matrix("world", IDENTITY)
            val whole = node.face == FaceMesh.WHOLE
            glBindVertexArray(faceArrays[if (whole) 0 else 1])
            glDrawElements(GL_TRIANGLES, (if (whole) solid else paint).size, GL_UNSIGNED_SHORT, 0)
        } else {
            prop.matrix("world", node.world)
            val mesh = node.mesh!!
            if (mesh.vao == 0) upload(mesh)
            glBindVertexArray(mesh.vao)
            glDrawElements(GL_TRIANGLES, mesh.indices.size, GL_UNSIGNED_SHORT, 0)
        }
    }

    private fun color(name: String, color: Int, times: Float) = glUniform3f(
        prop.place(name), Color.red(color) / 255f * times, Color.green(color) / 255f * times, Color.blue(color) / 255f * times,
    )

    private fun drawParticles(view: View, systems: List<ParticleSystem>) {
        glUseProgram(particle.id)
        particle.matrix("projection", view.projection)
        glEnable(GL_BLEND)
        glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA)
        glDepthMask(false)
        glBindVertexArray(particleArrays)
        glBindBuffer(GL_ARRAY_BUFFER, particleBuffer)
        for (system in systems) {
            particleData.clear()
            val count = system.write(particleData)
            if (count == 0) continue
            particleData.flip()
            glBufferData(GL_ARRAY_BUFFER, count * ParticleSystem.DRAWN * 4, particleData, GL_STREAM_DRAW)
            glBindTexture(GL_TEXTURE_2D, upload(system.image))
            glDrawArraysInstanced(GL_TRIANGLE_STRIP, 0, 4, count)
        }
        glDepthMask(true)
    }

    /** The face's points with smooth normals, and their places in a painted picture if a node
     *  needs them (the other face nodes ignore them). */
    private fun sendFace(face: Face) {
        val p = face.points
        val n = FloatArray(p.size)
        val t = paint
        for (k in t.indices step 3) {
            val a = t[k] * 3
            val b = t[k + 1] * 3
            val c = t[k + 2] * 3
            val ux = p[b] - p[a]; val uy = p[b + 1] - p[a + 1]; val uz = p[b + 2] - p[a + 2]
            val vx = p[c] - p[a]; val vy = p[c + 1] - p[a + 1]; val vz = p[c + 2] - p[a + 2]
            for (i in intArrayOf(a, b, c)) {
                n[i] += uy * vz - uz * vy
                n[i + 1] += uz * vx - ux * vz
                n[i + 2] += ux * vy - uy * vx
            }
        }
        val spots = picture?.takeIf { it.size == p.size / 3 * 2 }
        faceData.clear()
        for (i in p.indices step 3) {
            val length = sqrt(n[i] * n[i] + n[i + 1] * n[i + 1] + n[i + 2] * n[i + 2]).coerceAtLeast(1e-12f)
            faceData.put(p[i]).put(p[i + 1]).put(p[i + 2])
            faceData.put(n[i] / length).put(n[i + 1] / length).put(n[i + 2] / length)
            if (spots != null) faceData.put(spots[i / 3 * 2]).put(spots[i / 3 * 2 + 1]) else faceData.put(0f).put(0f)
        }
        faceData.flip()
        glBindBuffer(GL_ARRAY_BUFFER, faceVertices)
        glBufferData(GL_ARRAY_BUFFER, faceData.limit() * 4, faceData, GL_STREAM_DRAW)
    }

    private fun upload(mesh: Mesh) {
        mesh.vao = one { glGenVertexArrays(1, it, 0) }
        glGenBuffers(2, mesh.buffers, 0)
        glBindVertexArray(mesh.vao)
        glBindBuffer(GL_ARRAY_BUFFER, mesh.buffers[0])
        val vertices = floats(mesh.vertices.size)
        vertices.put(mesh.vertices).flip()
        glBufferData(GL_ARRAY_BUFFER, mesh.vertices.size * 4, vertices, GL_STATIC_DRAW)
        vertexLayout()
        glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, mesh.buffers[1])
        glBufferData(GL_ELEMENT_ARRAY_BUFFER, mesh.indices.size * 2, shorts(mesh.indices), GL_STATIC_DRAW)
    }

    private fun upload(image: Bitmap) = textures.getOrPut(image) {
        texture().also {
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR)
            GLUtils.texImage2D(GL_TEXTURE_2D, 0, image, 0)
            glGenerateMipmap(GL_TEXTURE_2D)
        }
    }

    private fun vertexLayout() {
        for ((slot, size, from) in listOf(Triple(0, 3, 0), Triple(1, 3, 3), Triple(2, 2, 6))) {
            glEnableVertexAttribArray(slot)
            glVertexAttribPointer(slot, size, GL_FLOAT, false, 32, from * 4)
        }
    }

    private fun texture(): Int {
        val id = one { glGenTextures(1, it, 0) }
        glBindTexture(GL_TEXTURE_2D, id)
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR)
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR)
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
        return id
    }

    private fun one(make: (IntArray) -> Unit) = IntArray(1).also(make)[0]
    private fun floats(count: Int): FloatBuffer =
        ByteBuffer.allocateDirect(count * 4).order(ByteOrder.nativeOrder()).asFloatBuffer()

    private fun shorts(values: ShortArray): java.nio.ShortBuffer {
        val buffer = ByteBuffer.allocateDirect(values.size * 2).order(ByteOrder.nativeOrder()).asShortBuffer()
        buffer.put(values).flip()
        return buffer
    }

    private companion object {
        val IDENTITY = FloatArray(16).also { android.opengl.Matrix.setIdentityM(it, 0) }
    }
}
