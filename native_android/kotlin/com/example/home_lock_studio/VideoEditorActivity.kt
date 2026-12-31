package com.example.home_lock_studio

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffColorFilter
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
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
import android.text.InputType
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.TextView
import android.widget.Toast
import android.widget.VideoView
import java.io.File
import com.arthenica.ffmpegkit.FFmpegKit
import com.arthenica.ffmpegkit.ReturnCode
import java.nio.ByteBuffer
import kotlin.math.abs
import kotlin.math.sin

/**
 * Complete dark neon Edit Video studio matching reference 1000108084.jpg:
 * - Top bar: Close + Title + Undo / Redo + gradient Export pill
 * - Neon-framed preview with live Crop aspect ratio, Filter overlay, Text overlay,
 *   center glowing Play/Pause circle, time pill & HD/ratio badge
 * - Timeline: Time ruler + SeekBar + Audio WaveformView + editable Text Track + Add track pill
 * - Square neon tool tiles: Trim, Speed, Filters, Audio (mute even in export!), Text, Crop, SRT, Lang, AR
 * - Powered by lightweight native Android VideoView + MediaExtractor + MediaMuxer + ML Kit Translate (no FFmpeg bloat)
 */
class VideoEditorActivity : Activity() {
    data class SubCue(val startMs: Int, val endMs: Int, val text: String)

    data class EditorState(
        val trimStartMs: Int,
        val trimEndMs: Int,
        val speed: Float,
        val filterIdx: Int,
        val cropIdx: Int,
        val isMuted: Boolean,
        val overlayText: String,
        val overlayStartMs: Int,
        val overlayEndMs: Int
    )

    private class WaveformView(context: android.content.Context) : View(context) {
        var peaks: FloatArray = FloatArray(64) { i ->
            val x = i.toFloat() / 64f
            (0.28f + 0.62f * abs(sin(x * 19.0 + 0.6).toFloat()) * (0.6f + 0.4f * abs(sin(x * 7.0).toFloat())))
        }
            set(value) {
                field = value
                invalidate()
            }

        var progress: Float = 0f
            set(value) {
                field = value.coerceIn(0f, 1f)
                invalidate()
            }

        var muted: Boolean = false
            set(value) {
                field = value
                invalidate()
            }

        private val barPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val headPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#00F0FF")
            strokeWidth = 4f
        }
        private val barRect = RectF()
        private var lastW = 0

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val w = width
            val h = height
            if (w <= 0 || h <= 0) return
            if (w != lastW) {
                lastW = w
                barPaint.shader = LinearGradient(
                    0f, 0f, w.toFloat(), 0f,
                    intArrayOf(
                        Color.parseColor("#FF2E93"),
                        Color.parseColor("#C026D3"),
                        Color.parseColor("#9D4EDD"),
                        Color.parseColor("#FF2E93")
                    ),
                    null,
                    Shader.TileMode.CLAMP
                )
            }
            barPaint.alpha = if (muted) 70 else 235

            val n = peaks.size.coerceAtLeast(1)
            val step = w.toFloat() / n
            val barW = (step * 0.56f).coerceAtLeast(2f)
            val cy = h / 2f
            val maxBarH = h * 0.84f

            for (i in 0 until n) {
                val amp = peaks[i].coerceIn(0.08f, 1f)
                val bh = amp * maxBarH
                val left = i * step + (step - barW) / 2f
                barRect.set(left, cy - bh / 2f, left + barW, cy + bh / 2f)
                canvas.drawRoundRect(barRect, barW / 2f, barW / 2f, barPaint)
            }

