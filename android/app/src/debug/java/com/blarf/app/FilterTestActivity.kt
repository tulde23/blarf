package com.blarf.app

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.os.Bundle
import android.util.Log
import com.blarf.app.camera.Face
import com.blarf.app.camera.FaceCamera
import com.blarf.app.camera.FaceModel
import com.blarf.app.camera.FaceTracker
import com.blarf.app.camera.Gpu
import com.blarf.app.camera.Stage
import com.blarf.app.camera.VideoRecorder
import com.blarf.app.camera.View
import com.blarf.app.filters.Emoji
import com.blarf.app.filters.FilterCatalog
import com.blarf.app.filters.Strength
import com.blarf.app.photo.PhotoCatalog
import com.blarf.app.photo.PhotoFaces
import com.blarf.app.photo.PhotoFiles
import com.blarf.app.photo.PhotoRender
import com.blarf.app.scene.Vec3
import com.blarf.app.scene.transformPoint
import java.io.File
import java.util.concurrent.CountDownLatch
import kotlin.concurrent.thread
import org.json.JSONArray
import org.json.JSONObject

/**
 * Debug builds only: puts every filter on a still photo, through the real face tracker and
 * renderer, and saves a picture of each, so filters can be checked without a face at the camera.
 *
 *     D=/sdcard/Android/data/com.blarf.app/files
 *     adb push face.jpg $D/live.jpg       # one face, upright 9:16, for the live filters
 *     adb push group.jpg $D/photo.jpg     # any photo, for the photo filters; photo-2.jpg and so on too
 *     adb shell am start -n com.blarf.app/.FilterTestActivity
 *     #   add --es only bald,afro to draw just those live filters
 *     #   add --es stack bald,afro,bigeyes to draw those at once as well
 *     adb logcat -s BlarfTest             # ends with "done"
 *     adb pull $D/out
 *
 * Live filters come out twice: as the person is ("calm"), and with the mouth open, eyebrows up and
 * a smile ("acting"). out/face.json is the face itself, for the iPhone app's stand-in camera.
 */
class FilterTestActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Emoji.prepare(this)
        thread {
            try {
                run()
            } catch (e: Throwable) {
                Log.e(TAG, "failed", e)
            }
            Log.i(TAG, "done")
            runOnUiThread { finish() }
        }
    }

    private fun run() {
        val folder = getExternalFilesDir(null)!!
        val only = intent.getStringExtra("only")?.split(",")
        val out = File(folder, "out").apply { deleteRecursively(); mkdirs() }
        fun save(image: Bitmap, name: String) = File(out, "$name.jpg").outputStream().use { image.compress(Bitmap.CompressFormat.JPEG, 90, it) }

        BitmapFactory.decodeFile(File(folder, "live.jpg").path)?.let { picture ->
            val model = FaceModel(this)
            val tracker = FaceTracker(this, model)
            val small = FaceCamera.smallMirrored(picture)
            var found: Face? = null
            val started = System.nanoTime()
            for (k in 1L..20L) found = tracker.find(small, k * 33)
            Log.i(TAG, "tracking takes ${(System.nanoTime() - started) / 20_000_000} ms")
            val face = found ?: return@let Log.e(TAG, "no face").let {}
            Log.i(TAG, "matrix ${face.toCamera.joinToString { "%.3f".format(it) }}")
            Log.i(TAG, "nose ${face.nose} mouth ${face.mouth} eyes ${face.eye(true)} ${face.eye(false)}")
            Log.i(TAG, "open ${face.mouthOpen} smile ${face.smile} brows ${face.browsUp} frown ${face.browsDown} pucker ${face.pucker} blink ${face.eyesClosed}")
            val acting = Face(face.toCamera, face.points, mapOf(
                "jawOpen" to 0.7f, "browInnerUp" to 0.8f, "mouthSmileLeft" to 0.7f, "mouthSmileRight" to 0.7f,
                "browDownLeft" to 0.4f, "browDownRight" to 0.4f, "mouthPucker" to 0.6f, "eyeLookUpLeft" to 0.4f, "eyeLookUpRight" to 0.4f,
            ), face.skin, face.hair)
            Log.i(TAG, "brows " + listOf(107, 105, 70, 336, 334, 300).joinToString { i -> transformPoint(face.fromCamera, Vec3(face.points[i * 3], face.points[i * 3 + 1], face.points[i * 3 + 2])).run { "%.3f %.3f %.3f".format(x, y, z) } })
            File(out, "face.json").writeText(forIPhone(face, model))
            openGl()
            val gpu = Gpu(model)
            for ((mood, who) in listOf("calm" to face, "acting" to acting)) for (filter in FilterCatalog.all.filter { only == null || it.id in only }) {
                val stage = Stage(gpu)
                // Squishy: pull the nose to the right.
                val (noseX, noseY) = View(picture.width.toFloat() / picture.height, 540f / 1170).onScreen(transformPoint(who.toCamera, who.nose))
                stage.take(picture, who)
                if (filter === FilterCatalog.squishy) {
                    filter.reset()
                    stage.draw(listOf(filter), 540, 1170, 1 / 30f)  // it needs to have seen the face first
                    FilterCatalog.squishy.fingerDown(noseX, noseY)
                }
                repeat(45) { k ->
                    if (filter === FilterCatalog.squishy) FilterCatalog.squishy.fingerMoved(noseX + k * 0.004f, noseY + k * 0.001f)
                    stage.draw(listOf(filter), 540, 1170, 1 / 30f)
                }
                save(gpu.read(), "live-$mood-${filter.id}")
            }
            // Filters with a slider, at both ends of it.
            for (filter in FilterCatalog.all.filter { it.startingAmount != null && (only == null || it.id in only) }) for ((end, amount) in listOf("least" to 0f, "most" to 1f)) {
                filter.amount = amount
                val stage = Stage(gpu)
                stage.take(picture, acting)
                repeat(3) { stage.draw(listOf(filter), 540, 1170, 1 / 30f) }
                save(gpu.read(), "slider-$end-${filter.id}")
                filter.amount = filter.startingAmount!!
            }
            // Any filters at once, from --es stack a,b,c.
            intent.getStringExtra("stack")?.split(",")?.let { ids ->
                val stage = Stage(gpu)
                stage.take(picture, acting)
                repeat(30) { stage.draw(ids.map(FilterCatalog::filter), 540, 1170, 1 / 30f) }
                save(gpu.read(), "stack-custom")
            }
            if (only != null) return
            // A two-second silent video of one filter.
            val clip = VideoRecorder(File(out, "clip.mp4"), 540, 1170, sound = false)
            val stage = Stage(gpu)
            stage.take(picture, acting)
            repeat(60) {
                stage.draw(listOf(FilterCatalog.filter("blarf"), FilterCatalog.filter("bigears")), 540, 1170, 1 / 30f)
                clip.add { gpu.present(0, clip.width, clip.height) }
                Thread.sleep(33)
            }
            val finished = CountDownLatch(1)
            clip.stop { file -> Log.i(TAG, "video ${file?.length()} bytes"); finished.countDown() }
            finished.await()
            // Four at once, props and warps together.
            for ((k, ids) in listOf(listOf("googly", "fancy", "bigmouth", "bunny"), listOf("robot", "hearts", "royal", "bighead"), listOf("squishy", "bigeyes", "pinchy", "wizard")).withIndex()) {
                val stage = Stage(gpu)
                stage.take(picture, acting)
                repeat(30) { stage.draw(ids.map(FilterCatalog::filter), 540, 1170, 1 / 30f) }
                save(gpu.read(), "stack-$k")
            }
            tracker.close()
        }

        for (file in folder.listFiles { f -> f.name.startsWith("photo") && f.extension == "jpg" }.orEmpty().sorted()) {
            val name = file.nameWithoutExtension
            // Opened the way a picked photo is.
            val photo = checkNotNull(PhotoFiles.open(this, Uri.fromFile(file))) { "Couldn't open the photo" }
            val started = System.nanoTime()
            val faces = PhotoFaces.find(this, photo)
            Log.i(TAG, "$name: ${faces.size} faces in ${(System.nanoTime() - started) / 1_000_000} ms")
            for (f in faces) Log.i(TAG, "eyes ${f.scale.toInt()} px, nose ${f.nose.y}, mouth ${f.mouth.y} open ${f.mouthOpen}, chin ${f.chin}, half ${f.halfWidth}")
            for (filter in PhotoCatalog.all) save(PhotoRender.apply(listOf(filter to Strength.NORMAL), photo, faces), "$name-${filter.id}")
            val pile = listOf("cool", "bighead", "royal").map { PhotoCatalog.filter(it) to 1f }
            save(PhotoRender.apply(pile, photo, faces), "$name-stack")
        }
    }

    /** The face for the iPhone app's stand-in camera: see Blarf/Camera/StandIn.swift. */
    private fun forIPhone(face: Face, model: FaceModel): String {
        val points = (0 until model.points.size / 3).flatMap { i ->
            val p = transformPoint(face.fromCamera, Vec3(face.points[i * 3], face.points[i * 3 + 1], face.points[i * 3 + 2]))
            listOf(p.x, p.y, p.z)
        }
        fun eye(left: Boolean) = face.eye(left).run { JSONArray(listOf(x, y, z)) }
        return JSONObject()
            .put("transform", JSONArray(face.toCamera.toList()))
            .put("vertices", JSONArray(points))
            .put("triangles", JSONArray(model.skin.toList()))
            .put("leftEye", eye(true)).put("rightEye", eye(false))
            .put("expressions", JSONObject(face.expressions))
            .toString()
    }

    private fun openGl() {
        val display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        EGL14.eglInitialize(display, IntArray(2), 0, IntArray(2), 1)
        val configs = arrayOfNulls<EGLConfig>(1)
        val want = intArrayOf(
            EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_ALPHA_SIZE, 8,
            EGL14.EGL_RENDERABLE_TYPE, 0x40, VideoRecorder.RECORDABLE, 1, EGL14.EGL_SURFACE_TYPE, EGL14.EGL_PBUFFER_BIT, EGL14.EGL_NONE,
        )
        EGL14.eglChooseConfig(display, want, 0, configs, 0, 1, IntArray(1), 0)
        val context = EGL14.eglCreateContext(display, configs[0], EGL14.EGL_NO_CONTEXT, intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE), 0)
        val surface = EGL14.eglCreatePbufferSurface(display, configs[0], intArrayOf(EGL14.EGL_WIDTH, 540, EGL14.EGL_HEIGHT, 1170, EGL14.EGL_NONE), 0)
        check(EGL14.eglMakeCurrent(display, surface, surface, context)) { "No GL" }
    }

    private companion object {
        const val TAG = "BlarfTest"
    }
}
