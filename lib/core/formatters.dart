import 'package:intl/intl.dart';

/// Pembantu format angka & waktu
class Fmt {
  static String price(num? v, {int decimals = 2}) {
    if (v == null) return '-';
    final f = NumberFormat.currency(
      symbol: '',
      decimalDigits: decimals,
    );
    return f.format(v).trim();
  }

  static String signed(num? v, {int decimals = 2, String suffix = ''}) {
    if (v == null) return '-';
    final sign = v > 0 ? '+' : '';
    return '$sign${v.toStringAsFixed(decimals)}$suffix';
  }

  static String pct(num? v, {int decimals = 2}) {
    if (v == null) return '-';
    final sign = v > 0 ? '+' : '';
    return '$sign${v.toStringAsFixed(decimals)}%';
  }

  static String money(num? v, {int decimals = 2}) {
    if (v == null) return '-';
    final f = NumberFormat.currency(symbol: r'$', decimalDigits: decimals);
    return f.format(v);
  }

  static String timeLocal(DateTime? dt, {bool withDate = false}) {
    if (dt == null) return '-';
    final local = dt.toLocal();
    return withDate
        ? DateFormat('dd MMM HH:mm').format(local)
        : DateFormat('HH:mm').format(local);
  }

  /// Emoji bendera dari kode negara ISO
  static String flag(String countryCode) {
    const flags = {
      'USD': '🇺🇸', 'JPY': '🇯🇵', 'HKD': '🇭🇰', 'CNY': '🇨🇳',
      'AUD': '🇦🇺', 'EUR': '🇪🇺', 'GBP': '🇬🇧', 'CAD': '🇨🇦',
      'CHF': '🇨🇭', 'NZD': '🇳🇿', 'SGD': '🇸🇬', 'KRW': '🇰🇷',
      'ALL': '🌐', 'All': '🌐',
    };
    return flags[countryCode] ?? '🌐';
  }
}
