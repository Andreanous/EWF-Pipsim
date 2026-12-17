import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_svg/flutter_svg.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/config.dart';
import '../core/pricing.dart';
import '../models/instrument.dart';
import '../models/user_data.dart';
import '../providers/providers.dart';
import '../services/api_service.dart';
import '../widgets/gradient_backdrop.dart';
import 'alerts_screen.dart';
import 'instrument_detail_screen.dart';
import 'journal_screen.dart';

/// Watchlist: hero card P/L + aksi cepat, kartu instrumen ala app broker
/// (logo | nama | sparkline | harga + perubahan), auto-refresh, alert harga.
class WatchlistScreen extends ConsumerStatefulWidget {
  /// Ganti tab utama (index HomeShell): 1=Kalender, 2=News.
  /// Jurnal dibuka sebagai halaman sendiri lewat [JournalScreen].
  final void Function(int index)? onGoTab;
  const WatchlistScreen({super.key, this.onGoTab});

  @override
  ConsumerState<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends ConsumerState<WatchlistScreen>
    with AutomaticKeepAliveClientMixin {
  bool _checkingAlerts = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Pantau harga untuk pemicu alert + bar update (listenManual valid di luar build;
    // refresh berkala dijalankan InstrumentsNotifier)
    ref.listenManual(instrumentsProvider, (prev, next) {
      final infos = next.valueOrNull;
      if (infos == null) return;
      setState(() {});
      if (!_checkingAlerts) _checkAlerts(infos);
    });
  }

  Future<void> _refresh() async {
    await ref.read(instrumentsProvider.notifier).refresh();
    if (!mounted) return;
    final infos = ref.read(instrumentsProvider).valueOrNull;
    if (infos != null) _checkAlerts(infos);
  }

  void _checkAlerts(List<InstrumentInfo> infos) {
    _checkingAlerts = true;
    final triggered = ref.read(alertsProvider.notifier).checkAgainst(infos);
    _checkingAlerts = false;
    if (triggered.isNotEmpty && mounted) {
      for (final a in triggered) {
        InstrumentInfo? info;
        for (final i in infos) {
          if (i.id == a.instrument) {
            info = i;
            break;
          }
        }
        final price = info?.quote?.price;
        final dirText = a.kondisi == 'above' ? 'naik ke' : 'turun ke';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ALERT ${info?.label ?? a.instrument}: harga $dirText '
              '${Fmt.price(price, decimals: info?.quote?.decimals ?? 2)} '
              '(level ${Fmt.price(a.value, decimals: info?.quote?.decimals ?? 2)})',
            ),
            backgroundColor: a.kondisi == 'above'
                ? AppColors.up
                : AppColors.down,
            duration: const Duration(seconds: 8),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final instrumentsAsync = ref.watch(instrumentsProvider);
    final settings = ref.watch(settingsProvider);
    final selectedWatchlist = ref.watch(selectedWatchlistProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Bercak gradient hijau & oranye di atas dasar putih.
          const Positioned.fill(
            child: GradientBackdrop(blobs: GradientBackdrop.watchlist),
          ),
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: instrumentsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => _ErrorView(
                  message: e is ApiException ? e.message : '$e',
                  onRetry: _refresh,
                ),
                data: (list) {
                  final favorites = ref.watch(favoritesProvider);
                  final isFavorites =
                      selectedWatchlist == AppConfig.watchlistFavorites;
                  // Tab "Semua" = seluruh market dari backend; tab "Favorit" = yang
                  // sudah di-like pengguna, tetap mengikuti urutan market.
                  final shown = isFavorites
                      ? list.where((i) => favorites.contains(i.id)).toList()
                      : list;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
                    children: [
                      _GreetingHeader(name: settings.userName),
                      const SizedBox(height: 16),
                      _HeroCard(
                        stats: ref.watch(journalStatsProvider),
                        demoBalance: settings.demoBalance,
                        onGoTab: widget.onGoTab,
                      ),
                      const SizedBox(height: 18),
                      _WatchlistTabs(
                        selected: selectedWatchlist,
                        favoriteCount: favorites.length,
                        allCount: list.length,
                        onChanged: (key) =>
                            ref.read(selectedWatchlistProvider.notifier).state =
                                key,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isFavorites ? 'Favorit kamu' : 'Semua market',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (shown.isEmpty)
                        _EmptyFavorites(
                          onExplore: () =>
                              ref
                                      .read(selectedWatchlistProvider.notifier)
                                      .state =
                                  AppConfig.watchlistAll,
                        )
                      else
                        for (final info in shown) ...[
                          InstrumentCard(
                            info: info,
                            onTap: () => _openDetail(info),
                            onShowSpec: () => showInstrumentSpecSheet(context, info),
                            isFavorite: favorites.contains(info.id),
                            onToggleFavorite: () => ref
                                .read(favoritesProvider.notifier)
                                .toggle(info.id),
                          ),
                          const SizedBox(height: 10),
                        ],
                      const SizedBox(height: 8),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openDetail(InstrumentInfo info) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InstrumentDetailScreen(instrumentId: info.id),
      ),
    );
  }
}

/// Gerak harga minimum sesuai Spesifikasi Kontrak BBJ. Instrumen yang tidak
/// ada di brosur memakai patokan 1.00 dan diberi catatan "estimasi".
String _minMoveLabel(String id) {
  switch (id.toLowerCase()) {
    case 'xauusd':
      return 'USD 0.01 / troy oz';
    case 'bco10':
      return 'USD 0.01 / barel';
    case 'jpn225':
      return '5 Point';
    case 'hk50':
      return '1 Point';
    case 'usdjpy':
      return '0.01 (1 pip)';
    case 'gbpusd':
    case 'eurusd':
    case 'audusd':
    case 'usdchf':
      return '0.0001 (1 pip)';
    default:
      return '1.00 (estimasi)';
  }
}

Widget _specRow(String label, String value, {bool highlight = false}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 126,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
              color: highlight
                  ? BrandColors.greenDark
                  : const Color(0xFF111827),
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _specSection(String title, List<Widget> rows) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 14),
      Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: BrandColors.orangeDark,
          letterSpacing: 0.8,
        ),
      ),
      const SizedBox(height: 6),
      ...rows,
    ],
  );
}

