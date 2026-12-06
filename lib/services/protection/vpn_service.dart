import 'dart:async';
import 'package:flutter/services.dart';

class VpnStatsEvent {
  final String status;
  final int queries;
  final int blocked;

  const VpnStatsEvent({
    required this.status,
    required this.queries,
    required this.blocked,
  });
}

class VpnService {
  static const MethodChannel _methodChannel =
      MethodChannel('com.clearnet.adshield/vpn_control');
  static const EventChannel _eventChannel =
      EventChannel('com.clearnet.adshield/vpn_events');

  Future<bool> startProtection() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('startProtection');
      return result ?? false;
    } on MissingPluginException {
      // Fallback for widget tests / non-Android hosts
      return true;
    }
  }

  Future<bool> stopProtection() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('stopProtection');
      return result ?? false;
    } on MissingPluginException {
      return true;
    }
  }

  Future<bool> updateFilterRules({
    required List<String> allowlist,
    required List<String> blocklist,
  }) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'updateFilterRules',
        {'allowlist': allowlist, 'blocklist': blocklist},
      );
      return result ?? false;
    } on MissingPluginException {
      return true;
    }
  }

  Stream<VpnStatsEvent> get events {
    return _eventChannel.receiveBroadcastStream().map((dynamic event) {
      final map = Map<Object?, Object?>.from(event as Map);
      return VpnStatsEvent(
        status: map['status'] as String? ?? 'disconnected',
        queries: (map['queries'] as num?)?.toInt() ?? 0,
        blocked: (map['blocked'] as num?)?.toInt() ?? 0,
      );
    });
  }
}
