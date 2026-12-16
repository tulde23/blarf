package com.blarf.app.camera

import android.content.Context
import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.opengl.GLSurfaceView
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Size
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.blarf.app.filters.FaceFilter
import com.blarf.app.filters.FilterCatalog
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import javax.microedition.khronos.egl.EGL10
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.egl.EGLDisplay
import javax.microedition.khronos.opengles.GL10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * The front camera with face tracking, and the filter drawn on the face.
 *
 * Each camera picture goes through the face tracker and only then to the screen, together with the
 * face found in it, so props never lag behind the head.
 */
class FaceCamera(private val context: Context) {
    /** Something to tell the person, or null. */
    var problem by mutableStateOf<String?>(null)
        private set

    private class Picture(val bitmap: Bitmap, val face: Face?)

    private val model = FaceModel(context)
    private val worker = Executors.newSingleThreadScheduledExecutor()
    private var tracker: FaceTracker? = null  // worker thread only
    private var lastTime = 0L
    private val next = AtomicReference<Picture?>()
    private val wantedPhoto = AtomicReference<((Bitmap) -> Unit)?>()
    private var recorder: VideoRecorder? = null  // render thread only
    private var provider: ProcessCameraProvider? = null
    private var running = false

    @Volatile
    private var filters = listOf(FilterCatalog.filter(FilterCatalog.STARTING_ID))

    val view = GLSurfaceView(context).apply {
        setEGLContextClientVersion(3)
        setEGLConfigChooser { egl, display -> recordable(egl, display) }
        preserveEGLContextOnPause = true
        setRenderer(Screen())
        renderMode = GLSurfaceView.RENDERMODE_WHEN_DIRTY
    }

    /** Puts these filters on the face, all at once. */
    fun use(filters: List<FaceFilter>) {
        this.filters = filters
        view.requestRender()
    }

