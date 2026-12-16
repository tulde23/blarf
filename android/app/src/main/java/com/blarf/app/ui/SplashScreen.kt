package com.blarf.app.ui

import android.provider.Settings
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.imageResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.TextUnitType
import com.blarf.app.R
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.min

/**
 * The animated splash, the same as the iPhone's SplashView.swift: from the system's launch screen
 * (the blob alone on blue) the blob hops up and blarfs a rainbow that spells BLARF!, and "Silly
 * face filters" rises in under it. Drawn on a 390×844 board scaled to fit, so the numbers are the
 * design's. A tap skips it; with animations turned off it shows the last frame, still.
 */
@Composable
fun SplashScreen(onFinish: () -> Unit) {
    val context = LocalContext.current
    val still = remember { Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
    val finish by rememberUpdatedState(onFinish)
    val blob = ImageBitmap.imageResource(R.drawable.launch_blob)
    val measurer = rememberTextMeasurer()
    val start = if (still) 1f else 0f
    val hop = remember { Animatable(start) }
    val pour = remember { Animatable(start) }
    val letters = remember { List(WORD.size) { Animatable(start) } }
    val tagline = remember { Animatable(start) }

    LaunchedEffect(Unit) {
        if (still) {
            delay(1500)
            finish()
            return@LaunchedEffect
        }
        coroutineScope {
            delay(150)
            launch { hop.animateTo(1f, spring(dampingRatio = 0.6f, stiffness = 195f)) }
            delay(350)
            launch { pour.animateTo(1f, tween(1100, easing = CubicBezierEasing(0.3f, 0.6f, 0.4f, 1f))) }
            delay(950)
            for (letter in letters) {
                launch { letter.animateTo(1f, spring(dampingRatio = 0.5f, stiffness = 320f)) }
                delay(150)
            }
            launch { tagline.animateTo(1f, tween(450)) }
            delay(1100)
            finish()
        }
    }

    Canvas(
        Modifier
            .fillMaxSize()
            .background(Look.sky)
            .clickable(remember { MutableInteractionSource() }, indication = null) { finish() }
            .clearAndSetSemantics {
                contentDescription = "Blarf. Silly face filters."
                onClick("Skip the intro") { finish(); true }
            },
    ) {
        val fit = min(size.width / BOARD.width, size.height / BOARD.height)
        withTransform({
            translate((size.width - BOARD.width * fit) / 2, (size.height - BOARD.height * fit) / 2)
            scale(fit, fit, Offset.Zero)
        }) {
            for ((x, y, r, color) in SPRINKLES) drawCircle(color, r, Offset(x, y))
            if (pour.value > 0) STREAMS.forEachIndexed { i, stream ->
                val measure = PathMeasure().apply { setPath(stream, false) }
                val part = Path()
                measure.getSegment(0f, measure.length * pour.value, part)
                drawPath(part, Look.rainbow[i], style = Stroke(9f, cap = StrokeCap.Round))
            }
            blob(blob, hop.value, density / fit)
            word(measurer, letters.map { it.value }, fit)
            tagline(measurer, tagline.value, fit)
        }
    }
}

private val BOARD = Size(390f, 844f)

/** At first exactly the launch screen's picture (147dp wide, centered), then its place on the
 *  board. `dp` is one dp in board units. */
private fun DrawScope.blob(image: ImageBitmap, hop: Float, dp: Float) {
    fun mix(a: Float, b: Float) = a + (b - a) * hop
    val w = mix(147f * dp, 146.7f)
    val h = w * image.height / image.width
    val x = mix(BOARD.width / 2, 113.4f)
    val y = mix(BOARD.height / 2, 216.4f)
    translate(x - w / 2, y - h / 2) {
        scale(w / image.width, h / image.height, Offset.Zero) {
            drawImage(image, dstSize = IntSize(image.width, image.height))
        }
    }
}

/** BLARF!: rainbow stripes inside, a dark outline, and a hard drop shadow. */
private fun DrawScope.word(measurer: TextMeasurer, shown: List<Float>, fit: Float) {
    val style = TextStyle(fontFamily = Look.round, fontWeight = FontWeight.Bold, fontSize = boardUnits(96f))
    val laid = WORD.map { measurer.measure(it.text, style) }
    var x = (BOARD.width - laid.sumOf { it.size.width }) / 2f
    laid.forEachIndexed { i, text ->
        val letter = WORD[i]
        val w = text.size.width.toFloat()
        val h = text.size.height.toFloat()
        val at = Offset(x, 440f + letter.lift)
        if (shown[i] > 0.001f) withTransform({
            val middle = Offset(at.x + w / 2, at.y + h / 2)
            rotate(letter.tilt, middle)
            scale(shown[i], shown[i], middle)
        }) {
            val outline = Stroke(6f, join = StrokeJoin.Round)
            for (shift in listOf(Offset(4f, 4f), Offset.Zero)) drawText(text, Look.ink, at + shift, drawStyle = outline)
            // The text remembers the outline's style, so filling has to be asked for.
            drawText(text, Look.ink, at + Offset(4f, 4f), drawStyle = Fill)
            val stops = Look.rainbow.flatMapIndexed { k, c -> listOf(k / 6f to c, (k + 1) / 6f to c) }
            drawText(text, Brush.verticalGradient(*stops.toTypedArray(), startY = h * 0.18f, endY = h * 0.84f), at, drawStyle = Fill)
        }
        x += w
    }
}

private fun DrawScope.tagline(measurer: TextMeasurer, shown: Float, fit: Float) {
    if (shown <= 0) return
    val style = TextStyle(fontFamily = Look.round, fontWeight = FontWeight.SemiBold, fontSize = boardUnits(22f), color = Color.White)
    val text = measurer.measure("Silly face filters", style)
    val w = text.size.width + 44f
    val h = text.size.height + 16f
    val x = (BOARD.width - w) / 2
    val y = 600f + 18f * (1 - shown)
    rotate(-2f, Offset(BOARD.width / 2, y + h / 2)) {
        drawRoundRect(Look.ink, Offset(x, y), Size(w, h), CornerRadius(h / 2), alpha = shown)
        drawText(text, topLeft = Offset(x + 22, y + 8), alpha = shown)
    }
}

/** A font size that comes out at this many board units whatever the phone's text size. */
private fun DrawScope.boardUnits(units: Float) = TextUnit(units / density / fontScale, TextUnitType.Sp)

private class Letter(val text: String, val tilt: Float, val lift: Float)

private val WORD = listOf(
    Letter("B", -8f, 0f), Letter("L", 5f, -8f), Letter("A", -4f, 0f), Letter("R", 7f, -6f), Letter("F", -6f, 0f), Letter("!", 6f, -10f),
)

/** The six bands of the stream, from the blob's mouth, out to the right, and down onto the B. */
private val STREAMS = listOf(
    floatArrayOf(151f, 213f, 280f, 200f, 352f, 290f, 318f, 372f, 292f, 432f, 150f, 418f, 66f, 462f),
    floatArrayOf(151f, 220f, 272f, 210f, 340f, 294f, 308f, 368f, 284f, 424f, 146f, 410f, 64f, 452f),
    floatArrayOf(151f, 227f, 264f, 220f, 328f, 298f, 298f, 364f, 276f, 416f, 142f, 402f, 62f, 442f),
    floatArrayOf(151f, 234f, 256f, 230f, 316f, 302f, 288f, 360f, 268f, 408f, 138f, 394f, 60f, 432f),
    floatArrayOf(151f, 241f, 248f, 240f, 304f, 306f, 278f, 356f, 260f, 400f, 134f, 386f, 58f, 422f),
    floatArrayOf(151f, 248f, 240f, 250f, 292f, 310f, 268f, 352f, 252f, 392f, 130f, 378f, 56f, 412f),
).map { c ->
    Path().apply {
        moveTo(c[0], c[1])
        cubicTo(c[2], c[3], c[4], c[5], c[6], c[7])
        cubicTo(c[8], c[9], c[10], c[11], c[12], c[13])
    }
}

private data class Sprinkle(val x: Float, val y: Float, val radius: Float, val color: Color)

private val SPRINKLES = Color.White.copy(alpha = 0.6f).let { white ->
    listOf(
        Sprinkle(52f, 90f, 7f, white), Sprinkle(330f, 96f, 5f, white), Sprinkle(350f, 200f, 6f, Look.sun),
        Sprinkle(24f, 330f, 5f, Look.sun), Sprinkle(350f, 690f, 7f, white), Sprinkle(40f, 720f, 6f, Look.pink),
        Sprinkle(200f, 780f, 4f, white), Sprinkle(310f, 770f, 5f, Color(0xFF3CCF91)),
    )
}
