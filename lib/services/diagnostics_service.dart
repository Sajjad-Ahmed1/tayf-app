import 'dart:io';
import 'package:http/http.dart' as http;
import 'monitor_service.dart';
import 'wifi_scan_service.dart';

enum Severity { critical, warning, info, ok }

/// Who carries out the fix — the design's "capability tag" honesty marker.
enum Capability { inApp, manual }

enum InsightAction { retest, steps }

/// Diagnosis card content: likely cause → evidence → one next step.
class Insight {
  final Severity severity;
  final String title;
  final String body;
  final String evidence;
  final Capability capability;
  final InsightAction action;
  final String actionLabel;
  final List<String> steps;
  final Map<String, String> details; // "technical details", collapsed by default
  const Insight({
    required this.severity,
    required this.title,
    required this.body,
    required this.evidence,
    required this.capability,
    required this.action,
    required this.actionLabel,
    this.steps = const [],
    this.details = const {},
  });
}

class DiagReport {
  final DateTime at;
  final bool gatewayKnown;
  final int gatewayMs; // -1 = no reply
  final bool dnsOk;
  final bool internetOk;
  final int internetMs; // TCP to 1.1.1.1
  final int? rssi;
  final int? channel;
  final int crowd;
  final double? loss;
  final List<Insight> insights; // most severe first; never empty
  const DiagReport(this.at, this.gatewayKnown, this.gatewayMs, this.dnsOk, this.internetOk, this.internetMs,
      this.rssi, this.channel, this.crowd, this.loss, this.insights);

  bool get hasProblems => insights.any((i) => i.severity != Severity.ok);
  int get problemCount => insights.where((i) => i.severity != Severity.ok).length;
}

