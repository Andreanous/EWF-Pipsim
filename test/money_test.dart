import 'package:analisis_market/core/config.dart';
import 'package:analisis_market/core/etrade_margin.dart';
import 'package:analisis_market/core/pricing.dart';
import 'package:analisis_market/models/instrument.dart';
import 'package:analisis_market/models/user_data.dart';
import 'package:flutter_test/flutter_test.dart';

JournalEntry entry({
  required String id,
  required String instrument,
  required double entryPrice,
  required double exitPrice,
  required double pointValue,
  double lot = 1,
}) {
  return JournalEntry(
    id: id,
    instrument: instrument,
    direction: 'BUY',
    entry: entryPrice,
    exit: exitPrice,
    lot: lot,
    pointValue: pointValue,
    createdAt: DateTime(2026, 12, 1, 9),
    closedAt: DateTime(2026, 12, 1, 10),
  );
}

/// Angka yang dipakai layar Call/Auto Liq:
/// jarak dalam pip dibagi nilai USD per pip, lalu dikali ukuran pip supaya
/// jadi selisih harga mentah. Margin mengikuti instrumen, bukan angka global.
double marginPrice(double balance, double avgEntry, String instrument,
    double pointValue, double marginPct) {
  final perLotValue = AppConfig.pointValueUsd(instrument, avgEntry, pointValue);
  final distance =
      (balance - AppConfig.marginDayOf(instrument) * marginPct) / perLotValue;
  return avgEntry - distance * AppConfig.pointSizeOf(instrument);
}

