import 'package:flutter/material.dart';
import '../models/level.dart';
import '../services/app_state.dart';
import '../services/password_strength.dart';
import '../services/wifi_scan_service.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../util/ar_format.dart';
import '../widgets/cards.dart';
import '../widgets/np_widgets.dart';

/// Password security for the user's OWN network. The OS never gives apps the
/// saved Wi‑Fi password, so the user types it; it's evaluated on-device only,
/// never stored or sent.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final _ctrl = TextEditingController();
  bool _obscure = true;
  PasswordResult? _r;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return Scaffold(
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final c = context.np;
          final ssid = s.network?.ssid;
          final connected = s.connected;
          final crowders = <NearbyNetwork>[];
          if (connected != null) {
            final is24 = connected.frequency < 3000;
            crowders.addAll(s.scan.networks.where((n) =>
                n.ssid != connected.ssid &&
                (is24 ? n.frequency < 3000 && (n.channel - connected.channel).abs() < 5 : n.channel == connected.channel)));
          }
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Sp.xl, Sp.lg, Sp.xl, Sp.x2),
              children: [
                ScreenHeader(
                  'أمان الشبكة',
                  subtitle: [
                    if (ssid != null) ssid,
                    if (s.scannedAt != null) 'آخر فحص ${ArFormat.ago(s.scannedAt!)}',
                  ].join(' · '),
                  back: true,
                ),
                const SizedBox(height: Sp.lg),
                NpCard(
                  radius: Rad.xl,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('افحص قوة رمز شبكتك', style: T.titleS(c.textPrimary)),
                    const SizedBox(height: Sp.xs),
                    Text('اكتب رمز شبكتك لنقيس مدى سهولة تخمينه. الفحص يتم على جهازك فقط — لا يُحفظ ولا يُرسل.',
                        style: T.bodyS(c.textSecondary)),
                    const SizedBox(height: Sp.lg),
                    TextField(
                      controller: _ctrl,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      textDirection: TextDirection.ltr,
                      style: T.metricS(c.textPrimary),
                      onChanged: (v) => setState(() => _r = v.isEmpty ? null : PasswordStrength.evaluate(v)),
                      decoration: InputDecoration(
                        hintText: 'رمز الشبكة',
                        hintStyle: T.bodyM(c.textTertiary),
                        filled: true,
                        fillColor: c.bgSurface,
                        prefixIcon: IconButton(
                          tooltip: _obscure ? 'إظهار' : 'إخفاء',
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: c.textTertiary),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(Rad.md), borderSide: BorderSide(color: c.borderStrong)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(Rad.md), borderSide: BorderSide(color: c.borderStrong)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(Rad.md), borderSide: BorderSide(color: c.accent, width: 1.5)),
                      ),
                    ),
                  ]),
                ),
                if (_r != null) ...[
                  const SizedBox(height: Sp.lg),
                  _PasswordCard(result: _r!, security: connected?.security, gateway: s.network?.gatewayIp),
                ],
                if (crowders.isNotEmpty) ...[
                  const SizedBox(height: Sp.lg),
                  const SectionTitle('شبكات قد تزاحمك'),
                  const SizedBox(height: Sp.lg),
                  for (final n in crowders.take(4)) ...[
                    NearbyNetworkRow(n, crowd: channelCrowd(n, s.scan.networks)),
                    const SizedBox(height: Sp.lg),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PasswordCard extends StatelessWidget {
  final PasswordResult result;
  final String? security; // WPA3 / WPA2 / WPA / WEP / OPEN from the scan
  final String? gateway;
  const _PasswordCard({required this.result, this.security, this.gateway});

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final r = result;
    final (Level level, String title, String sub) = switch (r.strength) {
      Strength.factoryDefault => (Level.poor, 'رمز افتراضي معروف', 'يشبه رموز المصنع المنشورة — غيّره فوراً'),
      Strength.veryWeak => (Level.poor, 'رمزك ضعيف جداً', 'يمكن تخمينه في وقت قصير جداً'),
      Strength.weak => (Level.fair, 'رمزك ضعيف', 'يمكن تخمينه بسرعة'),
      Strength.strong => (Level.good, 'رمزك قوي', 'صعب التخمين — أحسنت'),
    };
    final p = level.palette(context);

    final checks = [
      ...r.checks,
      if (security != null)
        Check(security == 'WPA3' || security == 'WPA2',
            security == 'OPEN' ? 'الشبكة مفتوحة بلا تشفير' : 'التشفير $security${security == 'WPA' || security == 'WEP' ? ' — قديم وضعيف' : ''}'),
    ];

    return NpCard(
      radius: Rad.xl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge('shield', bg: p.surface, fg: p.text, size: 44, iconSize: 22, radius: 14),
          const SizedBox(width: Sp.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('قوة رمز الشبكة', style: T.overline(c.textTertiary)),
              const SizedBox(height: 3),
              Text(title, style: T.titleS(c.textPrimary)),
              Text(sub, style: T.bodyS(p.text)),
            ]),
          ),
        ]),
        const SizedBox(height: Sp.lg),
        StrengthMeter(filled: r.meter, color: p.solid),
        const SizedBox(height: Sp.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.sm),
          decoration: BoxDecoration(color: c.bgSubtle, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Text('زمن التخمين المتوقع:', style: T.labelS(c.textTertiary)),
            const SizedBox(width: Sp.sm),
            Text(r.timeToGuess, style: T.metricS(p.text)),
          ]),
        ),
        const SizedBox(height: Sp.lg),
        for (final ch in checks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              NpIcon(ch.pass ? 'check' : 'alert', size: 18, color: ch.pass ? c.goodText : (level == Level.poor ? c.poorText : c.fairText)),
              const SizedBox(width: 10),
              Expanded(child: Text(ch.label, style: T.bodyM(c.textPrimary))),
            ]),
          ),
        if (r.strength != Strength.strong) ...[
          const SizedBox(height: Sp.lg),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(Rad.lg)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('اجعله 12 حرفاً على الأقل، واخلط رموزاً وأحرفاً كبيرة وصغيرة، وتجنّب الكلمات المعروفة.',
                  style: T.bodyS(c.textPrimary)),
              const SizedBox(height: Sp.md),
              Row(children: [
                NpButton.secondary('كيف أغيّره؟', onPressed: () => showStepsSheet(context, 'تغيير رمز الشبكة', [
                      'افتح المتصفح واكتب عنوان الراوتر: ${gateway ?? '192.168.1.1'}',
                      'سجّل الدخول ببيانات المدير (غالباً مطبوعة أسفل الراوتر).',
                      'اذهب إلى إعدادات الشبكة اللاسلكية (Wireless / WLAN) ثم الأمان (Security).',
                      'اختر التشفير WPA2 أو WPA3، واكتب رمزاً جديداً من 12 حرفاً أو أكثر.',
                      'احفظ، ثم أعد توصيل أجهزتك بالرمز الجديد.',
                    ])),
                const Spacer(),
                const CapabilityTag(inApp: false),
              ]),
            ]),
          ),
        ],
      ]),
    );
  }
}
