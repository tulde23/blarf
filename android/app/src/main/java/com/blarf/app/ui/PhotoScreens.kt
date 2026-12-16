package com.blarf.app.ui

import android.content.ActivityNotFoundException
import android.graphics.Bitmap
import android.graphics.SurfaceTexture
import android.media.MediaPlayer
import android.util.Log
import android.view.Surface
import android.view.TextureView
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.blarf.app.R
import com.blarf.app.filters.Strength
import com.blarf.app.photo.PhotoCatalog
import com.blarf.app.photo.PhotoFace
import com.blarf.app.photo.PhotoFaces
import com.blarf.app.photo.PhotoFiles
import com.blarf.app.photo.PhotoRender
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.conflate
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

private enum class Saving(val title: String) { IDLE("Save"), WORKING("Saving"), SAVED("Saved!"), FAILED("Save") }

/** What was just made: a photo, or a video. */
sealed interface Taken {
    val shape: Float

    class Photo(val image: Bitmap) : Taken {
        override val shape = image.width.toFloat() / image.height
    }

    class Video(val file: File, override val shape: Float) : Taken
}

/**
 * The photo or video just taken: Retake, Save and Share. Nothing is saved until Save is tapped. Share hands
 * the picture to Android's own share sheet; Blarf itself never touches the network.
 */
