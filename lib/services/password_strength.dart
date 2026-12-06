import 'dart:math';

enum Strength { factoryDefault, veryWeak, weak, strong }

class PasswordResult {
  final Strength strength;
  final int meter; // 0..4 filled segments
  final String timeToGuess; // human readable (Arabic)
  final List<Check> checks;
  const PasswordResult(this.strength, this.meter, this.timeToGuess, this.checks);
}

class Check {
  final bool pass;
  final String label;
  const Check(this.pass, this.label);
}

/// Evaluates how guessable the user's OWN Wi‑Fi password is — entirely on
/// device. The OS never exposes saved Wi‑Fi passwords to apps, so the user
/// types it here; it is never stored or sent.
class PasswordStrength {
  static const _common = [
    'password', 'passw0rd', '12345678', '123456789', '1234567890', '87654321',
    'qwerty', 'qwertyui', 'admin', 'wifi', 'internet', 'iloveyou', 'abc123',
    '00000000', '11111111', '88888888', '66666666', '12341234', '11223344',
    'baghdad', 'iraq', 'welcome', 'letmein', 'home',
  ];

  /// Factory passwords are typically 8–10 random lowercase/digit chars or
  /// all-digit strings printed on the router label.
  static bool _looksFactory(String pw) =>
      RegExp(r'^\d{8,10}$').hasMatch(pw) || RegExp(r'^[a-z0-9]{8,10}$').hasMatch(pw) && RegExp(r'\d').hasMatch(pw);

  static PasswordResult evaluate(String pw) {
    final lower = pw.toLowerCase();
    final hasLetter = RegExp(r'[A-Za-z؀-ۿ]').hasMatch(pw);
    final hasDigit = RegExp(r'\d').hasMatch(pw);
    final hasSymbol = RegExp(r'[^A-Za-z0-9؀-ۿ]').hasMatch(pw);
    final hasUpperAndLower = RegExp(r'[A-Z]').hasMatch(pw) && RegExp(r'[a-z]').hasMatch(pw);
    final len = pw.length;
    final isCommon = _common.any((c) => lower == c || (c.length >= 5 && lower.contains(c)));
    final isFactory = _looksFactory(pw) || _common.take(3).contains(lower);

    final checks = <Check>[
      Check(len >= 12, len >= 12 ? '$len حرفاً — طول جيد' : (len <= 10 ? '$len أحرف فقط — قصير' : '$len حرفاً — قصير قليلاً')),
      Check(hasLetter && hasDigit && hasSymbol, () {
        if (hasLetter && hasDigit && hasSymbol) return 'يخلط أحرفاً وأرقاماً ورموزاً';
        if (hasLetter && hasDigit) return 'أحرف وأرقام بدون رموز';
        if (hasDigit && !hasLetter) return 'أرقام فقط';
        return 'أحرف فقط بدون أرقام أو رموز';
      }()),
      Check(!isCommon, isCommon ? 'يحتوي كلمة شائعة' : 'لا يحتوي كلمات شائعة'),
      Check(!isFactory, isFactory ? 'يشبه رمز المصنع الافتراضي' : 'ليس رمز المصنع الافتراضي'),
    ];

    final secs = _seconds(pw, isCommon || isFactory);
    Strength s;
    int meter;
    if (isFactory) {
      s = Strength.factoryDefault;
      meter = 1;
    } else if (isCommon || secs < 3600 * 24) {
      s = Strength.veryWeak;
      meter = 1;
    } else if (secs < 3.15e9 /* ~100 years */ || !(len >= 12 && (hasSymbol || hasUpperAndLower))) {
      s = Strength.weak;
      meter = 2;
    } else {
      s = Strength.strong;
      meter = 4;
    }
    return PasswordResult(s, meter, _human(secs), checks);
  }

  /// Rough crack time at ~1e10 guesses/sec (offline WPA handshake attack on GPUs
  /// is slower; this is deliberately pessimistic).
  static double _seconds(String pw, bool known) {
    if (known || pw.isEmpty) return 0;
    var pool = 0;
    if (RegExp(r'[a-z]').hasMatch(pw)) pool += 26;
    if (RegExp(r'[A-Z]').hasMatch(pw)) pool += 26;
    if (RegExp(r'\d').hasMatch(pw)) pool += 10;
    if (RegExp(r'[؀-ۿ]').hasMatch(pw)) pool += 36;
    if (RegExp(r'[^A-Za-z0-9؀-ۿ]').hasMatch(pw)) pool += 33;
    if (pool == 0) pool = 1;
    // Repeated characters reduce effective length.
    final unique = pw.split('').toSet().length;
    final effLen = min(pw.length, unique * 2);
    // Use doubles: pow(int, int) overflows 64-bit ints for long passwords.
    return pow(pool.toDouble(), effLen) / 2 / 1e10;
  }

  static String _human(double s) {
    if (s < 1) return 'فوري';
    if (s < 60) return 'ثوانٍ';
    if (s < 3600) return _ar((s / 60).round(), 'دقيقة', 'دقيقتان', 'دقائق');
    if (s < 86400) return _ar((s / 3600).round(), 'ساعة', 'ساعتان', 'ساعات');
    if (s < 2.6e6) return _ar((s / 86400).round(), 'يوم', 'يومان', 'أيام', many: 'يوماً');
    if (s < 3.15e7) return _ar((s / 2.6e6).round(), 'شهر', 'شهران', 'أشهر', many: 'شهراً');
    if (s < 3.15e9) return _ar((s / 3.15e7).round(), 'سنة', 'سنتان', 'سنوات');
    return 'قرون';
  }

  /// Arabic number agreement: 1 → "دقيقة", 2 → "دقيقتان", 3–10 → "3 دقائق", 11+ → "11 دقيقة".
  static String _ar(int n, String one, String two, String few, {String? many}) {
    if (n <= 1) return one;
    if (n == 2) return two;
    if (n <= 10) return '$n $few';
    return '$n ${many ?? one}';
  }
}
