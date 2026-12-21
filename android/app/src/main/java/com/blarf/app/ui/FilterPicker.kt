package com.blarf.app.ui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.snapping.SnapPosition
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.blarf.app.filters.FilterChoice
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.launch
import kotlin.math.abs

private val SIZE = 64.dp

/** With the one in the middle that makes eight at once: the most, when the kept bubbles fit
 *  across the screen (on a narrow one, fewer: see FilterPicker). */
private const val MOST_KEPT = 7

/** The space between kept bubbles, and kept clear at either edge of the screen. */
private val BUBBLE_GAP = 8.dp
private val EDGE = 16.dp

/**
 * The filters along the bottom, as a carousel: whichever filter sits in the middle, right above
 * the shutter, is the one on your face. Swipe to change it (it snaps, with a tick for each
 * filter), or tap one to bring it to the middle. Its name shows above the row.
 *
 * Add keeps the filter on while you swipe to more. The kept ones wait above as small bubbles, in
 * one row; tap a bubble to take it off. Add goes away once that row is full, so how many can be
 * worn at once depends on the screen's width, up to eight.
 */
@Composable
fun FilterPicker(
    items: List<FilterChoice>,
    selected: String,
    kept: List<String>,
    onKept: (List<String>) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    onSelect: (String) -> Unit,
) {
    val start = items.indexOfFirst { it.id == selected }.coerceAtLeast(0)
    val state = rememberLazyListState(start)
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val select by rememberUpdatedState(onSelect)

    // How wide a kept bubble is (padding, icon, gap, cross), allowing for the widest icon, so we
    // know how many fit in a row. Measured, because the text size follows the phone's settings.
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    val iconStyle = LocalTextStyle.current.copy(fontSize = 20.sp)
    val bubble = remember(items, measurer, density, iconStyle) {
        with(density) {
            val icon = items.maxOf { measurer.measure(it.icon, iconStyle).size.width }.toDp()
            val cross = measurer.measure("✕", Look.text.copy(fontSize = 13.sp)).size.width.toDp()
            12.dp + icon + 6.dp + cross + 12.dp
        }
    }

    LaunchedEffect(items) {
        snapshotFlow {
            val layout = state.layoutInfo
            val middle = (layout.viewportStartOffset + layout.viewportEndOffset) / 2
            layout.visibleItemsInfo.minByOrNull { abs(it.offset + it.size / 2 - middle) }?.index ?: start
        }.distinctUntilChanged().drop(1).collect { index ->
            haptics.performHapticFeedback(HapticFeedbackType.SegmentFrequentTick)
            select(items[index].id)
        }
    }

    BoxWithConstraints(modifier.fillMaxWidth()) {
        val width = maxWidth
        val fit = ((width - EDGE * 2 + BUBBLE_GAP) / (bubble + BUBBLE_GAP)).toInt()
        // If the screen narrows (turned, or a window resized) with more kept than now fit, they all
        // stay on, but no more can be added.
        val mostKept = fit.coerceIn(0, MOST_KEPT)
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
            if (kept.isNotEmpty()) Row(Modifier.wrapContentWidth(unbounded = true), horizontalArrangement = Arrangement.spacedBy(BUBBLE_GAP)) {
                for (item in kept.mapNotNull { id -> items.firstOrNull { it.id == id } }) {
                    Row(
                        Modifier
                            .clip(CircleShape)
                            .background(Look.glass)
                            .border(2.dp, Look.pink, CircleShape)
                            .clickable(enabled = enabled) { onKept(kept - item.id) }
                            .padding(horizontal = 12.dp, vertical = 8.dp)
                            .clearAndSetSemantics {
                                contentDescription = "Take off ${item.name}"
                                role = Role.Button
                                onClick { onKept(kept - item.id); true }
                            },
                        horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(item.icon, fontSize = 20.sp)
                        Text("✕", style = Look.text, fontSize = 13.sp, color = Color.White)
                    }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(
                    items.firstOrNull { it.id == selected }?.name.orEmpty(),
                    style = Look.text, fontWeight = FontWeight.Bold, color = Color.Black,
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(Look.sun)
                        .padding(horizontal = 14.dp, vertical = 4.dp)
                        .clearAndSetSemantics {},
                )
                if (selected != items.first().id && selected !in kept && kept.size < mostKept) {
                    Text(
                        "+ Add", style = Look.text, fontWeight = FontWeight.Bold, color = Color.White,
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(Look.glass)
                            .border(2.dp, Look.pink, CircleShape)
                            .clickable(enabled = enabled, role = Role.Button) {
                                haptics.performHapticFeedback(HapticFeedbackType.Confirm)
                                onKept(kept + selected)
                            }
                            .padding(horizontal = 14.dp, vertical = 6.dp),
                    )
                }
            }
            Box(Modifier.fillMaxWidth()) {
                LazyRow(
                    state = state,
                    userScrollEnabled = enabled,
                    flingBehavior = rememberSnapFlingBehavior(state, SnapPosition.Center),
                    // Room either side so the first and last filters can reach the middle.
                    contentPadding = PaddingValues(horizontal = (width - SIZE) / 2),
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.height(SIZE * 1.15f),
                ) {
                    itemsIndexed(items, key = { _, item -> item.id }) { index, item ->
                        val centered = item.id == selected
                        val grow by animateFloatAsState(if (centered) 1.12f else 0.88f, label = "grow")
                        val go = { scope.launch { state.animateScrollToItem(index) }; Unit }
                        Box(
                            Modifier
                                .size(SIZE)
                                .graphicsLayer {
                                    scaleX = grow
                                    scaleY = grow
                                    alpha = if (centered) 1f else 0.8f
                                }
                                .clip(CircleShape)
                                .background(Look.glass)
                                .border(3.dp, if (centered) Look.sun else Color.Transparent, CircleShape)
                                .clickable(enabled = enabled, onClick = go)
                                .clearAndSetSemantics {
                                    contentDescription = item.name
                                    role = Role.Button
                                    this.selected = centered
                                    onClick { go(); true }
                                },
                            contentAlignment = Alignment.Center,
                        ) { Text(item.icon, fontSize = 32.sp) }
                    }
                }
            }
        }
    }
}
