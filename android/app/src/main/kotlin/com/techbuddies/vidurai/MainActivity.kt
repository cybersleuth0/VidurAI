package com.techbuddies.vidurai

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        // Service reads this to send captures to Dart; null when the engine is gone.
        @Volatile var channel: MethodChannel? = null
        private const val REQ_PROJECTION = 4711
    }

    private var pendingStart: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vidurai/overlay")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> start(result)
                "stop" -> {
                    stopService(Intent(this, BubbleService::class.java))
                    result.success(null)
                }
                "isReaderOn" -> result.success(ReaderService.isOurComponentEnabled(this))
                "openReaderSettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                    result.success(null)
                }
                "openAppInfo" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "isRunning" -> result.success(BubbleService.instance != null)
                "showResult" -> {
                    BubbleService.instance?.showCard(
                        call.argument<String>("verdict") ?: "careful",
                        call.argument<Int>("score") ?: 0,
                        call.argument<List<String>>("reasons") ?: emptyList(),
                    )
                    result.success(null)
                }
                "showGuide" -> {
                    BubbleService.instance?.showGuide(
                        call.argument<Int>("step") ?: 1,
                        call.argument<String>("readItems") ?: "",
                        call.argument<String>("ask") ?: "",
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun start(result: MethodChannel.Result) {
        if (!Settings.canDrawOverlays(this)) {
            startActivity(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
            )
            result.success("needs_overlay") // user taps the button again after allowing
            return
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        pendingStart?.success("cancelled")
        pendingStart = result
        val mpm = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        @Suppress("DEPRECATION")
        startActivityForResult(mpm.createScreenCaptureIntent(), REQ_PROJECTION)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_PROJECTION) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val r = pendingStart
        pendingStart = null
        if (resultCode == Activity.RESULT_OK && data != null) {
            startForegroundService(
                Intent(this, BubbleService::class.java)
                    .putExtra("code", resultCode)
                    .putExtra("data", data)
            )
            r?.success("started")
        } else r?.success("cancelled")
    }
}