/// Bottom sheet berisi spesifikasi kontrak satu instrumen. Biaya, margin,
/// spread, dan rollover dibaca dari [AppConfig]; ukuran kontrak & feed dari
/// data yang dikirim backend.
void showInstrumentSpecSheet(BuildContext context, InstrumentInfo info) {
  final id = info.id;
  final q = info.quote;
  final decimals = q?.decimals ?? 2;
  final spread = AppConfig.spreadOf(id);
  final pointValue = AppConfig.pointValueUsd(
    id,
    q?.price ?? 0,
    info.pointValuePerLot,
  );
  final rolloverBuy =
      (AppConfig.bbjRolloverBuy[id] ?? 0) * (1 + AppConfig.bbjVatPct);
  final rolloverSell =
      (AppConfig.bbjRolloverSell[id] ?? 0) * (1 + AppConfig.bbjVatPct);
  final code = AppConfig.bbjCodeOf(id);
  final contractSize = info.contractUnit == 'contract'
      ? '1 kontrak'
      : '${Fmt.price(info.contractSize, decimals: 0)} ${info.contractUnit}';
  final status = info.market.nextChangeAt == null
      ? info.market.label
      : '${info.market.label} · ${info.market.nextAction} '
          '${Fmt.timeLocal(info.market.nextChangeAt, withDate: true)}';
  final feedSpread = q?.marketSpread;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              info.label,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              info.name,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            _specSection('KONTRAK', [
              _specRow('Kode BBJ', code),
              _specRow('Ukuran kontrak', contractSize),
              _specRow('Gerak minimum', _minMoveLabel(id)),
              _specRow('Nilai / poin', Fmt.money(pointValue)),
              _specRow('Sesi terbaik', info.bestSessions.join(' · ')),
              _specRow('Status pasar', status),
            ]),
            _specSection('HARGA & SPREAD', [
              _specRow(
                'Harga pasar',
                q == null
                    ? '-'
                    : Fmt.price(q.price, decimals: decimals),
              ),
              if (q != null)
                _specRow(
                  'Ask / Bid demo',
                  '${Fmt.price(Pricing.ask(q, id), decimals: decimals)} / '
                      '${Fmt.price(Pricing.bid(q, id), decimals: decimals)}',
                ),
              _specRow(
                'Spread demo',
                '${Fmt.price(spread, decimals: decimals)} total '
                '(${Fmt.price(spread / 2, decimals: decimals)} / sisi)',
                highlight: true,
              ),
              if (q?.bid != null && q?.ask != null)
                _specRow(
                  'Bid / Ask feed',
                  '${Fmt.price(q!.bid!, decimals: decimals)} / '
                      '${Fmt.price(q.ask!, decimals: decimals)}',
                ),
              if (feedSpread != null)
                _specRow(
                  'Spread feed',
                  Fmt.price(feedSpread, decimals: decimals),
                ),
              if (q != null)
                _specRow('Sumber', q.source),
            ]),
            _specSection('MARGIN & BIAYA', [
              _specRow('Margin day', Fmt.money(AppConfig.marginDayOf(info.id))),
              _specRow(
                'Margin overnight',
                Fmt.money(AppConfig.marginOvernightOf(info.id)),
              ),
              _specRow(
                'Maintenance',
                '${(AppConfig.bbjMaintenancePct * 100).toStringAsFixed(0)}% '
                '(${Fmt.money(AppConfig.marginDayOf(info.id) *
                    AppConfig.bbjMaintenancePct)})',
              ),
              _specRow(
                'Auto liquidation',
                '${(AppConfig.bbjAutoLiquidationPct * 100).toStringAsFixed(0)}% '
                '(${Fmt.money(AppConfig.marginOvernightOf(info.id) *
                    AppConfig.bbjAutoLiquidationPct)})',
              ),
              _specRow(
                'Facility fee',
                '${Fmt.money(AppConfig.bbjFacilityFeePerSide)} / lot / sisi',
              ),
              _specRow(
                'VAT',
                '${(AppConfig.bbjVatPct * 100).toStringAsFixed(0)}% '
                '(${Fmt.money(AppConfig.bbjFacilityFeePerSide *
                    2 * AppConfig.bbjVatPct)} / lot buka-tutup)',
              ),
              _specRow(
                'Rollover BUY',
                '${Fmt.money(rolloverBuy)} / lot / malam',
              ),
              _specRow(
                'Rollover SELL',
                '${Fmt.money(rolloverSell)} / lot / malam',
              ),
            ]),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandColors.orange.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                code == '-'
                    ? 'US30, NAS100, dan US500 belum ada di Spesifikasi '
                        'Kontrak BBJ. Nilai poin, spread, dan margin memakai '
                        'angka estimasi.'
                    : 'Biaya dan rollover mengikuti Spesifikasi Kontrak BBJ. '
                        'Margin per instrumen mengikuti e-trade demo '
                        '(XUL10 USD 3.000/lot overnight; indeks berbeda). '
                        'Spread demo adalah total dua sisi; harga order '
                        'simetris di sekitar harga pasar, bukan bid/ask feed '
                        'chart.',
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.45,
                  color: Color(0xFF4B5563),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Header sapaan pengganti judul "Analisis Market": avatar inisial di kiri,
