import 'dart:async';
import 'package:flutter/services.dart';

class InstalledAppInfo {
  final String appName;
  final String packageName;
  final String iconBase64;

  const InstalledAppInfo({
    required this.appName,
    required this.packageName,
    this.iconBase64 = '',
  });

  factory InstalledAppInfo.fromMap(Map<Object?, Object?> map) {
    return InstalledAppInfo(
      appName: map['appName'] as String? ?? '',
      packageName: map['packageName'] as String? ?? '',
      iconBase64: map['iconBase64'] as String? ?? '',
    );
  }
}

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

  Future<List<InstalledAppInfo>> getInstalledApps() async {
    try {
      final raw = await _methodChannel.invokeMethod<List<dynamic>>('getInstalledApps');
      if (raw == null) return [];
      return raw
          .map((e) => InstalledAppInfo.fromMap(Map<Object?, Object?>.from(e as Map)))
          .toList();
    } on MissingPluginException {
      return [];
    }
  }

  Future<bool> setBypassedApps(List<String> packages) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'setBypassedApps',
        {'packages': packages},
      );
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

  Future<List<InstalledAppInfo>> getInstalledApps() async {
    try {
      final raw = await _methodChannel.invokeMethod<List<dynamic>>('getInstalledApps');
      if (raw == null) return [];
      return raw
          .map((e) => InstalledAppInfo.fromMap(Map<Object?, Object?>.from(e as Map)))
          .toList();
    } on MissingPluginException {
      return [];
    }
  }

  Future<bool> setBypassedApps(List<String> packages) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'setBypassedApps',
        {'packages': packages},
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
