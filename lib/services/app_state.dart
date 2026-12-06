import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'diagnostics_service.dart';
import 'history_store.dart';
import 'monitor_service.dart';
import 'network_service.dart';
import 'wifi_scan_service.dart';

/// Single source of truth for the app. Screens rebuild with ListenableBuilder.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState._();
  static final AppState I = AppState._();

  final _net = NetworkService();
  final _scan = WifiScanService();
  final _diag = DiagnosticsService();
  final _history = HistoryStore();
  final monitor = MonitorService();

  NetworkInfoData? network;
  bool locationGranted = false;

  ScanOutcome scan = const ScanOutcome(ScanStatus.loading);
  DateTime? scannedAt;

  DiagReport? diag;
  bool diagRunning = false;

  List<TestRecord> history = const [];
  ThemeMode themeMode = ThemeMode.system;

  StreamSubscription<bool>? _connSub;
  bool _started = false;

  /// Screenshot/test mode: keep the injected demo state, never touch the
  /// network, scanner or platform channels.
  @visibleForTesting
  bool frozen = false;

  TestRecord? get lastTest => history.isEmpty ? null : history.first;

  /// The connected network as seen by the scanner (has RSSI, channel, security).
  NearbyNetwork? get connected {
    final ssid = network?.ssid;
    if (ssid == null || scan.status != ScanStatus.ok) return null;
    for (final n in scan.networks) {
      if (n.ssid == ssid) return n;
    }
    return null;
  }

  /// Average download over the history (the "your usual" baseline).
  double? usualDownload({int last = 20}) {
    if (history.isEmpty) return null;
    final h = history.take(last);
    return h.map((r) => r.downloadMbps).reduce((a, b) => a + b) / h.length;
  }

  double? usualScore({int last = 20}) {
    if (history.isEmpty) return null;
    final h = history.take(last);
    return h.map((r) => r.score).reduce((a, b) => a + b) / h.length;
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    final p = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values[(p.getInt('tayf_theme') ?? 0).clamp(0, 2)];
    history = await _history.load();
    await monitor.load();
    monitor.onChange = notifyListeners;
    monitor.start();
    notifyListeners();

    locationGranted = await _hasLocation();
    await refreshNetwork();
    unawaited(_refreshScanThenDiagnose());

    _connSub = _net.onWifiStream.listen((_) async {
      await refreshNetwork();
      unawaited(_refreshScanThenDiagnose());
    });
  }

  Future<void> _refreshScanThenDiagnose() async {
    await scanNearby();
    await runDiagnostics();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      monitor.start();
      // The user may have granted permission in system settings.
      _hasLocation().then((g) async {
        if (g != locationGranted) {
          locationGranted = g;
          await refreshNetwork();
          await scanNearby();
        }
      });
    } else if (state == AppLifecycleState.paused) {
      monitor.stop();
    }
  }

  @override
  void dispose() {
    _connSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<bool> _hasLocation() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    return Permission.locationWhenInUse.isGranted;
  }

  /// Asks for the permissions needed to read the Wi‑Fi name and scan nearby
  /// networks. Returns true if location was granted.
  Future<bool> requestLocation() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    var st = await Permission.locationWhenInUse.status;
    if (st.isPermanentlyDenied) {
      await openAppSettings();
      return false;
    }
    st = await Permission.locationWhenInUse.request();
    if (Platform.isAndroid) {
      // Android 13+: scanning also needs NEARBY_WIFI_DEVICES (no-op below 13).
      await Permission.nearbyWifiDevices.request();
    }
    locationGranted = st.isGranted;
    await refreshNetwork();
    await _refreshScanThenDiagnose();
    return locationGranted;
  }

  Future<void> refreshNetwork() async {
    if (frozen) return;
    network = await _net.current();
    notifyListeners();
  }

  Future<void> scanNearby() async {
    if (frozen) return;
    if (scan.status != ScanStatus.ok) {
      scan = const ScanOutcome(ScanStatus.loading);
      notifyListeners();
    }
    scan = await _scan.scan();
    scannedAt = DateTime.now();
    notifyListeners();
  }

  Future<DiagReport> runDiagnostics() async {
    if (frozen && diag != null) return diag!;
    if (diagRunning && diag != null) return diag!;
    diagRunning = true;
    notifyListeners();
    try {
      network ??= await _net.current();
      diag = await _diag.run(
        gatewayIp: network?.gatewayIp,
        connected: connected,
        nearby: scan.networks,
        loss: monitor.lossLastHour(),
      );
    } finally {
      diagRunning = false;
      notifyListeners();
    }
    return diag!;
  }

  Future<void> addRecord(TestRecord r) async {
    await _history.add(r);
    history = await _history.load();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await _history.clear();
    history = const [];
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('tayf_theme', m.index);
  }
}
