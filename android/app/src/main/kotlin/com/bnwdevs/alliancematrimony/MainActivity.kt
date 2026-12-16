package com.bnwdevs.alliancematrimony

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.net.Uri
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var notificationChannel: MethodChannel? = null
    private var screenReceiver: BroadcastReceiver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "alliancematrimony/screen_lock"
        )
        notificationChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "alliancematrimony/notifications"
        ).also { notificationMethodChannel ->
            notificationMethodChannel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "isEnabled" -> result.success(
                        NotificationManagerCompat.from(this).areNotificationsEnabled()
                    )
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 931)
                        } else if (!NotificationManagerCompat.from(this).areNotificationsEnabled()) {
                            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            })
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "alliancematrimony/install_referrer"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getReferralCode" -> {
                    val referrer = InstallReferrerClient.newBuilder(this).build()
                    referrer.startConnection(object : InstallReferrerStateListener {
                        override fun onInstallReferrerSetupFinished(code: Int) {
                            try {
                                if (code != InstallReferrerClient.InstallReferrerResponse.OK) {
                                    result.error("install_referrer", "Unable to read Google Play install referrer.", null)
                                    return
                                }
                                val raw = referrer.installReferrer.installReferrer
                                val referralCode = Uri.parse("https://example.invalid/?$raw")
                                    .getQueryParameter("referral_code")
                                result.success(referralCode?.takeIf {
                                    Regex("^(?:EXT[A-F0-9]{16}|RF[A-F0-9]{6})$").matches(it)
                                })
                            } catch (error: android.os.RemoteException) {
                                result.error("install_referrer", "Unable to read Google Play install referrer.", null)
                            } catch (error: IllegalStateException) {
                                result.error("install_referrer", "Unable to read Google Play install referrer.", null)
                            } finally {
                                referrer.endConnection()
                            }
                        }
                        override fun onInstallReferrerServiceDisconnected() {}
                    })
                }
                "getProfileCode" -> {
                    val preferences = getSharedPreferences("guest_profile_referrer", MODE_PRIVATE)
                    if (preferences.getBoolean("handled", false)) {
                        result.success(null)
                    } else {
                        val referrer = InstallReferrerClient.newBuilder(this).build()
                        referrer.startConnection(object : InstallReferrerStateListener {
                            override fun onInstallReferrerSetupFinished(code: Int) {
                                try {
                                    if (code != InstallReferrerClient.InstallReferrerResponse.OK) {
                                        result.error("install_referrer", "Unable to read Google Play install referrer.", null)
                                        return
                                    }
                                    val raw = referrer.installReferrer.installReferrer
                                    val profileCode = Uri.parse("https://example.invalid/?$raw")
                                        .getQueryParameter("profile")
                                    result.success(profileCode?.takeIf {
                                        Regex("^ALMA[0-9]{7}$").matches(it)
                                    })
                                } catch (error: Exception) {
                                    result.error("install_referrer", "Unable to read Google Play install referrer.", null)
                                } finally {
                                    referrer.endConnection()
                                }
                            }
                            override fun onInstallReferrerServiceDisconnected() {}
                        })
                    }
                }
                "markHandled" -> {
                    getSharedPreferences("guest_profile_referrer", MODE_PRIVATE)
                        .edit().putBoolean("handled", true).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        screenReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                channel?.invokeMethod("screenOff", null)
            }
        }
        registerReceiver(screenReceiver, IntentFilter(Intent.ACTION_SCREEN_OFF))
        window.setFlags(
            android.view.WindowManager.LayoutParams.FLAG_SECURE,
            android.view.WindowManager.LayoutParams.FLAG_SECURE
        )
    }

    override fun onDestroy() {
        screenReceiver?.let { unregisterReceiver(it) }
        screenReceiver = null
        super.onDestroy()
    }
}