/// "Selamat pagi," + nama, dan tombol lonceng alert di kanan.
class _GreetingHeader extends ConsumerWidget {
  final String name;
  const _GreetingHeader({required this.name});

  static String _greeting(DateTime t) {
    final h = t.hour;
    if (h < 11) return 'Selamat pagi,';
    if (h < 15) return 'Selamat siang,';
    if (h < 19) return 'Selamat sore,';
    return 'Selamat malam,';
  }

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'T';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activeAlerts = ref.watch(activeAlertsCountProvider);

    return Row(
      children: [
        // Avatar inisial dengan gradient brand (belum ada foto profil).
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [BrandColors.greenDark, BrandColors.orange],
            ),
          ),
          child: Text(
            _initials,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(DateTime.now()),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.muted,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: const Color(0xFF111827),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AlertsScreen()),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Badge(
                  isLabelVisible: activeAlerts > 0,
                  label: Text('$activeAlerts'),
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    size: 22,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tab navigasi watchlist: Favorit (kiri, default) dan Semua (kanan).
/// Dibuat custom supaya posisi kiri/kanan pasti dan bisa menampilkan jumlah
/// market tanpa membuat header sesak.
class _WatchlistTabs extends StatelessWidget {
  final String selected;
  final int favoriteCount;
  final int allCount;
  final ValueChanged<String> onChanged;

  const _WatchlistTabs({
    required this.selected,
    required this.favoriteCount,
    required this.allCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _tab(
              theme,
              key: AppConfig.watchlistFavorites,
              icon: favoriteCount > 0
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              label: AppConfig.watchlistLabels[AppConfig.watchlistFavorites]!,
              count: favoriteCount,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _tab(
              theme,
              key: AppConfig.watchlistAll,
              icon: Icons.public_rounded,
              label: AppConfig.watchlistLabels[AppConfig.watchlistAll]!,
              count: allCount,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(
    ThemeData theme, {
    required String key,
    required IconData icon,
    required String label,
    required int count,
  }) {
    final active = selected == key;
    final fg = active ? Colors.white : AppColors.muted;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () => onChanged(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: active ? BrandColors.greenDeep : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: active ? BrandColors.orange : fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white.withValues(alpha: 0.16)
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: active ? Colors.white : AppColors.muted,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keadaan kosong saat belum ada market yang di-like.
class _EmptyFavorites extends StatelessWidget {
  final VoidCallback onExplore;
  const _EmptyFavorites({required this.onExplore});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(Icons.star_border_rounded, size: 44, color: BrandColors.orange),
          const SizedBox(height: 10),
          Text(
            'Belum ada market favorit',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tandai market dengan ikon bintang.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: onExplore,
            icon: const Icon(Icons.public_rounded, size: 18),
            label: const Text('Jelajahi Semua Market'),
          ),
        ],
      ),
    );
  }
}

/// Hero card gelap di atas watchlist: Net P/L jurnal + aksi cepat.
class _HeroCard extends StatelessWidget {
  final JournalStats stats;
  final double demoBalance;
  final void Function(int index)? onGoTab;
  const _HeroCard({
    required this.stats,
    required this.demoBalance,
    this.onGoTab,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 10),
      decoration: BoxDecoration(
        color: BrandColors.greenDeep,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          Positioned(right: -24, top: -34, child: _circle(110)),
          Positioned(right: 58, top: 48, child: _circle(64)),
          SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                const Text(
                  'Equity Demo',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  Fmt.money(demoBalance),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Net P/L Jurnal: ${Fmt.money(stats.netPnl)}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _action(
                        icon: Icons.event_outlined,
                        label: 'Kalender',
                        onTap: () => onGoTab?.call(1),
                      ),
                      _action(
                        icon: Icons.newspaper_outlined,
                        label: 'News',
                        onTap: () => onGoTab?.call(2),
                      ),
                      _action(
                        icon: Icons.menu_book_outlined,
                        label: 'Jurnal',
                        // HomeShell hanya punya 4 tab (0-3), jadi index 4 dulu
                        // bikin IndexedStack out of range -> layar blank.
                        // Jurnal dibuka sebagai halaman penuh, sama seperti dari Atur.
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const JournalScreen(),
                          ),
                        ),
                        highlight: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _circle(double s) => Container(
    width: s,
    height: s,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.05),
      shape: BoxShape.circle,
    ),
  );

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool highlight = false,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: highlight
                  ? BrandColors.orange
                  : Colors.white.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

class _StatusDot extends StatelessWidget {
  final MarketStatus status;
  const _StatusDot({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = status.open ? AppColors.up : AppColors.muted;
    return Tooltip(
      message: status.nextChangeAt != null
          ? 'Next ${status.nextAction}: ${Fmt.timeLocal(status.nextChangeAt, withDate: true)}'
          : status.label,
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

/// Sparkline mini (30 candle H1) — sekali muat per sesi, gagal = kosong.
class _Sparkline extends ConsumerWidget {
  final String instrumentId;
  final bool up;
  const _Sparkline({required this.instrumentId, required this.up});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sparklineProvider(instrumentId));
    return SizedBox(
      width: 54,
      height: 30,
      child: async.when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const SizedBox.shrink(),
        data: (points) => points.length < 2
            ? const SizedBox.shrink()
            : CustomPaint(
                size: const Size(54, 30),
                painter: _SparkPainter(
                  points,
                  up ? AppColors.up : AppColors.down,
                ),
              ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> data;
  final Color color;
  _SparkPainter(this.data, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    var min = data.first, max = data.first;
    for (final v in data) {
      if (v < min) min = v;
      if (v > max) max = v;
    }
    final span = max - min == 0 ? 1.0 : max - min;
    final step = size.width / (data.length - 1);
    Offset pt(int i) => Offset(
      i * step,
      size.height - 2 - ((data[i] - min) / span) * (size.height - 4),
    );

    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < data.length; i++) {
      line.lineTo(pt(i).dx, pt(i).dy);
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.data != data || old.color != color;
}

class InstrumentCard extends StatelessWidget {
  final InstrumentInfo info;
  final VoidCallback onTap;

  /// Ikon "i" di samping judul: membuka spesifikasi kontrak tanpa pindah halaman.
  final VoidCallback? onShowSpec;

  /// Status like pengguna. Bintang di kanan kartu untuk like/unlike.
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  const InstrumentCard({
    super.key,
    required this.info,
    required this.onTap,
    this.onShowSpec,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = info.quote;
    final decimals = q?.decimals ?? 2;
    final up = (q?.change ?? 0) >= 0;
    final changeColor = q == null
        ? AppColors.muted
        : up
        ? AppColors.up
        : AppColors.down;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: AppConfig.instrumentLogos.containsKey(info.id)
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child:
                            AppConfig.instrumentLogos[info.id]!.endsWith('.svg')
                            ? SvgPicture.asset(
                                AppConfig.instrumentLogos[info.id]!,
                                fit: BoxFit.cover,
                                width: 36,
                                height: 36,
                              )
                            : Image.asset(
                                AppConfig.instrumentLogos[info.id]!,
                                fit: BoxFit.cover,
                                width: 36,
                                height: 36,
                                errorBuilder: (_, _, _) =>
                                    _fallbackIcon(info.label, theme),
                              ),
                      )
                    : _fallbackIcon(info.label, theme),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _StatusDot(status: info.market),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            info.label,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        // Badge spesifikasi di samping judul instrumen.
                        if (onShowSpec != null) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Lihat spesifikasi kontrak',
                            child: InkWell(
                              onTap: onShowSpec,
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 19,
                                height: 19,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      BrandColors.greenDark,
                                      BrandColors.orange,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: BrandColors.greenDark
                                          .withValues(alpha: 0.18),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.info,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    // Detail kecil nama instrumen (mis. "Gold Spot vs US Dollar").
                    const SizedBox(height: 2),
                    Text(
                      info.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Sparkline(instrumentId: info.id, up: up),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    q == null ? '-' : Fmt.price(q.price, decimals: decimals),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (q != null)
                    Text(
                      '${up ? '▲' : '▼'} ${Fmt.pct(q.changePct)}',
                      style: TextStyle(
                        color: changeColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  else
                    Text(
                      info.error ?? 'Data tidak tersedia',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
              if (onToggleFavorite != null) ...[
                IconButton(
                  tooltip: isFavorite
                      ? 'Hapus dari favorit'
                      : 'Tambah ke favorit',
                  onPressed: onToggleFavorite,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 26,
                    height: 32,
                  ),
                  iconSize: 22,
                  icon: Icon(
                    isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                    color: isFavorite ? BrandColors.orange : AppColors.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackIcon(String label, ThemeData theme) => Text(
    label.substring(0, 1),
    style: TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 15,
      color: theme.colorScheme.onPrimaryContainer,
    ),
  );
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 40),
        Icon(
          Icons.cloud_off,
          size: 56,
          color: Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(height: 12),
        Text(
          'Gagal memuat data',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          '$message\n\nPastikan backend berjalan, lalu cek URL backend di menu Atur.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      ],
    );
  }
}