@Composable
fun TakenPreview(taken: Taken, againTitle: String = "Retake", onClose: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    var saving by remember { mutableStateOf(Saving.IDLE) }
    BackHandler(onBack = onClose)

    Column(
        Modifier
            .fillMaxSize()
            .background(Look.night)
            .pointerInput(Unit) {}  // nothing reaches the camera underneath
            .padding(horizontal = 20.dp)
            .navigationBarsPadding()
            .padding(bottom = 12.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        PageTitle("Ha! Nice one.", tilt = -2f, onClose = onClose)
        Box(Modifier.weight(1f).fillMaxWidth().padding(end = 8.dp), contentAlignment = Alignment.Center) {
            val corners = RoundedCornerShape(24.dp)
            Box(Modifier.aspectRatio(taken.shape).rotate(-1.5f)) {
                Box(Modifier.matchParentSize().offset(8.dp, 8.dp).background(Look.pink, corners))
                val frame = Modifier.matchParentSize().clip(corners).border(4.dp, Color.White, corners)
                when (taken) {
                    is Taken.Photo -> Image(taken.image.asImageBitmap(), contentDescription = "Your photo", modifier = frame)
                    is Taken.Video -> LoopingVideo(taken.file, frame)
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            val corners = RoundedCornerShape(18.dp)
            BigButton(
                againTitle, R.drawable.ic_again, Color.White,
                Modifier.weight(1f).clip(corners).border(3.dp, Color.White.copy(alpha = 0.7f), corners), onClick = onClose,
            )
            BigButton(
                saving.title, if (saving == Saving.SAVED) R.drawable.ic_check else R.drawable.ic_save, Look.ink,
                Modifier.weight(1f).clip(corners).background(Color.White), enabled = saving == Saving.IDLE || saving == Saving.FAILED,
            ) {
                saving = Saving.WORKING
                scope.launch {
                    saving = try {
                        withContext(Dispatchers.IO) {
                            when (taken) {
                                is Taken.Photo -> PhotoFiles.save(context.applicationContext, taken.image)
                                is Taken.Video -> PhotoFiles.save(context.applicationContext, taken.file)
                            }
                        }
                        haptics.performHapticFeedback(HapticFeedbackType.Confirm)
                        Saving.SAVED
                    } catch (e: Exception) {
                        Log.e("Blarf", "Couldn't save", e)
                        Saving.FAILED
                    }
                }
            }
            Box(Modifier.weight(1f)) {
                Box(Modifier.matchParentSize().offset(4.dp, 4.dp).background(Look.pink, corners))
                BigButton(
                    "Share", R.drawable.ic_share, Look.ink,
                    Modifier.fillMaxWidth().clip(corners).background(Look.sun).border(3.dp, Look.ink, corners),
                ) {
                    scope.launch {
                        try {
                            context.startActivity(withContext(Dispatchers.IO) {
                                when (taken) {
                                    is Taken.Photo -> PhotoFiles.share(context, taken.image)
                                    is Taken.Video -> PhotoFiles.shareVideo(context, taken.file)
                                }
                            })
                        } catch (e: ActivityNotFoundException) {
                            Log.w("Blarf", "Nothing to share with", e)
                        } catch (e: java.io.IOException) {
                            Log.e("Blarf", "Couldn't share", e)
                        }
                    }
                }
            }
        }
        if (saving == Saving.FAILED) {
            Text("Couldn't save that one. Try again?", style = Look.text, color = Look.sun, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        }
    }
}

/** Filters on a photo you already have. Finds the faces once, then redraws the photo whenever the
 *  filter changes. Everything happens on the phone. */
@Composable
fun PhotoEditor(source: Bitmap, onClose: () -> Unit) {
    val context = LocalContext.current
    var faces by remember { mutableStateOf<List<PhotoFace>?>(null) }  // null while looking
    var selected by remember { mutableStateOf(PhotoCatalog.STARTING_ID) }
    var kept by remember { mutableStateOf(listOf<String>()) }
    val amounts = remember { mutableStateMapOf<String, Float>() }  // each warp's slider
    var result by remember { mutableStateOf<Bitmap?>(null) }
    var finished by remember { mutableStateOf<Bitmap?>(null) }
    val ready = !faces.isNullOrEmpty()
    BackHandler(onBack = onClose)

    LaunchedEffect(source) {
        faces = withContext(Dispatchers.Default) {
            try {
                PhotoFaces.find(context.applicationContext, source)
            } catch (e: RuntimeException) {
                Log.e("Blarf", "Couldn't look for faces", e)
                emptyList()
            }
        }
    }
    LaunchedEffect(faces) {
        val found = faces?.takeIf { it.isNotEmpty() } ?: return@LaunchedEffect
        // One at a time, skipping to the latest, so dragging the slider doesn't pile up work.
        snapshotFlow { (kept + selected).distinct().map { PhotoCatalog.filter(it) to (amounts[it] ?: Strength.NORMAL) } }.conflate().collect { wearing ->
            result = withContext(Dispatchers.Default) { PhotoRender.apply(wearing, source, found) }
        }
    }

    Column(
        Modifier
            .fillMaxSize()
            .background(Look.night)
            .pointerInput(Unit) {}
            .navigationBarsPadding()
            .padding(bottom = 12.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(Modifier.padding(horizontal = 20.dp)) { PageTitle("Silly up a photo", onClose = onClose) }
        Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
            Image(
                (result ?: source).asImageBitmap(), contentDescription = "Your photo",
                modifier = Modifier.aspectRatio(source.width.toFloat() / source.height).clip(RoundedCornerShape(20.dp)),
            )
            if (!ready) {
                Column(
                    Modifier.padding(horizontal = 24.dp).clip(RoundedCornerShape(16.dp)).background(Look.night.copy(alpha = 0.85f)).padding(18.dp),
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    if (faces == null) CircularProgressIndicator(color = Look.sun)
                    Text(
                        if (faces == null) "Looking for faces…"
                        else "Couldn't find a face in this one. Try a photo where a person, cat or dog is close up and looking at the camera.",
                        style = Look.text, color = Color.White, textAlign = TextAlign.Center,
                    )
                }
            }
        }
        if (ready && PhotoCatalog.filter(selected).bumps != null) {
            SillySlider(amounts[selected] ?: Strength.NORMAL, Modifier.padding(horizontal = 24.dp)) { amounts[selected] = it }
        }
        FilterPicker(PhotoCatalog.choices, selected, kept, { kept = it }, Modifier.alpha(if (ready) 1f else 0.4f), enabled = ready) { selected = it }
        BigButton(
            "Next", R.drawable.ic_next, Look.ink,
            Modifier.alpha(if (ready) 1f else 0.5f).padding(horizontal = 20.dp).fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Look.sun),
            enabled = ready && result != null,
        ) { finished = result }
    }
    finished?.let { TakenPreview(Taken.Photo(it), againTitle = "Back") { finished = null } }
}

/** Plays the video over and over, with its sound. */
@Composable
private fun LoopingVideo(file: File, modifier: Modifier) {
    val player = remember(file) { MediaPlayer() }
    DisposableEffect(player) { onDispose { player.release() } }
    LifecycleResumeEffect(player) {
        runCatching { player.start() }  // not ready yet the first time; it starts itself then
        onPauseOrDispose { runCatching { player.pause() } }
    }
    AndroidView(
        { context ->
            TextureView(context).apply {
                surfaceTextureListener = object : TextureView.SurfaceTextureListener {
                    override fun onSurfaceTextureAvailable(texture: SurfaceTexture, width: Int, height: Int) {
                        try {
                            player.setSurface(Surface(texture))
                            player.setDataSource(file.path)
                            player.isLooping = true
                            player.setOnPreparedListener { it.start() }
                            player.prepareAsync()
                        } catch (e: Exception) {
                            Log.e("Blarf", "Couldn't play the video", e)
                        }
                    }

                    override fun onSurfaceTextureDestroyed(texture: SurfaceTexture) = true
                    override fun onSurfaceTextureSizeChanged(texture: SurfaceTexture, width: Int, height: Int) {}
                    override fun onSurfaceTextureUpdated(texture: SurfaceTexture) {}
                }
            }
        },
        modifier.semantics { contentDescription = "Your video" },
    )
}

@Composable
private fun BigButton(title: String, icon: Int, color: Color, modifier: Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    Row(
        modifier.clickable(enabled = enabled, role = Role.Button, onClick = onClick).height(56.dp),
        horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
    ) {
        Symbol(icon, color)
        Box(Modifier.width(6.dp))
        Text(title, style = Look.text, fontWeight = FontWeight.Bold, color = color, maxLines = 1)
    }
}
