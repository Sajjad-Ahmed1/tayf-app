import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/diagnostics_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/speed_test_screen.dart';
import 'services/app_state.dart';
import 'theme/np_colors.dart';
import 'theme/np_theme.dart';
import 'widgets/np_widgets.dart';
import 'widgets/tab_switcher.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Fonts are bundled in assets/google_fonts — never download at runtime
  // (works offline on first launch, no request to Google).
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    for (final f in ['ReadexPro', 'GeistMono']) {
      yield LicenseEntryWithLineBreaks(
          ['google_fonts'], await rootBundle.loadString('assets/licenses/OFL-$f.txt'));
    }
  });
  runApp(const TayfApp());
  AppState.I.start();
}

class TayfApp extends StatelessWidget {
  const TayfApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) => MaterialApp(
        title: 'طيف',
        debugShowCheckedModeBanner: false,
        theme: NpTheme.light(),
        darkTheme: NpTheme.dark(),
        themeMode: AppState.I.themeMode,
        // Arabic-first: locale drives RTL and Arabic Material strings.
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const HomeShell(),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;
  static const _pages = [
    HomeScreen(),
    SpeedTestScreen(),
    DiagnosticsScreen(),
    HistoryScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: c.bgSurfaceRaised,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
      child: TabSwitcher(
        go: (v) => setState(() => _i = v),
        child: Scaffold(
          body: IndexedStack(index: _i, children: _pages),
          bottomNavigationBar: _TabBar(index: _i, onTap: (v) => setState(() => _i = v)),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _TabBar({required this.index, required this.onTap});

  static const _items = [
    ('home', 'الرئيسية'),
    ('speed', 'السرعة'),
    ('pulse', 'التشخيص'),
    ('history', 'السجل'),
    ('settings', 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.np;
    return Container(
      decoration: BoxDecoration(
        color: c.bgSurfaceRaised,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    label: _items[i].$2,
                    child: InkResponse(
                      onTap: () => onTap(i),
                      radius: 36,
                      child: SizedBox(
                        height: 56,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 52,
                            height: 30,
                            decoration: BoxDecoration(
                              color: i == index ? c.accentSubtle : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: NpIcon(_items[i].$1, size: 22, color: i == index ? c.textAccent : c.textTertiary),
                          ),
                          const SizedBox(height: 4),
                          ExcludeSemantics(
                            child: Text(_items[i].$2,
                                maxLines: 1,
                                style: T.labelS(i == index ? c.textAccent : c.textTertiary)),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
