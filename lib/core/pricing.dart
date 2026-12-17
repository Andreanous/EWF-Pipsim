import 'dart:math' as math;

import '../core/config.dart';
import '../models/instrument.dart';

/// Harga sisi BUY (ask) & SELL (bid) untuk mode demo.
///
/// Scanner TradingView hanya memberi satu harga (last/mid), jadi spread dibuat
/// sendiri dari [AppConfig.demoSpread]:
///   ask = mid + spread/2   -> harga yang dipakai saat BUY
///   bid = mid - spread/2   -> harga yang dipakai saat SELL
///
/// Konsekuensi yang benar secara trading: posisi BUY dibuka di ask dan ditutup
/// di bid, jadi begitu posisi dibuka PnL langsung minus sebesar spread.
class Pricing {
  static double ask(Quote q, String instrumentId) =>
      _round(q.price + AppConfig.spreadOf(instrumentId) / 2, q.decimals);

  static double bid(Quote q, String instrumentId) =>
      _round(q.price - AppConfig.spreadOf(instrumentId) / 2, q.decimals);

  /// Harga entry sesuai sisi order.
  static double entry(String side, Quote q, String instrumentId) =>
      side == 'BUY' ? ask(q, instrumentId) : bid(q, instrumentId);

  /// Harga exit: BUY ditutup di bid, SELL ditutup di ask.
  static double exit(String side, Quote q, String instrumentId) =>
      side == 'BUY' ? bid(q, instrumentId) : ask(q, instrumentId);

  static double _round(double v, int decimals) {
    final f = math.pow(10, decimals).toDouble();
    return (v * f).roundToDouble() / f;
  }
}
