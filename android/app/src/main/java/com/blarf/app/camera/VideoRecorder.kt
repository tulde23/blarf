package com.blarf.app.camera

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLExt
import android.util.Log
import java.io.File
import java.nio.ByteBuffer
import kotlin.concurrent.thread
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Records what's on screen (the camera picture with its filters, none of the buttons) to an MP4,
 * with sound if it's allowed. It all stays in `file`.
 *
 * Made, drawn to and stopped on the render thread; the encoders run on threads of their own.
 */
class VideoRecorder(private val file: File, screenWidth: Int, screenHeight: Int, sound: Boolean) {
    /** The video's size: the screen's shape, no longer than 1920, in the 16s encoders like. */
    val width: Int
    val height: Int

    private val video = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
    private val display = EGL14.eglGetCurrentDisplay()
    private val context = EGL14.eglGetCurrentContext()
    private val surface: android.opengl.EGLSurface
    private val input: android.view.Surface
    private val started = System.nanoTime()
    private val movie: Movie
    private val videoThread: Thread
    private val soundThread: Thread?
    private var frames = 0

    @Volatile private var stopping = false
    @Volatile private var failed = false

    init {
        val shrink = min(1f, 1920f / max(screenWidth, screenHeight))
        fun fit(length: Int) = (length * shrink / 16).roundToInt() * 16
        width = fit(screenWidth)
        height = fit(screenHeight)

        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, 8_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, 30)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        video.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        input = video.createInputSurface()
        surface = EGL14.eglCreateWindowSurface(display, config(), input, intArrayOf(EGL14.EGL_NONE), 0)
        video.start()

