import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/app_state.dart';
import '../services/wifi_scan_service.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../util/ar_format.dart';
import '../widgets/cards.dart';
import '../widgets/np_widgets.dart';
import 'security_screen.dart';

/// Nearby networks — signal shown as a word first, dBm second.
/// Android only; iOS does not allow apps to list nearby networks.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key});
  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  @override
  void initState() {
    super.initState();
    AppState.I.scanNearby();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return Scaffold(
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final c = context.np;
          final scan = s.scan;
          final ssid = s.network?.ssid;
          final others = scan.networks.where((n) => n.ssid != ssid).toList();

          String subtitle;
          switch (scan.status) {
            case ScanStatus.loading:
              subtitle = 'نبحث عن الشبكات حولك…';
            case ScanStatus.ok:
              subtitle = '${ArFormat.networks(scan.networks.length)} حولك · مرتّبة حسب القوة';
            default:
              subtitle = 'قوة الإشارة بالكلمة لا بالرقم';
          }

          return SafeArea(
            child: RefreshIndicator(
              onRefresh: s.scanNearby,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Sp.xl, Sp.lg, Sp.xl, Sp.x2),
                children: [
                  ScreenHeader('الشبكات القريبة', subtitle: subtitle, back: true),
                  const SizedBox(height: Sp.lg),
                  if (ssid != null) ...[
                    ConnectedNetworkRow(
                      ssid: ssid,
                      info: s.connected,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SecurityScreen())),
                    ),
                    const SizedBox(height: Sp.lg),
                  ],
                  ..._body(context, s, others),
                  if (scan.status == ScanStatus.ok)
                    Padding(
                      padding: const EdgeInsets.only(top: Sp.sm),
                      child: Text('اسحب للأسفل للتحديث. يحدّ Android عدد مرات المسح إلى 4 كل دقيقتين.',
                          textAlign: TextAlign.center, style: T.bodyS(c.textTertiary)),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _body(BuildContext context, AppState s, List<NearbyNetwork> others) {
    switch (s.scan.status) {
      case ScanStatus.loading:
        return const [Padding(padding: EdgeInsets.all(Sp.x3), child: Center(child: CircularProgressIndicator()))];
      case ScanStatus.unsupported:
        return const [
          NoticeCard(
            icon: 'info',
            title: 'غير مدعوم على هذا الجهاز',
            body: 'نظام iOS لا يسمح للتطبيقات بسرد الشبكات القريبة. هذه الميزة تعمل على Android.',
          ),
        ];
      case ScanStatus.needsPermission:
        return [
          NoticeCard(
            icon: 'wifi',
            title: 'نحتاج إذن الموقع',
            body: 'يشترط Android إذن الموقع لمسح شبكات Wi‑Fi القريبة. لا نتتبّع موقعك ولا نرسل أي بيانات.',
            actionLabel: 'منح الإذن',
            onAction: () => s.requestLocation(),
          ),
        ];
      case ScanStatus.locationOff:
        return [
          NoticeCard(
            icon: 'info',
            title: 'خدمة الموقع متوقفة',
            body: 'شغّل الموقع من الإعدادات السريعة، ثم اسحب للتحديث. يتطلب Android ذلك لمسح الشبكات.',
            actionLabel: 'فتح الإعدادات',
            onAction: () => openAppSettings(),
          ),
        ];
      case ScanStatus.failed:
        return [
          NoticeCard(
            icon: 'alert',
            title: 'تعذّر المسح',
            body: 'لم نتمكن من مسح الشبكات الآن. تأكد أن Wi‑Fi مفعّل ثم أعد المحاولة.',
            actionLabel: 'أعد المحاولة',
            onAction: s.scanNearby,
          ),
        ];
      case ScanStatus.ok:
        if (others.isEmpty) {
          return [
            Padding(
              padding: const EdgeInsets.all(Sp.x2),
              child: Text('لا توجد شبكات أخرى قريبة.', textAlign: TextAlign.center, style: T.bodyM(context.np.textSecondary)),
            ),
          ];
        }
        return [
          const SectionTitle('شبكات أخرى'),
          const SizedBox(height: Sp.lg),
          for (final n in others) ...[
            NearbyNetworkRow(n, crowd: channelCrowd(n, s.scan.networks)),
            const SizedBox(height: Sp.lg),
          ],
        ];
    }
  }
}
