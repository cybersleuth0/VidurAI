package com.techbuddies.vidurai

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/** Reads the visible product page text (Blinkit/Instamart only, see reader_service.xml) when the bubble asks. */
class ReaderService : AccessibilityService() {
    companion object {
        @Volatile var instance: ReaderService? = null
        private val APPS = setOf("com.grofers.customerapp", "in.swiggy.android", "in.swiggy.android.instamart")
        private val STOP = Regex("(?i)similar products|people also bought|you might also like|top \\d+ products|customers also (bought|viewed)")
        private const val MAX_CHARS = 15000 // Blinkit repeats each row (container desc + children); maker rows sit at the end
        // Sheet is lazy: top headers vanish once the user scrolls it, so any section header means "sheet open"
        private val SHEET = setOf("all details", "highlights", "key information", "nutritional information", "info", "key features")
        private const val MAX_SCROLLS = 20

        fun isOurComponentEnabled(ctx: android.content.Context): Boolean {
            val on = android.provider.Settings.Secure.getString(
                ctx.contentResolver, android.provider.Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            return on.split(':').any { it.endsWith("${ctx.packageName}/${ReaderService::class.java.name}") || it.endsWith("${ctx.packageName}/.ReaderService") }
        }
    }

    override fun onServiceConnected() { instance = this }
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}
    override fun onInterrupt() {}
    override fun onUnbind(intent: android.content.Intent?): Boolean { instance = null; return super.onUnbind(intent) }
    override fun onDestroy() { instance = null; super.onDestroy() }

    /** Blocking (sleeps): call from a background thread only. Returns null when the foreground app is not supported. */
    fun readPage(): String? {
        val root = rootInActiveWindow ?: return null
        if (root.packageName?.toString() !in APPS) return null
        val seen = LinkedHashSet<String>()
        var stopped = false
        var sheetOpen = false

        // Returns true if new text was added. Stops adding at the first recommendations heading.
        fun collect(): Boolean {
            val r = rootInActiveWindow ?: return false
            val before = seen.size
            fun walk(n: AccessibilityNodeInfo) {
                if (stopped) return
                if (!sheetOpen && !n.isVisibleToUser) return // product page is a ViewPager: skip neighbour products off screen
                for (t in listOf(n.text, n.contentDescription)) {
                    val s = t?.toString()?.trim().orEmpty()
                    if (s.isEmpty()) continue
                    if (STOP.containsMatchIn(s)) { stopped = true; return }
                    seen.add(s)
                }
                for (i in 0 until n.childCount) n.getChild(i)?.let { walk(it) }
            }
            walk(r)
            return seen.size > before
        }

        // The user opens Blinkit's "View details" sheet and expands sections; we only scroll it to read lazily-rendered rows, never click.
        fun isSheet(n: AccessibilityNodeInfo) {
            if (sheetOpen) return
            for (t in listOf(n.text, n.contentDescription)) {
                val s = t?.toString()?.trim().orEmpty()
                if (s.lowercase() in SHEET) { sheetOpen = true; return }
            }
            for (i in 0 until n.childCount) n.getChild(i)?.let { isSheet(it) }
        }
        rootInActiveWindow?.let { isSheet(it) }
        collect()
        var swipes = 0
        if (sheetOpen) {
            // Blinkit exposes off-screen rows too, so "no new text" is not the end; the end is when the visible screen stops changing.
            fun visibleSig(): String {
                val sb = StringBuilder()
                fun walk(n: AccessibilityNodeInfo) {
                    if (!n.isVisibleToUser) return
                    if (n.text != null || n.contentDescription != null) { val r = android.graphics.Rect(); n.getBoundsInScreen(r); sb.append(r.top).append('|') } // Compose may mark off-screen rows visible; their position still moves on scroll
                    n.text?.let { sb.append(it).append('|') }
                    n.contentDescription?.let { sb.append(it).append('|') }
                    for (i in 0 until n.childCount) n.getChild(i)?.let { walk(it) }
                }
                rootInActiveWindow?.let { walk(it) }
                return sb.toString()
            }
            var prev = visibleSig()
            var still = 0 // one swipe can be swallowed mid-fling; stop only after 2 unchanged screens
            while (!stopped && swipes < MAX_SCROLLS) {
                swipeUp()
                swipes++
                Thread.sleep(700)
                collect()
                val sig = visibleSig()
                still = if (sig == prev) still + 1 else 0
                if (still >= 2) break
                prev = sig
            }
        }
        Log.d("VidurAI", "sheetOpen=$sheetOpen swipes=$swipes texts=${seen.size}")
        return seen.joinToString("\n").take(MAX_CHARS)
    }


    /** Real touch swipe (ACTION_SCROLL_FORWARD is ignored by Blinkit's Compose sheet). Blocks until the gesture ends. */
    private fun swipeUp(): Boolean = swipe(0.75f, 0.32f)

    private fun swipe(from: Float, to: Float): Boolean {
        val m = resources.displayMetrics
        val path = Path().apply { moveTo(m.widthPixels / 2f, m.heightPixels * from); lineTo(m.widthPixels / 2f, m.heightPixels * to) }
        val g = GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(path, 0, 300)).build()
        val latch = CountDownLatch(1)
        var done = false
        val ok = dispatchGesture(g, object : GestureResultCallback() {
            override fun onCompleted(d: GestureDescription?) { done = true; latch.countDown() }
            override fun onCancelled(d: GestureDescription?) { latch.countDown() }
        }, null)
        return ok && latch.await(2, TimeUnit.SECONDS) && done
    }
}
