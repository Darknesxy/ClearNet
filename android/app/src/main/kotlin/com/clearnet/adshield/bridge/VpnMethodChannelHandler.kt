package com.clearnet.adshield.bridge

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.VpnService
import android.os.Handler
import android.os.Looper
import android.util.Base64
import com.clearnet.adshield.engine.lifecycle.ClearNetVpnService
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * Bridges Flutter MethodChannel & EventChannel calls to ClearNetVpnService.
 */
class VpnMethodChannelHandler(
    private val activity: Activity,
    messenger: BinaryMessenger
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val VPN_PERMISSION_REQUEST_CODE = 2001
        private const val METHOD_CHANNEL = "com.clearnet.adshield/vpn_control"
        private const val EVENT_CHANNEL = "com.clearnet.adshield/vpn_events"
    }

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var pendingStartResult: MethodChannel.Result? = null

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
        ClearNetVpnService.statusListener = { status, queries, blocked ->
            mainHandler.post {
                eventSink?.success(
                    mapOf(
                        "status" to status,
                        "queries" to queries,
                        "blocked" to blocked
                    )
                )
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startProtection" -> handleStartProtection(result)
            "stopProtection" -> {
                val intent = Intent(activity, ClearNetVpnService::class.java).apply {
                    action = ClearNetVpnService.ACTION_STOP
                }
                activity.startService(intent)
                result.success(true)
            }
            "getProtectionStatus" -> {
                result.success(if (ClearNetVpnService.isRunning) "connected" else "disconnected")
            }
            "updateFilterRules" -> {
                val allowlist = call.argument<List<String>>("allowlist") ?: emptyList()
                val blocklist = call.argument<List<String>>("blocklist") ?: emptyList()
                ClearNetVpnService.filterListManager.updateRules(allowlist, blocklist)
                result.success(true)
            }
            "getInstalledApps" -> handleGetInstalledApps(result)
            "setBypassedApps" -> {
                val packages = call.argument<List<String>>("packages") ?: emptyList()
                ClearNetVpnService.bypassedPackages = packages.toSet()
                if (ClearNetVpnService.isRunning) {
                    val stopIntent = Intent(activity, ClearNetVpnService::class.java).apply {
                        action = ClearNetVpnService.ACTION_STOP
                    }
                    activity.startService(stopIntent)
                    startVpnService()
                }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun handleStartProtection(result: MethodChannel.Result) {
        val prepareIntent = VpnService.prepare(activity)
        if (prepareIntent != null) {
            pendingStartResult = result
            activity.startActivityForResult(prepareIntent, VPN_PERMISSION_REQUEST_CODE)
        } else {
            startVpnService()
            result.success(true)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int) {
        if (requestCode == VPN_PERMISSION_REQUEST_CODE) {
            val pending = pendingStartResult
            pendingStartResult = null
            if (resultCode == Activity.RESULT_OK) {
                startVpnService()
                pending?.success(true)
            } else {
                pending?.success(false)
            }
        }
    }

    private fun startVpnService() {
        val intent = Intent(activity, ClearNetVpnService::class.java).apply {
            action = ClearNetVpnService.ACTION_START
        }
        activity.startForegroundService(intent)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun handleGetInstalledApps(result: MethodChannel.Result) {
        Executors.newSingleThreadExecutor().execute {
            try {
                val pm = activity.packageManager
                val launcherIntent = Intent(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_LAUNCHER)
                }
                val resolveInfos = pm.queryIntentActivities(launcherIntent, PackageManager.MATCH_ALL)
                val seen = HashSet<String>()
                val apps = mutableListOf<Map<String, String>>()

                for (info in resolveInfos) {
                    val pkg = info.activityInfo?.packageName ?: continue
                    if (pkg == activity.packageName || !seen.add(pkg)) continue
                    val name = info.loadLabel(pm).toString()
                    val iconBase64 = try {
                        drawableToBase64(info.loadIcon(pm))
                    } catch (_: Exception) {
                        ""
                    }
                    apps.add(
                        mapOf(
                            "appName" to name,
                            "packageName" to pkg,
                            "iconBase64" to iconBase64
                        )
                    )
                }
                apps.sortBy { it["appName"]?.lowercase() }
                mainHandler.post { result.success(apps) }
            } catch (e: Exception) {
                mainHandler.post { result.error("APP_DISCOVERY_ERROR", e.message, null) }
            }
        }
    }

    private fun drawableToBase64(drawable: Drawable): String {
        val bitmap = Bitmap.createBitmap(48, 48, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, canvas.width, canvas.height)
        drawable.draw(canvas)
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 80, out)
        return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
    }
}
