package com.blarf.app.filters

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sign

/**
 * The slider's effect on a funhouse warp. In the middle the face is as it is. To the right the
 * filter does what it's named for, first up to its designed strength ([NORMAL]) and then well past
 * it. To the left it does the opposite, so Big Ears becomes tiny ears.
 */
object Strength {
    const val NORMAL = 0.75f

    /** A warp spot's radius and strength with the slider at `amount`, 0...1. Past the designed
     *  strength the spot also spreads, because strength alone tops out. */
    fun tune(radius: Float, strength: Float, amount: Float): Pair<Float, Float> {
        val side = amount * 2 - 1  // -1...1
        val way = sign(side) * sign(strength)
        val less = min(1f, abs(side) * 2)
        val extra = max(0f, abs(side) * 2 - 1)
        val size = abs(strength) * less + (if (way < 0) 0.6f else 0.4f) * extra
        return radius * (1 + 0.5f * extra) to (way * size).coerceIn(-1.5f, 0.9f)
    }
}
