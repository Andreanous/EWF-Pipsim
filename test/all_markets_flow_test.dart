import 'package:analisis_market/core/config.dart';
import 'package:analisis_market/core/pricing.dart';
import 'package:analisis_market/models/demo_trade.dart';
import 'package:analisis_market/models/instrument.dart';
import 'package:analisis_market/models/user_data.dart';
import 'package:analisis_market/providers/providers.dart';
import 'package:analisis_market/services/storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Harga acuan hanya supaya ask/bid tidak nol; yang diuji adalah alur
/// buka -> tutup -> saldo -> jurnal -> tersimpan, bukan arah harga.
const _price = {
  'xauusd': 3606.10,
  'bco10': 95.05,
  'jpn225': 40000.0,
  'hk50': 22000.0,
  'us30': 40000.0,
  'nas100': 20000.0,
  'us500': 6000.0,
  'gbpusd': 1.2700,
  'eurusd': 1.0800,
  'audusd': 0.6600,
  'usdchf': 0.8800,
  'usdjpy': 155.00,
};

const _decimals = {
  'xauusd': 2,
  'bco10': 2,
  'jpn225': 0,
  'hk50': 0,
  'us30': 2,
  'nas100': 2,
  'us500': 2,
  'gbpusd': 5,
  'eurusd': 5,
  'audusd': 5,
  'usdchf': 5,
  'usdjpy': 3,
};

void main() {
  test('buka + tutup 1 lot di semua market mengubah saldo dan jurnal', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();
    final container = ProviderContainer(
      overrides: [storageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    // Mulai dari saldo yang benar-benar dipakai aplikasi (seed demo), bukan
    // angka mati, supaya tes tetap sah saat seed berubah.
    var expectedBalance = container.read(settingsProvider).demoBalance;

    for (final id in AppConfig.instruments) {
      final q = Quote(
        instrument: id,
        label: AppConfig.labelOf(id),
        name: AppConfig.labelOf(id),
        price: _price[id]!,
        prevClose: _price[id]!,
        change: 0,
        changePct: 0,
        decimals: _decimals[id]!,
        source: 'test',
      );
      final entryPrice = Pricing.entry('BUY', q, id);
      final exitPrice = Pricing.exit('BUY', q, id);

      await container.read(demoTradesProvider.notifier).add(
            DemoTrade(
              id: 'trade-$id',
              instrument: id,
              direction: 'BUY',
              entryPrice: entryPrice,
              lot: AppConfig.demoLot,
              pointValue: AppConfig.defaultPointValue[id]!,
              openedAt: DateTime(2026, 12, 3, 8),
            ),
          );
      expect(
        container.read(activeDemoTradesProvider(id)).length,
        1,
        reason: '$id gagal dibuka',
      );

      final closed = await container
          .read(demoTradesProvider.notifier)
          .close('trade-$id', exitPrice: exitPrice);
      expect(closed, isNotNull, reason: '$id gagal ditutup');

      final entry = JournalEntry(
        id: closed!.id,
        instrument: closed.instrument,
        direction: closed.direction,
        entry: closed.entryPrice,
        exit: exitPrice,
        lot: closed.lot,
        pointValue: closed.pointValue,
        createdAt: closed.openedAt,
        closedAt: DateTime(2026, 12, 3, 9),
      );
      final pnl = entry.netPnl;
      expectedBalance += pnl;

      final settings = container.read(settingsProvider);
      await container.read(settingsProvider.notifier).update(
            settings.copyWith(demoBalance: settings.demoBalance + pnl),
          );
      await container.read(journalProvider.notifier).add(entry);

      expect(
        container.read(activeDemoTradesProvider(id)),
        isEmpty,
        reason: '$id masih aktif setelah ditutup',
      );
    }

    expect(container.read(journalProvider).length, AppConfig.instruments.length);
    expect(
      container.read(settingsProvider).demoBalance,
      closeTo(expectedBalance, 0.001),
    );

    // Yang terpenting untuk APK release: setelah proses dibuka ulang,
    // saldo & riwayat tetap terbaca dari SharedPreferences.
    final reloaded = await StorageService.init();
    expect(
      reloaded.loadSettings().demoBalance,
      closeTo(expectedBalance, 0.001),
    );
    expect(reloaded.loadJournal().length, AppConfig.instruments.length);
    expect(reloaded.loadDemoTrades(), isEmpty);
  });
}
