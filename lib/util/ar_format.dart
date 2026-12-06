/// Arabic (Iraqi/Levantine month names) date & time formatting, without intl.
class ArFormat {
  static const months = [
    'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
    'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
  ];
  // DateTime.weekday: 1 = Monday … 7 = Sunday
  static const weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

  /// Wraps a Latin token (SSID, "5 GHz", "WPA3") in a left-to-right isolate so
  /// the bidi algorithm doesn't reorder it inside an Arabic sentence.
  static String ltr(String s) => '${String.fromCharCode(0x2066)}$s${String.fromCharCode(0x2069)}';

  static String weekday(DateTime d) => weekdays[d.weekday - 1];
  static String dayMonth(DateTime d) => '${d.day} ${months[d.month - 1]}';
  static String fullDay(DateTime d) => '${weekday(d)} ${dayMonth(d)}';

  /// "9:12 ص" / "10:40 م"
  static String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'ص' : 'م'}';
  }

  /// "اليوم · 9:12 ص", "أمس · 10:40 م", "الأربعاء · 8:55 م", "3 آذار · 8:55 م"
  static String relativeDayTime(DateTime d, {DateTime? now}) {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    final String label;
    if (diff == 0) {
      label = 'اليوم';
    } else if (diff == 1) {
      label = 'أمس';
    } else if (diff < 7 && diff > 0) {
      label = weekday(d);
    } else {
      label = dayMonth(d);
    }
    return '$label · ${time(d)}';
  }

  /// "28 تشرين الثاني – 4 كانون الأول"
  static String range(DateTime from, DateTime to) => '${dayMonth(from)} – ${dayMonth(to)}';

  /// "قبل دقيقتين", "قبل 5 دقائق", "الآن"
  static String ago(DateTime d, {DateTime? now}) {
    now ??= DateTime.now();
    final s = now.difference(d).inSeconds;
    if (s < 45) return 'الآن';
    final m = (s / 60).round();
    if (m < 60) return 'قبل ${_count(m, 'دقيقة', 'دقيقتين', 'دقائق')}';
    final h = (m / 60).round();
    if (h < 24) return 'قبل ${_count(h, 'ساعة', 'ساعتين', 'ساعات')}';
    final days = (h / 24).round();
    return 'قبل ${_count(days, 'يوم', 'يومين', 'أيام')}';
  }

  /// Arabic counting: 1 → "دقيقة", 2 → "دقيقتين", 3–10 → "3 دقائق", 11+ → "11 دقيقة".
  static String _count(int n, String one, String two, String few) {
    if (n == 1) return one;
    if (n == 2) return two;
    if (n <= 10) return '$n $few';
    return '$n $one';
  }

  static String networks(int n) {
    if (n == 1) return 'شبكة واحدة';
    if (n == 2) return 'شبكتان';
    if (n <= 10) return '$n شبكات';
    return '$n شبكة';
  }

  static String greeting([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    return (h >= 4 && h < 12) ? 'صباح الخير' : 'مساء الخير';
  }
}