void main() {
  group('net P/L', () {
    test('close di harga entry tetap memotong fee dan VAT', () {
      final e = entry(
        id: 'a',
        instrument: 'xauusd',
        entryPrice: 3600,
        exitPrice: 3600,
        pointValue: 100,
      );
      expect(e.pnl, 0);
      expect(e.netPnl, closeTo(-33.30, 0.001));
    });

    test('statistik net memakai net P/L, bukan P/L kotor', () {
      final stats = JournalStats.fromEntries([
        entry(
            id: 'a',
            instrument: 'xauusd',
            entryPrice: 3600,
            exitPrice: 3600.5,
            pointValue: 100),
        entry(
            id: 'b',
            instrument: 'xauusd',
            entryPrice: 3600,
            exitPrice: 3599.8,
            pointValue: 100),
      ]);
      expect(stats.netPnl, closeTo(-36.60, 0.001));
      expect(stats.wins, 1);
      expect(stats.losses, 1);
    });
  });

  group('margin e-trade per instrumen', () {
    test('XUL10 \$3.000 overnight, instrumen lain \$2.000', () {
      expect(AppConfig.marginDayOf('xauusd'), closeTo(1000, 0.001));
      expect(AppConfig.marginOvernightOf('xauusd'), closeTo(3000, 0.001));
      expect(AppConfig.marginDayOf('jpn225'), closeTo(1000, 0.001));
      expect(AppConfig.marginOvernightOf('jpn225'), closeTo(2000, 0.001));
      expect(AppConfig.marginDayOf('hk50'), closeTo(1000, 0.001));
      expect(AppConfig.marginOvernightOf('hk50'), closeTo(2000, 0.001));
      expect(AppConfig.marginOvernightOf('bco10'), closeTo(2000, 0.001));
      expect(AppConfig.bbjMarginLocking, closeTo(300, 0.001));
    });
  });

  group('rumus margin & Call/Auto Liq e-trade', () {
    // Snapshot e-trade 3 Des 2026: XUL10 5 lot BUY @3657.18, balance
    // 57.414,86, point value USD 100/lot, JPK50 10 BUY + 10 SELL.
    const snapshot = [
      MarginPosition(instrument: 'xauusd', direction: 'BUY', lot: 5),
      MarginPosition(instrument: 'jpn225', direction: 'BUY', lot: 10),
      MarginPosition(instrument: 'jpn225', direction: 'SELL', lot: 10),
    ];

    test('dtm 8.000 dan ntm 18.000 persis seperti accountsummary', () {
      expect(EtradeMargin.dayTotal(snapshot), closeTo(8000, 0.001));
      expect(EtradeMargin.nightTotal(snapshot), closeTo(18000, 0.001));
    });

    test('posisi hedged: net 0, locking 10 lot x \$300', () {
      final jpk = EtradeMargin.split(snapshot, 'jpn225');
      expect(jpk.net, closeTo(0, 0.001));
      expect(jpk.locking, closeTo(10, 0.001));
      expect(EtradeMargin.dayOf(snapshot, 'jpn225'), closeTo(3000, 0.001));
      expect(EtradeMargin.effectiveLots(snapshot, 'xauusd'), closeTo(5, 0.001));
    });

    test('JPK50 asimetris BUY 10 / SELL 15: net 5, locking 10', () {
      const asym = [
        MarginPosition(instrument: 'jpn225', direction: 'BUY', lot: 10),
        MarginPosition(instrument: 'jpn225', direction: 'SELL', lot: 15),
      ];
      final l = EtradeMargin.split(asym, 'jpn225');
      expect(l.net, closeTo(5, 0.001));
      expect(l.locking, closeTo(10, 0.001));
      // 5 x 1.000 + 10 x 300 = 8.000 harian
      expect(EtradeMargin.dayTotal(asym), closeTo(8000, 0.001));
      // 5 x 2.000 + 10 x 300 = 13.000 overnight
      expect(EtradeMargin.nightTotal(asym), closeTo(13000, 0.001));
    });

    test('tambah 1 BUY ke posisi kalah arah menurunkan dtm 700', () {
      // Terukur di e-trade 4 Des: net 5 -> 4, locking 10 -> 11, dtm -700.
      const before = [
        MarginPosition(instrument: 'jpn225', direction: 'BUY', lot: 10),
        MarginPosition(instrument: 'jpn225', direction: 'SELL', lot: 15),
      ];
      const after = [
        MarginPosition(instrument: 'jpn225', direction: 'BUY', lot: 11),
        MarginPosition(instrument: 'jpn225', direction: 'SELL', lot: 15),
      ];
      expect(
        EtradeMargin.dayTotal(before) - EtradeMargin.dayTotal(after),
        closeTo(700, 0.001),
      );
    });

    test('HKK50 1 lot: 1.000 harian, 2.000 overnight', () {
      const hkk = [
        MarginPosition(instrument: 'hk50', direction: 'BUY', lot: 1),
      ];
      expect(EtradeMargin.dayTotal(hkk), closeTo(1000, 0.001));
      expect(EtradeMargin.nightTotal(hkk), closeTo(2000, 0.001));
    });

    test('tarif locking 300 sama di gold, forex, energi, dan indeks', () {
      // Diuji satu-satu di e-trade 4 Des: buka 1 lot berlawanan arah lalu
      // baca delta dtm/ntm. Semua cocok dengan -rate + 300.
      for (final id in ['xauusd', 'audusd', 'bco10', 'jpn225', 'hk50']) {
        final pos = [
          MarginPosition(instrument: id, direction: 'BUY', lot: 2),
          MarginPosition(instrument: id, direction: 'SELL', lot: 1),
        ];
        final l = EtradeMargin.split(pos, id);
        expect(l.net, closeTo(1, 0.001), reason: '$id net');
        expect(l.locking, closeTo(1, 0.001), reason: '$id locking');
        expect(
          EtradeMargin.dayOf(pos, id),
          closeTo(AppConfig.marginDayOf(id) + 300, 0.001),
          reason: '$id margin harian',
        );
        expect(
          EtradeMargin.nightOf(pos, id),
          closeTo(AppConfig.marginOvernightOf(id) + 300, 0.001),
          reason: '$id margin overnight',
        );
      }
    });

    test('XUL10 5 BUY + 1 SELL: 4.300 harian, 12.300 overnight', () {
      // Terukur: dtm 21.600 -> 20.900 (-700), ntm 44.600 -> 41.900 (-2.700).
      const pos = [
        MarginPosition(instrument: 'xauusd', direction: 'BUY', lot: 5),
        MarginPosition(instrument: 'xauusd', direction: 'SELL', lot: 1),
      ];
      expect(EtradeMargin.dayTotal(pos), closeTo(4300, 0.001));
      expect(EtradeMargin.nightTotal(pos), closeTo(12300, 0.001));
    });

    test('portofolio 4 Des: dtm 21.600 dan ntm 44.600', () {
      // Rekonstruksi persis dari openPositionsDetail e-trade.
      const live = [
        MarginPosition(instrument: 'xauusd', direction: 'BUY', lot: 5),
        MarginPosition(instrument: 'jpn225', direction: 'BUY', lot: 11),
        MarginPosition(instrument: 'jpn225', direction: 'SELL', lot: 15),
        MarginPosition(instrument: 'bco10', direction: 'BUY', lot: 1),
        MarginPosition(instrument: 'audusd', direction: 'BUY', lot: 2),
        MarginPosition(instrument: 'eurusd', direction: 'BUY', lot: 1),
        MarginPosition(instrument: 'gbpusd', direction: 'BUY', lot: 1),
        MarginPosition(instrument: 'usdchf', direction: 'BUY', lot: 1),
        MarginPosition(instrument: 'usdjpy', direction: 'BUY', lot: 1),
        MarginPosition(instrument: 'hk50', direction: 'BUY', lot: 3),
        MarginPosition(instrument: 'hk50', direction: 'SELL', lot: 1),
      ];
      expect(EtradeMargin.dayTotal(live), closeTo(21600, 0.001));
      expect(EtradeMargin.nightTotal(live), closeTo(44600, 0.001));
    });

    test('CM XUL10 = 3559.55 (margin harian, posisi lain dikecualikan)', () {
      final distance = EtradeMargin.callDistance(
        balance: 57414.86,
        lots: 5,
        perLotValue: 100,
        dayTotal: EtradeMargin.dayTotal(snapshot),
        ownDay: EtradeMargin.dayOf(snapshot, 'xauusd'),
      );
      expect(3657.18 - distance, closeTo(3559.55, 0.01));
    });

    test('AL XUL10 = 3553.15 (memakai margin overnight total akun)', () {
      final distance = EtradeMargin.liquidationDistance(
        balance: 57414.86,
        lots: 5,
        perLotValue: 100,
        nightTotal: EtradeMargin.nightTotal(snapshot),
      );
      expect(3657.18 - distance, closeTo(3553.15, 0.01));
    });

    test('tanpa posisi lain, CM memakai margin instrumen sendiri', () {
      const only = [
        MarginPosition(instrument: 'xauusd', direction: 'BUY', lot: 5),
      ];
      final distance = EtradeMargin.callDistance(
        balance: 57414.86,
        lots: 5,
        perLotValue: 100,
        dayTotal: EtradeMargin.dayTotal(only),
        ownDay: EtradeMargin.dayOf(only, 'xauusd'),
      );
      // balance - 0.70 x 5.000 = 53.914,86 -> /500 = 107.8297
      expect(3657.18 - distance, closeTo(3549.35, 0.01));
    });
  });

  group('spread XAUUSD', () {
    test('total bid-ask 0.80 sesuai XUL10 BBJ (0.40 per sisi)', () {
      final q = Quote(
        instrument: 'xauusd',
        label: 'XAUUSD',
        name: 'Gold',
        price: 4000,
        prevClose: 4000,
        change: 0,
        changePct: 0,
        decimals: 2,
        source: 'test',
      );

      expect(AppConfig.spreadOf('xauusd'), closeTo(0.80, 0.001));
      expect(Pricing.ask(q, 'xauusd'), closeTo(4000.40, 0.001));
      expect(Pricing.bid(q, 'xauusd'), closeTo(3999.60, 0.001));

      // BUY di ask lalu ditutup di bid = rugi 0.80 x $100/lot = $80.
      expect(
        (Pricing.entry('BUY', q, 'xauusd') -
                Pricing.exit('BUY', q, 'xauusd')) *
            AppConfig.defaultPointValue['xauusd']!,
        closeTo(80, 0.001),
      );
    });
  });

  group('nilai poin saat quote belum ada', () {
    test('JPY dan CHF memakai kurs acuan, bukan sepuluh dolar per pip', () {
      expect(AppConfig.pointValueUsd('usdjpy', 0, 10), closeTo(6.25, 0.001));
      expect(
        AppConfig.pointValueUsd('usdchf', 0, 10),
        closeTo(11.9048, 0.001),
      );
      expect(AppConfig.defaultPointValue['usdjpy'], 6.25);
    });
  });

  group('harga Call Margin', () {
    test('XAUUSD (pointSize 1) tidak berubah', () {
      expect(
        marginPrice(10000, 3600, 'xauusd', 100, AppConfig.bbjMaintenancePct),
        closeTo(3507, 0.001),
      );
    });

    test('EURUSD dikonversi pip ke harga', () {
      expect(
        marginPrice(10000, 1.08, 'eurusd', 10, AppConfig.bbjMaintenancePct),
        closeTo(0.987, 0.0001),
      );
    });

    test('BCO10 dikonversi 0.01 ke harga', () {
      expect(
        marginPrice(10000, 95, 'bco10', 10, AppConfig.bbjMaintenancePct),
        closeTo(85.70, 0.0001),
      );
    });
  });
}
