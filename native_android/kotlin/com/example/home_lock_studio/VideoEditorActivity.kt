package com.example.home_lock_studio

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.TextView
import android.widget.Toast
import android.widget.VideoView
import java.io.File
import java.nio.ByteBuffer

/**
 * Lightweight native Video Player, Montage Trim Editor & Offline Arabic Subtitle Translator
 * using Android's built-in VideoView + MediaExtractor + MediaMuxer + Google ML Kit Translate.
 */
class VideoEditorActivity : Activity() {
    data class SubCue(val startMs: Int, val endMs: Int, val text: String)

    private lateinit var videoView: VideoView
    private lateinit var subtitleTv: TextView
    private lateinit var seekBar: SeekBar
    private lateinit var timeTv: TextView
    private lateinit var statusTv: TextView
    private lateinit var playBtn: Button
    private lateinit var trimInfoTv: TextView
    private lateinit var srcLangBtn: Button

    private val handler = Handler(Looper.getMainLooper())
    private val pickSubReq = 8810
    private var videoPath: String = ""
    private var videoTitle: String = "فيديو"
    private var durationMs: Int = 0
    private var trimStartMs: Int = 0
    private var trimEndMs: Int = 0
    private var speed: Float = 1.0f
    private var activeMp: MediaPlayer? = null

    private var subtitles: List<SubCue> = emptyList()
    private val sourceLangs = listOf("en", "fr", "es", "ja", "ko", "ru", "tr", "de", "it", "id", "zh")
    private var srcLangIdx = 0
    private var translatingSubs = false

