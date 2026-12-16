package com.blarf.app.photo

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import androidx.exifinterface.media.ExifInterface
import java.io.File
import java.io.IOException
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Reading, saving and sharing photos. None of it needs a storage permission. */
object PhotoFiles {
    /** The picked photo, upright and no bigger than `longest` pixels on its long side. */
    fun open(context: Context, uri: Uri, longest: Int = 2400): Bitmap? {
        val resolver = context.contentResolver
        val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        // Reading only the size always gives back null, so check the size and not the result.
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, size) }
        if (size.outWidth <= 0) return null
        val options = BitmapFactory.Options()
        while (max(size.outWidth, size.outHeight) / (options.inSampleSize.coerceAtLeast(1) * 2) >= longest) {
            options.inSampleSize = options.inSampleSize.coerceAtLeast(1) * 2
        }
        val raw = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) } ?: return null
        val turn = resolver.openInputStream(uri)?.use { ExifInterface(it) }
        val shrink = min(1f, longest.toFloat() / max(raw.width, raw.height))
        val upright = Matrix().apply {
            setScale(shrink, shrink)
            if (turn?.isFlipped == true) postScale(-1f, 1f)
            postRotate((turn?.rotationDegrees ?: 0).toFloat())
        }
        return Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, upright, true)
    }

    /** Adds the picture to the phone's photos, in Pictures/Blarf. */
    fun save(context: Context, image: Bitmap) = add(
        context, MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), "jpg", "image/jpeg", Environment.DIRECTORY_PICTURES,
    ) { write(image, it) }

    /** Adds the video to the phone's photos, in Movies/Blarf. */
    fun save(context: Context, video: File) = add(
        context, MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), "mp4", "video/mp4", Environment.DIRECTORY_MOVIES,
    ) { out -> video.inputStream().use { it.copyTo(out) } }

    private fun add(context: Context, place: Uri, ending: String, type: String, folder: String, write: (java.io.OutputStream) -> Unit) {
        val resolver = context.contentResolver
        val details = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, "Blarf ${System.currentTimeMillis()}.$ending")
            put(MediaStore.MediaColumns.MIME_TYPE, type)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "$folder/Blarf")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(place, details) ?: throw IOException("No place to save")
        try {
            resolver.openOutputStream(uri)?.use(write) ?: throw IOException("Can't save")
            resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
    }

    /** Android's share sheet for the picture. The copy it lends out is deleted the next time
     *  something is shared or Blarf starts. */
    fun share(context: Context, image: Bitmap): Intent {
        forgetShared(context)
        val file = File(sharedFolder(context).apply { mkdirs() }, "blarf-${System.currentTimeMillis()}.jpg")
        file.outputStream().use { write(image, it) }
        return share(context, file, "image/jpeg")
    }

    fun shareVideo(context: Context, video: File) = share(context, video, "video/mp4")

    /** Where the next video goes. Like shared pictures, it's cleared out when Blarf starts. */
    fun newVideo(context: Context): File {
        forgetShared(context)
        return File(sharedFolder(context).apply { mkdirs() }, "blarf-${System.currentTimeMillis()}.mp4")
    }

    private fun share(context: Context, file: File, kind: String): Intent {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.share", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = kind
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = android.content.ClipData.newRawUri("Made with Blarf", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return Intent.createChooser(send, null)
    }

    fun forgetShared(context: Context) {
        sharedFolder(context).deleteRecursively()
    }

    private fun sharedFolder(context: Context) = File(context.cacheDir, "share")

    private fun write(image: Bitmap, out: java.io.OutputStream) {
        if (!image.compress(Bitmap.CompressFormat.JPEG, 94, out)) throw IOException("Can't write the photo")
    }
}
