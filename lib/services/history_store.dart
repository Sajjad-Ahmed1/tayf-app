import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/level.dart';

class TestRecord {
  final DateTime at;
  final double downloadMbps;
  final double uploadMbps;
  final int latencyMs;
  final String ssid;
  const TestRecord(this.at, this.downloadMbps, this.uploadMbps, this.latencyMs, this.ssid);

  int get score => Scoring.score(downloadMbps, uploadMbps, latencyMs);
  Level get level => Scoring.levelFor(score);

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'd': downloadMbps,
        'u': uploadMbps,
        'l': latencyMs,
        's': ssid,
      };

  factory TestRecord.fromJson(Map<String, dynamic> j) => TestRecord(
        DateTime.parse(j['at'] as String),
        (j['d'] as num).toDouble(),
        (j['u'] as num).toDouble(),
        (j['l'] as num).toInt(),
        j['s'] as String? ?? '',
      );
}

/// Local-only history of speed tests (newest first). Nothing leaves the device.
class HistoryStore {
  static const _key = 'tayf_history';
  static const _max = 500;

  Future<List<TestRecord>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(_key) ?? [];
    final out = <TestRecord>[];
    for (final e in raw) {
      try {
        out.add(TestRecord.fromJson(jsonDecode(e) as Map<String, dynamic>));
      } catch (_) {/* skip corrupt entry */}
    }
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  Future<void> add(TestRecord r) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(_key) ?? [];
    raw.add(jsonEncode(r.toJson()));
    // Keep the most recent entries (they're appended in time order).
    final trimmed = raw.length > _max ? raw.sublist(raw.length - _max) : raw;
    await p.setStringList(_key, trimmed);
  }

  Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}
