package com.example.home_lock_studio

import android.graphics.Bitmap
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/**
 * Lightweight offline OCR helper powered by Google ML Kit Text Recognition.
 * Runs 100% locally on Android without requiring internet access.
 */
object OfflineOcr {
    private val recognizer by lazy {
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    }

    fun recognizeText(
        bitmap: Bitmap,
        onSuccess: (String) -> Unit,
        onError: (String) -> Unit
    ) {
        try {
            val image = InputImage.fromBitmap(bitmap, 0)
            recognizer.process(image)
                .addOnSuccessListener { result ->
                    val text = result.text?.trim().orEmpty()
                    onSuccess(text)
                }
                .addOnFailureListener { e ->
                    onError(e.localizedMessage ?: "تعذّر قراءة النص من الصورة")
                }
        } catch (e: Exception) {
            onError(e.localizedMessage ?: "خطأ في قراءة الصورة")
        }
    }
}
