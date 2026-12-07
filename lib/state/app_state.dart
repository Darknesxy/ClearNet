import 'dart:async';
import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/api/api_client.dart';
import '../services/api/api_exception.dart';
import '../services/api/auth_api_service.dart';
import '../services/api/filter_api_service.dart';
import '../services/api/settings_api_service.dart';
import '../services/api/token_storage.dart';
import '../services/api/usage_api_service.dart';
import '../services/protection/vpn_service.dart';

enum ProtectionStatus { disconnected, connecting, connected, paused }

class AppState extends ChangeNotifier {
  final VpnService _vpnService;
  late final TokenStorage _tokenStorage;
  late final ApiClient _apiClient;
  late final AuthApiService _authApi;
  late final SettingsApiService _settingsApi;
  late final FilterApiService _filterApi;
  late final UsageApiService _usageApi;
  StreamSubscription<VpnStatsEvent>? _vpnSub;

  ThemeMode _themeMode = ThemeMode.dark;
  ProtectionStatus _protectionStatus = ProtectionStatus.disconnected;
  int _selectedNavIndex = 0;
  int _dnsQueries = 0;
  int _blockedQueries = 0;

  UserProfile? _currentUser;
  String _dnsUpstream = '1.1.1.1';
  bool _autoStart = false;
  bool _isAuthLoading = false;
  bool _isSettingsLoading = false;
  String? _authError;
  String? _settingsError;

  List<FilterListItem> _filterLists = [];
  List<CustomRuleItem> _customRules = [];
  bool _isFiltersLoading = false;
  String? _filtersError;

  UsageTodayData _usage = const UsageTodayData();
  bool _isUsageLoading = false;
  String? _usageError;

