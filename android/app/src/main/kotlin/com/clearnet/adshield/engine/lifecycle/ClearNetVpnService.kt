package com.clearnet.adshield.engine.lifecycle

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import com.clearnet.adshield.engine.dns.DnsResolver
import com.clearnet.adshield.engine.filters.DomainRuleEngine
import com.clearnet.adshield.engine.filters.FilterListManager
import com.clearnet.adshield.engine.forwarding.TunnelPacketForwarder
import com.clearnet.adshield.engine.network.NetworkStateMonitor

/**
 * Foreground Android VpnService that configures DNS-only TUN routing
 * for both IPv4 and IPv6 without root access.
 */
class ClearNetVpnService : VpnService() {

    companion object {
        const val ACTION_START = "com.clearnet.adshield.START"
        const val ACTION_STOP = "com.clearnet.adshield.STOP"
        private const val CHANNEL_ID = "adshield_vpn_channel"
        private const val NOTIFICATION_ID = 1001

        val ruleEngine = DomainRuleEngine()
        val filterListManager = FilterListManager(ruleEngine)

        @Volatile
        var bypassedPackages: Set<String> = emptySet()

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        var statusListener: ((status: String, queries: Long, blocked: Long) -> Unit)? = null
    }

    private var tunInterface: ParcelFileDescriptor? = null
    private var forwarder: TunnelPacketForwarder? = null
    private var networkMonitor: NetworkStateMonitor? = null

    override fun onCreate() {
        super.onCreate()
        filterListManager.loadDefaultLists()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopVpn()
            return START_NOT_STICKY
        }
        startVpn()
        return START_STICKY
    }

    private fun startVpn() {
        if (isRunning) return

        startForeground(NOTIFICATION_ID, buildNotification())

        val builder = Builder()
            .setSession("AdShield DNS Protection")
            .setMtu(1500)
            // IPv4 DNS-only routing
            .addAddress("10.0.0.2", 32)
            .addDnsServer("10.0.0.1")
            .addRoute("10.0.0.1", 32)
            // IPv6 DNS-only routing
            .addAddress("fd00:1:fd00:1::2", 128)
            .addDnsServer("fd00:1:fd00:1::1")
            .addRoute("fd00:1:fd00:1::1", 128)

        try {
            builder.addDisallowedApplication(packageName)
            for (pkg in bypassedPackages) {
                if (pkg != packageName) {
                    try {
                        builder.addDisallowedApplication(pkg)
                    } catch (_: Exception) {
                        // Package may have been uninstalled
                    }
                }
            }
        } catch (_: Exception) {
            // Ignore if not applicable
        }

        tunInterface = builder.establish() ?: run {
            stopSelf()
            return
        }

        isRunning = true
        statusListener?.invoke("connected", 0, 0)

        val resolver = DnsResolver(this)
        forwarder = TunnelPacketForwarder(
            tunFd = tunInterface!!,
            ruleEngine = ruleEngine,
            dnsResolver = resolver
        ) { queries, blocked ->
            statusListener?.invoke("connected", queries, blocked)
        }.also { it.start() }

        networkMonitor = NetworkStateMonitor(this) {
            // Network transition detected; stateless DatagramSockets will use the new default network
        }.also { it.start() }
    }

    private fun stopVpn() {
        isRunning = false
        networkMonitor?.stop()
        networkMonitor = null
        forwarder?.stop()
        forwarder = null
        try {
            tunInterface?.close()
        } catch (_: Exception) {
        }
        tunInterface = null
        statusListener?.invoke("disconnected", 0, 0)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        stopVpn()
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "AdShield Protection",
                NotificationManager.IMPORTANCE_LOW
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("AdShield Active")
            .setContentText("Local DNS ad & tracker protection is running")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .build()
    }
}
