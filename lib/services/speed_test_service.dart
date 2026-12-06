import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

enum SpeedPhase { idle, latency, download, upload, done }

class SpeedResult {
  final double downloadMbps;
  final double uploadMbps;
  final int latencyMs;
  final int jitterMs;
  const SpeedResult(this.downloadMbps, this.uploadMbps, this.latencyMs, this.jitterMs);
}

/// Live progress pushed to the UI while a test runs.
class SpeedProgress {
  final SpeedPhase phase;
  final double liveMbps; // current phase's instantaneous speed
  final int latencyMs; // -1 until measured
  final double downloadMbps; // final download value once that phase ends, else 0
  final double secondsLeft; // whole-test estimate
  final List<double> trace; // download samples so far (for the waveform)
  const SpeedProgress(this.phase, this.liveMbps, this.latencyMs, this.downloadMbps, this.secondsLeft, this.trace);
}

class SpeedTestCancelled implements Exception {}

/// Real download/upload/latency measurement over HTTP against Cloudflare's
/// public speed-test endpoints. Time-bound (≈16 s total) and cancellable.
class SpeedTestService {
  static const _host = 'https://speed.cloudflare.com';
  static const _downDuration = Duration(seconds: 8);
  static const _upDuration = Duration(seconds: 6);
  static const _parallel = 3;

  bool _cancelled = false;
  final _clients = <http.Client>[];

  void cancel() {
    _cancelled = true;
    for (final c in _clients) {
      c.close();
    }
    _clients.clear();
  }

  http.Client _client() {
    final c = http.Client();
    _clients.add(c);
    return c;
  }

  void _check() {
    if (_cancelled) throw SpeedTestCancelled();
  }

  /// City of the Cloudflare edge serving the test (e.g. "Baghdad"), if available.
  Future<String?> serverCity() async {
    try {
      final r = await http.get(Uri.parse('$_host/meta')).timeout(const Duration(seconds: 4));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      return (j['city'] ?? j['colo'])?.toString();
    } catch (_) {
      return null;
    }
  }

  /// Median of several small requests on a kept-alive connection (first one
  /// includes the TLS handshake, so it's discarded). Returns (latency, jitter).
  Future<(int, int)> measureLatency({int tries = 7}) async {
    final client = _client();
    final samples = <int>[];
    for (var i = 0; i < tries; i++) {
      _check();
      final sw = Stopwatch()..start();
      try {
        await client.get(Uri.parse('$_host/__down?bytes=0')).timeout(const Duration(seconds: 4));
        sw.stop();
        if (i > 0) samples.add(sw.elapsedMilliseconds);
      } catch (_) {
        _check();
      }
    }
    if (samples.isEmpty) return (-1, 0);
    samples.sort();
    final median = samples[samples.length ~/ 2];
    var jitter = 0.0;
    for (var i = 1; i < samples.length; i++) {
      jitter += (samples[i] - samples[i - 1]).abs();
    }
    jitter = samples.length > 1 ? jitter / (samples.length - 1) : 0;
    return (median, jitter.round());
  }

  /// Runs the full test. [onProgress] fires several times per second.
  Future<SpeedResult> run({required void Function(SpeedProgress p) onProgress}) async {
    _cancelled = false;
    final totalSecs = 1.5 + _downDuration.inSeconds + _upDuration.inSeconds;
    final clock = Stopwatch()..start();
    double left() => max(0, totalSecs - clock.elapsedMilliseconds / 1000);
    final trace = <double>[];

    onProgress(SpeedProgress(SpeedPhase.latency, 0, -1, 0, left(), trace));
    final (latency, jitter) = await measureLatency();
    _check();

    // ---- Download: parallel streams, bytes counted over a fixed window ----
    var down = 0.0;
    {
      var bytes = 0;
      final sw = Stopwatch()..start();
      var lastBytes = 0, lastMs = 0;
      var warmBytes = 0, warmMs = 0;
      final done = Completer<void>();
      final ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
        final ms = sw.elapsedMilliseconds;
        final inst = ms > lastMs ? (bytes - lastBytes) * 8 / ((ms - lastMs) / 1000) / 1e6 : 0.0;
        lastBytes = bytes;
        lastMs = ms;
        if (ms >= 1000 && warmMs == 0) {
          warmBytes = bytes;
          warmMs = ms;
        }
        // Smooth the live number a little so it doesn't jitter.
        final live = trace.isEmpty ? inst : trace.last * 0.6 + inst * 0.4;
        trace.add(live);
        onProgress(SpeedProgress(SpeedPhase.download, live, latency, 0, left(), List.of(trace)));
        if (ms >= _downDuration.inMilliseconds && !done.isCompleted) done.complete();
      });

