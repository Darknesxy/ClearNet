package com.clearnet.adshield.engine.forwarding

import android.os.ParcelFileDescriptor
import com.clearnet.adshield.engine.dns.DnsPacketParser
import com.clearnet.adshield.engine.dns.DnsResolver
import com.clearnet.adshield.engine.filters.DomainRuleEngine
import com.clearnet.adshield.engine.filters.RuleDecision
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.concurrent.atomic.AtomicLong

/**
 * Reads raw packets from the TUN interface, evaluates DNS queries against
 * DomainRuleEngine, and writes synthetic or upstream DNS responses back.
 */
class TunnelPacketForwarder(
    private val tunFd: ParcelFileDescriptor,
    private val ruleEngine: DomainRuleEngine,
    private val dnsResolver: DnsResolver,
    private val onStatsUpdated: (queries: Long, blocked: Long) -> Unit
) {
    private val scope = CoroutineScope(Dispatchers.IO)
    private var readerJob: Job? = null
    private val totalQueries = AtomicLong(0)
    private val blockedQueries = AtomicLong(0)
    private val writeLock = Any()

    fun start() {
        val input = FileInputStream(tunFd.fileDescriptor)
        val output = FileOutputStream(tunFd.fileDescriptor)

        readerJob = scope.launch {
            val buffer = ByteArray(32767)
            while (isActive) {
                val length = try {
                    input.read(buffer)
                } catch (_: Exception) {
                    break
                }
                if (length <= 0) continue

                val packetCopy = buffer.copyOf(length)
                launch {
                    handlePacket(packetCopy, length, output)
                }
            }
        }
    }

    private fun handlePacket(packet: ByteArray, length: Int, output: FileOutputStream) {
        val parsed = DnsPacketParser.parse(packet, length) ?: return
        val queries = totalQueries.incrementAndGet()
        val decision = ruleEngine.evaluate(parsed.queryDomain)

        val responsePacket: ByteArray? = if (decision == RuleDecision.BLOCK) {
            val blocked = blockedQueries.incrementAndGet()
            onStatsUpdated(queries, blocked)
            DnsPacketParser.buildNxDomainPacket(parsed)
        } else {
            onStatsUpdated(queries, blockedQueries.get())
            val upstreamDns = dnsResolver.resolve(parsed.dnsPayload)
            upstreamDns?.let { DnsPacketParser.wrapUdpResponse(parsed, it) }
        }

        if (responsePacket != null) {
            synchronized(writeLock) {
                try {
                    output.write(responsePacket)
                } catch (_: Exception) {
                    // TUN closed during teardown
                }
            }
        }
    }

    fun stop() {
        readerJob?.cancel()
        readerJob = null
    }
}
