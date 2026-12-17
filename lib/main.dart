import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_theme.dart';
import 'core/config.dart';
import 'core/trial.dart';
import 'providers/providers.dart';
import 'screens/splash_screen.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  final storage = await StorageService.init();

  // Masa uji dihitung sekali di sini: tanggal pertama aplikasi dijalankan
  // (disimpan permanen) + 30 hari. Gerbangnya dipakai ApiService dan
  // SocketService sebagai lapis kedua setelah layar splash.
  // `trialServerExpired` menang atas hitungan lokal: server mencatat awal masa
  // uji per perangkat, jadi reinstall tidak mengulang 30 hari.
  // Build internal (--dart-define=INTERNAL=true) tidak pernah terkunci.
  final trial = storage.loadTrial();
  final trialExpired = resolveTrialLocked(
    internalBuild: AppConfig.internalBuild,
    localExpired: trial.isExpired,
    serverExpired: storage.trialServerExpired,
  );
  TrialGate.expired = trialExpired;

  runApp(
    ProviderScope(
      overrides: [storageProvider.overrideWithValue(storage)],
      child: AnalisisMarketApp(trialExpired: trialExpired),
    ),
  );
}

class AnalisisMarketApp extends StatelessWidget {
  final bool trialExpired;

  const AnalisisMarketApp({super.key, this.trialExpired = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EWF PipSim',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: SplashScreen(trialExpired: trialExpired),
    );
  }
}