      Future<void> worker() async {
        final client = _client();
        while (!done.isCompleted && !_cancelled) {
          try {
            final resp = await client.send(http.Request('GET', Uri.parse('$_host/__down?bytes=50000000')));
            await for (final chunk in resp.stream) {
              bytes += chunk.length;
              if (done.isCompleted || _cancelled) break;
            }
          } catch (_) {
            if (done.isCompleted || _cancelled) break;
            await Future.delayed(const Duration(milliseconds: 200));
          }
        }
      }

      final workers = List.generate(_parallel, (_) => worker());
      await done.future;
      ticker.cancel();
      _check();
      // Steady-state average: ignore the first second (TCP slow start).
      final ms = sw.elapsedMilliseconds;
      final b = warmMs > 0 ? bytes - warmBytes : bytes;
      final secs = (warmMs > 0 ? ms - warmMs : ms) / 1000;
      down = secs > 0 ? b * 8 / secs / 1e6 : 0;
      for (final c in List.of(_clients)) {
        c.close();
      }
      _clients.clear();
      await Future.wait(workers).timeout(const Duration(seconds: 2), onTimeout: () => []);
    }
    _check();

    // ---- Upload: repeated 1 MB POSTs from parallel workers ----
    var up = 0.0;
    {
      final payload = Uint8List(1000 * 1000);
      var bytes = 0;
      final sw = Stopwatch()..start();
      var lastBytes = 0, lastMs = 0;
      double live = 0;
      final done = Completer<void>();
      final ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
        final ms = sw.elapsedMilliseconds;
        final inst = ms > lastMs ? (bytes - lastBytes) * 8 / ((ms - lastMs) / 1000) / 1e6 : 0.0;
        lastBytes = bytes;
        lastMs = ms;
        live = live * 0.6 + inst * 0.4;
        onProgress(SpeedProgress(SpeedPhase.upload, live, latency, down, left(), List.of(trace)));
        if (ms >= _upDuration.inMilliseconds && !done.isCompleted) done.complete();
      });

      Future<void> worker() async {
        final client = _client();
        while (!done.isCompleted && !_cancelled) {
          try {
            await client.post(Uri.parse('$_host/__up'), body: payload).timeout(const Duration(seconds: 10));
            if (!done.isCompleted) bytes += payload.length;
          } catch (_) {
            if (done.isCompleted || _cancelled) break;
            await Future.delayed(const Duration(milliseconds: 200));
          }
        }
      }

      final workers = List.generate(2, (_) => worker());
      await done.future;
      ticker.cancel();
      _check();
      final secs = sw.elapsedMilliseconds / 1000;
      up = secs > 0 ? bytes * 8 / secs / 1e6 : 0;
      for (final c in List.of(_clients)) {
        c.close();
      }
      _clients.clear();
      await Future.wait(workers).timeout(const Duration(seconds: 2), onTimeout: () => []);
    }

    final result = SpeedResult(down, up, latency, jitter);
    onProgress(SpeedProgress(SpeedPhase.done, down, latency, down, 0, trace));
    return result;
  }
}
