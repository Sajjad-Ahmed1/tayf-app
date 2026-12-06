import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/level.dart';

/// One reachability probe.
class ProbeSample {
  final DateTime at;
  final int latencyMs; // -1 = failed
  const ProbeSample(this.at, this.latencyMs);
  bool get ok => latencyMs >= 0;
  Map<String, dynamic> toJson() => {'t': at.millisecondsSinceEpoch, 'l': latencyMs};
  factory ProbeSample.fromJson(Map<String, dynamic> j) =>
      ProbeSample(DateTime.fromMillisecondsSinceEpoch(j['t'] as int), j['l'] as int);
}

/// Aggregate for one clock hour.
class HourBucket {
  final DateTime hour;
  int ok, total;
  HourBucket(this.hour, this.ok, this.total);
  double get ratio => total == 0 ? 0 : ok / total;
  Level get level {
    if (total == 0) return Level.unknown;
    if (ratio >= 0.98) return Level.good;
    if (ratio >= 0.9) return Level.fair;
    return Level.poor;
  }
}

/// Lightweight connectivity monitor: a TCP probe to 1.1.1.1:443 once a minute
/// while the app is in the foreground. Feeds the 24 h stability strip and the
/// evidence timeline. Only timing + success is stored — locally.
class MonitorService {
  static const _key = 'tayf_probes';
  static const _interval = Duration(minutes: 1);
  static const _keep = Duration(hours: 24);

  final List<ProbeSample> samples = [];
  Timer? _timer;
  void Function()? onChange;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return;
    try {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      samples
        ..clear()
        ..addAll(list.map(ProbeSample.fromJson));
      _prune();
    } catch (_) {}
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(samples.map((s) => s.toJson()).toList()));
  }

  void _prune() {
    final cutoff = DateTime.now().subtract(_keep);
    samples.removeWhere((s) => s.at.isBefore(cutoff));
  }

  static Future<int> probe({String host = '1.1.1.1', int port = 443}) async {
    final sw = Stopwatch()..start();
    try {
      final s = await Socket.connect(host, port, timeout: const Duration(seconds: 3));
      sw.stop();
      s.destroy();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return -1;
    }
  }

  Future<void> tick() async {
    final ms = await probe();
    samples.add(ProbeSample(DateTime.now(), ms));
    _prune();
    await _save();
    onChange?.call();
  }

  void start() {
    if (_timer != null) return;
    final last = samples.isEmpty ? null : samples.last.at;
    if (last == null || DateTime.now().difference(last) > const Duration(seconds: 50)) tick();
    _timer = Timer.periodic(_interval, (_) => tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// 24 buckets, oldest first, ending with the current hour.
  List<HourBucket> hours({DateTime? now}) {
    now ??= DateTime.now();
    final cur = DateTime(now.year, now.month, now.day, now.hour);
    final buckets = List.generate(24, (i) => HourBucket(cur.subtract(Duration(hours: 23 - i)), 0, 0));
    for (final s in samples) {
      final h = DateTime(s.at.year, s.at.month, s.at.day, s.at.hour);
      final idx = 23 - cur.difference(h).inHours;
      if (idx < 0 || idx > 23) continue;
      buckets[idx].total++;
      if (s.ok) buckets[idx].ok++;
    }
    return buckets;
  }

  /// Share of successful probes over the last 24 h; null with no data.
  double? stability() {
    if (samples.isEmpty) return null;
    return samples.where((s) => s.ok).length / samples.length;
  }

  /// Last [n] samples (oldest first).
  List<ProbeSample> recent([int n = 60]) =>
      samples.length <= n ? List.of(samples) : samples.sublist(samples.length - n);

  /// Loss share over the last hour; null with no data.
  double? lossLastHour() {
    final cutoff = DateTime.now().subtract(const Duration(hours: 1));
    final r = samples.where((s) => s.at.isAfter(cutoff)).toList();
    if (r.isEmpty) return null;
    return r.where((s) => !s.ok).length / r.length;
  }
}
