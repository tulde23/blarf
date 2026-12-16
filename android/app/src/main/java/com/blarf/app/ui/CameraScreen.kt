package com.blarf.app.ui

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.provider.Settings
import android.util.Log
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.blarf.app.R
import com.blarf.app.camera.FaceCamera
import com.blarf.app.filters.FilterCatalog
import com.blarf.app.filters.WarpFilter
import com.blarf.app.photo.PhotoFiles
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** The whole app: the camera with a filter on your face, and the photo pages over it. `started`
 *  turns true when the splash is done; the camera permission is asked for then. */
@Composable
fun CameraScreen(started: Boolean) {
    val context = LocalContext.current
    val activity = LocalActivity.current
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val camera = remember { FaceCamera(context.applicationContext) }
    DisposableEffect(camera) { onDispose { camera.close() } }

    var selected by rememberSaveable { mutableStateOf(FilterCatalog.STARTING_ID) }
    var taken by remember { mutableStateOf<Taken?>(null) }
    var recording by remember { mutableStateOf(false) }
    val notes = remember { context.getSharedPreferences("blarf", Context.MODE_PRIVATE) }
    var hint by remember { mutableStateOf(!notes.getBoolean("hasRecorded", false)) }  // "hold for a video", until they have
    var editing by remember { mutableStateOf<Bitmap?>(null) }
    var sorry by remember { mutableStateOf<String?>(null) }
    var kept by rememberSaveable { mutableStateOf(listOf<String>()) }
    val amounts = remember { mutableStateMapOf<String, Float>() }  // each warp's slider
    val flash = remember { Animatable(0f) }

    fun allowed() = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
    var hasCamera by remember { mutableStateOf(allowed()) }
    var refused by remember { mutableStateOf(false) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        hasCamera = it
        refused = !it
    }
    var askedForSound by rememberSaveable { mutableStateOf(false) }
    val askForSound = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        askedForSound = true  // either way: without it videos are silent
        sorry = "Ready! Hold the button to record."
    }
    fun startVideo() {
        val sound = ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        if (!sound && !askedForSound) return askForSound.launch(Manifest.permission.RECORD_AUDIO)
        sorry = null
        hint = false
        notes.edit().putBoolean("hasRecorded", true).apply()
        recording = true
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        val shape = camera.view.width.toFloat() / camera.view.height
        camera.record(PhotoFiles.newVideo(context), sound) { file ->
            recording = false
            if (file != null) taken = Taken.Video(file, shape) else sorry = "That video didn't work. Try again?"
        }
    }
    LaunchedEffect(recording) {
        if (recording) {
            delay(LONGEST_VIDEO)
            camera.stopRecording()
        }
    }
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) scope.launch {
            // The system picker hands over only this one photo: no library permission.
            sorry = null
            editing = withContext(Dispatchers.IO) { runCatching { PhotoFiles.open(context, uri) }.onFailure { Log.e("Blarf", "Couldn't open the photo", it) }.getOrNull() }
            if (editing == null) sorry = "Couldn't open that photo. Try another one?"
        }
    }

    val wearing = (kept + selected).distinct().map(FilterCatalog::filter)
    LaunchedEffect(wearing) { camera.use(wearing) }

    val covered = taken != null || editing != null
    LifecycleResumeEffect(started, hasCamera, covered) {
        hasCamera = allowed()
        if (started && !covered) {
            if (hasCamera) camera.start(this) else if (!refused) ask.launch(Manifest.permission.CAMERA)
        }
        onPauseOrDispose { camera.stop() }
    }

    val squishy = FilterCatalog.squishy in wearing
    Box(Modifier.fillMaxSize().background(Color.Black)) {
        if (hasCamera) {
            AndroidView({ camera.view }, Modifier.fillMaxSize().then(if (squishy) Modifier.squish() else Modifier))
        } else if (started) {
            NoCamera(Modifier.align(Alignment.Center)) {
                if (activity != null && ActivityCompat.shouldShowRequestPermissionRationale(activity, Manifest.permission.CAMERA)) {
                    ask.launch(Manifest.permission.CAMERA)
                } else {
                    context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
                }
            }
        }
        if (flash.value > 0) Box(Modifier.fillMaxSize().alpha(flash.value).background(Color.White))

        if (squishy && hasCamera) {
            Row(
                Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 16.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Pill("Drag your face to squish it!")
                Pill("Reset", R.drawable.ic_again) {
                    FilterCatalog.squishy.reset()
                    haptics.performHapticFeedback(HapticFeedbackType.ContextClick)
                }
            }
        }

        Column(
            Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(bottom = 12.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            (camera.problem ?: sorry ?: "Tap for a photo, hold for a video".takeIf { hint && hasCamera })?.let {
                Text(
                    it, style = Look.text, color = Color.White, textAlign = TextAlign.Center,
                    modifier = Modifier.padding(horizontal = 16.dp).clip(RoundedCornerShape(12.dp)).background(Look.glass).padding(12.dp),
                )
            }
            if (!recording) {
                val warp = FilterCatalog.filter(selected) as? WarpFilter
                if (warp != null && hasCamera) {
                    SillySlider(amounts[warp.id] ?: warp.amount, Modifier.padding(horizontal = 24.dp)) {
                        amounts[warp.id] = it
                        warp.amount = it
                    }
                }
                FilterPicker(FilterCatalog.choices, selected, kept, { kept = it }) { id ->
                    selected = id
                    if (id == FilterCatalog.squishy.id && id !in kept) FilterCatalog.squishy.reset()
                }
            }
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                if (!recording) Box(
                    Modifier
                        .align(Alignment.CenterStart)
                        .padding(start = 32.dp)
                        .size(54.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(Look.glass)
                        .clickable(role = Role.Button) { pick.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                        .semantics { contentDescription = "Put filters on a photo" },
                    contentAlignment = Alignment.Center,
                ) { Symbol(R.drawable.ic_photo) }
                Shutter(enabled = hasCamera, recording, onHold = ::startVideo, onRelease = camera::stopRecording) {
                    sorry = null
                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    scope.launch {
                        flash.snapTo(0.85f)
                        flash.animateTo(0f, tween(300, delayMillis = 60))
                    }
                    camera.snapshot { image ->
                        scope.launch {
                            delay(180)  // let the flash land first
                            taken = Taken.Photo(image)
                        }
                    }
                }
            }
        }

        taken?.let { TakenPreview(it) { taken = null } }
        editing?.let { PhotoEditor(it) { editing = null } }
    }
}

/** Sends finger drags to the Squishy filter. */
private fun Modifier.squish() = pointerInput(Unit) {
    awaitEachGesture {
        val squishy = FilterCatalog.squishy
        val down = awaitFirstDown()
        squishy.fingerDown(down.position.x / size.width, down.position.y / size.height)
        try {
            do {
                val finger = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                squishy.fingerMoved(finger.position.x / size.width, finger.position.y / size.height)
                finger.consume()
            } while (finger.pressed)
        } finally {
            squishy.fingerUp()
        }
    }
}

/** Tap for a photo; hold for a video, which runs until you let go. */
@Composable
private fun Shutter(enabled: Boolean, recording: Boolean, onHold: () -> Unit, onRelease: () -> Unit, onTap: () -> Unit) {
    val hold by rememberUpdatedState(onHold)
    val release by rememberUpdatedState(onRelease)
    val tap by rememberUpdatedState(onTap)
    val done = remember { Animatable(0f) }
    LaunchedEffect(recording) {
        done.snapTo(0f)
        if (recording) done.animateTo(1f, tween(LONGEST_VIDEO.toInt(), easing = LinearEasing))
    }
    Box(
        Modifier
            .size(86.dp)
            .alpha(if (enabled) 1f else 0.5f)
            .drawBehind {
                val line = 5.dp.toPx()
                val ring = size.minDimension / 2 - line
                drawCircle(Color.White, ring, style = Stroke(line))
                drawCircle(if (recording) Color.Red else Color.White, ring * if (recording) 0.5f else 0.78f)
                if (recording) drawArc(
                    Color.Red, -90f, 360 * done.value, useCenter = false,
                    topLeft = Offset(center.x - ring, center.y - ring), size = Size(ring * 2, ring * 2), style = Stroke(line),
                )
            }
            .then(if (!enabled) Modifier else Modifier.pointerInput(Unit) {
                var held = false
                detectTapGestures(
                    onPress = {
                        held = false
                        tryAwaitRelease()
                        if (held) release()
                    },
                    onLongPress = {
                        held = true
                        hold()
                    },
                    onTap = { tap() },
                )
            })
            .semantics(mergeDescendants = true) {
                contentDescription = if (recording) "Stop the video" else "Take photo"
                role = Role.Button
                // Holding is hard with a screen reader, so there it's one tap to stop and a
                // separate action to start.
                onClick { if (recording) release() else tap(); true }
                customActions = listOf(CustomAccessibilityAction("Record a video") { hold(); true })
            },
    )
}

/** Milliseconds. */
private const val LONGEST_VIDEO = 60_000L

@Composable
private fun Pill(text: String, icon: Int? = null, onClick: (() -> Unit)? = null) {
    Row(
        Modifier
            .clip(CircleShape)
            .background(Look.glass)
            .then(if (onClick != null) Modifier.clickable(role = Role.Button, onClick = onClick) else Modifier)
            .padding(horizontal = 14.dp, vertical = 10.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        icon?.let { Symbol(it) }
        Text(text, style = Look.text, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Color.White)
    }
}

@Composable
private fun NoCamera(modifier: Modifier, onFix: () -> Unit) {
    Column(modifier.padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp)) {
        Text(
            "Blarf needs the camera to put filters on your face. The picture never leaves your phone.",
            style = Look.text, color = Color.White, textAlign = TextAlign.Center,
        )
        Text(
            "Turn on the camera", style = Look.text, fontWeight = FontWeight.Bold, color = Look.ink,
            modifier = Modifier.clip(RoundedCornerShape(18.dp)).background(Look.sun).clickable(role = Role.Button, onClick = onFix).padding(horizontal = 22.dp, vertical = 14.dp),
        )
    }
}
