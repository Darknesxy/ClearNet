package com.clearnet.adshield.engine.dns

import java.nio.ByteBuffer

data class ParsedDnsPacket(
    val isIpv6: Boolean,
    val srcIp: ByteArray,
    val dstIp: ByteArray,
    val srcPort: Int,
    val dstPort: Int,
    val dnsPayload: ByteArray,
    val queryDomain: String
)

/**
 * Validates and parses IPv4/IPv6 UDP DNS packets from the TUN interface,
 * and constructs synthetic NXDOMAIN responses for blocked domains.
 */
object DnsPacketParser {
    private const val PROTO_UDP = 17
    private const val DNS_PORT = 53

    fun parse(packet: ByteArray, length: Int): ParsedDnsPacket? {
        if (length < 28) return null
        val version = (packet[0].toInt() ushr 4) and 0x0F

        return when (version) {
            4 -> parseIpv4(packet, length)
            6 -> parseIpv6(packet, length)
            else -> null
        }
    }

    private fun parseIpv4(packet: ByteArray, length: Int): ParsedDnsPacket? {
        val ihl = (packet[0].toInt() and 0x0F) * 4
        if (ihl < 20 || length < ihl + 8 + 12) return null
        if ((packet[9].toInt() and 0xFF) != PROTO_UDP) return null

        val srcIp = packet.copyOfRange(12, 16)
        val dstIp = packet.copyOfRange(16, 20)
        return parseUdpAndDns(packet, length, ihl, isIpv6 = false, srcIp, dstIp)
    }

    private fun parseIpv6(packet: ByteArray, length: Int): ParsedDnsPacket? {
        if (length < 40 + 8 + 12) return null
        if ((packet[6].toInt() and 0xFF) != PROTO_UDP) return null

        val srcIp = packet.copyOfRange(8, 24)
        val dstIp = packet.copyOfRange(24, 40)
        return parseUdpAndDns(packet, length, 40, isIpv6 = true, srcIp, dstIp)
    }

    private fun parseUdpAndDns(
        packet: ByteArray,
        length: Int,
        udpOffset: Int,
        isIpv6: Boolean,
        srcIp: ByteArray,
        dstIp: ByteArray
    ): ParsedDnsPacket? {
        val srcPort = ((packet[udpOffset].toInt() and 0xFF) shl 8) or (packet[udpOffset + 1].toInt() and 0xFF)
        val dstPort = ((packet[udpOffset + 2].toInt() and 0xFF) shl 8) or (packet[udpOffset + 3].toInt() and 0xFF)
        if (dstPort != DNS_PORT) return null

        val dnsOffset = udpOffset + 8
        if (dnsOffset + 12 > length) return null

        val dnsPayload = packet.copyOfRange(dnsOffset, length)
        val domain = extractQueryDomain(dnsPayload) ?: return null

        return ParsedDnsPacket(
            isIpv6 = isIpv6,
            srcIp = srcIp,
            dstIp = dstIp,
            srcPort = srcPort,
            dstPort = dstPort,
            dnsPayload = dnsPayload,
            queryDomain = domain
        )
    }

    private fun extractQueryDomain(dns: ByteArray): String? {
        if (dns.size < 13) return null
        val sb = StringBuilder()
        var idx = 12
        var safety = 0
        while (idx < dns.size && safety++ < 64) {
            val len = dns[idx].toInt() and 0xFF
            if (len == 0) break
            if ((len and 0xC0) != 0) return null // Reject compressed/malformed question labels
            idx++
            if (idx + len > dns.size) return null
            if (sb.isNotEmpty()) sb.append('.')
            for (i in 0 until len) {
                sb.append(dns[idx + i].toInt().toChar())
            }
            idx += len
        }
        return if (sb.isEmpty()) null else sb.toString()
    }

    /**
     * Builds a synthetic NXDOMAIN DNS response wrapped in an IPv4/IPv6 + UDP packet.
     */
    fun buildNxDomainPacket(query: ParsedDnsPacket): ByteArray {
        val dnsResp = query.dnsPayload.copyOf()
        if (dnsResp.size >= 4) {
            // Set QR=1 (response), keep RD, set RCODE=3 (NXDOMAIN)
            dnsResp[2] = (dnsResp[2].toInt() or 0x80).toByte()
            dnsResp[3] = ((dnsResp[3].toInt() and 0xF0) or 0x03).toByte()
        }
        return wrapUdpResponse(query, dnsResp)
    }

    fun wrapUdpResponse(query: ParsedDnsPacket, dnsResponse: ByteArray): ByteArray {
        return if (query.isIpv6) {
            wrapIpv6Udp(query.dstIp, query.srcIp, query.dstPort, query.srcPort, dnsResponse)
        } else {
            wrapIpv4Udp(query.dstIp, query.srcIp, query.dstPort, query.srcPort, dnsResponse)
        }
    }

    private fun wrapIpv4Udp(
        srcIp: ByteArray,
        dstIp: ByteArray,
        srcPort: Int,
        dstPort: Int,
        payload: ByteArray
    ): ByteArray {
        val totalLen = 20 + 8 + payload.size
        val buf = ByteBuffer.allocate(totalLen)
        buf.put(0x45.toByte())
        buf.put(0x00.toByte())
        buf.putShort(totalLen.toShort())
        buf.putShort(0)
        buf.putShort(0x4000.toShort())
        buf.put(64.toByte())
        buf.put(PROTO_UDP.toByte())
        buf.putShort(0) // Checksum placeholder
        buf.put(srcIp)
        buf.put(dstIp)

        // UDP header (checksum 0 is valid for IPv4 UDP)
        buf.putShort(srcPort.toShort())
        buf.putShort(dstPort.toShort())
        buf.putShort((8 + payload.size).toShort())
        buf.putShort(0)
        buf.put(payload)

        val bytes = buf.array()
        val checksum = ipChecksum(bytes, 0, 20)
        bytes[10] = ((checksum ushr 8) and 0xFF).toByte()
        bytes[11] = (checksum and 0xFF).toByte()
        return bytes
    }

    private fun wrapIpv6Udp(
        srcIp: ByteArray,
        dstIp: ByteArray,
        srcPort: Int,
        dstPort: Int,
        payload: ByteArray
    ): ByteArray {
        val udpLen = 8 + payload.size
        val buf = ByteBuffer.allocate(40 + udpLen)
        buf.putInt(0x60000000)
        buf.putShort(udpLen.toShort())
        buf.put(PROTO_UDP.toByte())
        buf.put(64.toByte())
        buf.put(srcIp)
        buf.put(dstIp)
        buf.putShort(srcPort.toShort())
        buf.putShort(dstPort.toShort())
        buf.putShort(udpLen.toShort())
        buf.putShort(0)
        buf.put(payload)
        return buf.array()
    }

    private fun ipChecksum(data: ByteArray, offset: Int, length: Int): Int {
        var sum = 0
        var i = offset
        while (i < offset + length) {
            val word = ((data[i].toInt() and 0xFF) shl 8) or (data[i + 1].toInt() and 0xFF)
            sum += word
            if ((sum and 0xFFFF0000.toInt()) != 0) {
                sum = (sum and 0xFFFF) + (sum ushr 16)
            }
            i += 2
        }
        return sum.inv() and 0xFFFF
    }
}
