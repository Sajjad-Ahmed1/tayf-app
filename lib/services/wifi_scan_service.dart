import 'dart:io';
import 'package:wifi_scan/wifi_scan.dart';
import '../models/level.dart';

class NearbyNetwork {
  final String ssid;
  final String bssid;
  final int rssi; // dBm
  final int frequency; // MHz
  final String capabilities;
  const NearbyNetwork(this.ssid, this.bssid, this.rssi, this.frequency, this.capabilities);

  int get channel {
    final f = frequency;
    if (f == 2484) return 14;
    if (f >= 2412 && f <= 2472) return (f - 2407) ~/ 5;
    if (f >= 5000 && f <= 5895) return (f - 5000) ~/ 5;
    if (f >= 5955 && f <= 7115) return (f - 5950) ~/ 5; // 6 GHz
    return 0;
  }

  String get band {
    if (frequency >= 5925) return '6 GHz';
    if (frequency >= 4900) return '5 GHz';
    return '2.4 GHz';
  }

  bool get secured => security != 'OPEN';

  /// Best security scheme advertised by the access point.
  String get security {
    final c = capabilities.toUpperCase();
    if (c.contains('SAE') || c.contains('WPA3')) return 'WPA3';
    if (c.contains('WPA2') || c.contains('RSN')) return 'WPA2';
    if (c.contains('WPA')) return 'WPA';
    if (c.contains('WEP')) return 'WEP';
    return 'OPEN';
  }

  int get bars => Scoring.bars(rssi);
  Level get level => Scoring.signalLevel(rssi);
  String get quality => Scoring.signalWord(rssi);
}

enum ScanStatus { loading, ok, unsupported, needsPermission, locationOff, failed }

class ScanOutcome {
  final ScanStatus status;
  final List<NearbyNetwork> networks;
  const ScanOutcome(this.status, [this.networks = const []]);
}

/// Nearby Wi‑Fi scanning. Android only — Apple does not let iOS apps list
/// nearby networks, so iOS always reports [ScanStatus.unsupported].
class WifiScanService {
  Future<ScanOutcome> scan() async {
    if (!Platform.isAndroid) return const ScanOutcome(ScanStatus.unsupported);
    try {
      final canStart = await WiFiScan.instance.canStartScan(askPermissions: false);
      final mapped = _map(canStart);
      if (mapped != null && canStart != CanStartScan.yes) {
        // Starting may be throttled by Android (4 scans / 2 min) — cached results
        // are still fine, so only bail out on permission / service problems.
        if (mapped != ScanStatus.failed) return ScanOutcome(mapped);
      }
      if (canStart == CanStartScan.yes) await WiFiScan.instance.startScan();
      final canGet = await WiFiScan.instance.canGetScannedResults(askPermissions: false);
      switch (canGet) {
        case CanGetScannedResults.yes:
          break;
        case CanGetScannedResults.notSupported:
          return const ScanOutcome(ScanStatus.unsupported);
        case CanGetScannedResults.noLocationServiceDisabled:
          return const ScanOutcome(ScanStatus.locationOff);
        default:
          return const ScanOutcome(ScanStatus.needsPermission);
      }
      final results = await WiFiScan.instance.getScannedResults();
      // One row per SSID: keep the strongest access point.
      final best = <String, NearbyNetwork>{};
      for (final e in results) {
        if (e.ssid.isEmpty) continue;
        final n = NearbyNetwork(e.ssid, e.bssid, e.level, e.frequency, e.capabilities);
        final prev = best[e.ssid];
        if (prev == null || n.rssi > prev.rssi) best[e.ssid] = n;
      }
      final list = best.values.toList()..sort((a, b) => b.rssi.compareTo(a.rssi));
      return ScanOutcome(ScanStatus.ok, list);
    } catch (_) {
      return const ScanOutcome(ScanStatus.failed);
    }
  }

  ScanStatus? _map(CanStartScan c) {
    switch (c) {
      case CanStartScan.yes:
        return ScanStatus.ok;
      case CanStartScan.notSupported:
        return ScanStatus.unsupported;
      case CanStartScan.noLocationServiceDisabled:
        return ScanStatus.locationOff;
      case CanStartScan.noLocationPermissionRequired:
      case CanStartScan.noLocationPermissionDenied:
      case CanStartScan.noLocationPermissionUpgradeAccuracy:
        return ScanStatus.needsPermission;
      case CanStartScan.failed:
        return ScanStatus.failed;
    }
  }
}

/// Number of *other* networks sharing (or, on 2.4 GHz, overlapping) a channel.
int channelCrowd(NearbyNetwork target, List<NearbyNetwork> all) {
  if (target.channel == 0) return 0;
  final is24 = target.frequency < 3000;
  return all.where((n) {
    if (n.ssid == target.ssid) return false;
    if (is24) return n.frequency < 3000 && (n.channel - target.channel).abs() < 5;
    return n.channel == target.channel;
  }).length;
}
