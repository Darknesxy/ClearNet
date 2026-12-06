package com.clearnet.adshield.engine.dns

import android.net.VpnService
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress

/**
 * Forwards allowed DNS queries to upstream resolvers using protected sockets
 * so outbound DNS traffic bypasses the TUN interface.
 */
class DnsResolver(private val vpnService: VpnService) {
    private val primaryUpstream = InetAddress.getByName("1.1.1.1")
    private val fallbackUpstream = InetAddress.getByName("8.8.8.8")
    private val timeoutMs = 2500

    fun resolve(dnsPayload: ByteArray): ByteArray? {
        return queryUpstream(dnsPayload, primaryUpstream)
            ?: queryUpstream(dnsPayload, fallbackUpstream)
    }

    private fun queryUpstream(payload: ByteArray, server: InetAddress): ByteArray? {
        var socket: DatagramSocket? = null
        return try {
            socket = DatagramSocket()
            if (!vpnService.protect(socket)) {
                return null
            }
            socket.soTimeout = timeoutMs
            val request = DatagramPacket(payload, payload.size, server, 53)
            socket.send(request)

            val responseBuf = ByteArray(4096)
            val responsePacket = DatagramPacket(responseBuf, responseBuf.size)
            socket.receive(responsePacket)
            responseBuf.copyOf(responsePacket.length)
        } catch (_: Exception) {
            null
        } finally {
            socket?.close()
        }
    }
}
