package com.techbuddies.vidurai

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.animation.ValueAnimator
import android.graphics.Typeface
import android.text.SpannableString
import android.text.Spanned
import android.text.TextPaint
import android.text.style.MetricAffectingSpan
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.util.Log
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import java.io.ByteArrayOutputStream

class BubbleService : Service() {
    companion object {
        @Volatile var instance: BubbleService? = null
        private const val OK = 0xFF2E7D5B.toInt()
        private const val CAREFUL = 0xFFE39B3A.toInt()
        private const val PROBLEM = 0xFFC0503A.toInt()
        private const val INK = 0xFF1C2540.toInt()
        private const val BG = 0xFFFFFCF7.toInt()
        private const val ACCENT = 0xFF4B5FD1.toInt()
    }

    private val main = Handler(android.os.Looper.getMainLooper())
    private lateinit var bgThread: HandlerThread
    private lateinit var bg: Handler
    private lateinit var wm: WindowManager
    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var bubble: TextView? = null
    private var card: View? = null
    private var busy = false
    private var dots: ValueAnimator? = null

    /// "• • •" bouncing one after another (wave); stops itself once busy clears.
    private fun startDots() {
        dots?.cancel()
        val h = dp(5)
        dots = ValueAnimator.ofFloat(0f, 4f).apply { // 3 bounces + 1 beat rest
            duration = 1200; repeatCount = ValueAnimator.INFINITE
            interpolator = android.view.animation.LinearInterpolator()
            addUpdateListener { a ->
                if (!busy) { a.cancel(); return@addUpdateListener }
                val t = a.animatedValue as Float
                val txt = SpannableString("• • •")
                for (k in 0..2) {
                    val local = t - k
                    val up = if (local in 0f..1f) (h * Math.sin(local * Math.PI)).toInt() else 0
                    txt.setSpan(object : MetricAffectingSpan() {
                        override fun updateDrawState(tp: TextPaint) { tp.baselineShift -= up }
                        override fun updateMeasureState(tp: TextPaint) { tp.baselineShift -= up }
                    }, k * 2, k * 2 + 1, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
                bubble?.text = txt
            }
            start()
        }
    }

    // Pre-tap frame (bg thread only): fallback when a static screen emits no new frame after hiding the bubble.
    private var stale: Image? = null
    private var count = 0 // captures in this guided session
    private val lock = Any()
    private var held: Image? = null // newest frame; ImageReader only emits on screen change

    private fun swapHeld(n: Image?): Image? = synchronized(lock) { val o = held; held = n; o }

    override fun onBind(i: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        bgThread = HandlerThread("vidurai-capture").also { it.start() }
        bg = Handler(bgThread.looper)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (instance != null || intent == null) return START_NOT_STICKY // token is single-use
        startForegroundNow()
        @Suppress("DEPRECATION")
        val data = intent.getParcelableExtra<Intent>("data")
        if (data == null) { stopSelf(); return START_NOT_STICKY }
        try {
            val mpm = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val p = mpm.getMediaProjection(intent.getIntExtra("code", 0), data)!!
            projection = p
            // Must be registered before createVirtualDisplay (Android 14+).
            p.registerCallback(object : MediaProjection.Callback() {
                override fun onStop() { main.post { stopSelf() } }
            }, main)
            setupCapture(p)
            instance = this
            addBubble()
        } catch (e: Exception) {
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun startForegroundNow() {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel("bubble", "VidurAI bubble", NotificationManager.IMPORTANCE_LOW)
        )
        val n = Notification.Builder(this, "bubble")
            .setContentTitle("VidurAI is ready")
            .setContentText("VidurAI is ready — tap the bubble on any product")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 29)
            startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        else startForeground(1, n)
    }

    private fun screen(): Triple<Int, Int, Int> {
        val dpi = resources.displayMetrics.densityDpi
        if (Build.VERSION.SDK_INT >= 30) {
            val b = wm.currentWindowMetrics.bounds
            return Triple(b.width(), b.height(), dpi)
        }
        val m = android.util.DisplayMetrics()
        @Suppress("DEPRECATION") wm.defaultDisplay.getRealMetrics(m)
        return Triple(m.widthPixels, m.heightPixels, dpi)
    }

    private fun setupCapture(p: MediaProjection) {
        val (w, h, dpi) = screen()
        val r = ImageReader.newInstance(w, h, PixelFormat.RGBA_8888, 3)
        r.setOnImageAvailableListener({ rd ->
            val img = try { rd.acquireLatestImage() } catch (e: Exception) { null }
            if (img != null) swapHeld(img)?.close()
        }, bg)
        reader = r
        display = p.createVirtualDisplay(
            "vidurai", w, h, dpi, DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            r.surface, null, null
        )
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun params(w: Int, h: Int, gravity: Int) = WindowManager.LayoutParams(
        w, h, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
        PixelFormat.TRANSLUCENT
    ).also { it.gravity = gravity }

    @SuppressLint("ClickableViewAccessibility")
    private fun addBubble() {
        val b = TextView(this).apply {
            text = "✦"; textSize = 26f; setTextColor(Color.WHITE)
            setTypeface(null, Typeface.BOLD); gravity = Gravity.CENTER
            // same blue→indigo→orange as the app's gradient button (widgets.dart)
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(0xFF2563EB.toInt(), 0xFF6366F1.toInt(), 0xFFF97316.toInt()),
            ).apply { shape = GradientDrawable.OVAL }
            elevation = dp(6).toFloat()
        }
        val lp = params(dp(56), dp(56), Gravity.TOP or Gravity.START).apply { x = dp(12); y = dp(260) }
        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0; var moved = false
        b.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ox = lp.x; oy = lp.y; moved = false }
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.rawX - sx; val dy = e.rawY - sy
                    if (Math.abs(dx) > dp(6) || Math.abs(dy) > dp(6)) moved = true
                    if (moved) { lp.x = ox + dx.toInt(); lp.y = oy + dy.toInt(); wm.updateViewLayout(b, lp) }
                }
                MotionEvent.ACTION_UP -> if (!moved) onBubbleTap()
            }
            true
        }
        wm.addView(b, lp)
        bubble = b
    }

    private fun onBubbleTap() {
        if (busy) return
        busy = true
        removeCard()
        val reader = ReaderService.instance
        if (reader == null) { captureScreen(); return }
        startDots() // reading the page; stays visible (not a screenshot)
        Thread {
            val text = try { reader.readPage() } catch (e: Exception) { Log.d("VidurAI", "read failed: $e"); null }
            Log.d("VidurAI", "page text ${text?.length}")
            text?.replace("\n", " | ")?.chunked(900)?.forEach { Log.d("VidurAI", "page: $it") } // full dump for debugging
            main.post {
                val ch = MainActivity.channel
                if (text != null && text.length >= 80 && ch != null) ch.invokeMethod("onPageText", text)
                else captureScreen() // wrong app / too little text: screenshot as before
            }
        }.start()
    }

    private fun captureScreen() {
        bubble?.visibility = View.GONE
        bg.post { stale?.close(); stale = swapHeld(null) } // prefer a frame without our overlay
        main.postDelayed({ grab(0) }, 250)
    }

    // The new frame after hiding the bubble may take a moment; retry briefly.
    private fun grab(attempt: Int) {
        bg.post {
            val bytes = try { latestPng(useStale = attempt >= 8) } catch (e: Exception) { null }
            main.post {
                if (bytes == null && attempt < 8) { main.postDelayed({ grab(attempt + 1) }, 100); return@post }
                bubble?.visibility = View.VISIBLE; startDots()
                if (bytes == null) { showCard("error", 0, listOf("Could not read the screen. Try again.")); return@post }
                val ch = MainActivity.channel
                if (ch == null) showCard("error", 0, listOf("Open VidurAI first"))
                else ch.invokeMethod("onCapture", bytes)
            }
        }
    }

    private fun latestPng(useStale: Boolean): ByteArray? {
        val fresh = swapHeld(null)
        val img = fresh ?: if (useStale) stale else null
        if (img == null) return null
        if (img === stale) stale = null else { stale?.close(); stale = null }
        if (fresh == null) Log.d("VidurAI", "no new frame, using pre-tap frame")
        img.use {
            val plane = it.planes[0]
            val rowPx = plane.rowStride / plane.pixelStride
            val full = Bitmap.createBitmap(rowPx, it.height, Bitmap.Config.ARGB_8888)
            full.copyPixelsFromBuffer(plane.buffer)
            val bmp = if (rowPx != it.width) Bitmap.createBitmap(full, 0, 0, it.width, it.height) else full
            val out = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
            val bytes = out.toByteArray()
            Log.d("VidurAI", "capture ${it.width}x${it.height} ${bytes.size}B")
            return bytes
        }
    }

    fun showCard(verdict: String, score: Int, reasons: List<String>) {
        main.post {
            busy = false
            bubble?.apply { visibility = View.VISIBLE; text = label() }
            removeCard()
            val (color, label) = when (verdict) {
                "ok" -> OK to "Good to buy"
                "careful" -> CAREFUL to "Think twice"
                "problem" -> PROBLEM to "Don't buy yet"
                else -> INK to "VidurAI"
            }
            val box = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(16), dp(12), dp(16), dp(16))
                background = GradientDrawable().apply {
                    setColor(BG); cornerRadius = dp(20).toFloat(); setStroke(dp(2), color)
                }
                elevation = dp(8).toFloat()
            }
            val head = LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL }
            head.addView(TextView(this).apply {
                text = if (verdict == "error") label else "$label  •  $score/100"
                setTextColor(color); textSize = 17f; setTypeface(null, Typeface.BOLD)
            }, LinearLayout.LayoutParams(0, -2, 1f))
            head.addView(TextView(this).apply {
                text = "✕"; textSize = 20f; setTextColor(INK); setPadding(dp(12), 0, 0, 0)
                setOnClickListener { if (verdict == "error") removeCard() else reset() } // error keeps the session
            })
            box.addView(head)
            reasons.take(2).forEach {
                box.addView(TextView(this).apply {
                    text = "• $it"; setTextColor(INK); textSize = 14f; setPadding(0, dp(6), 0, 0)
                })
            }
            val lp = params(resources.displayMetrics.widthPixels - dp(32), -2, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL)
                .apply { y = dp(48) }
            wm.addView(box, lp)
            card = box
        }
    }

    private fun label() = if (count > 0) "✦·$count" else "✦"

    /// Closes any card and tells Dart to drop the session.
    private fun reset() {
        count = 0
        removeCard()
        bubble?.text = "✦"
        MainActivity.channel?.invokeMethod("onReset", null)
    }

    fun showGuide(step: Int, readItems: String, ask: String) {
        main.post {
            busy = false
            count = step
            Log.d("VidurAI", "guide step=$step read=$readItems")
            bubble?.apply { visibility = View.VISIBLE; text = label() }
            removeCard()
            val box = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(16), dp(12), dp(16), dp(16))
                background = GradientDrawable().apply {
                    setColor(BG); cornerRadius = dp(20).toFloat(); setStroke(dp(2), ACCENT)
                }
                elevation = dp(8).toFloat()
            }
            val head = LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL }
            head.addView(TextView(this).apply {
                text = "Step $step · I need more"
                setTextColor(ACCENT); textSize = 17f; setTypeface(null, Typeface.BOLD)
            }, LinearLayout.LayoutParams(0, -2, 1f))
            head.addView(TextView(this).apply {
                text = "✕"; textSize = 20f; setTextColor(INK); setPadding(dp(12), 0, 0, 0)
                setOnClickListener { removeCard() }
            })
            box.addView(head)
            if (readItems.isNotEmpty()) box.addView(TextView(this).apply {
                text = "Read: $readItems"; setTextColor(INK); textSize = 13f; setPadding(0, dp(6), 0, 0)
            })
            box.addView(TextView(this).apply {
                text = ask; setTextColor(INK); textSize = 15f; setTypeface(null, Typeface.BOLD)
                setPadding(0, dp(8), 0, dp(10))
            })
            val lp = params(resources.displayMetrics.widthPixels - dp(32), -2, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL)
                .apply { y = dp(48) }
            wm.addView(box, lp)
            card = box
        }
    }

    private fun removeCard() {
        card?.let { runCatching { wm.removeView(it) } }
        card = null
    }

    override fun onDestroy() {
        dots?.cancel()
        instance = null
        removeCard()
        bubble?.let { runCatching { wm.removeView(it) } }
        display?.release()
        reader?.close()
        swapHeld(null)?.close()
        projection?.stop()
        bgThread.quitSafely()
        super.onDestroy()
    }
}
