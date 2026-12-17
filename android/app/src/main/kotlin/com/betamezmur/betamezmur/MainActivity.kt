package com.betamezmur.betamezmur

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.view.animation.AccelerateDecelerateInterpolator
import android.widget.FrameLayout
import android.widget.TextView
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.zip.ZipFile

class MainActivity : FlutterActivity() {
    private val channelName = "betamezmur/share"
    private val apkMimeType = "application/vnd.android.package-archive"
    private val startupTag = "StartupNative"

    private var launchSplashView: View? = null
    private val launchHandler = Handler(Looper.getMainLooper())
    private var launchTransitionStarted = false
    private var launchTextStarted = false
    private var launchTextFinished = false
    private var flutterUiReady = false
    private var systemSplashRemoved = false
    private var systemSplashProvider: android.window.SplashScreenViewProvider? = null
    private var launchShownAtMs: Long = 0L
    private var processStartMs: Long = 0L
    private val textDelayMs = 1000L
    private val textRevealMs = 900L
    private val textSettleMs = 120L
    private val handoffFadeMs = 220L
    private val maxBrandingMs = 6500L
    private val brandText = "BetaMezmur"

    private fun slog(msg: String) {
        val now = SystemClock.uptimeMillis()
        val sinceProcess = if (processStartMs > 0) now - processStartMs else -1
        Log.i(startupTag, "[+$sinceProcess ms] $msg")
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        processStartMs = android.os.Process.getStartUptimeMillis()
        slog("Activity.onCreate start")

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { provider ->
                systemSplashProvider = provider
                slog("System splash exit listener fired (holding system splash view for single-presentation text reveal)")
                // Keep the system splash view on screen and animate text on it.
                // This avoids a second branding screen/overlay.
                attachTextRevealToSystemSplash(provider)
            }
        }

        super.onCreate(savedInstanceState)

