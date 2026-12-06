# AdShield (ClearNet) — Technical Architecture

## 1. System Overview
AdShield is a privacy-focused, non-root Android ad and tracker filtering application built with:
- **Flutter (Dart)** for the cross-platform UI, state management, and Material 3 design.
- **Kotlin** for the native Android `VpnService` and local DNS filtering engine.
- **Node.js + PostgreSQL** for user accounts, filter-list distribution, usage accounting, and server-side Google Play Billing verification.

## 2. Flutter & Kotlin Integration
- **`MethodChannel("com.clearnet.adshield/vpn_control")`**: Invokes native lifecycle commands (`startProtection`, `stopProtection`, `pauseProtection`, `updateFilterRules`, `setBypassedApps`, `getInstalledApps`).
- **`EventChannel("com.clearnet.adshield/vpn_events")`**: Streams live VPN state and local filtering statistics from Kotlin to Flutter.
- Flutter UI (`screens/`, `widgets/`) is strictly separated from business logic (`state/`) and platform/API services (`services/`).

## 3. DNS-Only Routing, TUN Interface & Upstream Socket Protection
- **DNS-Only Routing**: `VpnService.Builder` configures a virtual TUN interface (e.g., `10.0.0.2/32`) and routes **only** the virtual DNS server IP (`10.0.0.1/32` via `addDnsServer` and `addRoute`) through the TUN interface—never `0.0.0.0/0`. Normal HTTP/HTTPS/streaming traffic bypasses the VPN entirely, preserving speed and minimizing battery usage.
- **Upstream Socket Protection**: Every outbound socket created by `DnsResolver` to query an upstream DNS server (`1.1.1.1`, `8.8.8.8`, or system DNS) is protected with `VpnService.protect(socket)` so upstream queries do not loop back into the TUN interface.

## 4. IPv4 and IPv6 DNS Handling
- The TUN interface and `DnsPacketParser` / `DnsResolver` must handle both **IPv4 (`A` records, IPv4 UDP/TCP headers)** and **IPv6 (`AAAA` records, IPv6 UDP/TCP headers)** DNS queries.
- Blocked domains return a synthetic `0.0.0.0` (for `A`) or `::` (for `AAAA`) or `NXDOMAIN` response.
- If the device has IPv6 connectivity, `VpnService.Builder` configures both IPv4 and IPv6 DNS routes so IPv6 DNS queries do not leak around the filter.

## 5. Packet Validation, Malformed DNS Handling & Network Transition Testing
- **Packet Validation**: `DnsPacketParser` validates IP header length, protocol (UDP/TCP), port 53, and DNS header/question bounds before parsing labels to prevent buffer overflows or crashes.
- **Malformed DNS Packets**: Any truncated, corrupted, or non-DNS packet is safely dropped or ignored without crashing the coroutine loop.
- **Network Transition Testing**: `NetworkStateMonitor` (`ConnectivityManager.NetworkCallback`) detects Wi-Fi ↔ Mobile Data transitions and refreshes upstream DNS sockets. Phase 3 includes explicit testing of network handoffs.

## 6. VPN Crash Recovery & Fail-Open Limitations
- **Fail-Open Behavior**: If `ClearNetVpnService` is stopped by the user or killed by Android, the OS immediately tears down the TUN interface and restores normal system DNS—internet connectivity is never permanently lost.
- **Crash Recovery**: If the service crashes unexpectedly, Android's `START_STICKY` / foreground service lifecycle can restart it, though in-flight DNS queries during the brief restart window will time out and retry normally.
- **Optional Future Feature**: `BootReceiver` and automatic startup on device boot are **not** MVP requirements and will be added as optional future features.

## 7. Encrypted DNS & Platform Limitations
- **Android Private DNS (DoT), DoH & Hardcoded DNS**:
  - If Android's **Private DNS** (DNS-over-TLS, port 853) or a browser's built-in **DNS-over-HTTPS (DoH)** is enabled, DNS queries bypass port 53 and the local VPN DNS proxy.
  - Apps that **hardcode** their own DNS resolvers (e.g., querying `8.8.8.8:53` directly) are only caught if their destination IP is routed or if standard system DNS is used; DoH/DoT hardcoded inside apps cannot be intercepted without TLS MITM (which AdShield explicitly forbids).
- **YouTube & Other Applications**:
  - YouTube and Instagram serve video/in-feed ads from the **same domains and CDNs** (`googlevideo.com`, `youtube.com`, `instagram.com`, `fbcdn.net`) as normal content.
  - DNS filtering **cannot** block first-party ads served on content domains without breaking playback/feeds. AdShield blocks third-party ad/tracker domains without breaking video playback and **never** claims 100% YouTube ad blocking.