        val microphone = if (sound) microphone() else null
        movie = Movie(file, tracks = if (microphone != null) 2 else 1)
        videoThread = thread(name = "video") { guarded { drain(video, toEnd = true) } }
        soundThread = microphone?.let { thread(name = "sound") { guarded { record(it) } } }
    }

    /** Adds one picture: `draw` must draw it, `width` by `height`, into framebuffer 0. */
    fun add(draw: () -> Unit) {
        if (failed || stopping) return
        val drawTo = EGL14.eglGetCurrentSurface(EGL14.EGL_DRAW)
        val readFrom = EGL14.eglGetCurrentSurface(EGL14.EGL_READ)
        if (!EGL14.eglMakeCurrent(display, surface, surface, context)) return
        try {
            draw()
            EGLExt.eglPresentationTimeANDROID(display, surface, System.nanoTime() - started)
            EGL14.eglSwapBuffers(display, surface)
            frames++
        } finally {
            EGL14.eglMakeCurrent(display, drawTo, readFrom, context)
        }
    }

    /** Finishes the file and hands it over, or null if nothing usable was recorded. `done` runs on
     *  a background thread. */
    fun stop(done: (File?) -> Unit) {
        if (stopping) return
        stopping = true
        if (frames > 0) runCatching { video.signalEndOfInputStream() }
        EGL14.eglDestroySurface(display, surface)
        thread(name = "finish video") {
            if (frames > 0) videoThread.join(5000)
            soundThread?.join(5000)
            val good = movie.finish() && frames > 0 && !failed && !videoThread.isAlive
            runCatching { video.stop() }
            video.release()
            input.release()
            if (!good) file.delete()
            done(file.takeIf { good })
        }
    }

    private fun guarded(work: () -> Unit) = try {
        work()
    } catch (e: Exception) {
        if (frames > 0 || !stopping) {
            Log.e("Blarf", "Recording failed", e)
            failed = true
        }
        Unit
    }

    /** Moves what an encoder has finished into the movie; `toEnd` waits for the very last of it. */
    private fun drain(codec: MediaCodec, toEnd: Boolean) {
        val info = MediaCodec.BufferInfo()
        while (true) {
            val slot = codec.dequeueOutputBuffer(info, if (toEnd) 20_000 else 0)
            if (slot == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                movie.add(codec, codec.outputFormat)
            } else if (slot >= 0) {
                val isSetup = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                if (!isSetup && info.size > 0) movie.write(codec, codec.getOutputBuffer(slot)!!, info)
                codec.releaseOutputBuffer(slot, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
            } else if (!toEnd || (stopping && frames == 0)) {
                return
            }
        }
    }

    // Asked for only once the person has allowed it (see CameraScreen).
    @SuppressLint("MissingPermission")
    private fun microphone(): AudioRecord? = try {
        val smallest = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        AudioRecord(MediaRecorder.AudioSource.CAMCORDER, RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, max(smallest * 2, 16384))
            .takeIf { it.state == AudioRecord.STATE_INITIALIZED }
    } catch (e: RuntimeException) {
        Log.w("Blarf", "No microphone; the video will be silent", e)
        null
    }

    private fun record(microphone: AudioRecord) {
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        try {
            codec.configure(
                MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, RATE, 1).apply {
                    setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                    setInteger(MediaFormat.KEY_BIT_RATE, 96_000)
                },
                null, null, MediaCodec.CONFIGURE_FLAG_ENCODE,
            )
            codec.start()
            microphone.startRecording()
            val from = (System.nanoTime() - started) / 1000
            var samples = 0L
            while (true) {
                val slot = codec.dequeueInputBuffer(20_000)
                if (slot >= 0) {
                    val last = stopping
                    val buffer = codec.getInputBuffer(slot)!!
                    val bytes = if (last) 0 else max(0, microphone.read(buffer, min(buffer.capacity(), 2048)))
                    codec.queueInputBuffer(slot, 0, bytes, from + samples * 1_000_000 / RATE, if (last) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                    samples += bytes / 2
                    if (last) return drain(codec, toEnd = true)
                }
                drain(codec, toEnd = false)
            }
        } finally {
            runCatching { microphone.stop() }
            microphone.release()
            runCatching { codec.stop() }
            codec.release()
        }
    }

    private fun config(): EGLConfig {
        val id = IntArray(1)
        EGL14.eglQueryContext(display, context, EGL14.EGL_CONFIG_ID, id, 0)
        val found = arrayOfNulls<EGLConfig>(1)
        EGL14.eglChooseConfig(display, intArrayOf(EGL14.EGL_CONFIG_ID, id[0], EGL14.EGL_NONE), 0, found, 0, 1, IntArray(1), 0)
        return found[0]!!
    }

    /** The MP4. It can't start until every track has said what it is, so early pieces wait. */
    private class Movie(file: File, private val tracks: Int) {
        private class Piece(val codec: MediaCodec, val data: ByteBuffer, val info: MediaCodec.BufferInfo)

        private val muxer = MediaMuxer(file.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        private val ids = HashMap<MediaCodec, Int>()
        private val waiting = ArrayList<Piece>()
        private var running = false

        @Synchronized
        fun add(codec: MediaCodec, format: MediaFormat) {
            ids[codec] = muxer.addTrack(format)
            if (ids.size == tracks) start()
        }

        private fun start() {
            muxer.start()
            running = true
            for (piece in waiting) ids[piece.codec]?.let { muxer.writeSampleData(it, piece.data, piece.info) }
            waiting.clear()
        }

        @Synchronized
        fun write(codec: MediaCodec, data: ByteBuffer, info: MediaCodec.BufferInfo) {
            if (running) return muxer.writeSampleData(ids.getValue(codec), data, info)
            data.position(info.offset).limit(info.offset + info.size)
            val copy = ByteBuffer.allocateDirect(info.size).put(data).apply { flip() }
            waiting += Piece(codec, copy, MediaCodec.BufferInfo().apply { set(0, info.size, info.presentationTimeUs, info.flags) })
        }

        @Synchronized
        fun finish(): Boolean = try {
            // If one track never got going, keep what the other recorded.
            if (!running && ids.isNotEmpty()) start()
            if (running) muxer.stop()
            running
        } catch (e: RuntimeException) {
            Log.e("Blarf", "Couldn't finish the video", e)
            false
        } finally {
            muxer.release()
        }
    }

    companion object {
        private const val RATE = 44_100

        /** Wanted of a GL config so its pictures can also go to a video encoder. */
        const val RECORDABLE = 0x3142
    }
}
