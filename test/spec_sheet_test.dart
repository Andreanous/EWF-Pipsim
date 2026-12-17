import 'package:analisis_market/models/instrument.dart';
import 'package:analisis_market/providers/providers.dart';
import 'package:analisis_market/screens/watchlist_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ikon info di kartu watchlist membuka spesifikasi kontrak',
      (tester) async {
    final info = InstrumentInfo(
      id: 'xauusd',
      label: 'XAUUSD',
      name: 'Gold Spot vs US Dollar',
      tradingview: 'OANDA:XAUUSD',
      contractSize: 100,
      contractUnit: 'oz',
      pointValuePerLot: 100,
      bestSessions: const ['London', 'New York'],
      activeBestSessions: const ['London'],
      market: const MarketStatus(
        open: true,
        label: 'Buka',
        nextAction: 'tutup',
      ),
      quote: const Quote(
        instrument: 'xauusd',
        label: 'XAUUSD',
        name: 'Gold Spot vs US Dollar',
        price: 3606.10,
        prevClose: 3606.14,
        change: -0.04,
        changePct: -0.001,
        decimals: 2,
        source: 'tradingview-stream',
        bid: 3605.82,
        ask: 3606.39,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sparklineProvider.overrideWith((ref, id) async => <double>[]),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => InstrumentCard(
                info: info,
                onTap: () {},
                onShowSpec: () => showInstrumentSpecSheet(context, info),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.info), findsOneWidget);
    await tester.tap(find.byIcon(Icons.info));
    await tester.pumpAndSettle();

    expect(find.text('KONTRAK'), findsOneWidget);
    expect(find.text('XUL10 BBJ'), findsOneWidget);
    expect(find.textContaining('0.80 total'), findsOneWidget);
    expect(find.textContaining('USD 0.01 / troy oz'), findsOneWidget);
    expect(find.textContaining('\$1,000.00'), findsWidgets);
    expect(find.textContaining('\$3,000.00'), findsOneWidget);
    expect(find.textContaining('\$5.55 / lot / malam'), findsWidgets);
  });
}
