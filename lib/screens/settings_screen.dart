import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/app_state.dart';
import '../theme/np_colors.dart';
import '../theme/np_theme.dart';
import '../theme/tokens.dart';
import '../widgets/np_widgets.dart';

const appVersion = '1.0.0';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final c = context.np;
        final mobile = Platform.isAndroid || Platform.isIOS;
        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Sp.xl, Sp.lg, Sp.xl, Sp.x2),
            children: [
              const ScreenHeader('الإعدادات'),
              const SizedBox(height: Sp.lg),
              _Tile(
                icon: 'settings',
                title: 'المظهر',
                subtitle: 'فاتح أو داكن أو حسب النظام',
                trailing: SegmentedControl(
                  labels: const ['النظام', 'فاتح', 'داكن'],
                  selected: s.themeMode.index,
                  onChanged: (i) => s.setTheme(ThemeMode.values[i]),
                ),
                stacked: true,
              ),
              if (mobile) ...[
                const SizedBox(height: Sp.md),
                _Tile(
                  icon: 'wifi',
                  title: 'إذن الموقع',
                  subtitle: s.locationGranted
                      ? 'ممنوح — نقرأ اسم الشبكة والشبكات القريبة'
                      : 'غير ممنوح — اسم الشبكة والشبكات القريبة غير متاحة',
                  trailing: s.locationGranted
                      ? NpButton.secondary('الإعدادات', onPressed: openAppSettings)
                      : NpButton('منح', onPressed: () => s.requestLocation()),
                ),
              ],
              const SizedBox(height: Sp.md),
              _Tile(
                icon: 'history',
                title: 'سجل الاختبارات',
                subtitle: s.history.isEmpty ? 'لا توجد اختبارات محفوظة' : '${s.history.length} اختبار محفوظ على جهازك',
                trailing: NpButton.secondary(
                  'مسح',
                  onPressed: s.history.isEmpty
                      ? null
                      : () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('مسح السجل؟'),
                              content: const Text('ستُحذف كل نتائج اختبارات السرعة المحفوظة. لا يمكن التراجع.'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text('مسح', style: TextStyle(color: c.poorText)),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) await s.clearHistory();
                        },
                ),
              ),
              const SizedBox(height: Sp.md),
              const _Tile(
                icon: 'shield',
                title: 'الخصوصية',
                subtitle: 'كل القياسات والسجل تبقى على جهازك. لا حسابات، لا إعلانات، ولا نرسل بياناتك لأي جهة. '
                    'اختبار السرعة يتصل بخوادم Cloudflare العامة فقط لقياس السرعة.',
                stacked: true,
              ),
              const SizedBox(height: Sp.md),
              const _Tile(
                icon: 'info',
                title: 'عن التطبيق',
                subtitle: 'طيف · Tayf — الإصدار $appVersion\nمراقبة هادئة للـ Wi‑Fi: الحكم أولاً، ثم الأرقام.',
              ),
              const SizedBox(height: Sp.x2),
              Center(child: Text('تصميم وتنفيذ · سجّاد أحمد', style: T.bodyS(c.textTertiary))),
            ],
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final String icon, title, subtitle;
  final Widget? trailing;
  final bool stacked; // put trailing on its own line
  const _Tile({required this.icon, required this.title, required this.subtitle, this.trailing, this.stacked = false});
  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: T.labelM(c.textPrimary)),
      const SizedBox(height: 2),
      Text(subtitle, style: T.bodyS(c.textTertiary)),
    ]);
    return NpCard(
      elevated: false,
      padding: const EdgeInsets.all(Sp.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(icon, bg: c.bgSubtle, fg: c.textSecondary),
          const SizedBox(width: Sp.md),
          Expanded(child: text),
          if (trailing != null && !stacked) ...[const SizedBox(width: Sp.md), trailing!],
        ]),
        if (trailing != null && stacked) ...[
          const SizedBox(height: Sp.md),
          Align(alignment: AlignmentDirectional.centerStart, child: trailing!),
        ],
      ]),
    );
  }
}