  AppState({
    VpnService? vpnService,
    TokenStorage? tokenStorage,
    ApiClient? apiClient,
    AuthApiService? authApi,
    SettingsApiService? settingsApi,
  }) : _vpnService = vpnService ?? VpnService() {
    _tokenStorage = tokenStorage ?? TokenStorage();
    _apiClient = apiClient ??
        ApiClient(
          tokenStorage: _tokenStorage,
          onSessionExpired: _handleSessionExpired,
        );
    _authApi = authApi ?? AuthApiService(client: _apiClient, tokenStorage: _tokenStorage);
    _settingsApi = settingsApi ?? SettingsApiService(client: _apiClient);
    _filterApi = FilterApiService(client: _apiClient);
    _usageApi = UsageApiService(client: _apiClient);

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
  VpnService get vpnService => _vpnService;
  ProtectionStatus get protectionStatus => _protectionStatus;
  int get selectedNavIndex => _selectedNavIndex;
  int get dnsQueries => _dnsQueries;
  int get blockedQueries => _blockedQueries;

  UserProfile? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  String get dnsUpstream => _dnsUpstream;
  bool get autoStart => _autoStart;
  bool get isAuthLoading => _isAuthLoading;
  bool get isSettingsLoading => _isSettingsLoading;
  String? get authError => _authError;
  String? get settingsError => _settingsError;
  List<FilterListItem> get filterLists => List.unmodifiable(_filterLists);
  List<CustomRuleItem> get customRules => List.unmodifiable(_customRules);
  bool get isFiltersLoading => _isFiltersLoading;
  String? get filtersError => _filtersError;
  UsageTodayData get usage => _usage;
  bool get isUsageLoading => _isUsageLoading;
  String? get usageError => _usageError;

  bool get isProtected => _protectionStatus == ProtectionStatus.connected;

  void _handleSessionExpired() {
    _clearUserScopedState();
    _authError = 'Session expired. Please log in again.';
    notifyListeners();
  }

  void _clearUserScopedState() {
    _currentUser = null;
    _dnsUpstream = '1.1.1.1';
    _autoStart = false;
    _settingsError = null;
    _filterLists = [];
    _customRules = [];
    _filtersError = null;
    _usage = const UsageTodayData();
    _usageError = null;
  }

  Future<void> restoreSession() async {
    final token = await _tokenStorage.getRefreshToken();
    if (token == null || token.isEmpty) return;

    _isAuthLoading = true;
    _authError = null;
    notifyListeners();

    try {
      _currentUser = await _authApi.fetchMe();
      await loadSettings();
    } on ApiException catch (e) {
      if (e.type == ApiErrorType.unauthorized) {
        _clearUserScopedState();
      } else {
        _authError = e.message;
      }
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _isAuthLoading = true;
    _authError = null;
    notifyListeners();

    try {
      _currentUser = await _authApi.login(email: email, password: password);
      await loadSettings();
      return true;
    } on ApiException catch (e) {
      _authError = e.message;
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    String displayName = '',
  }) async {
    _isAuthLoading = true;
    _authError = null;
    notifyListeners();

    try {
      _currentUser = await _authApi.register(
        email: email,
        password: password,
        displayName: displayName,
      );
      await loadSettings();
      return true;
    } on ApiException catch (e) {
      _authError = e.message;
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _authApi.logout();
    _clearUserScopedState();
    _authError = null;
    notifyListeners();
  }

  Future<bool> deleteAccount() async {
    _isAuthLoading = true;
    _authError = null;
    notifyListeners();

    try {
      await _authApi.deleteAccount();
      _clearUserScopedState();
      return true;
    } on ApiException catch (e) {
      _authError = e.message;
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadSettings() async {
    if (!isAuthenticated) return;
    _isSettingsLoading = true;
    _settingsError = null;
    notifyListeners();

    try {
      final settings = await _settingsApi.getSettings();
      _applySettings(settings);
    } on ApiException catch (e) {
      _settingsError = e.message;
    } finally {
      _isSettingsLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateSettings({
    ThemeMode? themeMode,
    String? dnsUpstream,
    bool? autoStart,
  }) async {
    if (themeMode != null) _themeMode = themeMode;
    if (dnsUpstream != null) _dnsUpstream = dnsUpstream;
    if (autoStart != null) _autoStart = autoStart;
    notifyListeners();

    if (!isAuthenticated) return;
    _isSettingsLoading = true;
    _settingsError = null;
    notifyListeners();

    try {
      final updated = await _settingsApi.updateSettings(
        themeMode: themeMode == ThemeMode.light
            ? 'light'
            : themeMode == ThemeMode.dark
                ? 'dark'
                : null,
        dnsUpstream: dnsUpstream,
        autoStart: autoStart,
      );
      _applySettings(updated);
    } on ApiException catch (e) {
      _settingsError = e.message;
    } finally {
      _isSettingsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadUsage() async {
    if (!isAuthenticated) return;
    _isUsageLoading = true;
    _usageError = null;
    notifyListeners();

    try {
      _usage = await _usageApi.getTodayUsage();
    } on ApiException catch (e) {
      _usageError = e.message;
    } finally {
      _isUsageLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadFiltersAndRules() async {
    if (!isAuthenticated) return;
    _isFiltersLoading = true;
    _filtersError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _filterApi.getFilters(),
        _filterApi.getRules(),
      ]);
      _filterLists = results[0] as List<FilterListItem>;
      _customRules = results[1] as List<CustomRuleItem>;
      await _syncRulesToNativeEngine();
    } on ApiException catch (e) {
      _filtersError = e.message;
    } finally {
      _isFiltersLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addCustomRule({
    required String rawDomain,
    required String ruleType,
  }) async {
    final normalized = FilterApiService.normalizeDomain(rawDomain);
    if (normalized == null) {
      _filtersError = 'Invalid domain name';
      notifyListeners();
      return false;
    }
    _isFiltersLoading = true;
    _filtersError = null;
    notifyListeners();

    try {
      final rule = await _filterApi.addRule(domain: normalized, ruleType: ruleType);
      _customRules = [
        rule,
        ..._customRules.where((r) => r.domain != rule.domain),
      ];
      await _syncRulesToNativeEngine();
      return true;
    } on ApiException catch (e) {
      _filtersError = e.message;
      return false;
    } finally {
      _isFiltersLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteCustomRule(String id) async {
    _isFiltersLoading = true;
    _filtersError = null;
    notifyListeners();

    try {
      await _filterApi.deleteRule(id);
      _customRules = _customRules.where((r) => r.id != id).toList();
      await _syncRulesToNativeEngine();
      return true;
    } on ApiException catch (e) {
      _filtersError = e.message;
      return false;
    } finally {
      _isFiltersLoading = false;
      notifyListeners();
    }
  }

  Future<void> _syncRulesToNativeEngine() async {
    final allowlist = _customRules
        .where((r) => r.ruleType == 'allow')
        .map((r) => r.domain)
        .toList();
    final blocklist = _customRules
        .where((r) => r.ruleType == 'block')
        .map((r) => r.domain)
        .toList();
    await _vpnService.updateFilterRules(
      allowlist: allowlist,
      blocklist: blocklist,
    );
  }

  void _applySettings(UserSettingsData data) {
    _themeMode = data.themeMode == 'light' ? ThemeMode.light : ThemeMode.dark;
    _dnsUpstream = data.dnsUpstream;
    _autoStart = data.autoStart;
  }

  void toggleTheme() {
    final next = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    updateSettings(themeMode: next);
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
