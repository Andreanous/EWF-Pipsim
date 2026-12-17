import 'config.dart';

/// Satu posisi terbuka, hanya field yang dibutuhkan untuk menghitung margin.
class MarginPosition {
  final String instrument;
  final String direction; // BUY / SELL
  final double lot;

  const MarginPosition({
    required this.instrument,
    required this.direction,
    required this.lot,
  });
}

/// Pemecahan lot satu instrumen mengikuti istilah e-trade:
/// `net` = selisih BUY dan SELL, `locking` = sisi yang saling menutup.
class InstrumentLots {
  final double net;
  final double locking;

  const InstrumentLots(this.net, this.locking);

  double get total => net + locking;
}

/// Rumus margin & harga Call Margin / Auto Liquidation yang direkonstruksi
/// langsung dari e-trade demo (`GET /etrade/accountsummary`, field `dtm`,
/// `ntm`, `cm`, `al`) pada 2026-12-04.
///
/// Model margin yang terverifikasi dengan mengubah satu lot per instrumen:
///
///   margin = |net| x rate instrumen + locking x USD 300
///
/// Bukti (snapshot 3 Des 2026, XUL10 5 BUY, JPK50 10 BUY + 10 SELL):
///   dtm = 5x1.000 + 10x300        =  8.000
///   ntm = 5x3.000 + 10x300        = 18.000
///
/// Bukti kedua (4 Des 2026, JPK50 BUY 10 / SELL 15):
///   net 5, locking 10 -> 5x1.000 + 10x300 =  8.000 harian
///   net 5, locking 10 -> 5x2.000 + 10x300 = 13.000 overnight
/// Menambah 1 BUY (net 4, locking 11) menurunkan dtm tepat 700
/// (= 1.000 - 300), persis seperti model ini.
///
/// Harga Call/AL (diverifikasi dari `cm`/`al` e-trade):
///   CM = entry - (balance - margin_lain - 0.70 x dtm) / (lot x pointValue)
///   AL = entry - (balance - 0.30 x ntm) / (lot x pointValue)
///
/// CM memakai margin HARIAN dan mengecualikan margin posisi lain,
/// AL memakai margin OVERNIGHT total akun.
class EtradeMargin {
  const EtradeMargin._();

  /// Pisahkan lot satu instrumen menjadi `net` dan `locking`.
  ///
  /// Contoh terverifikasi: JPK50 BUY 10 + SELL 10 -> net 0, locking 10;
  /// BUY 10 + SELL 15 -> net 5, locking 10.
  static InstrumentLots split(
    Iterable<MarginPosition> positions,
    String instrument,
  ) {
    var buy = 0.0;
    var sell = 0.0;
    for (final p in positions) {
      if (p.instrument != instrument) continue;
      if (p.direction == 'BUY') {
        buy += p.lot;
      } else {
        sell += p.lot;
      }
    }
    final net = (buy - sell).abs();
    final locking = buy < sell ? buy : sell;
    return InstrumentLots(net, locking);
  }

  /// Lot yang kena margin penuh (bukan sisi locking) pada satu instrumen.
  static double effectiveLots(
    Iterable<MarginPosition> positions,
    String instrument,
  ) =>
      split(positions, instrument).net;

  /// Margin harian satu instrumen.
  static double dayOf(Iterable<MarginPosition> positions, String instrument) {
    final l = split(positions, instrument);
    return l.net * AppConfig.marginDayOf(instrument) +
        l.locking * AppConfig.bbjMarginLocking;
  }

  /// Margin overnight satu instrumen.
  static double nightOf(Iterable<MarginPosition> positions, String instrument) {
    final l = split(positions, instrument);
    return l.net * AppConfig.marginOvernightOf(instrument) +
        l.locking * AppConfig.bbjMarginLocking;
  }

  /// Total margin harian seluruh akun (= `dtm` di e-trade).
  static double dayTotal(Iterable<MarginPosition> positions) =>
      _total(positions, overnight: false);

  /// Total margin overnight seluruh akun (= `ntm` di e-trade).
  static double nightTotal(Iterable<MarginPosition> positions) =>
      _total(positions, overnight: true);

  static double _total(
    Iterable<MarginPosition> positions, {
    required bool overnight,
  }) {
    final instruments = <String>{for (final p in positions) p.instrument};
    var total = 0.0;
    for (final id in instruments) {
      total += overnight ? nightOf(positions, id) : dayOf(positions, id);
    }
    return total;
  }

  /// Jarak harga (dalam poin) dari entry ke Call Margin.
  ///
  /// `balance` adalah New Balance (belum termasuk floating P/L). `ownDay` dan
  /// `dayTotal` memakai margin harian; selisihnya adalah margin posisi lain
  /// yang ikut menahan akun.
  static double callDistance({
    required double balance,
    required double lots,
    required double perLotValue,
    required double dayTotal,
    required double ownDay,
  }) {
    if (lots <= 0 || perLotValue <= 0) return 0;
    final otherDay = dayTotal - ownDay;
    if (otherDay < 0) return 0;
    return (balance - otherDay - AppConfig.bbjMaintenancePct * dayTotal) /
        (lots * perLotValue);
  }

  /// Jarak harga (dalam poin) dari entry ke Auto Liquidation.
  ///
  /// Memakai margin OVERNIGHT total akun, bukan margin harian.
  static double liquidationDistance({
    required double balance,
    required double lots,
    required double perLotValue,
    required double nightTotal,
  }) {
    if (lots <= 0 || perLotValue <= 0) return 0;
    return (balance - AppConfig.bbjAutoLiquidationPct * nightTotal) /
        (lots * perLotValue);
  }
}
