package com.devpatel.feedlock.share

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import java.io.File

class ShareImageException(val code: String, message: String? = null) : RuntimeException(message ?: code)

object ImageSharer {
    const val MAX_BYTES = 5 * 1024 * 1024
    const val SHARE_DIR = "share"
    const val FILE_NAME = "feedlock_card.png"

    private val PNG_HEADER = byteArrayOf(
        (-119).toByte(),
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A
    )

    fun sharePng(activity: Activity, bytes: ByteArray?): Boolean {
        if (bytes == null || bytes.isEmpty()) {
            throw ShareImageException("INVALID_ARG", "Image is empty.")
        }
        if (bytes.size > MAX_BYTES) {
            throw ShareImageException("INVALID_ARG", "Image is too large.")
        }
        if (!hasPngHeader(bytes)) {
            throw ShareImageException("INVALID_ARG", "Image must be a PNG.")
        }

        try {
            val dir = File(activity.cacheDir, SHARE_DIR).apply {
                if (!exists()) mkdirs()
            }
            val file = File(dir, FILE_NAME)
            file.writeBytes(bytes)

            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.share", file)
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                clipData = ClipData.newRawUri("Feedlock progress", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivity(Intent.createChooser(sendIntent, "Share progress"))
            return true
        } catch (e: Exception) {
            throw ShareImageException("SHARE_FAILED", "Couldn't open share menu.")
        }
    }

    private fun hasPngHeader(bytes: ByteArray): Boolean {
        if (bytes.size < PNG_HEADER.size) return false
        for (i in PNG_HEADER.indices) {
            if (bytes[i] != PNG_HEADER[i]) return false
        }
        return true
    }
}
