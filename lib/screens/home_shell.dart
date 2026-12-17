import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import '../providers/providers.dart';
import 'calendar_screen.dart';
import 'news_screen.dart';
import 'settings_screen.dart';
import 'watchlist_screen.dart';

/// Navigasi utama: Watchlist, Kalender, News, Pengaturan
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  static const _tabCount = 4;
  int _index = 0;

  /// Pengaman: jangan pernah set index di luar jumlah tab, karena IndexedStack
  /// dan NavigationBar akan melempar error (layar jadi blank).
  void _goTab(int i) {
    if (i < 0 || i >= _tabCount || i == _index) return;
    setState(() => _index = i);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowDisclaimer());
  }

  Future<void> _maybeShowDisclaimer() async {
    final settings = ref.read(settingsProvider);
    if (settings.disclaimerAccepted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Peringatan Risiko'),
        content: SingleChildScrollView(
          child: Text(
            '${AppConfig.disclaimer}\n\n'
            'Aplikasi ini menyediakan data harga, indikator teknikal, dan sinyal '
            'analisis (termasuk AI) untuk tujuan edukasi.\n\n'
            'Harga dari penyedia data publik bisa tertunda atau tidak akurat '
            'dibanding broker Anda. Selalu verifikasi sebelum trading.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keluar'),
          ),
          FilledButton(
            onPressed: () {
              ref.read(settingsProvider.notifier).update(
                    settings.copyWith(disclaimerAccepted: true),
                  );
              Navigator.pop(ctx);
            },
            child: const Text('Saya Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          WatchlistScreen(onGoTab: _goTab),
          const CalendarScreen(),
          const NewsScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.candlestick_chart_outlined), label: 'Watchlist'),
          NavigationDestination(icon: Icon(Icons.event_outlined), label: 'Kalender'),
          NavigationDestination(icon: Icon(Icons.newspaper_outlined), label: 'News'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Atur'),
        ],
      ),
    );
  }
}
