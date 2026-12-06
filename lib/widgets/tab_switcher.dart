import 'package:flutter/widgets.dart';

class Tabs {
  static const home = 0, speed = 1, diagnostics = 2, history = 3, settings = 4;
}

/// Lets any screen switch tabs (e.g. Home → "اختبر السرعة").
class TabSwitcher extends InheritedWidget {
  final void Function(int index) go;
  const TabSwitcher({super.key, required this.go, required super.child});
  static void of(BuildContext context, int index) =>
      context.dependOnInheritedWidgetOfExactType<TabSwitcher>()?.go(index);
  @override
  bool updateShouldNotify(TabSwitcher old) => false;
}
