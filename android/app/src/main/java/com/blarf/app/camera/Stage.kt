package com.blarf.app.camera

import android.graphics.Bitmap
import com.blarf.app.filters.FaceFilter
import com.blarf.app.scene.Node
import com.blarf.app.scene.ParticleSystem

/** Puts one or more filters on the tracked face and draws the result. Render thread only. */
class Stage(private val gpu: Gpu) {
    /** A filter that's on the face now. */
    private class Worn(val filter: FaceFilter) {
        val props = filter.make()
        val particles = mutableListOf<Pair<Node, ParticleSystem>>()
        var seconds = 0f

        init {
            props.each { node -> node.particles.forEach { particles += node to it } }
        }
    }

    private var worn = emptyList<Worn>()
    private var face: Face? = null
    private var imageAspect = 0f

    /** A new camera picture and the face in it, if there is one. */
    fun take(picture: Bitmap, face: Face?) {
        gpu.show(picture)
        imageAspect = picture.width.toFloat() / picture.height
        this.face = face
    }

    fun draw(wanted: List<FaceFilter>, width: Int, height: Int, dt: Float, target: Int = 0) {
        gpu.resize(width, height)
        if (wanted != worn.map { it.filter }) {
            worn.filter { it.filter !in wanted }.forEach { gpu.forget(it.props) }
            // A filter that stays on carries on where it was.
            worn = wanted.map { filter -> worn.firstOrNull { it.filter === filter } ?: Worn(filter) }
        }
        val view = if (imageAspect > 0) View(imageAspect, width.toFloat() / height) else null
        val face = face
        for (one in worn) {
            one.seconds += dt
            if (face != null) {
                one.filter.update(one.props, face, dt * 60)
                one.props.place(face.toCamera, one.seconds)
            }
            for ((node, system) in one.particles) system.step(dt, node.world, face != null)
        }
        val bends = if (face != null && view != null) worn.mapNotNull { it.filter.bend(face, view) } else emptyList()
        gpu.draw(view, worn.map { it.props }, face, worn.flatMap { one -> one.particles.map { it.second } }, bends, target)
    }
}
