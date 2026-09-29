package com.example.utils

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.widget.Toast
import androidx.core.content.FileProvider
import com.example.data.LogoEntity
import com.example.ui.components.LogoBitmapExporter
import java.io.File
import java.io.FileOutputStream
import java.io.OutputStream

object LogoExporter {

    fun shareLogo(context: Context, logo: LogoEntity, transparentBg: Boolean) {
        try {
            val bitmap = LogoBitmapExporter.generateBitmap(logo, resolution = 1200, transparentBg = transparentBg)
            val imagesDir = File(context.cacheDir, "images").apply { mkdirs() }
            val cleanName = logo.name.replace("\\s+".toRegex(), "_").ifEmpty { "logo" }
            val extension = if (transparentBg) "png" else "jpg"
            val file = File(imagesDir, "${cleanName}_${System.currentTimeMillis()}.$extension")

            val outputStream = FileOutputStream(file)
            if (transparentBg) {
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, outputStream)
            } else {
                bitmap.compress(Bitmap.CompressFormat.JPEG, 95, outputStream)
            }
            outputStream.flush()
            outputStream.close()

            val uri = FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                file
            )

            val intent = Intent(Intent.ACTION_SEND).apply {
                type = if (transparentBg) "image/png" else "image/jpeg"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, "شعار تجاري - ${logo.name}")
                putExtra(Intent.EXTRA_TEXT, "تم تصميم هذا الشعار التجاري عبر تطبيق LogoCraft: ${logo.name} - ${logo.slogan}")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            context.startActivity(Intent.createChooser(intent, "مشاركة الشعار عبر..."))
        } catch (e: Exception) {
            Toast.makeText(context, "حدث خطأ أثناء المشاركة: ${e.message}", Toast.LENGTH_SHORT).show()
        }
    }

    fun saveToGallery(context: Context, logo: LogoEntity, transparentBg: Boolean) {
        try {
            val bitmap = LogoBitmapExporter.generateBitmap(logo, resolution = 1400, transparentBg = transparentBg)
            val cleanName = logo.name.replace("\\s+".toRegex(), "_").ifEmpty { "logo" }
            val extension = if (transparentBg) "png" else "jpg"
            val mimeType = if (transparentBg) "image/png" else "image/jpeg"
            val filename = "${cleanName}_${System.currentTimeMillis()}.$extension"

            var outputStream: OutputStream? = null

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, filename)
                    put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/LogoCraft")
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }

                val uri: Uri? = context.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                if (uri != null) {
                    outputStream = context.contentResolver.openOutputStream(uri)
                    if (transparentBg) {
                        bitmap.compress(Bitmap.CompressFormat.PNG, 100, outputStream!!)
                    } else {
                        bitmap.compress(Bitmap.CompressFormat.JPEG, 95, outputStream!!)
                    }
                    outputStream.flush()
                    outputStream.close()

                    values.clear()
                    values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                    context.contentResolver.update(uri, values, null, null)

                    Toast.makeText(context, "تم حفظ الشعار في معرض الصور بنجاح! 🎨", Toast.LENGTH_LONG).show()
                } else {
                    Toast.makeText(context, "فشل حفظ الصورة", Toast.LENGTH_SHORT).show()
                }
            } else {
                val picturesDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
                val appDir = File(picturesDir, "LogoCraft").apply { mkdirs() }
                val file = File(appDir, filename)
                outputStream = FileOutputStream(file)
                if (transparentBg) {
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, outputStream)
                } else {
                    bitmap.compress(Bitmap.CompressFormat.JPEG, 95, outputStream)
                }
                outputStream.flush()
                outputStream.close()

                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DATA, file.absolutePath)
                    put(MediaStore.Images.Media.MIME_TYPE, mimeType)
                }
                context.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                Toast.makeText(context, "تم حفظ الشعار في الصور بنجاح!", Toast.LENGTH_LONG).show()
            }
        } catch (e: Exception) {
            Toast.makeText(context, "خطأ في التصدير: ${e.message}", Toast.LENGTH_SHORT).show()
        }
    }
}
