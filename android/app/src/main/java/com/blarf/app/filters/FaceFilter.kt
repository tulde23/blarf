package com.blarf.app.filters

import com.blarf.app.camera.Face
import com.blarf.app.camera.View
import com.blarf.app.scene.Node

/**
 * One face filter: it builds the props for a face and keeps them in step as the face moves.
 * The iPhone app has the same class with the same numbers; keep the two alike.
 *
 * Props are placed in face space (see [Face]). Everything runs on the render thread.
 */
open class FaceFilter(
    val id: String, val name: String, val icon: String,
    /** Where this filter's size slider starts, 0...1, or null if it has none. */
    val startingAmount: Float? = null,
) {
    /** The slider, 0...1. Set on the main thread, read on the render thread. */
    @Volatile var amount = startingAmount ?: 0f

    /** The props for one face. */
    open fun make(): Node = Node()

    /** Called for every frame: drive the props from the face's expressions. `steps` is how many
     *  sixtieths of a second have passed, for things that grow or fall. */
    open fun update(node: Node, face: Face, steps: Float) {}

    /** How to bend the finished picture, or null to leave it alone. */
    open fun bend(face: Face, view: View): Bend? = null
}

/** A pass over the whole picture after the props are drawn. See Shaders.PRESENT. */
sealed interface Bend {
    /** One filter's round spots, up to four, bulged out or pinched in. Four floats each: center x and y on
     *  screen (0...1 from the top-left), radius in screen heights, and strength (above 0 bulges,
     *  below 0 pinches). */
    class Spots(val values: FloatArray) : Bend

    /** Up to twelve finger smears, oldest first. `at`: x, y, the finger's radius, 1 if used.
     *  `move`: how far it was dragged, x and y. Four floats each. */
    class Smears(val at: FloatArray, val move: FloatArray) : Bend
}
