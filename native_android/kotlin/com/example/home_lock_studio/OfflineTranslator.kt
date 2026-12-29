package com.example.home_lock_studio

import android.os.Handler
import android.os.Looper
import java.util.concurrent.atomic.AtomicBoolean

import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.TranslateRemoteModel
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.TranslatorOptions

/**
 * Offline on-device translator powered by Google ML Kit Translate.
 * Downloads each language model once (30-60 MB), then works 100% offline.
 */
object OfflineTranslator {

    private fun resolveLang(code: String): String {
        return when (code.lowercase().trim()) {
            "ar" -> TranslateLanguage.ARABIC
            "en" -> TranslateLanguage.ENGLISH
            "fr" -> TranslateLanguage.FRENCH
            "es" -> TranslateLanguage.SPANISH
            "it" -> TranslateLanguage.ITALIAN
            "de" -> TranslateLanguage.GERMAN
            "ru" -> TranslateLanguage.RUSSIAN
            "ja" -> TranslateLanguage.JAPANESE
            "ko" -> TranslateLanguage.KOREAN
            "zh" -> TranslateLanguage.CHINESE
            "id" -> TranslateLanguage.INDONESIAN
            "tr" -> TranslateLanguage.TURKISH
            "pt" -> TranslateLanguage.PORTUGUESE
            "hi" -> TranslateLanguage.HINDI
            "ur" -> TranslateLanguage.URDU
            "fa" -> TranslateLanguage.PERSIAN
            "nl" -> TranslateLanguage.DUTCH
            "pl" -> TranslateLanguage.POLISH
            "sv" -> TranslateLanguage.SWEDISH
            "el" -> TranslateLanguage.GREEK
            "th" -> TranslateLanguage.THAI
            "vi" -> TranslateLanguage.VIETNAMESE
            else -> TranslateLanguage.fromLanguageTag(code) ?: TranslateLanguage.ENGLISH
        }
    }

    fun translate(
        text: String,
        sourceCode: String,
        targetCode: String,
        onSuccess: (String) -> Unit,
        onError: (String) -> Unit
    ) {
        if (text.isBlank()) {
            onSuccess("")
            return
        }
        val src = resolveLang(sourceCode)
        val dst = resolveLang(targetCode)
        if (src == dst) {
            onSuccess(text)
            return
        }
        val options = TranslatorOptions.Builder()
            .setSourceLanguage(src)
            .setTargetLanguage(dst)
            .build()
        val translator = Translation.getClient(options)
        val conditions = DownloadConditions.Builder().build()

        translator.downloadModelIfNeeded(conditions)
            .addOnSuccessListener {
                translator.translate(text)
                    .addOnSuccessListener { translated ->
                        translator.close()
                        onSuccess(translated)
                    }
                    .addOnFailureListener { e ->
                        translator.close()
                        onError(e.localizedMessage ?: "فشلت الترجمة")
                    }
            }
            .addOnFailureListener { e ->
                translator.close()
                onError(e.localizedMessage ?: "تعذّر تحميل حزمة اللغة (تأكد من الاتصال بالنت أول مرة فقط)")
            }
    }

    /**
     * Translates a list of lines while keeping any leading LRC timestamps like [00:15.20] intact.
     */
    fun translateLines(
        lines: List<String>,
        sourceCode: String,
        targetCode: String,
        onSuccess: (List<String>) -> Unit,
        onError: (String) -> Unit
    ) {
        if (lines.isEmpty()) {
            onSuccess(emptyList())
            return
        }
        val src = resolveLang(sourceCode)
        val dst = resolveLang(targetCode)
        if (src == dst) {
            onSuccess(lines)
            return
        }

        val options = TranslatorOptions.Builder()
            .setSourceLanguage(src)
            .setTargetLanguage(dst)
            .build()
        val translator = Translation.getClient(options)
        val conditions = DownloadConditions.Builder().build()
        val lrcRegex = Regex("""^(\s*(?:\[\d{1,2}:\d{2}(?:[.:]\d{1,3})?\])+)(.*)$""")

        translator.downloadModelIfNeeded(conditions)
            .addOnSuccessListener {
                val results = MutableList(lines.size) { "" }
                fun next(idx: Int) {
                    if (idx >= lines.size) {
                        translator.close()
                        onSuccess(results)
                        return
                    }
                    val raw = lines[idx]
                    val match = lrcRegex.matchEntire(raw)
                    val prefix = match?.groupValues?.get(1) ?: ""
                    val body = (match?.groupValues?.get(2) ?: raw).trim()
                    if (body.isEmpty()) {
                        results[idx] = raw
                        next(idx + 1)
                        return
                    }
                    translator.translate(body)
                        .addOnSuccessListener { tr ->
                            results[idx] = if (prefix.isNotEmpty()) "$prefix $tr" else tr
                            next(idx + 1)
                        }
                        .addOnFailureListener {
                            results[idx] = raw
                            next(idx + 1)
                        }
                }
                next(0)
            }
            .addOnFailureListener { e ->
                translator.close()
                onError(e.localizedMessage ?: "تعذّر تحميل حزمة اللغة (تأكد من الاتصال بالنت أول مرة فقط)")
            }
    }

    fun getDownloadedModels(
        onSuccess: (List<String>) -> Unit,
        onError: (String) -> Unit
    ) {
        val manager = RemoteModelManager.getInstance()
        manager.getDownloadedModels(TranslateRemoteModel::class.java)
            .addOnSuccessListener { models ->
                onSuccess(models.map { it.language }.sorted())
            }
            .addOnFailureListener { e ->
                onError(e.localizedMessage ?: "تعذّر جلب اللغات المحملة")
            }
    }

    fun downloadModel(
        langCode: String,
        onSuccess: () -> Unit,
        onError: (String) -> Unit
    ) {
        val manager = RemoteModelManager.getInstance()
        val model = TranslateRemoteModel.Builder(resolveLang(langCode)).build()
        val conditions = DownloadConditions.Builder().build()
        val finished = AtomicBoolean(false)
        val mainHandler = Handler(Looper.getMainLooper())
        val timeoutRunnable = Runnable {
            if (finished.compareAndSet(false, true)) {
                onError("انتهت مهلة تحميل حزمة اللغة ($langCode) — تأكد من الإنترنت أو تحديث Google Play Services وأعد المحاولة")
            }
        }
        mainHandler.postDelayed(timeoutRunnable, 45_000L)
        manager.download(model, conditions)
            .addOnSuccessListener {
                mainHandler.removeCallbacks(timeoutRunnable)
                if (finished.compareAndSet(false, true)) {
                    onSuccess()
                }
            }
            .addOnFailureListener { e ->
                mainHandler.removeCallbacks(timeoutRunnable)
                if (finished.compareAndSet(false, true)) {
                    onError(e.localizedMessage ?: "تعذّر تحميل حزمة اللغة ($langCode)")
                }
            }
    }

    fun deleteModel(
        langCode: String,
        onSuccess: () -> Unit,
        onError: (String) -> Unit
    ) {
        val manager = RemoteModelManager.getInstance()
        val model = TranslateRemoteModel.Builder(resolveLang(langCode)).build()
        manager.deleteDownloadedModel(model)
            .addOnSuccessListener { onSuccess() }
            .addOnFailureListener { e -> onError(e.localizedMessage ?: "تعذّر حذف اللغة") }
    }
}