    private val tickRunnable = object : Runnable {
        override fun run() {
            try {
                if (videoView.isPlaying) {
                    val pos = videoView.currentPosition
                    seekBar.progress = pos
                    timeTv.text = "${fmt(pos)} / ${fmt(durationMs)}"
                    updateSubtitleOverlay(pos)
                }
            } catch (_: Exception) {
            }
            handler.postDelayed(this, 250L)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        videoPath = intent.getStringExtra("path") ?: ""
        videoTitle = intent.getStringExtra("title") ?: "فيديو"

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#0B0B12"))
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            setPadding(20, 32, 20, 20)
        }

        // Top Bar
        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val backBtn = Button(this).apply {
            text = "رجوع"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#24243A"))
            setOnClickListener { finish() }
        }
        val titleTv = TextView(this).apply {
            text = videoTitle
            setTextColor(Color.WHITE)
            textSize = 14f
            setPadding(18, 0, 12, 0)
            maxLines = 1
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        topBar.addView(backBtn)
        topBar.addView(titleTv)
        root.addView(topBar)

        // Video preview + Subtitle overlay container
        val frame = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            ).apply {
                topMargin = 12
                bottomMargin = 10
            }
            setBackgroundColor(Color.BLACK)
        }
        videoView = VideoView(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
                Gravity.CENTER
            )
        }
        frame.addView(videoView)

        subtitleTv = TextView(this).apply {
            text = ""
            setTextColor(Color.WHITE)
            textSize = 16f
            gravity = Gravity.CENTER
            setPadding(24, 10, 24, 10)
            visibility = View.GONE
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#B3000000"))
                cornerRadius = 18f
            }
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            ).apply {
                bottomMargin = 24
                leftMargin = 20
                rightMargin = 20
            }
        }
        frame.addView(subtitleTv)
        root.addView(frame)

        // SeekBar + Time
        seekBar = SeekBar(this)
        root.addView(seekBar)

        timeTv = TextView(this).apply {
            text = "00:00 / 00:00"
            setTextColor(Color.parseColor("#D4D4D8"))
            textSize = 12f
            gravity = Gravity.CENTER
            setPadding(0, 4, 0, 8)
        }
        root.addView(timeTv)

        // Playback controls row
        val playRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        playBtn = Button(this).apply {
            text = "إيقاف مؤقت"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#7C4DFF"))
            setOnClickListener {
                if (videoView.isPlaying) {
                    videoView.pause()
                    text = "تشغيل"
                } else {
                    videoView.start()
                    text = "إيقاف مؤقت"
                }
            }
        }
        val speedBtn = Button(this).apply {
            text = "السرعة: 1x"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#24243A"))
            setOnClickListener {
                speed = when (speed) {
                    0.5f -> 1.0f
                    1.0f -> 1.5f
                    1.5f -> 2.0f
                    else -> 0.5f
                }
                text = "السرعة: ${if (speed == 1.0f || speed == 2.0f) speed.toInt().toString() else speed}x"
                applySpeed()
            }
        }
        playRow.addView(playBtn)
        playRow.addView(speedBtn)
        root.addView(playRow)

        // Subtitle controls row (Load SRT + Source Language + Translate to Arabic offline)
        val subRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(0, 10, 0, 4)
        }
        val loadSubBtn = Button(this).apply {
            text = "ملف SRT"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#1D4ED8"))
            setOnClickListener { openSubtitlePicker() }
        }
        srcLangBtn = Button(this).apply {
            text = "من: ${sourceLangs[srcLangIdx].uppercase()}"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#334155"))
            setOnClickListener {
                srcLangIdx = (srcLangIdx + 1) % sourceLangs.size
                text = "من: ${sourceLangs[srcLangIdx].uppercase()}"
            }
        }
        val translateSubBtn = Button(this).apply {
            text = "ترجمة عربي"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#0F766E"))
            setOnClickListener { translateSubtitlesToArabic() }
        }
        subRow.addView(loadSubBtn)
        subRow.addView(srcLangBtn)
        subRow.addView(translateSubBtn)
        root.addView(subRow)

        // Trim controls
        trimInfoTv = TextView(this).apply {
            text = "تحديد القص: من 00:00 إلى نهاية الفيديو"
            setTextColor(Color.parseColor("#C4B5FD"))
            textSize = 12f
            gravity = Gravity.CENTER
            setPadding(0, 8, 0, 4)
        }
        root.addView(trimInfoTv)

        val trimRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        val setStartBtn = Button(this).apply {
            text = "بداية القص"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#1E293B"))
            setOnClickListener {
                trimStartMs = videoView.currentPosition.coerceAtLeast(0)
                if (trimEndMs <= trimStartMs) trimEndMs = durationMs
                updateTrimLabel()
            }
        }
        val setEndBtn = Button(this).apply {
            text = "نهاية القص"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#1E293B"))
            setOnClickListener {
                val cur = videoView.currentPosition
                if (cur > trimStartMs + 500) {
                    trimEndMs = cur
                    updateTrimLabel()
                } else {
                    Toast.makeText(this@VideoEditorActivity, "لازم النهاية تكون بعد البداية", Toast.LENGTH_SHORT).show()
                }
            }
        }
        val exportBtn = Button(this).apply {
            text = "حفظ المقطع"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#059669"))
            setOnClickListener { exportTrimmedVideo() }
        }
        trimRow.addView(setStartBtn)
        trimRow.addView(setEndBtn)
        trimRow.addView(exportBtn)
        root.addView(trimRow)

        statusTv = TextView(this).apply {
            text = ""
            setTextColor(Color.parseColor("#A7F3D0"))
            textSize = 12f
            gravity = Gravity.CENTER
            setPadding(0, 6, 0, 0)
        }
        root.addView(statusTv)

        setContentView(root)

        if (videoPath.isBlank() || !File(videoPath).exists()) {
            statusTv.text = "تعذّر العثور على ملف الفيديو"
            return
        }

        // Auto-load saved translated Arabic SRT or sidecar .srt next to the video
        autoLoadSidecarSubtitle()

        videoView.setVideoURI(Uri.fromFile(File(videoPath)))
        videoView.setOnPreparedListener { mp ->
            activeMp = mp
            durationMs = mp.duration.coerceAtLeast(1)
            trimEndMs = durationMs
            seekBar.max = durationMs
            timeTv.text = "00:00 / ${fmt(durationMs)}"
            updateTrimLabel()
            applySpeed()
            videoView.start()
            handler.post(tickRunnable)
        }
        videoView.setOnCompletionListener {
            playBtn.text = "تشغيل"
        }

        seekBar.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(sb: SeekBar?, progress: Int, fromUser: Boolean) {
                if (fromUser) {
                    videoView.seekTo(progress)
                    timeTv.text = "${fmt(progress)} / ${fmt(durationMs)}"
                    updateSubtitleOverlay(progress)
                }
            }
            override fun onStartTrackingTouch(sb: SeekBar?) {}
            override fun onStopTrackingTouch(sb: SeekBar?) {}
        })
    }

    private fun autoLoadSidecarSubtitle() {
        val vFile = File(videoPath)
        val baseName = vFile.nameWithoutExtension
        val savedDir = File(filesDir, "subtitles")
        val savedAr = File(savedDir, "${baseName}_ar.srt")
        val sidecar = File(vFile.parentFile, "$baseName.srt")
        val target = when {
            savedAr.exists() -> savedAr
            sidecar.exists() -> sidecar
            else -> null
        }
        if (target != null) {
            try {
                val cues = parseSrt(target.readText(Charsets.UTF_8))
                if (cues.isNotEmpty()) {
                    subtitles = cues
                    statusTv.text = if (target == savedAr) {
                        "تم تحميل الترجمة العربية المحفوظة (${cues.size} سطر)"
                    } else {
                        "تم تحميل ملف الترجمة التلقائي: ${target.name} (${cues.size} سطر)"
                    }
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun openSubtitlePicker() {
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "*/*"
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, pickSubReq)
        } catch (e: Exception) {
            Toast.makeText(this, "تعذّر فتح مدير الملفات: ${e.localizedMessage}", Toast.LENGTH_SHORT).show()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == pickSubReq && resultCode == RESULT_OK && data?.data != null) {
            try {
                val text = contentResolver.openInputStream(data.data!!)?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
                val cues = parseSrt(text)
                if (cues.isEmpty()) {
                    Toast.makeText(this, "الملف مش بصيغة SRT أو VTT صالحة", Toast.LENGTH_LONG).show()
                    return
                }
                subtitles = cues
                statusTv.text = "تم تحميل الترجمة (${cues.size} سطر) — اضغط ترجمة عربي لو أجنبية"
                updateSubtitleOverlay(videoView.currentPosition)
            } catch (e: Exception) {
                Toast.makeText(this, "فشل قراءة الملف: ${e.localizedMessage}", Toast.LENGTH_SHORT).show()
            }
        }
    }

    private fun translateSubtitlesToArabic() {
        if (translatingSubs) return
        if (subtitles.isEmpty()) {
            Toast.makeText(this, "اختر ملف ترجمة (SRT/VTT) للفيديو الأول، وبعدين هترجمهولك عربي بدون نت", Toast.LENGTH_LONG).show()
            return
        }
        val src = sourceLangs[srcLangIdx]
        translatingSubs = true
        statusTv.text = "جاري ترجمة ${subtitles.size} سطر للعربي (${src.uppercase()} → AR)..."
        val lines = subtitles.map { it.text.replace("\n", " ") }
        OfflineTranslator.translateLines(
            lines = lines,
            sourceCode = src,
            targetCode = "ar",
            onSuccess = { translatedLines ->
                translatingSubs = false
                subtitles = subtitles.mapIndexed { i, cue ->
                    cue.copy(text = translatedLines.getOrNull(i) ?: cue.text)
                }
                saveArabicSrt(subtitles)
                runOnUiThread {
                    statusTv.text = "تمت الترجمة العربية وحفظها تلقائياً ✨ (${subtitles.size} سطر)"
                    updateSubtitleOverlay(videoView.currentPosition)
                    Toast.makeText(this, "تمت ترجمة الفيديو للعربي بدون نت!", Toast.LENGTH_SHORT).show()
                }
            },
            onError = { err ->
                translatingSubs = false
                runOnUiThread {
                    statusTv.text = "تعذّرت الترجمة: $err"
                    Toast.makeText(this, err, Toast.LENGTH_LONG).show()
                }
            }
        )
    }

    private fun saveArabicSrt(cues: List<SubCue>) {
        try {
            val savedDir = File(filesDir, "subtitles")
            if (!savedDir.exists()) savedDir.mkdirs()
            val baseName = File(videoPath).nameWithoutExtension
            val outFile = File(savedDir, "${baseName}_ar.srt")
            val sb = StringBuilder()
            cues.forEachIndexed { idx, cue ->
                sb.append(idx + 1).append('\n')
                sb.append(fmtSrtTime(cue.startMs)).append(" --> ").append(fmtSrtTime(cue.endMs)).append('\n')
                sb.append(cue.text).append("\n\n")
            }
            outFile.writeText(sb.toString(), Charsets.UTF_8)
        } catch (_: Exception) {
        }
    }

    private fun updateSubtitleOverlay(posMs: Int) {
        if (subtitles.isEmpty()) {
            subtitleTv.visibility = View.GONE
            return
        }
        val active = subtitles.firstOrNull { posMs in it.startMs..it.endMs }
        if (active != null && active.text.isNotBlank()) {
            subtitleTv.text = active.text
            subtitleTv.visibility = View.VISIBLE
        } else {
            subtitleTv.visibility = View.GONE
        }
    }

    private fun parseSrt(raw: String): List<SubCue> {
        val cleaned = raw.removePrefix("\uFEFF").replace("\r\n", "\n").replace("\r", "\n")
        val timeRegex = Regex("""(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})""")
        val out = mutableListOf<SubCue>()
        val blocks = cleaned.split(Regex("""\n\s*\n"""))
        for (block in blocks) {
            val lines = block.trim().lines().filter { it.isNotBlank() }
            if (lines.isEmpty()) continue
            val timeLineIdx = lines.indexOfFirst { timeRegex.containsMatchIn(it) }
            if (timeLineIdx < 0) continue
            val m = timeRegex.find(lines[timeLineIdx]) ?: continue
            val startMs = toMs(m.groupValues[1], m.groupValues[2], m.groupValues[3], m.groupValues[4])
            val endMs = toMs(m.groupValues[5], m.groupValues[6], m.groupValues[7], m.groupValues[8])
            val text = lines.drop(timeLineIdx + 1)
                .joinToString("\n")
                .replace(Regex("<[^>]+>"), "")
                .trim()
            if (text.isNotEmpty() && endMs > startMs) {
                out.add(SubCue(startMs, endMs, text))
            }
        }
        return out
    }

    private fun toMs(h: String, m: String, s: String, ms: String): Int {
        val milli = ms.padEnd(3, '0').take(3).toIntOrNull() ?: 0
        return (h.toIntOrNull() ?: 0) * 3600000 +
            (m.toIntOrNull() ?: 0) * 60000 +
            (s.toIntOrNull() ?: 0) * 1000 + milli
    }

    private fun fmtSrtTime(ms: Int): String {
        val safe = ms.coerceAtLeast(0)
        val h = safe / 3600000
        val m = (safe % 3600000) / 60000
        val s = (safe % 60000) / 1000
        val milli = safe % 1000
        return String.format("%02d:%02d:%02d,%03d", h, m, s, milli)
    }

    private fun applySpeed() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                activeMp?.let {
                    it.playbackParams = it.playbackParams.setSpeed(speed)
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun updateTrimLabel() {
        trimInfoTv.text = "نطاق القص: من ${fmt(trimStartMs)} إلى ${fmt(trimEndMs)}"
    }

    private fun exportTrimmedVideo() {
        if (trimEndMs <= trimStartMs + 300) {
            Toast.makeText(this, "حدد نطاق قص صحيح الأول", Toast.LENGTH_SHORT).show()
            return
        }
        statusTv.text = "جاري حفظ المقطع..."
        Thread {
            try {
                val outDir = File(
                    getExternalFilesDir(Environment.DIRECTORY_MOVIES) ?: filesDir,
                    "trimmed"
                )
                if (!outDir.exists()) outDir.mkdirs()
                val outFile = File(outDir, "clip_${System.currentTimeMillis()}.mp4")
                trimMp4(videoPath, outFile.absolutePath, trimStartMs.toLong() * 1000L, trimEndMs.toLong() * 1000L)
                runOnUiThread {
                    statusTv.text = "تم حفظ المقطع بنجاح: ${outFile.name}"
                    Toast.makeText(this, "تم حفظ المقطع في ${outFile.name}", Toast.LENGTH_LONG).show()
                }
            } catch (e: Exception) {
                runOnUiThread {
                    statusTv.text = "تعذّر حفظ المقطع: ${e.localizedMessage ?: "خطأ غير معروف"}"
                }
            }
        }.start()
    }

    private fun trimMp4(srcPath: String, dstPath: String, startUs: Long, endUs: Long) {
        val extractor = MediaExtractor()
        extractor.setDataSource(srcPath)
        val muxer = MediaMuxer(dstPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val trackMap = HashMap<Int, Int>()
        var maxBuf = 256 * 1024

        for (i in 0 until extractor.trackCount) {
            val format = extractor.getTrackFormat(i)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("video/") || mime.startsWith("audio/")) {
                extractor.selectTrack(i)
                val outTrack = muxer.addTrack(format)
                trackMap[i] = outTrack
                if (format.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                    maxBuf = maxOf(maxBuf, format.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE))
                }
            }
        }
        muxer.start()
        val buf = ByteBuffer.allocate(maxBuf)
        val info = MediaCodec.BufferInfo()
        extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

        while (true) {
            val sampleTrack = extractor.sampleTrackIndex
            if (sampleTrack < 0) break
            val sampleTime = extractor.sampleTime
            if (sampleTime > endUs) break
            val outTrack = trackMap[sampleTrack]
            if (outTrack == null) {
                extractor.advance()
                continue
            }
            val size = extractor.readSampleData(buf, 0)
            if (size < 0) break
            info.offset = 0
            info.size = size
            info.presentationTimeUs = (sampleTime - startUs).coerceAtLeast(0L)
            info.flags = extractor.sampleFlags
            muxer.writeSampleData(outTrack, buf, info)
            extractor.advance()
        }
        muxer.stop()
        muxer.release()
        extractor.release()
    }

    private fun fmt(ms: Int): String {
        val s = (ms / 1000).coerceAtLeast(0)
        return String.format("%02d:%02d", s / 60, s % 60)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        try {
            videoView.stopPlayback()
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
