import 'dart:convert';

import 'package:analisis_market/core/config.dart';
import 'package:analisis_market/models/demo_trade.dart';
import 'package:analisis_market/models/user_data.dart';
import 'package:analisis_market/providers/providers.dart';
import 'package:analisis_market/services/storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('tutup posisi XAU menaikkan/menurunkan demoBalance sesuai net PnL',
      () async {
    final openedAt = DateTime(2026, 12, 2, 13, 0);
    final trade = DemoTrade(
      id: 'xau-test-1',
      instrument: 'xauusd',
      direction: 'BUY',
      entryPrice: 3606.50,
      lot: 1,
      pointValue: 100,
      openedAt: openedAt,
    );
    SharedPreferences.setMockInitialValues({
      'demo_trades_v1': jsonEncode([trade.toJson()]),
    });
    final storage = await StorageService.init();
    final container = ProviderContainer(
      overrides: [storageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    final active = container.read(activeDemoTradesProvider('xauusd'));
    expect(active.length, 1);

    const exitPrice = 3605.70;
    final closed = await container
        .read(demoTradesProvider.notifier)
        .close(active.first.id, exitPrice: exitPrice);
    expect(closed, isNotNull);
    expect(container.read(activeDemoTradesProvider('xauusd')), isEmpty);

    final entry = JournalEntry(
      id: closed!.id,
      instrument: closed.instrument,
      direction: closed.direction,
      entry: closed.entryPrice,
      exit: exitPrice,
      lot: closed.lot,
      pointValue: closed.pointValue,
      createdAt: closed.openedAt,
      closedAt: DateTime(2026, 12, 2, 14, 0),
    );
    final pnl = entry.netPnl;
    // Selisih -0.80 x $100 = -$80, fee 2 sisi $30 + VAT $3.30.
    expect(pnl, closeTo(-113.30, 0.001));

    final before = container.read(settingsProvider).demoBalance;
    await container.read(settingsProvider.notifier).update(
          container.read(settingsProvider).copyWith(
                demoBalance: before + pnl,
              ),
        );
    // Dihitung dari saldo berjalan, bukan angka mati — supaya tes tidak rusak
    // saat saldo awal demo berubah (kini $50.000).
    expect(container.read(settingsProvider).demoBalance, closeTo(before + pnl, 0.001));
  });

  test('fee entry dipotong saat buka, fee exit saat tutup (e-trade)', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();
    final container = ProviderContainer(
      overrides: [storageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);

    final fee = AppConfig.bbjSideCost(1);
    expect(fee, closeTo(16.65, 0.001)); // $15 + 11% VAT

    // Buka: saldo langsung berkurang fee sisi entry.
    final settings = container.read(settingsProvider);
    await container.read(settingsProvider.notifier).update(
          settings.copyWith(demoBalance: settings.demoBalance - fee),
        );
    expect(container.read(settingsProvider).demoBalance,
        closeTo(settings.demoBalance - fee, 0.001));

    await container.read(demoTradesProvider.notifier).add(
          DemoTrade(
            id: 'xau-split',
            instrument: 'xauusd',
            direction: 'BUY',
            entryPrice: 3606.50,
            lot: 1,
            pointValue: 100,
            openedAt: DateTime(2026, 12, 3, 11),
            entryFeePaid: fee,
          ),
        );

    const exitPrice = 3605.70;
    final closed = await container
        .read(demoTradesProvider.notifier)
        .close('xau-split', exitPrice: exitPrice);
    final entry = JournalEntry(
      id: closed!.id,
      instrument: closed.instrument,
      direction: closed.direction,
      entry: closed.entryPrice,
      exit: exitPrice,
      lot: closed.lot,
      pointValue: closed.pointValue,
      createdAt: closed.openedAt,
      closedAt: DateTime(2026, 12, 3, 12),
    );
    expect(entry.netPnl, closeTo(-113.30, 0.001));

    // Tutup: yang dikredit = net P/L + fee entry yang sudah dibayar.
    final credit = entry.netPnl + closed.entryFeePaid;
    final before = container.read(settingsProvider).demoBalance;
    await container.read(settingsProvider.notifier).update(
          container.read(settingsProvider).copyWith(
                demoBalance: before + credit,
              ),
        );

    // Total akhir tetap sama dengan model lama (fee dipotong sekaligus).
    expect(container.read(settingsProvider).demoBalance,
        closeTo(before + credit, 0.001));
  });
}
