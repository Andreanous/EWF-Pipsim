import 'package:analisis_market/main.dart';
import 'package:analisis_market/providers/providers.dart';
import 'package:analisis_market/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Aplikasi ter-load dan menampilkan tab utama', (tester) async {
    await initializeDateFormatting('id_ID', null);
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageProvider.overrideWithValue(storage)],
        child: const AnalisisMarketApp(),
      ),
    );
    // Splash menunggu 2900 ms sebelum push ke HomeShell. Bila backend tidak
    // terjangkau (seperti di test), cek masa uji baru menyerah setelah
    // timeout-nya — jadi beri ruang lebih.
    await tester.pump(const Duration(milliseconds: 3200));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 600));

    // Navigasi bawah harus muncul
    expect(find.text('Watchlist'), findsOneWidget);
    expect(find.text('Kalender'), findsOneWidget);
    expect(find.text('Atur'), findsOneWidget);

    // Lepas widget agar timer refresh ikut dibatalkan
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