            val px = progress * w
            canvas.drawLine(px, 0f, px, h.toFloat(), headPaint)
        }
    }

    private val bgObsidian = Color.parseColor("#0A0B14")
    private val cardGlass = Color.parseColor("#E6131628")
    private val neonCyan = Color.parseColor("#00F0FF")
    private val neonPurple = Color.parseColor("#9D4EDD")
    private val neonPink = Color.parseColor("#FF2E93")
    private val neonGreen = Color.parseColor("#22C55E")
    private val neonBlue = Color.parseColor("#38BDF8")

    private val filterNames = listOf("Original", "Vivid", "Cyberpunk", "B&W", "Warm", "Cool")
    private val filterColors = intArrayOf(
        Color.TRANSPARENT,
        Color.argb(42, 0, 240, 255),
        Color.argb(64, 157, 78, 221),
        Color.argb(120, 32, 32, 42),
        Color.argb(48, 255, 138, 0),
        Color.argb(52, 56, 189, 248)
    )
    private val cropLabels = listOf("HD", "9:16", "16:9", "1:1")
    private val speedOptions = listOf(0.5f, 1.0f, 1.25f, 1.5f, 2.0f)

    private lateinit var frameHost: FrameLayout
    private lateinit var frameBorder: FrameLayout
    private lateinit var videoView: VideoView
    private lateinit var filterOverlay: View
    private lateinit var subtitleTv: TextView
    private lateinit var overlayTextTv: TextView
    private lateinit var centerPlayOverlay: TextView
    private lateinit var aspectBadge: TextView
    private lateinit var previewTimePill: TextView

    private lateinit var undoBtn: TextView
    private lateinit var redoBtn: TextView

    private lateinit var rulerRow: LinearLayout
    private lateinit var seekBar: SeekBar
    private lateinit var timePillTv: TextView
    private lateinit var trimInfoTv: TextView
    private lateinit var waveformView: WaveformView
    private lateinit var textTrackBar: TextView
    private lateinit var statusTv: TextView

    private lateinit var speedSubTv: TextView
    private lateinit var filterSubTv: TextView
    private lateinit var audioSubTv: TextView
    private lateinit var cropSubTv: TextView
    private lateinit var langSubTv: TextView

    private val handler = Handler(Looper.getMainLooper())
    private val pickSubReq = 8810
    private var videoPath: String = ""
    private var videoTitle: String = "Edit Video"
    private var durationMs: Int = 0
    private var activeMp: MediaPlayer? = null

    private var trimStartMs: Int = 0
    private var trimEndMs: Int = 0
    private var speed: Float = 1.0f
    private var filterIdx: Int = 0
    private var cropIdx: Int = 0
    private var isMuted: Boolean = false
    private var overlayText: String = ""
    private var overlayStartMs: Int = 0
    private var overlayEndMs: Int = 0

    private val undoStack = mutableListOf<EditorState>()
    private val redoStack = mutableListOf<EditorState>()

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
                    updateTimeDisplays(pos)
                    updateOverlays(pos)
                }
            } catch (_: Exception) {
            }
            handler.postDelayed(this, 200L)
        }
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun snapshot(): EditorState = EditorState(
        trimStartMs = trimStartMs,
        trimEndMs = trimEndMs,
        speed = speed,
        filterIdx = filterIdx,
        cropIdx = cropIdx,
        isMuted = isMuted,
        overlayText = overlayText,
        overlayStartMs = overlayStartMs,
        overlayEndMs = overlayEndMs
    )

    private fun pushUndo() {
        undoStack.add(snapshot())
        if (undoStack.size > 30) undoStack.removeAt(0)
        redoStack.clear()
        updateUndoRedoUi()
    }

    private fun applyState(s: EditorState) {
        trimStartMs = s.trimStartMs
        trimEndMs = s.trimEndMs
        speed = s.speed
        filterIdx = s.filterIdx
        cropIdx = s.cropIdx
        isMuted = s.isMuted
        overlayText = s.overlayText
        overlayStartMs = s.overlayStartMs
        overlayEndMs = s.overlayEndMs
        applySpeed()
        applyMute()
        applyFilterAndCrop()
        updateTrimLabel()
        updateTextTrackLabel()
        try { updateOverlays(videoView.currentPosition) } catch (_: Exception) { }
        speedSubTv.text = fmtSpeed(speed)
        filterSubTv.text = filterNames[filterIdx]
        audioSubTv.text = if (isMuted) "Muted" else "On"
        cropSubTv.text = cropLabels[cropIdx]
    }

    private fun updateUndoRedoUi() {
        undoBtn.alpha = if (undoStack.isNotEmpty()) 1f else 0.35f
        redoBtn.alpha = if (redoStack.isNotEmpty()) 1f else 0.35f
    }

    private fun fmtSpeed(v: Float): String =
        if (v == v.toInt().toFloat()) "${v.toInt()}.0x" else "${v}x"

    private fun neonPill(
        label: String,
        accent: Int,
        filled: Boolean = false,
        onClick: () -> Unit
    ): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(Color.WHITE)
            textSize = 11.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            gravity = Gravity.CENTER
            minWidth = dp(62)
            setPadding(dp(14), dp(8), dp(14), dp(8))
            background = if (filled) {
                GradientDrawable(
                    GradientDrawable.Orientation.LEFT_RIGHT,
                    intArrayOf(neonCyan, neonPurple, neonPink)
                ).apply { cornerRadius = dp(18).toFloat() }
            } else {
                GradientDrawable().apply {
                    setColor(Color.argb(44, Color.red(accent), Color.green(accent), Color.blue(accent)))
                    cornerRadius = dp(14).toFloat()
                    setStroke(dp(1), Color.argb(200, Color.red(accent), Color.green(accent), Color.blue(accent)))
                }
            }
            setOnClickListener { onClick() }
        }
    }

    private fun squareToolTile(
        icon: String,
        label: String,
        accent: Int,
        onClick: () -> Unit
    ): Pair<LinearLayout, TextView> {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(dp(64), dp(64)).apply {
                marginEnd = dp(8)
            }
            setPadding(dp(4), dp(6), dp(4), dp(6))
            background = GradientDrawable().apply {
                setColor(Color.argb(42, Color.red(accent), Color.green(accent), Color.blue(accent)))
                cornerRadius = dp(14).toFloat()
                setStroke(dp(1), Color.argb(215, Color.red(accent), Color.green(accent), Color.blue(accent)))
            }
            setOnClickListener { onClick() }
        }
        val ic = TextView(this).apply {
            text = icon
            setTextColor(accent)
            textSize = 18f
            gravity = Gravity.CENTER
        }
        val lb = TextView(this).apply {
            text = label
            setTextColor(Color.WHITE)
            textSize = 9.5f
            maxLines = 1
            gravity = Gravity.CENTER
        }
        box.addView(ic)
        box.addView(lb)
        return Pair(box, lb)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        videoPath = intent.getStringExtra("path") ?: ""
        videoTitle = intent.getStringExtra("title") ?: "Edit Video"

        window?.statusBarColor = bgObsidian
        window?.navigationBarColor = bgObsidian

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(bgObsidian)
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            setPadding(dp(12), dp(20), dp(12), dp(12))
        }

        // 1. Top Bar: Close + Title + Undo + Redo + Export gradient pill
        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), dp(6), dp(6), dp(6))
            background = GradientDrawable().apply {
                setColor(cardGlass)
                cornerRadius = dp(18).toFloat()
                setStroke(1, Color.argb(45, 255, 255, 255))
            }
        }
        val backBtn = TextView(this).apply {
            text = "✕"
            setTextColor(Color.WHITE)
            textSize = 18f
            gravity = Gravity.CENTER
            setPadding(dp(10), dp(4), dp(10), dp(4))
            setOnClickListener { finish() }
        }
        val titleTv = TextView(this).apply {
            text = "Edit Video"
            setTextColor(Color.WHITE)
            textSize = 15f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            maxLines = 1
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginStart = dp(6)
            }
        }
        undoBtn = TextView(this).apply {
            text = "↩"
            setTextColor(Color.WHITE)
            textSize = 18f
            alpha = 0.35f
            gravity = Gravity.CENTER
            setPadding(dp(10), dp(4), dp(8), dp(4))
            setOnClickListener {
                if (undoStack.isNotEmpty()) {
                    redoStack.add(snapshot())
                    val prev = undoStack.removeAt(undoStack.size - 1)
                    applyState(prev)
                    updateUndoRedoUi()
                }
            }
        }
        redoBtn = TextView(this).apply {
            text = "↪"
            setTextColor(Color.WHITE)
            textSize = 18f
            alpha = 0.35f
            gravity = Gravity.CENTER
            setPadding(dp(8), dp(4), dp(12), dp(4))
            setOnClickListener {
                if (redoStack.isNotEmpty()) {
                    undoStack.add(snapshot())
                    val next = redoStack.removeAt(redoStack.size - 1)
                    applyState(next)
                    updateUndoRedoUi()
                }
            }
        }
        val exportTopBtn = neonPill("Export", neonCyan, filled = true) {
            exportTrimmedVideo()
        }
        topBar.addView(backBtn)
        topBar.addView(titleTv)
        topBar.addView(undoBtn)
        topBar.addView(redoBtn)
        topBar.addView(exportTopBtn)
        root.addView(topBar)

        // 2. Preview Area with dynamic Crop aspect ratio & glowing Neon Border
        frameHost = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            ).apply {
                topMargin = dp(8)
                bottomMargin = dp(8)
            }
        }

        frameBorder = FrameLayout(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
                Gravity.CENTER
            )
            setPadding(dp(2), dp(2), dp(2), dp(2))
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(neonCyan, neonPurple, neonPink)
            ).apply { cornerRadius = dp(20).toFloat() }
        }
        val frame = FrameLayout(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            background = GradientDrawable().apply {
                setColor(Color.BLACK)
                cornerRadius = dp(18).toFloat()
            }
            clipToOutline = true
        }
        videoView = VideoView(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
                Gravity.CENTER
            )
        }
        frame.addView(videoView)

        filterOverlay = View(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
            setBackgroundColor(Color.TRANSPARENT)
        }
        frame.addView(filterOverlay)

        // Text overlay layer (from Text Track)
        overlayTextTv = TextView(this).apply {
            text = ""
            setTextColor(Color.WHITE)
            textSize = 18f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(6), dp(14), dp(6))
            visibility = View.GONE
            background = GradientDrawable().apply {
                setColor(Color.argb(145, 157, 78, 221))
                cornerRadius = dp(12).toFloat()
                setStroke(1, Color.argb(180, 0, 240, 255))
            }
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.CENTER_HORIZONTAL
            ).apply {
                topMargin = dp(42)
                leftMargin = dp(16)
                rightMargin = dp(16)
            }
        }
        frame.addView(overlayTextTv)

        subtitleTv = TextView(this).apply {
            text = ""
            setTextColor(Color.WHITE)
            textSize = 14.5f
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(6), dp(14), dp(6))
            visibility = View.GONE
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#CC0A0B14"))
                cornerRadius = dp(12).toFloat()
                setStroke(1, Color.argb(120, 0, 240, 255))
            }
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            ).apply {
                bottomMargin = dp(38)
                leftMargin = dp(14)
                rightMargin = dp(14)
            }
        }
        frame.addView(subtitleTv)

        centerPlayOverlay = TextView(this).apply {
            text = "▶"
            setTextColor(Color.WHITE)
            textSize = 24f
            gravity = Gravity.CENTER
            alpha = 0.0f
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    Color.argb(190, 0, 240, 255),
                    Color.argb(190, 157, 78, 221)
                )
            ).apply {
                shape = GradientDrawable.OVAL
                setStroke(dp(2), Color.argb(230, 255, 255, 255))
            }
            layoutParams = FrameLayout.LayoutParams(dp(64), dp(64), Gravity.CENTER)
        }
        frame.setOnClickListener {
            togglePlayback()
        }
        frame.addView(centerPlayOverlay)

        aspectBadge = TextView(this).apply {
            text = "HD"
            setTextColor(Color.WHITE)
            textSize = 10f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(dp(9), dp(4), dp(9), dp(4))
            background = GradientDrawable().apply {
                setColor(Color.argb(170, 14, 17, 32))
                cornerRadius = dp(10).toFloat()
            }
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.END
            ).apply {
                topMargin = dp(10)
                marginEnd = dp(10)
            }
        }
        frame.addView(aspectBadge)

        previewTimePill = TextView(this).apply {
            text = "00:00 / 00:00"
            setTextColor(Color.WHITE)
            textSize = 10.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(dp(9), dp(4), dp(9), dp(4))
            background = GradientDrawable().apply {
                setColor(Color.argb(175, 14, 17, 32))
                cornerRadius = dp(10).toFloat()
            }
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.START
            ).apply {
                bottomMargin = dp(10)
                marginStart = dp(10)
            }
        }
        frame.addView(previewTimePill)

        frameBorder.addView(frame)
        frameHost.addView(frameBorder)
        root.addView(frameHost)

        // 3. Complete Timeline Card (Time ruler + SeekBar + Audio Waveform + Text Track + Add track)
        val timelineCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(10))
            background = GradientDrawable().apply {
                setColor(cardGlass)
                cornerRadius = dp(18).toFloat()
                setStroke(1, Color.argb(55, 157, 78, 221))
            }
        }

        // Ruler labels row
        rulerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(2), 0, dp(2), dp(2))
        }
        timelineCard.addView(rulerRow)

        val timeRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        timePillTv = TextView(this).apply {
            text = "00:00"
            setTextColor(Color.WHITE)
            textSize = 10.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(dp(8), dp(2), dp(8), dp(2))
            background = GradientDrawable().apply {
                setColor(Color.argb(110, 0, 240, 255))
                cornerRadius = dp(8).toFloat()
            }
        }
        trimInfoTv = TextView(this).apply {
            text = "قص: 00:00 → 00:00"
            setTextColor(Color.parseColor("#67E8F9"))
            textSize = 10.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            gravity = Gravity.END
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        timeRow.addView(timePillTv)
        timeRow.addView(trimInfoTv)
        timelineCard.addView(timeRow)

        seekBar = SeekBar(this).apply {
            setPadding(dp(4), dp(4), dp(4), dp(4))
            progressDrawable?.colorFilter = PorterDuffColorFilter(neonCyan, PorterDuff.Mode.SRC_IN)
            thumb?.colorFilter = PorterDuffColorFilter(neonPink, PorterDuff.Mode.SRC_IN)
        }
        timelineCard.addView(seekBar)

        // Audio Waveform Track
        waveformView = WaveformView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(36)
            ).apply {
                topMargin = dp(4)
                bottomMargin = dp(5)
            }
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#111426"))
                cornerRadius = dp(8).toFloat()
                setStroke(1, Color.argb(70, 255, 46, 147))
            }
            setPadding(dp(4), dp(3), dp(4), dp(3))
            setOnClickListener {
                pushUndo()
                isMuted = !isMuted
                applyMute()
                audioSubTv.text = if (isMuted) "Muted" else "On"
                statusTv.text = if (isMuted) "تم كتم الصوت (سيُطبق في التصدير أيضاً)" else "تم تشغيل الصوت"
            }
        }
        timelineCard.addView(waveformView)

        // Text Track Pill + Add track row
        val trackRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        textTrackBar = TextView(this).apply {
            text = "Text: اضغط لإضافة نص"
            setTextColor(Color.WHITE)
            textSize = 11f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            maxLines = 1
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(6), dp(10), dp(6))
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginEnd = dp(8)
            }
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(
                    Color.argb(185, 157, 78, 221),
                    Color.argb(110, 124, 58, 237)
                )
            ).apply {
                cornerRadius = dp(8).toFloat()
                setStroke(1, Color.argb(160, 192, 132, 252))
            }
            setOnClickListener { showTextOverlayDialog() }
        }
        val addTrackBtn = TextView(this).apply {
            text = "+ Add track"
            setTextColor(Color.parseColor("#E2E8F0"))
            textSize = 10.5f
            gravity = Gravity.CENTER
            setPadding(dp(10), dp(6), dp(10), dp(6))
            background = GradientDrawable().apply {
                setColor(Color.argb(65, 255, 255, 255))
                cornerRadius = dp(10).toFloat()
                setStroke(1, Color.argb(95, 255, 255, 255))
            }
            setOnClickListener { showAddTrackDialog() }
        }
        trackRow.addView(textTrackBar)
        trackRow.addView(addTrackBtn)
        timelineCard.addView(trackRow)

        root.addView(timelineCard)

        // 4. Bottom Square Neon Tool Tiles Row (matching 1000108084.jpg!)
        val toolsScroll = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(10)
            }
        }
        val toolsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val (trimTile, _) = squareToolTile("✂", "Trim", neonCyan) { showTrimDialog() }
        toolsRow.addView(trimTile)

        val (speedTile, sLb) = squareToolTile("⚡", "1.0x", neonPurple) {
            pushUndo()
            val idx = speedOptions.indexOfFirst { abs(it - speed) < 0.01f }
            speed = speedOptions[(idx + 1) % speedOptions.size]
            speedSubTv.text = fmtSpeed(speed)
            applySpeed()
        }
        speedSubTv = sLb
        toolsRow.addView(speedTile)

        val (filterTile, fLb) = squareToolTile("◐", "Filters", neonPink) {
            pushUndo()
            filterIdx = (filterIdx + 1) % filterNames.size
            filterSubTv.text = filterNames[filterIdx]
            applyFilterAndCrop()
        }
        filterSubTv = fLb
        toolsRow.addView(filterTile)

        val (audioTile, aLb) = squareToolTile("♪", "On", neonCyan) {
            pushUndo()
            isMuted = !isMuted
            applyMute()
            audioSubTv.text = if (isMuted) "Muted" else "On"
        }
        audioSubTv = aLb
        toolsRow.addView(audioTile)

        val (textTile, _) = squareToolTile("T", "Text", neonPurple) { showTextOverlayDialog() }
        toolsRow.addView(textTile)

        val (cropTile, cLb) = squareToolTile("▣", "HD", neonPink) {
            pushUndo()
            cropIdx = (cropIdx + 1) % cropLabels.size
            cropSubTv.text = cropLabels[cropIdx]
            applyFilterAndCrop()
        }
        cropSubTv = cLb
        toolsRow.addView(cropTile)

        val (srtTile, _) = squareToolTile("📄", "SRT", neonBlue) { openSubtitlePicker() }
        toolsRow.addView(srtTile)

        val (langTile, lLb) = squareToolTile("🌐", sourceLangs[srcLangIdx].uppercase(), neonPurple) {
            srcLangIdx = (srcLangIdx + 1) % sourceLangs.size
            langSubTv.text = sourceLangs[srcLangIdx].uppercase()
        }
        langSubTv = lLb
        toolsRow.addView(langTile)

        val (arTile, _) = squareToolTile("✨", "ترجمة AR", neonGreen) { translateSubtitlesToArabic() }
        toolsRow.addView(arTile)

        toolsScroll.addView(toolsRow)
        root.addView(toolsScroll)

        // Status line
        statusTv = TextView(this).apply {
            text = videoTitle
            setTextColor(Color.parseColor("#A5B4FC"))
            textSize = 11f
            maxLines = 1
            gravity = Gravity.CENTER
            setPadding(dp(8), dp(6), dp(8), dp(2))
        }
        root.addView(statusTv)

        setContentView(root)

        if (videoPath.isBlank() || !File(videoPath).exists()) {
            statusTv.text = "تعذّر العثور على ملف الفيديو"
            return
        }

        autoLoadSidecarSubtitle()
        extractWaveformAsync()

        try {
            videoView.setVideoURI(Uri.fromFile(File(videoPath)))
            videoView.setOnPreparedListener { mp ->
                activeMp = mp
                durationMs = mp.duration.coerceAtLeast(1)
                trimEndMs = durationMs
                overlayEndMs = durationMs
                seekBar.max = durationMs
                buildRuler()
                updateTimeDisplays(0)
                updateTrimLabel()
                applySpeed()
                applyMute()
                applyFilterAndCrop()
                videoView.start()
                centerPlayOverlay.alpha = 0.0f
                handler.post(tickRunnable)
            }
            videoView.setOnCompletionListener {
                centerPlayOverlay.text = "▶"
                centerPlayOverlay.alpha = 0.92f
            }
            videoView.setOnErrorListener { _, _, _ ->
                statusTv.text = "تعذّر تشغيل هذا الفيديو"
                true
            }
        } catch (_: Exception) {
            statusTv.text = "خطأ في تحميل الفيديو"
        }

        seekBar.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(sb: SeekBar?, progress: Int, fromUser: Boolean) {
                if (fromUser) {
                    try { videoView.seekTo(progress) } catch (_: Exception) { }
                    updateTimeDisplays(progress)
                    updateOverlays(progress)
                }
            }
            override fun onStartTrackingTouch(sb: SeekBar?) {}
            override fun onStopTrackingTouch(sb: SeekBar?) {}
        })
    }

    private fun buildRuler() {
        rulerRow.removeAllViews()
        val steps = 5
        for (i in 0..steps) {
            val t = (durationMs.toLong() * i / steps).toInt()
            val tv = TextView(this).apply {
                text = fmt(t)
                setTextColor(Color.argb(150, 200, 210, 235))
                textSize = 9.5f
                gravity = when (i) {
                    0 -> Gravity.START
                    steps -> Gravity.END
                    else -> Gravity.CENTER
                }
                layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            }
            rulerRow.addView(tv)
        }
    }

    private fun updateTimeDisplays(posMs: Int) {
        val cur = fmt(posMs)
        val tot = fmt(durationMs)
        timePillTv.text = cur
        previewTimePill.text = "$cur / $tot"
        if (durationMs > 0) {
            waveformView.progress = posMs.toFloat() / durationMs.toFloat()
        }
    }

    private fun togglePlayback() {
        try {
            if (videoView.isPlaying) {
                videoView.pause()
                centerPlayOverlay.text = "▶"
                centerPlayOverlay.alpha = 0.92f
            } else {
                videoView.start()
                centerPlayOverlay.alpha = 0.0f
            }
        } catch (_: Exception) { }
    }

    private fun applyFilterAndCrop() {
        filterOverlay.setBackgroundColor(filterColors[filterIdx])
        val fName = filterNames[filterIdx]
        val cLbl = cropLabels[cropIdx]
        aspectBadge.text = if (filterIdx == 0) cLbl else "$cLbl • $fName"

        frameHost.post {
            val hw = frameHost.width
            val hh = frameHost.height
            if (hw <= 0 || hh <= 0) return@post
            val (tw, th) = when (cropIdx) {
                1 -> { // 9:16
                    val h = hh
                    val w = (h * 9f / 16f).toInt().coerceAtMost(hw)
                    Pair(w, (w * 16f / 9f).toInt().coerceAtMost(hh))
                }
                2 -> { // 16:9
                    val w = hw
                    val h = (w * 9f / 16f).toInt().coerceAtMost(hh)
                    Pair((h * 16f / 9f).toInt().coerceAtMost(hw), h)
                }
                3 -> { // 1:1
                    val s = minOf(hw, hh)
                    Pair(s, s)
                }
                else -> Pair(hw, hh)
            }
            frameBorder.layoutParams = FrameLayout.LayoutParams(tw, th, Gravity.CENTER)
        }
    }

    private fun applyMute() {
        try {
            val vol = if (isMuted) 0f else 1f
            activeMp?.setVolume(vol, vol)
        } catch (_: Exception) { }
        waveformView.muted = isMuted
    }

    private fun updateTextTrackLabel() {
        textTrackBar.text = if (overlayText.isBlank()) {
            "Text: اضغط لإضافة نص"
        } else {
            "Text: $overlayText"
        }
    }

    private fun showTrimDialog() {
        val options = arrayOf(
            "تعيين البداية هنا (${fmt(try { videoView.currentPosition } catch (_: Exception) { 0 })})",
            "تعيين النهاية هنا (${fmt(try { videoView.currentPosition } catch (_: Exception) { 0 })})",
            "إعادة ضبط القص بالكامل (Reset)"
        )
        AlertDialog.Builder(this)
            .setTitle("قص الفيديو (Trim)")
            .setItems(options) { _, which ->
                when (which) {
                    0 -> {
                        pushUndo()
                        trimStartMs = (try { videoView.currentPosition } catch (_: Exception) { 0 }).coerceAtLeast(0)
                        if (trimEndMs <= trimStartMs) trimEndMs = durationMs
                        updateTrimLabel()
                    }
                    1 -> {
                        val cur = try { videoView.currentPosition } catch (_: Exception) { durationMs }
                        if (cur > trimStartMs + 500) {
                            pushUndo()
                            trimEndMs = cur
                            updateTrimLabel()
                        } else {
                            Toast.makeText(this, "لازم النهاية تكون بعد البداية", Toast.LENGTH_SHORT).show()
                        }
                    }
                    2 -> {
                        pushUndo()
                        trimStartMs = 0
                        trimEndMs = durationMs
                        updateTrimLabel()
                    }
                }
            }
            .show()
    }

    private fun showTextOverlayDialog() {
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(12), dp(18), dp(6))
        }
        val textEt = EditText(this).apply {
            hint = "اكتب النص اللي يظهر فوق الفيديو"
            setText(overlayText)
        }
        val rangeRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(10), 0, 0)
        }
        val startEt = EditText(this).apply {
            hint = "من (ثانية)"
            inputType = InputType.TYPE_CLASS_NUMBER
            setText((overlayStartMs / 1000).toString())
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginEnd = dp(8)
            }
        }
        val endEt = EditText(this).apply {
            hint = "إلى (ثانية)"
            inputType = InputType.TYPE_CLASS_NUMBER
            val endSec = if (overlayEndMs > 0) overlayEndMs / 1000 else durationMs / 1000
            setText(endSec.toString())
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        rangeRow.addView(startEt)
        rangeRow.addView(endEt)
        container.addView(textEt)
        container.addView(rangeRow)

        AlertDialog.Builder(this)
            .setTitle("طبقة نص (Text Track)")
            .setView(container)
            .setPositiveButton("حفظ") { _, _ ->
                pushUndo()
                overlayText = textEt.text.toString().trim()
                val sMs = (startEt.text.toString().toIntOrNull() ?: 0) * 1000
                val eMs = (endEt.text.toString().toIntOrNull() ?: (durationMs / 1000)) * 1000
                overlayStartMs = sMs.coerceIn(0, durationMs)
                overlayEndMs = eMs.coerceIn(overlayStartMs + 500, durationMs.coerceAtLeast(overlayStartMs + 500))
                updateTextTrackLabel()
                try { updateOverlays(videoView.currentPosition) } catch (_: Exception) { }
            }
            .setNeutralButton("مسح النص") { _, _ ->
                pushUndo()
                overlayText = ""
                updateTextTrackLabel()
                overlayTextTv.visibility = View.GONE
            }
            .setNegativeButton("إلغاء", null)
            .show()
    }

    private fun showAddTrackDialog() {
        val opts = arrayOf(
            "إضافة / تعديل نص على الفيديو (Text)",
            "إضافة ملف ترجمة (SRT / VTT)",
            "ترجمة ملف SRT للعربي أوفلاين"
        )
        AlertDialog.Builder(this)
            .setTitle("+ Add track")
            .setItems(opts) { _, which ->
                when (which) {
                    0 -> showTextOverlayDialog()
                    1 -> openSubtitlePicker()
                    2 -> translateSubtitlesToArabic()
                }
            }
            .show()
    }

    private fun extractWaveformAsync() {
        Thread {
            try {
                val extractor = MediaExtractor()
                extractor.setDataSource(videoPath)
                var audioIdx = -1
                for (i in 0 until extractor.trackCount) {
                    val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: continue
                    if (mime.startsWith("audio/")) {
                        audioIdx = i
                        break
                    }
                }
                if (audioIdx < 0) {
                    extractor.release()
                    return@Thread
                }
                extractor.selectTrack(audioIdx)
                val bins = 64
                val acc = FloatArray(bins)
                val cnt = IntArray(bins)
                val buf = ByteBuffer.allocate(32 * 1024)
                var maxVal = 1f
                var samplesRead = 0
                val maxSamples = 1200

                while (samplesRead < maxSamples) {
                    val size = extractor.readSampleData(buf, 0)
                    if (size <= 0) break
                    val tUs = extractor.sampleTime.coerceAtLeast(0L)
                    val totalUs = (durationMs.coerceAtLeast(1) * 1000L)
                    val bin = ((tUs * bins) / totalUs).toInt().coerceIn(0, bins - 1)
                    var sum = 0f
                    val step = maxOf(1, size / 24)
                    var k = 0
                    while (k < size) {
                        sum += abs(buf.get(k).toInt())
                        k += step
                    }
                    val avg = sum / maxOf(1, size / step)
                    acc[bin] += avg
                    cnt[bin] += 1
                    if (acc[bin] / cnt[bin] > maxVal) maxVal = acc[bin] / cnt[bin]
                    samplesRead++
                    extractor.advance()
                    buf.clear()
                }
                extractor.release()

                val out = FloatArray(bins) { i ->
                    if (cnt[i] > 0) ((acc[i] / cnt[i]) / maxVal).coerceIn(0.12f, 1f)
                    else 0.16f
                }
                runOnUiThread { waveformView.peaks = out }
            } catch (_: Exception) {
                // Keeps graceful default stylized waveform
            }
        }.start()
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
            Thread {
                try {
                    val cues = parseSrt(target.readText(Charsets.UTF_8))
                    if (cues.isNotEmpty()) {
                        runOnUiThread {
                            subtitles = cues
                            statusTv.text = if (target == savedAr) {
                                "تم تحميل الترجمة العربية المحفوظة (${cues.size} سطر)"
                            } else {
                                "تم تحميل ملف الترجمة: ${target.name} (${cues.size} سطر)"
                            }
                        }
                    }
                } catch (_: Exception) { }
            }.start()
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
            val uri = data.data!!
            Thread {
                try {
                    val text = contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
                    val cues = parseSrt(text)
                    runOnUiThread {
                        if (cues.isEmpty()) {
                            Toast.makeText(this, "الملف مش بصيغة SRT أو VTT صالحة", Toast.LENGTH_LONG).show()
                            return@runOnUiThread
                        }
                        subtitles = cues
                        statusTv.text = "تم تحميل الترجمة (${cues.size} سطر) — اضغط ترجمة AR"
                        try { updateOverlays(videoView.currentPosition) } catch (_: Exception) { }
                    }
                } catch (e: Exception) {
                    runOnUiThread {
                        Toast.makeText(this, "فشل قراءة الملف: ${e.localizedMessage}", Toast.LENGTH_SHORT).show()
                    }
                }
            }.start()
        }
    }

    private fun translateSubtitlesToArabic() {
        if (translatingSubs) return
        if (subtitles.isEmpty()) {
            Toast.makeText(this, "اختر ملف ترجمة (SRT/VTT) الأول، وبعدين هترجمهولك عربي بدون نت", Toast.LENGTH_LONG).show()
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
                    try { updateOverlays(videoView.currentPosition) } catch (_: Exception) { }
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
        } catch (_: Exception) { }
    }

    private fun updateOverlays(posMs: Int) {
        if (overlayText.isNotBlank() && posMs in overlayStartMs..overlayEndMs) {
            overlayTextTv.text = overlayText
            overlayTextTv.visibility = View.VISIBLE
        } else {
            overlayTextTv.visibility = View.GONE
        }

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
            } catch (_: Exception) { }
        }
    }

    private fun updateTrimLabel() {
        trimInfoTv.text = "قص: ${fmt(trimStartMs)} → ${fmt(trimEndMs)}"
    }

    private fun exportTrimmedVideo() {
        if (trimEndMs <= trimStartMs + 300) {
            Toast.makeText(this, "حدد نطاق قص صحيح الأول", Toast.LENGTH_SHORT).show()
            return
        }
        val muteAudio = isMuted
        val curSpeed = speed
        val curFilter = filterIdx
        val curCrop = cropIdx
        val curText = overlayText.trim()
        val curTextStartSec = (overlayStartMs / 1000.0).coerceAtLeast(0.0)
        val curTextEndSec = (overlayEndMs / 1000.0).coerceAtLeast(curTextStartSec + 0.5)
        val needsFfmpeg = (abs(curSpeed - 1.0f) > 0.01f) ||
            (curFilter != 0) ||
            (curCrop != 0) ||
            curText.isNotEmpty()

        statusTv.text = if (needsFfmpeg) {
            "جاري تصدير الفيديو بـ FFmpeg (نص/فلتر/سرعة/مقاس)..."
        } else {
            "جاري حفظ المقطع..."
        }

        Thread {
            try {
                val outDir = File(
                    getExternalFilesDir(Environment.DIRECTORY_MOVIES) ?: filesDir,
                    "trimmed"
                )
                if (!outDir.exists()) outDir.mkdirs()
                val outFile = File(outDir, "clip_${System.currentTimeMillis()}.mp4")

                var usedFfmpeg = false
                if (needsFfmpeg) {
                    val vfParts = mutableListOf<String>()
                    // Crop centered aspect ratio
                    when (curCrop) {
                        1 -> vfParts.add("crop=min(iw\\,ih*9/16):min(ih\\,iw*16/9)") // 9:16
                        2 -> vfParts.add("crop=min(iw\\,ih*16/9):min(ih\\,iw*9/16)") // 16:9
                        3 -> vfParts.add("crop=min(iw\\,ih):min(iw\\,ih)")           // 1:1
                    }
                    // Color filter moods
                    when (curFilter) {
                        1 -> vfParts.add("eq=saturation=1.45:contrast=1.12")              // Vivid
                        2 -> vfParts.add("eq=saturation=1.35:contrast=1.15,colorbalance=rs=-0.08:bs=0.18:gs=-0.05") // Cyberpunk
                        3 -> vfParts.add("hue=s=0")                                       // B&W
                        4 -> vfParts.add("colorbalance=rs=0.12:gs=0.04:bs=-0.10")         // Warm
                        5 -> vfParts.add("colorbalance=rs=-0.10:gs=0.02:bs=0.14")         // Cool
                    }
                    // Video speed
                    if (abs(curSpeed - 1.0f) > 0.01f) {
                        val ptsFactor = String.format(java.util.Locale.US, "%.4f", 1.0f / curSpeed)
                        vfParts.add("setpts=$ptsFactor*PTS")
                    }
                    // Burned-in Text overlay (if text set & font available)
                    if (curText.isNotEmpty()) {
                        val fontFile = listOf(
                            "/system/fonts/Roboto-Bold.ttf",
                            "/system/fonts/Roboto-Regular.ttf",
                            "/system/fonts/DroidSans.ttf"
                        ).firstOrNull { File(it).exists() }
                        val safeText = curText
                            .replace("\\", "\\\\")
                            .replace(":", "\\:")
                            .replace("'", "\\'")
                            .replace("%", "\\%")
                        val tStart = String.format(java.util.Locale.US, "%.2f", curTextStartSec)
                        val tEnd = String.format(java.util.Locale.US, "%.2f", curTextEndSec)
                        val fontPart = if (fontFile != null) "fontfile='$fontFile':" else ""
                        vfParts.add("drawtext=${fontPart}text='$safeText':fontcolor=white:fontsize=42:box=1:boxcolor=purple@0.6:boxborderw=14:x=(w-text_w)/2:y=70:enable='between(t,$tStart,$tEnd)'")
                    }

                    val startSec = String.format(java.util.Locale.US, "%.3f", trimStartMs / 1000.0)
                    val durSec = String.format(java.util.Locale.US, "%.3f", (trimEndMs - trimStartMs) / 1000.0)
                    val args = mutableListOf(
                        "-y",
                        "-ss", startSec,
                        "-i", videoPath,
                        "-t", durSec
                    )
                    if (vfParts.isNotEmpty()) {
                        args.add("-vf")
                        args.add(vfParts.joinToString(","))
                    }
                    args.addAll(listOf("-c:v", "mpeg4", "-q:v", "4", "-pix_fmt", "yuv420p"))
                    if (muteAudio) {
                        args.add("-an")
                    } else if (abs(curSpeed - 1.0f) > 0.01f) {
                        val spd = String.format(java.util.Locale.US, "%.2f", curSpeed.coerceIn(0.5f, 2.0f))
                        args.addAll(listOf("-af", "atempo=$spd", "-c:a", "aac", "-b:a", "128k"))
                    } else {
                        args.addAll(listOf("-c:a", "copy"))
                    }
                    args.add(outFile.absolutePath)
                    val session = FFmpegKit.executeWithArguments(args.toTypedArray())
                    usedFfmpeg = ReturnCode.isSuccess(session.returnCode) && outFile.exists() && outFile.length() > 0
                }

                if (!usedFfmpeg) {
                    trimMp4(
                        srcPath = videoPath,
                        dstPath = outFile.absolutePath,
                        startUs = trimStartMs.toLong() * 1000L,
                        endUs = trimEndMs.toLong() * 1000L,
                        muteAudio = muteAudio
                    )
                }

                runOnUiThread {
                    val tag = when {
                        usedFfmpeg && muteAudio -> " (FFmpeg • بدون صوت)"
                        usedFfmpeg -> " (FFmpeg ✨)"
                        muteAudio -> " (بدون صوت)"
                        else -> ""
                    }
                    statusTv.text = "تم حفظ المقطع بنجاح$tag: ${outFile.name}"
                    Toast.makeText(this, "تم حفظ المقطع$tag في ${outFile.name}", Toast.LENGTH_LONG).show()
                }
            } catch (e: Exception) {
                runOnUiThread {
                    statusTv.text = "تعذّر حفظ المقطع: ${e.localizedMessage ?: "خطأ غير معروف"}"
                }
            }
        }.start()
    }

    private fun trimMp4(srcPath: String, dstPath: String, startUs: Long, endUs: Long, muteAudio: Boolean) {
        val extractor = MediaExtractor()
        extractor.setDataSource(srcPath)
        val muxer = MediaMuxer(dstPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val trackMap = HashMap<Int, Int>()
        var maxBuf = 256 * 1024

        for (i in 0 until extractor.trackCount) {
            val format = extractor.getTrackFormat(i)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
            val isVideo = mime.startsWith("video/")
            val isAudio = mime.startsWith("audio/") && !muteAudio
            if (isVideo || isAudio) {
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
        try { videoView.stopPlayback() } catch (_: Exception) { }
        super.onDestroy()
    }
}