        // Pre-Android 12: no system splash view API; use the single launch overlay.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            installLaunchSplashIfNeeded()
            onSystemSplashRemoved()
        }

        slog("Activity.onCreate end")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        slog("configureFlutterEngine")
        super.configureFlutterEngine(flutterEngine)

        flutterEngine.renderer.addIsDisplayingFlutterUiListener(object : FlutterUiDisplayListener {
            override fun onFlutterUiDisplayed() {
                flutterUiReady = true
                flutterEngine.renderer.removeIsDisplayingFlutterUiListener(this)
                slog("Flutter first UI frame displayed")
                // Fallback: on Android 12+ the system splash exit listener should fire,
                // but if it doesn't, expose overlay so text animation can run.
                if (!systemSplashRemoved) {
                    launchHandler.postDelayed({
                        if (!systemSplashRemoved) {
                            slog("Fallback: system splash exit not observed after first frame; exposing overlay")
                            onSystemSplashRemoved()
                        }
                    }, 300)
                }
                maybeHandOffLaunchSplash()
            }

            override fun onFlutterUiNoLongerDisplayed() {
                // no-op
            }
        })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareHtml" -> {
                        val text = call.argument<String>("text")
                        val html = call.argument<String>("html")
                        val subject = call.argument<String>("subject")

                        if (text.isNullOrBlank()) {
                            result.error("INVALID_ARGUMENT", "text is required", null)
                            return@setMethodCallHandler
                        }

                        try {
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                                if (!subject.isNullOrBlank()) {
                                    putExtra(Intent.EXTRA_SUBJECT, subject)
                                }
                                if (!html.isNullOrBlank()) {
                                    putExtra(Intent.EXTRA_HTML_TEXT, html)
                                }
                            }
                            startActivity(Intent.createChooser(intent, null))
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.error("NO_APP", "No app available to handle share", null)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }
                    "shareApk" -> {
                        try {
                            val prepared = prepareApkForSharing()
                            val authority = "${applicationContext.packageName}.fileprovider"
                            val uri = FileProvider.getUriForFile(this, authority, prepared.file)
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = apkMimeType
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                clipData = android.content.ClipData.newUri(contentResolver, prepared.file.name, uri)
                            }
                            startActivity(Intent.createChooser(intent, null))
                            result.success(true)
                        } catch (e: ShareApkException) {
                            result.error(e.code, e.message, e.details)
                        } catch (e: ActivityNotFoundException) {
                            result.error("NO_APP", "No app available to handle share", null)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun installLaunchSplashIfNeeded() {
        if (launchSplashView != null) return
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return
        val view = layoutInflater.inflate(R.layout.launch_splash, root, false)
        val title = view.findViewById<TextView>(R.id.launch_title)
        title.text = ""
        title.alpha = 1f
        root.addView(
            view,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        // Ensure overlay is above FlutterSurfaceView.
        view.bringToFront()
        view.elevation = 100f
        root.requestLayout()
        root.invalidate()
        launchSplashView = view
        slog("Native splash overlay added (waiting for system splash exit/logo-visible). contentChildCount=${root.childCount} topChild=${root.getChildAt(root.childCount - 1)?.javaClass?.simpleName}")

        // Re-assert topmost after Flutter view attaches.
        launchHandler.postDelayed({
            val v = launchSplashView ?: return@postDelayed
            val r = findViewById<ViewGroup>(android.R.id.content) ?: return@postDelayed
            v.bringToFront(); v.elevation = 100f; r.requestLayout(); r.invalidate()
            slog("Overlay reasserted on top; topChild=${r.getChildAt(r.childCount - 1)?.javaClass?.simpleName}")
        }, 300)
    }

    private fun attachTextRevealToSystemSplash(provider: android.window.SplashScreenViewProvider) {
        if (systemSplashRemoved || launchTransitionStarted) return
        val splashView = provider.view
        val iconView = provider.iconView

        val title = TextView(this).apply {
            text = ""
            setTextColor(android.graphics.Color.parseColor("#9781B4"))
            textSize = 27f
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            letterSpacing = 0.03f
            alpha = 1f
        }

        val lp: ViewGroup.LayoutParams = when (splashView) {
            is FrameLayout -> FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                gravity = android.view.Gravity.CENTER_HORIZONTAL or android.view.Gravity.TOP
                val iconBottom = if (iconView != null && iconView.height > 0) iconView.bottom else (splashView.height / 2 + dp(90))
                topMargin = iconBottom + dp(18)
            }
            else -> ViewGroup.MarginLayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }

        try {
            (splashView as? ViewGroup)?.addView(title, lp)
            // Fallback: if icon bounds were not ready, reposition after layout.
            splashView.post {
                val parent = title.layoutParams as? FrameLayout.LayoutParams ?: return@post
                val icon = iconView
                if (icon != null && icon.height > 0) {
                    val locIcon = IntArray(2)
                    val locSplash = IntArray(2)
                    icon.getLocationOnScreen(locIcon)
                    splashView.getLocationOnScreen(locSplash)
                    parent.topMargin = (locIcon[1] - locSplash[1]) + icon.height + dp(18)
                    parent.gravity = android.view.Gravity.CENTER_HORIZONTAL or android.view.Gravity.TOP
                    title.layoutParams = parent
                }
            }
            // Keep a reference so handoff logic/failsafes can clean up.
            launchSplashView = splashView
            slog("Attached text reveal to system splash view (single presentation)")
            onSystemSplashRemoved(titleOverride = title, handoffTarget = splashView)
        } catch (e: Exception) {
            Log.w(startupTag, "Failed to attach text reveal to system splash; falling back to overlay handoff", e)
            try { provider.remove() } catch (_: Exception) {}
            systemSplashProvider = null
            onSystemSplashRemoved()
        }
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun onSystemSplashRemoved() {
        onSystemSplashRemoved(titleOverride = null, handoffTarget = launchSplashView)
    }

    private fun onSystemSplashRemoved(titleOverride: TextView?, handoffTarget: View?) {
        if (systemSplashRemoved || (handoffTarget == null && launchSplashView == null) || launchTransitionStarted) return
        systemSplashRemoved = true
        launchShownAtMs = SystemClock.uptimeMillis()
        slog("Logo visible (system splash removed / overlay exposed)")

        // Safety cap from visible moment.
        launchHandler.postDelayed({
            slog("Safety cap reached; forcing handoff")
            handOffLaunchSplash(force = true)
        }, maxBrandingMs)

        // Start text reveal ~1s after logo becomes visible.
        launchHandler.postDelayed({
            val v = handoffTarget ?: launchSplashView
            if (v == null || launchTransitionStarted) {
                slog("Text animation skipped (viewGone=${v == null} transitionStarted=$launchTransitionStarted)")
                return@postDelayed
            }
            val t = titleOverride ?: (v.findViewById(R.id.launch_title) as? TextView)
            if (t == null) {
                slog("Text reveal skipped (no title view)")
                launchTextStarted = true
                launchTextFinished = true
                maybeHandOffLaunchSplash()
                return@postDelayed
            }
            (v.parent as? ViewGroup)?.let { p -> p.requestLayout(); p.invalidate() }
            launchTextStarted = true
            slog("Text reveal START (titleW=${t.width} titleH=${t.height})")

            val totalChars = brandText.length
            val stepMs = (textRevealMs / totalChars.coerceAtLeast(1)).coerceAtLeast(40L)
            for (i in 1..totalChars) {
                launchHandler.postDelayed({
                    val view = handoffTarget ?: launchSplashView ?: return@postDelayed
                    val title = titleOverride ?: (view.findViewById(R.id.launch_title) as? TextView) ?: return@postDelayed
                    title.text = brandText.substring(0, i)
                    if (i == totalChars) {
                        launchTextFinished = true
                        slog("Text reveal END")
                        maybeHandOffLaunchSplash()
                    }
                }, stepMs * i)
            }
            maybeHandOffLaunchSplash()
        }, textDelayMs)
    }

    private fun maybeHandOffLaunchSplash() {
        val view = launchSplashView ?: return
        if (launchTransitionStarted) return
        if (!flutterUiReady) return
        if (!systemSplashRemoved) return
        if (!launchTextStarted) return

        val minTotalMs = textDelayMs + textRevealMs + textSettleMs
        val elapsed = SystemClock.uptimeMillis() - launchShownAtMs
        val delay = (minTotalMs - elapsed).coerceAtLeast(0L)
        slog("Flutter ready; scheduling handoff in ${delay}ms (elapsed=${elapsed}ms textStarted=$launchTextStarted textFinished=$launchTextFinished)")
        launchHandler.postDelayed({ handOffLaunchSplash(force = false) }, delay)
    }

    private fun handOffLaunchSplash(force: Boolean) {
        val view = launchSplashView ?: return
        if (launchTransitionStarted) return
        if (!force && !flutterUiReady) return
        // Don't cut the text reveal before it completes unless forced by safety cap.
        if (!force && !launchTextFinished) {
            maybeHandOffLaunchSplash()
            return
        }
        launchTransitionStarted = true
        slog("Handoff START (force=$force flutterUiReady=$flutterUiReady textStarted=$launchTextStarted textFinished=$launchTextFinished)")

        view.animate()
            .alpha(0f)
            .setDuration(handoffFadeMs)
            .setInterpolator(AccelerateDecelerateInterpolator())
            .setListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: Animator) {
                    slog("Handoff fade END; removing splash view")
                    removeLaunchSplashView()
                }

                override fun onAnimationCancel(animation: Animator) {
                    slog("Handoff fade CANCELLED; removing splash view")
                    removeLaunchSplashView()
                }
            })
            .start()
    }

    private fun removeLaunchSplashView() {
        val view = launchSplashView ?: return
        val provider = systemSplashProvider
        if (provider != null && provider.view === view) {
            try {
                provider.remove()
                slog("System splash provider removed")
            } catch (e: Exception) {
                Log.w(startupTag, "Failed to remove system splash provider cleanly", e)
                (view.parent as? ViewGroup)?.removeView(view)
            } finally {
                systemSplashProvider = null
            }
        } else {
            (view.parent as? ViewGroup)?.removeView(view)
        }
        launchSplashView = null
        slog("Splash view removed")
    }

    override fun onDestroy() {
        launchHandler.removeCallbacksAndMessages(null)
        removeLaunchSplashView()
        super.onDestroy()
    }

    private fun prepareApkForSharing(): PreparedApk {
        val appInfo = applicationContext.applicationInfo
        val splitPaths = appInfo.splitSourceDirs?.filter { it.isNotBlank() } ?: emptyList()
        if (splitPaths.isNotEmpty()) {
            throw ShareApkException(
                "SPLIT_APK_UNSUPPORTED",
                "Installed app is a split APK installation; a standalone APK is unavailable to share.",
                mapOf("splitCount" to splitPaths.size)
            )
        }

        val sourcePath = appInfo.publicSourceDir ?: appInfo.sourceDir
            ?: throw ShareApkException("APK_NOT_FOUND", "Installed APK path is unavailable.", null)
        val sourceFile = File(sourcePath)
        if (!sourceFile.exists() || !sourceFile.isFile) {
            throw ShareApkException("APK_NOT_FOUND", "Installed APK file was not found.", null)
        }

        if (!isStandaloneArm64CompatibleApk(sourceFile)) {
            throw ShareApkException(
                "ARM64_APK_UNAVAILABLE",
                "A standalone ARM64-compatible APK is not available for this installation.",
                null
            )
        }

        val outputDir = File(cacheDir, "shared_apk")
        if (!outputDir.exists() && !outputDir.mkdirs() && !outputDir.exists()) {
            throw IOException("Could not create APK share cache directory.")
        }

        val versionName = try {
            val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(packageName, android.content.pm.PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            pkgInfo.versionName ?: "app"
        } catch (_: Exception) {
            "app"
        }
        val safeVersion = versionName.replace(Regex("[^A-Za-z0-9._-]"), "_")
        val outputFile = File(outputDir, "BetaMezmur-$safeVersion-${System.currentTimeMillis()}.apk")
        sourceFile.copyTo(outputFile, overwrite = false)
        return PreparedApk(outputFile)
    }

    private fun isStandaloneArm64CompatibleApk(apkFile: File): Boolean {
        ZipFile(apkFile).use { zip ->
            val nativeLibAbis = zip.entries().asSequence()
                .map { it.name }
                .filter { it.startsWith("lib/") && it.endsWith(".so") }
                .mapNotNull { name ->
                    val parts = name.split('/')
                    if (parts.size >= 3) parts[1] else null
                }
                .toSet()

            if (nativeLibAbis.isEmpty()) {
                // No native libraries: APK is ABI-agnostic and installable on ARM64 devices.
                return true;
            }

            // Standalone APK must include ARM64 libs. Reject ARM64-only-missing packages.
            return nativeLibAbis.contains("arm64-v8a")
        }
    }

    private data class PreparedApk(val file: File)

    private class ShareApkException(
        val code: String,
        override val message: String,
        val details: Map<String, Any?>?
    ) : Exception(message)
}
