import 'dart:async';
import 'package:flutter/material.dart';
import '../services/protection/vpn_service.dart';

enum ProtectionStatus { disconnected, connecting, connected, paused }

class AppState extends ChangeNotifier {
  final VpnService _vpnService;
  StreamSubscription<VpnStatsEvent>? _vpnSub;

  ThemeMode _themeMode = ThemeMode.dark;
  ProtectionStatus _protectionStatus = ProtectionStatus.disconnected;
  int _selectedNavIndex = 0;
  int _dnsQueries = 0;
  int _blockedQueries = 0;

  AppState({VpnService? vpnService}) : _vpnService = vpnService ?? VpnService() {
    _vpnSub = _vpnService.events.listen(
      (event) {
        _protectionStatus = event.status == 'connected'
            ? ProtectionStatus.connected
            : ProtectionStatus.disconnected;
        _dnsQueries = event.queries;
        _blockedQueries = event.blocked;
        notifyListeners();
      },
      onError: (_) {},
    );
  }

  ThemeMode get themeMode => _themeMode;
  ProtectionStatus get protectionStatus => _protectionStatus;
  int get selectedNavIndex => _selectedNavIndex;
  int get dnsQueries => _dnsQueries;
  int get blockedQueries => _blockedQueries;

  bool get isProtected => _protectionStatus == ProtectionStatus.connected;

  void toggleTheme() {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setNavIndex(int index) {
    _selectedNavIndex = index;
    notifyListeners();
  }

  Future<void> toggleProtection() async {
    if (_protectionStatus == ProtectionStatus.connected) {
      await _vpnService.stopProtection();
      _protectionStatus = ProtectionStatus.disconnected;
    } else {
      final started = await _vpnService.startProtection();
      if (started) {
        _protectionStatus = ProtectionStatus.connected;
      }
    }
    notifyListeners();
  }

  Future<void> pauseProtection() async {
    if (_protectionStatus == ProtectionStatus.connected) {
      await _vpnService.stopProtection();
      _protectionStatus = ProtectionStatus.paused;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _vpnSub?.cancel();
    super.dispose();
  }
}