/// Real connectivity diagnostics using raw sockets + HTTP, plus Wi‑Fi scan data.
class DiagnosticsService {
  Future<bool> dnsResolves(String host) async {
    try {
      final r = await InternetAddress.lookup(host).timeout(const Duration(seconds: 4));
      return r.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> internetReachable() async {
    try {
      final r = await http
          .get(Uri.parse('https://connectivitycheck.gstatic.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      return r.statusCode == 204 || r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Routers usually answer on 80 (admin page) or 53 (DNS); try both.
  Future<int> gatewayPing(String ip) async {
    for (final port in [80, 53, 443]) {
      final ms = await MonitorService.probe(host: ip, port: port);
      if (ms >= 0) return ms;
    }
    return -1;
  }

  Future<DiagReport> run({
    String? gatewayIp,
    NearbyNetwork? connected,
    List<NearbyNetwork> nearby = const [],
    double? loss,
  }) async {
    final results = await Future.wait([
      gatewayIp == null ? Future.value(-1) : gatewayPing(gatewayIp),
      dnsResolves('cloudflare.com').then((v) => v ? 1 : 0),
      internetReachable().then((v) => v ? 1 : 0),
      MonitorService.probe(),
    ]);
    final gwMs = results[0];
    final dns = results[1] == 1;
    final net = results[2] == 1 || results[3] >= 0;
    final netMs = results[3];
    final gwKnown = gatewayIp != null;
    final rssi = connected?.rssi;
    final crowd = connected == null ? 0 : channelCrowd(connected, nearby);

    String fmtMs(int v) => v < 0 ? 'no reply' : '$v ms';
    final details = <String, String>{
      'gateway': gwKnown ? '$gatewayIp · ${fmtMs(gwMs)}' : 'unknown',
      'DNS': dns ? 'ok' : 'no reply',
      'internet': net ? 'ok · ${fmtMs(netMs)}' : 'no reply',
      if (rssi != null) 'RSSI': '$rssi dBm',
      if (connected != null) 'channel': '${connected.band} · CH ${connected.channel}',
      if (loss != null) 'loss (1h)': '${(loss * 100).toStringAsFixed(1)}%',
    };

    final out = <Insight>[];

    if (!net && gwKnown && gwMs >= 0) {
      out.add(Insight(
        severity: Severity.critical,
        title: 'الإنترنت منقطع من جهة المزوّد',
        body: 'الراوتر يعمل ومتصل بجهازك، لكنه لا يصل إلى الإنترنت. المشكلة غالباً خارج منزلك.',
        evidence: 'gateway ${fmtMs(gwMs)} · ${dns ? 'internet no reply' : 'DNS no reply'}',
        capability: Capability.inApp,
        action: InsightAction.retest,
        actionLabel: 'أعد الفحص',
        details: details,
      ));
    } else if (!net && gwKnown && gwMs < 0) {
      out.add(Insight(
        severity: Severity.critical,
        title: 'لا يمكن الوصول إلى الراوتر',
        body: 'جهازك متصل بالشبكة لكن الراوتر لا يستجيب. غالباً يحتاج الراوتر إلى إعادة تشغيل.',
        evidence: 'gateway no reply · internet no reply',
        capability: Capability.manual,
        action: InsightAction.steps,
        actionLabel: 'كيف أصلحها؟',
        steps: const [
          'افصل الراوتر من الكهرباء وانتظر 30 ثانية ثم أعد توصيله.',
          'انتظر دقيقتين حتى تثبت أضواء الراوتر.',
          'تأكد أن سلك الإنترنت مثبّت جيداً في منفذ WAN.',
          'إن استمرت المشكلة، اتصل بمزوّد الخدمة.',
        ],
        details: details,
      ));
    } else if (!net) {
      out.add(Insight(
        severity: Severity.critical,
        title: 'لا يوجد اتصال بالإنترنت',
        body: 'لم نتمكن من الوصول إلى الإنترنت. تأكد أنك متصل بشبكة Wi‑Fi أو بيانات الهاتف.',
        evidence: 'internet no reply',
        capability: Capability.inApp,
        action: InsightAction.retest,
        actionLabel: 'أعد الفحص',
        details: details,
      ));
    } else if (!dns) {
      out.add(Insight(
        severity: Severity.warning,
        title: 'خادم DNS لا يستجيب جيداً',
        body: 'الإنترنت يصل، لكن ترجمة أسماء المواقع تفشل أحياناً، فتبدو بعض المواقع وكأنها لا تفتح.',
        evidence: 'DNS no reply · internet ${fmtMs(netMs)}',
        capability: Capability.manual,
        action: InsightAction.steps,
        actionLabel: 'كيف أحسّنها؟',
        steps: const [
          'افتح صفحة إعدادات الراوتر (عادةً 192.168.1.1).',
          'غيّر خادم DNS إلى 1.1.1.1 و 8.8.8.8.',
          'احفظ الإعدادات وأعد تشغيل الراوتر.',
        ],
        details: details,
      ));
    }

    if (rssi != null && rssi < -70) {
      out.add(Insight(
        severity: Severity.warning,
        title: 'الإشارة ضعيفة في مكانك الحالي',
        body: 'جهازك بعيد عن الراوتر أو تفصله جدران سميكة، وهذا يفسّر أي بطء تلاحظه.',
        evidence: 'RSSI $rssi dBm${loss != null ? ' · loss ${(loss * 100).toStringAsFixed(1)}%' : ''}',
        capability: Capability.manual,
        action: InsightAction.steps,
        actionLabel: 'كيف أحسّنها؟',
        steps: const [
          'اقترب من الراوتر أو قلّل الجدران بينكما.',
          'ضع الراوتر في مكان مرتفع ومفتوح وسط المنزل.',
          'أبعده عن الميكروويف والمرايا والأجهزة المعدنية.',
          'للمساحات الكبيرة، فكّر في موسّع شبكة أو نظام Mesh.',
        ],
        details: details,
      ));
    }

    if (net && netMs > 120) {
      out.add(Insight(
        severity: Severity.warning,
        title: 'زمن الاستجابة مرتفع',
        body: 'الصفحات تبدأ بالتحميل ببطء وقد تتأخر الألعاب والمكالمات. غالباً بسبب ضغط على الشبكة.',
        evidence: 'latency $netMs ms',
        capability: Capability.manual,
        action: InsightAction.steps,
        actionLabel: 'كيف أحسّنها؟',
        steps: const [
          'أوقف التنزيلات والتحديثات الكبيرة على الأجهزة الأخرى.',
          'أعد تشغيل الراوتر لتفريغ الضغط.',
          'إن تكرر الأمر في أوقات الذروة، فالمشكلة غالباً من المزوّد.',
        ],
        details: details,
      ));
    }

    if (connected != null && crowd >= 4) {
      out.add(Insight(
        severity: Severity.info,
        title: 'القناة مزدحمة بشبكات الجيران',
        body: '$crowd شبكة قريبة تستخدم قناة متداخلة مع شبكتك. تغيير القناة من إعدادات الراوتر قد يحسّن الثبات.',
        evidence: 'CH ${connected.channel} · $crowd overlapping SSIDs',
        capability: Capability.manual,
        action: InsightAction.steps,
        actionLabel: 'اعرض الخطوات',
        steps: [
          'افتح صفحة إعدادات الراوتر${gatewayIp != null ? ' ($gatewayIp)' : ''}.',
          'من إعدادات الشبكة اللاسلكية اختر قناة أقل ازدحاماً (1 أو 6 أو 11 في 2.4 GHz).',
          'إن كان الراوتر يدعم 5 GHz فاتصل بها — أقل ازدحاماً بكثير.',
        ],
        details: details,
      ));
    }

    if (out.isEmpty) {
      out.add(Insight(
        severity: Severity.ok,
        title: 'لا مشاكل تُذكر',
        body: 'الراوتر والإنترنت وخدمة DNS تعمل كما ينبغي.',
        evidence: [
          if (gwKnown) 'gateway ${fmtMs(gwMs)}',
          'internet ${fmtMs(netMs)}',
          if (rssi != null) 'RSSI $rssi dBm',
        ].join(' · '),
        capability: Capability.inApp,
        action: InsightAction.retest,
        actionLabel: 'أعد الفحص',
        details: details,
      ));
    }

    return DiagReport(DateTime.now(), gwKnown, gwMs, dns, net, netMs, rssi, connected?.channel, crowd, loss, out);
  }
}