    fun start(owner: LifecycleOwner) {
        if (running) return
        running = true
        problem = null
        view.onResume()
        standIn()?.let { return pretend(it) }
        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            if (!running) return@addListener
            try {
                val cameras = future.get()
                provider = cameras
                val analysis = ImageAnalysis.Builder()
                    .setResolutionSelector(
                        ResolutionSelector.Builder()
                            .setAspectRatioStrategy(AspectRatioStrategy.RATIO_16_9_FALLBACK_AUTO_STRATEGY)
                            .setResolutionStrategy(
                                ResolutionStrategy(Size(1920, 1080), ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER),
                            )
                            .build(),
                    )
                    .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                    .setOutputImageRotationEnabled(true)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()
                analysis.setAnalyzer(worker) { image -> look(image.use { it.toBitmap() }) }
                cameras.unbindAll()
                cameras.bindToLifecycle(owner, CameraSelector.DEFAULT_FRONT_CAMERA, analysis)
            } catch (e: Exception) {
                Log.e(TAG, "Camera didn't start", e)
                running = false
                problem = "The camera didn't start. Close other apps that use it and try again."
            }
        }, ContextCompat.getMainExecutor(context))
    }

    fun stop() {
        if (!running) return
        running = false
        pretending?.cancel(false)
        pretending = null
        provider?.unbindAll()
        stopRecording()
        view.onPause()
    }

    /**
     * Test builds only: a photo to use in place of the camera, for trying filters and taking
     * store screenshots without a face handy. It's the file camera.jpg in the app's folder:
     *
     *     adb push face.jpg /sdcard/Android/data/com.blarf.app/files/camera.jpg
     *
     * and to go back to the camera, adb shell rm it. An optional camera.txt beside it fakes
     * expressions, one to a line, such as `jawOpen=0.8` (MediaPipe's names).
     */
    private fun standIn(): File? {
        if (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) return null
        return context.getExternalFilesDir(null)?.resolve("camera.jpg")?.takeIf { it.exists() }
    }

    private fun pretend(file: File) {
        val picture = BitmapFactory.decodeFile(file.path) ?: return
        val acting = file.resolveSibling("camera.txt").takeIf { it.exists() }?.readLines().orEmpty()
            .mapNotNull { line -> line.split("=").takeIf { it.size == 2 }?.let { (name, much) -> name.trim() to (much.trim().toFloatOrNull() ?: 0f) } }
        pretending = worker.scheduleWithFixedDelay({ look(picture.copy(Bitmap.Config.ARGB_8888, false), acting.toMap()) }, 0, 12, TimeUnit.MILLISECONDS)
    }

    private var pretending: ScheduledFuture<*>? = null

    fun close() {
        stop()
        worker.execute {
            tracker?.close()
            tracker = null
        }
        worker.shutdown()
    }

    /** What's on screen right now: the camera picture with the filter, mirrored like a selfie. */
    fun snapshot(done: (Bitmap) -> Unit) {
        wantedPhoto.set(done)
        view.requestRender()
    }

    /** Starts a video of what's on screen. `done` gets the file once it has stopped, or null if
     *  there's nothing in it; it's called on the main thread. */
    fun record(file: File, sound: Boolean, done: (File?) -> Unit) {
        view.queueEvent {
            if (recorder != null) return@queueEvent
            recordingDone = done
            recorder = try {
                VideoRecorder(file, view.width, view.height, sound)
            } catch (e: Exception) {
                Log.e(TAG, "Can't record", e)
                main.post { done(null) }
                null
            }
        }
    }

    fun stopRecording() = view.queueEvent {
        val done = recordingDone
        recorder?.stop { file -> main.post { done?.invoke(file) } }
        recorder = null
        recordingDone = null
    }

    private val main = Handler(Looper.getMainLooper())
    private var recordingDone: ((File?) -> Unit)? = null  // render thread only

    /** One upright camera picture, on the worker thread. */
    private fun look(picture: Bitmap, acting: Map<String, Float> = emptyMap()) {
        val face = try {
            val tracker = tracker ?: FaceTracker(context, model).also { tracker = it }
            lastTime = max(lastTime + 1, SystemClock.uptimeMillis())
            val small = smallMirrored(picture)
            tracker.find(small, lastTime)?.let { if (acting.isEmpty()) it else Face(it.toCamera, it.points, it.expressions + acting, it.skin, it.hair) }
        } catch (e: RuntimeException) {
            Log.e(TAG, "Face tracking failed", e)
            null
        }
        next.getAndSet(Picture(picture, face))?.bitmap?.recycle()
        view.requestRender()
    }

    private inner class Screen : GLSurfaceView.Renderer {
        private lateinit var stage: Stage
        private lateinit var gpu: Gpu
        private var width = 1
        private var height = 1
        private var lastFrame = 0L

        override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
            gpu = Gpu(model)
            stage = Stage(gpu)
        }

        override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
            this.width = width
            this.height = height
        }

        override fun onDrawFrame(gl: GL10?) {
            next.getAndSet(null)?.let {
                stage.take(it.bitmap, it.face)
                it.bitmap.recycle()
            }
            val now = SystemClock.elapsedRealtimeNanos()
            val dt = if (lastFrame == 0L) 0f else min(0.1f, (now - lastFrame) / 1e9f)
            lastFrame = now
            stage.draw(filters, width, height, dt)
            wantedPhoto.getAndSet(null)?.let { done ->
                val photo = gpu.read()
                main.post { done(photo) }
            }
            recorder?.let { it.add { gpu.present(0, it.width, it.height) } }
        }
    }

    companion object {
        private const val TAG = "Blarf"

        /** A GL setup whose pictures can go to the video encoder as well as the screen. */
        private fun recordable(egl: EGL10, display: EGLDisplay): EGLConfig {
            val basics = intArrayOf(
                EGL10.EGL_RED_SIZE, 8, EGL10.EGL_GREEN_SIZE, 8, EGL10.EGL_BLUE_SIZE, 8,
                EGL10.EGL_RENDERABLE_TYPE, 0x40, // OpenGL ES 3
            )
            val found = arrayOfNulls<EGLConfig>(1)
            val count = IntArray(1)
            for (extra in listOf(intArrayOf(VideoRecorder.RECORDABLE, 1), intArrayOf())) {
                egl.eglChooseConfig(display, basics + extra + EGL10.EGL_NONE, found, 1, count)
                if (count[0] > 0) return found[0]!!
            }
            error("No OpenGL ES 3")
        }

        /** The picture as the face tracker gets it: mirrored, and no bigger than it needs. */
        fun smallMirrored(picture: Bitmap): Bitmap {
            val shrink = min(1f, 720f / max(picture.width, picture.height))
            val small = Bitmap.createBitmap(
                (picture.width * shrink).roundToInt(), (picture.height * shrink).roundToInt(), Bitmap.Config.ARGB_8888,
            )
            val flip = Matrix().apply {
                setScale(-small.width.toFloat() / picture.width, small.height.toFloat() / picture.height)
                postTranslate(small.width.toFloat(), 0f)
            }
            Canvas(small).drawBitmap(picture, flip, Paint(Paint.FILTER_BITMAP_FLAG))
            return small
        }
    }
}
