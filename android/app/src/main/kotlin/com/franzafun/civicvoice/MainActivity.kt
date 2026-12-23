package com.franzafun.civicvoice

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.ext.SdkExtensions
import android.provider.MediaStore
import android.view.WindowManager
import java.security.MessageDigest

class MainActivity : FlutterFragmentActivity() {
    // Screen privacy (Dec 22): block screenshots while the lock screen or
    // a private screen (code entry, passwords, Admin user details) shows;
    // with App Lock on, keep the Recents preview blank.
    private var appLockEnabled = false
    private var secure = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Android 12+ plays its own exit animation (about 350 ms) over the
        // app, which hides the opening animation in launch_reveal.dart. Take
        // the system splash away at once: the app starts on the same mark.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { splash ->
                splash.remove()
                // remove() resets the status bar style Flutter has set.
                supportFragmentManager.fragments
                    .filterIsInstance<FlutterFragment>()
                    .forEach { it.updateSystemUiOverlays() }
            }
        }
    }

    private fun applySecureFlag() {
        if (secure) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun onPause() {
        // Android 13+ blanks Recents via setRecentsScreenshotEnabled; older
        // versions need FLAG_SECURE set as the app leaves the screen.
        if (appLockEnabled && Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        applySecureFlag()
    }

    // Android's photo picker blanks the place saved in a photo unless the app
    // asks for it, and image_picker has no option for that. The picker shows
    // the choice to the person; if they say no, the photo still arrives.
    @Suppress("DEPRECATION")
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            SdkExtensions.getExtensionVersion(Build.VERSION_CODES.TIRAMISU) >= 23 &&
            intent.action == MediaStore.ACTION_PICK_IMAGES
        ) {
            intent.putExtra(EXTRA_REQUEST_LOCATION_METADATA_ACCESS, true)
        }
        super.startActivityForResult(intent, requestCode, options)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "civic_voice/screen_privacy",
        ).setMethodCallHandler { call, result ->
            val value = call.arguments as? Boolean
            when {
                value == null -> result.error("BAD_ARGUMENT", "Expected a boolean", null)
                call.method == "setAppLockEnabled" -> {
                    appLockEnabled = value
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        setRecentsScreenshotEnabled(!value)
                    }
                    result.success(null)
                }
                call.method == "setSecure" -> {
                    secure = value
                    applySecureFlag()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "civic_voice/config",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "opensPhotoPicker" ->
                    result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
                "googleMapsApiKey" -> result.success(BuildConfig.GOOGLE_MAPS_API_KEY)
                "googleMapsRequestConfig" -> {
                    try {
                        @Suppress("DEPRECATION")
                        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                                .signingInfo?.apkContentsSigners
                        } else {
                            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES).signatures
                        }
                        val certificate = signatures?.singleOrNull()
                            ?: throw IllegalStateException("Application signing identity unavailable")
                        val digest = MessageDigest.getInstance("SHA-1").digest(certificate.toByteArray())
                            .joinToString("") { "%02X".format(it.toInt() and 0xff) }
                        result.success(mapOf(
                            "apiKey" to BuildConfig.GOOGLE_MAPS_API_KEY,
                            "androidPackage" to packageName,
                            "androidCert" to digest,
                        ))
                    } catch (_: Exception) {
                        result.error("MAPS_CONFIG_UNAVAILABLE", "Maps application identity unavailable", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private companion object {
        // MediaStore.EXTRA_REQUEST_LOCATION_METADATA_ACCESS, which only the
        // Android 17 (37.1) SDK names.
        const val EXTRA_REQUEST_LOCATION_METADATA_ACCESS =
            "android.provider.extra.REQUEST_LOCATION_METADATA_ACCESS"
    }
}
