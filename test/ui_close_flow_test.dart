import 'package:analisis_market/core/config.dart';
import 'package:analisis_market/models/demo_trade.dart';
import 'package:analisis_market/models/instrument.dart';
import 'package:analisis_market/providers/providers.dart';
import 'package:analisis_market/screens/instrument_detail_screen.dart';
import 'package:analisis_market/services/api_service.dart';
import 'package:analisis_market/services/socket_service.dart';
import 'package:analisis_market/services/storage_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiService {
  final List<InstrumentInfo> infos;
  _FakeApi(this.infos) : super('http://local', 'test');

  @override
  Future<List<InstrumentInfo>> fetchInstruments() async => infos;
}

class _FakeSocket extends SocketService {
  @override
  void connect(String baseUrl) {}

  @override
  void onPriceUpdate(String instrumentId, Function(dynamic) callback) {}

  @override
  void disconnect() {}
}

InstrumentInfo _xauInfo() => InstrumentInfo(
      id: 'xauusd',
      label: 'XAUUSD',
      name: 'Gold Spot vs US Dollar',
      tradingview: 'OANDA:XAUUSD',
      contractSize: 100,
      contractUnit: 'oz',
      pointValuePerLot: 100,
      bestSessions: const ['London', 'New York'],
      activeBestSessions: const ['London'],
      market: const MarketStatus(open: true, label: 'Buka', nextAction: 'tutup'),
      quote: const Quote(
        instrument: 'xauusd',
        label: 'XAUUSD',
        name: 'Gold Spot vs US Dollar',
        price: 3606.10,
        prevClose: 3606.14,
        change: -0.04,
        changePct: -0.001,
        decimals: 2,
        source: 'test',
      ),
    );

Future<ProviderContainer> _pumpDetail(WidgetTester tester) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.linux;
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('RenderFlex overflowed')) return;
    previousOnError?.call(details);
  };
  addTearDown(() => FlutterError.onError = previousOnError);

  await initializeDateFormatting('id_ID', null);
  SharedPreferences.setMockInitialValues({});
  final storage = await StorageService.init();
  final info = _xauInfo();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storageProvider.overrideWithValue(storage),
        apiProvider.overrideWithValue(_FakeApi([info])),
        socketProvider.overrideWithValue(_FakeSocket()),
      ],
      child: const MaterialApp(
        home: InstrumentDetailScreen(instrumentId: 'xauusd'),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final scope = ProviderScope.containerOf(
    tester.element(find.byType(InstrumentDetailScreen)),
  );
  expect(scope.read(instrumentsProvider).hasValue, isTrue,
      reason: 'instrumentsProvider gagal load: ${scope.read(instrumentsProvider)}');
  return scope;
}

Future<void> _openBuy(WidgetTester tester) async {
  await tester.tap(find.text('BUY'));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining('BUY 1.00 Lot').last);
  await tester.pumpAndSettle();
}

/// Seed dua posisi lewat provider supaya test fokus ke jalur TUTUP per posisi.
Future<void> _seedTwoPositions(ProviderContainer scope) async {
  final fee = AppConfig.bbjSideCost(AppConfig.demoLot);
  var settings = scope.read(settingsProvider);
  settings = settings.copyWith(demoBalance: settings.demoBalance - fee * 2);
  await scope.read(settingsProvider.notifier).update(settings);

  for (var i = 0; i < 2; i++) {
    await scope.read(demoTradesProvider.notifier).add(
          DemoTrade(
            id: 'seed-$i',
            instrument: 'xauusd',
            direction: 'BUY',
            entryPrice: 3606.50,
            lot: AppConfig.demoLot,
            pointValue: 100,
            // Pakai waktu sekarang supaya test tidak bergantung pada tanggal
            // kalender (swap dihitung dari jumlah malam saat tutup).
            openedAt: DateTime.now().subtract(Duration(seconds: i)),
            entryFeePaid: fee,
          ),
        );
  }
}

Future<void> _openPositionsTab(WidgetTester tester) async {
  await tester.tap(find.text('Posisi'));
  await tester.pumpAndSettle();
}

/// Kartu posisi ada di bawah ringkasan, jadi harus di-scroll dulu dalam test.
Future<Finder> _scrollToPerPositionClose(WidgetTester tester) async {
  final close = find.byTooltip('Tutup posisi');
  for (var i = 0; i < 10 && close.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -180));
    await tester.pumpAndSettle();
  }
  expect(close, findsWidgets,
      reason: 'tombol tutup per posisi tidak ditemukan setelah scroll');
  return close;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tutup PER POSISI menulis saldo dan jurnal', (tester) async {
    try {
      final scope = await _pumpDetail(tester);
      // Selisih di bawah dihitung dari saldo berjalan, bukan angka mati,
      // supaya tes tidak rusak saat seed demo berubah (kini $50.000).
      final start = scope.read(settingsProvider).demoBalance;

      await _openBuy(tester);
      expect(scope.read(activeDemoTradesProvider('xauusd')).length, 1,
          reason: 'posisi tidak terbuka dari UI');

      await _openPositionsTab(tester);
      final close = await _scrollToPerPositionClose(tester);
      await tester.tap(close.first);
      await tester.pumpAndSettle();

      expect(scope.read(activeDemoTradesProvider('xauusd')), isEmpty,
          reason: 'posisi tidak tertutup dari UI');
      expect(scope.read(journalProvider).length, 1,
          reason: 'jurnal tidak tercatat saat tutup per posisi');
      expect(scope.read(settingsProvider).demoBalance,
          closeTo(start - 113.30, 0.001),
          reason: 'equity akhir tidak sesuai fee entry+exit dari UI');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('tutup POSISI DEMI POSISI tetap mencatat semua jurnal',
      (tester) async {
    try {
      final scope = await _pumpDetail(tester);
      final start = scope.read(settingsProvider).demoBalance;

      await _seedTwoPositions(scope);
      await tester.pumpAndSettle();
      expect(scope.read(activeDemoTradesProvider('xauusd')).length, 2,
          reason: 'dua posisi tidak terbuka dari UI');
      expect(scope.read(settingsProvider).demoBalance,
          closeTo(start - 33.30, 0.001),
          reason: 'fee entry belum dipotong dua kali');

      await _openPositionsTab(tester);

      // Tutup satu per satu — jalur tombol di kartu posisi,
      // BUKAN tombol "Tutup" di ringkasan.
      final expectedBalances = [start - 129.95, start - 226.60];
      for (var i = 0; i < 2; i++) {
        final close = await _scrollToPerPositionClose(tester);
        await tester.tap(close.first);
        await tester.pumpAndSettle();

        expect(scope.read(journalProvider).length, i + 1,
            reason: 'jurnal ke-${i + 1} tidak tercatat saat tutup per posisi');
        expect(scope.read(settingsProvider).demoBalance,
            closeTo(expectedBalances[i], 0.001),
            reason: 'equity setelah tutup posisi ke-${i + 1} salah');
        expect(scope.read(activeDemoTradesProvider('xauusd')).length, 1 - i,
            reason: 'jumlah posisi aktif setelah tutup ke-${i + 1} salah');
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
