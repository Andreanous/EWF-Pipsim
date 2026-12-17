import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../core/etrade_margin.dart';
import '../core/formatters.dart';
import '../core/pricing.dart';
import '../models/analysis.dart';
import '../models/instrument.dart';
import '../models/demo_trade.dart';
import '../models/user_data.dart';
import '../providers/providers.dart';
import '../widgets/analysis_cards.dart';
import '../widgets/common.dart';
import '../widgets/gradient_backdrop.dart';
import '../widgets/native_candle_chart.dart';
import '../widgets/tradingview_webview.dart';

/// Detail instrumen: chart + sinyal entry + indikator + AI
class InstrumentDetailScreen extends ConsumerStatefulWidget {
  final String instrumentId;
  const InstrumentDetailScreen({super.key, required this.instrumentId});

  @override
  ConsumerState<InstrumentDetailScreen> createState() =>
      _InstrumentDetailScreenState();
}

class _InstrumentDetailScreenState extends ConsumerState<InstrumentDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late String _interval;
  late String _mode;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _interval = settings.defaultInterval;
    _mode = settings.defaultMode;
    _tabController = TabController(length: 3, vsync: this);

    // Mulai ambil analisa di latar begitu layar dibuka (bagian cepat saja, tanpa
    // AI). Tab Analisa jadi sudah siap saat diketuk, bukan menunggu dari nol.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(analysisProvider(AnalysisRequest(
            instrument: widget.instrumentId,
            interval: _interval,
            mode: _mode,
          )).future)
          .ignore();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool get _supportsWebView {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  Widget build(BuildContext context) {
    final instrumentsAsync = ref.watch(instrumentsProvider);
    InstrumentInfo? info;
    for (final i in instrumentsAsync.valueOrNull ?? <InstrumentInfo>[]) {
      if (i.id == widget.instrumentId) {
        info = i;
        break;
      }
    }

    final activeTrades = ref.watch(
      activeDemoTradesProvider(widget.instrumentId),
    );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        centerTitle: true,
        // Toolbar lebih pendek supaya jarak atas label tidak terlalu lega.
        toolbarHeight: 44,
        // Background navigasi + nama market hijau (bukan warna teksnya).
        backgroundColor: BrandColors.greenDeep,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [BrandColors.greenDark, BrandColors.greenDeep],
            ),
          ),
        ),
        // Teks & ikon putih supaya terbaca di atas background hijau.
        iconTheme: const IconThemeData(color: BrandColors.white),
        titleTextStyle: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: BrandColors.white,
        ),
        title: Text(info?.label ?? widget.instrumentId.toUpperCase()),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: BrandColors.orange,
          labelColor: BrandColors.orange,
          // Tab tidak aktif putih transparan; yang aktif tetap oranye.
          unselectedLabelColor: BrandColors.white.withValues(alpha: 0.72),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelStyle: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
          tabs: const [
            Tab(
              height: 38,
              child: _TabLabel(icon: Icons.candlestick_chart, text: 'Chart'),
            ),
            Tab(
              height: 38,
              child: _TabLabel(icon: Icons.layers_outlined, text: 'Posisi'),
            ),
            Tab(
              height: 38,
              child: _TabLabel(icon: Icons.insights, text: 'Analisa'),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          _PendingOrderWatcher(instrumentId: widget.instrumentId),
          // Bercak gradient sama seperti halaman watchlist utama.
          const Positioned.fill(
            child: GradientBackdrop(blobs: GradientBackdrop.detail),
          ),
          Column(
            children: [
              // Background hitam di balik banner HANYA di tab Chart (index 0):
              // sudut rounded bawah banner menyingkap hitam, bukan putih.
              // Di tab Posisi/Analisa banner memakai latar biasa.
              if (info != null)
                AnimatedBuilder(
                  animation: _tabController,
                  builder: (context, child) {
                    return _tabController.index == 0
                        ? Container(color: Colors.black, child: child)
                        : child!;
                  },
                  child: _QuoteHeader(info: info),
                ),
              if (activeTrades.isNotEmpty)
                AnimatedBuilder(
                  animation: _tabController,
                  builder: (context, _) {
                    // Strip ringkas hanya di tab Chart/Analisa — di tab Posisi
                    // sudah ada ringkasan sendiri.
                    if (_tabController.index == 1) {
                      return const SizedBox.shrink();
                    }
                    return _PositionsStrip(
                      instrumentId: widget.instrumentId,
                      onTap: () => _tabController.animateTo(1),
                      dark: _tabController.index == 0,
                    );
                  },
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildChart(info),
                    _PositionsTab(instrumentId: widget.instrumentId),
                    _SignalTab(
                      instrumentId: widget.instrumentId,
                      interval: _interval,
                      mode: _mode,
                    ),
                  ],
                ),
              ),
              if (info != null)
                _TradeBar(
                  info: info,
                  onOrderPlaced: () => _tabController.animateTo(1),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChart(InstrumentInfo? info) {
    return Column(
      children: [
        Expanded(
          child: _supportsWebView && (info?.tradingview.isNotEmpty ?? false)
              ? TradingViewWebView(
                  symbol: info!.tradingview,
                  interval: _interval,
                )
              : NativeCandleChart(
                  instrumentId: widget.instrumentId,
                  interval: _interval,
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: WidgetStateProperty.all(
                        const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      minimumSize: WidgetStateProperty.all(
                        const Size(0, 32),
                      ),
                      textStyle: WidgetStateProperty.all(
                        const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    segments: [
                      for (final iv in ['M5', 'M15', 'H1', 'H4', 'D1'])
                        ButtonSegment(value: iv, label: Text(iv)),
                    ],
                    selected: {_interval},
                    onSelectionChanged: (s) =>
                        setState(() => _interval = s.first),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _mode,
                isDense: true,
                iconSize: 22,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 'scalping', child: Text('Scalping')),
                  DropdownMenuItem(value: 'intraday', child: Text('Intraday')),
                  DropdownMenuItem(value: 'swing', child: Text('Swing')),
                ],
                onChanged: (v) => setState(() => _mode = v ?? 'intraday'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Mengawasi harga live dan mengeksekusi pending order otomatis.
/// BUY_LIMIT kena saat ask <= harga limit; SELL_LIMIT saat bid >= harga limit.
class _PendingOrderWatcher extends ConsumerWidget {
  final String instrumentId;
  const _PendingOrderWatcher({required this.instrumentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    ref.listen<Quote?>(liveQuoteProvider(instrumentId), (previous, q) {
      if (q == null) return;
      final ask = Pricing.ask(q, instrumentId);
      final bid = Pricing.bid(q, instrumentId);
      ref
          .read(pendingOrdersProvider.notifier)
          .checkTriggers(instrumentId, ask, bid)
          .then((hits) async {
        if (hits.isEmpty) return;
        // Sama seperti market order: fee sisi entry langsung dipotong.
        var totalFee = 0.0;
        for (final h in hits) {
          totalFee += AppConfig.bbjSideCost(h.order.lot);
        }
        final settings = ref.read(settingsProvider);
        await ref.read(settingsProvider.notifier).update(
              settings.copyWith(demoBalance: settings.demoBalance - totalFee),
            );
        for (final h in hits) {
          final o = h.order;
          final fee = AppConfig.bbjSideCost(o.lot);
          await ref.read(demoTradesProvider.notifier).add(
                DemoTrade(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  instrument: o.instrument,
                  direction: o.direction,
                  entryPrice: h.fillPrice,
                  lot: o.lot,
                  pointValue: o.pointValue,
                  openedAt: DateTime.now(),
                  entryFeePaid: fee,
                ),
              );
        }
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              '${hits.length} pending order terkena: '
              '${hits.map((h) => h.order.type).join(', ')}',
            ),
          ),
        );
      });
    });
    return const SizedBox.shrink();
  }
}

/// Bar bawah: tombol BUY & SELL dengan harga live di dalam tombolnya.
/// Angka di tombol ikut stream Socket.IO, jadi user melihat harga yang akan
/// dia dapat sebelum menekan tombol.
class _TradeBar extends ConsumerWidget {
  final InstrumentInfo info;
  final VoidCallback? onOrderPlaced;
  const _TradeBar({required this.info, this.onOrderPlaced});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(liveQuoteProvider(info.id));
    final decimals = q?.decimals ?? 2;
    final buyText = q == null
        ? '—'
        : Fmt.price(Pricing.ask(q, info.id), decimals: decimals);
    final sellText = q == null
        ? '—'
        : Fmt.price(Pricing.bid(q, info.id), decimals: decimals);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: _SideButton(
              side: 'BUY',
              color: AppColors.up,
              priceText: buyText,
              onTap: () => _openOrder(context, ref, 'BUY'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SideButton(
              side: 'SELL',
              color: AppColors.down,
              priceText: sellText,
              onTap: () => _openOrder(context, ref, 'SELL'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openOrder(
    BuildContext context,
    WidgetRef ref,
    String direction,
  ) async {
    final before = ref.read(activeDemoTradesProvider(info.id)).length;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _OrderSheet(info: info, direction: direction),
    );
    // Kalau posisi baru benar-benar dibuka, langsung tampilkan tab Posisi.
    final after = ref.read(activeDemoTradesProvider(info.id)).length;
    if (after > before) onOrderPlaced?.call();
  }
}

class _SideButton extends StatelessWidget {
  final String side;
  final Color color;
  final String priceText;
  final VoidCallback onTap;

  const _SideButton({
    required this.side,
    required this.color,
    required this.priceText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isBuy = side == 'BUY';
    return SizedBox(
      height: 58,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  side,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isBuy ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 14,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              priceText,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Panel konfirmasi order. Harga di sini live (rebuild tiap tick) dan harga
/// yang dipakai untuk entry dibaca ulang tepat saat tombol konfirmasi ditekan.
/// Ukuran posisi tetap 1.00 lot; posisi boleh ditumpuk seperti MetaTrader.
class _OrderSheet extends ConsumerStatefulWidget {
  final InstrumentInfo info;
  final String direction;
  const _OrderSheet({required this.info, required this.direction});

  @override
  ConsumerState<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends ConsumerState<_OrderSheet> {
  String _type = 'MARKET'; // MARKET / BUY_LIMIT / SELL_LIMIT
  final _limitCtrl = TextEditingController();

  @override
  void dispose() {
    _limitCtrl.dispose();
    super.dispose();
  }

  String get _effectiveDirection => _type == 'MARKET'
      ? widget.direction
      : (_type == 'BUY_LIMIT' ? 'BUY' : 'SELL');

  double? _suggestedLimit(Quote? q) {
    if (q == null) return null;
    final step = 6 * AppConfig.pointSizeOf(widget.info.id);
    return _type == 'BUY_LIMIT'
        ? Pricing.bid(q, widget.info.id) - step
        : Pricing.ask(q, widget.info.id) + step;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = widget.info;
    final q = ref.watch(liveQuoteProvider(info.id));
    final decimals = q?.decimals ?? 2;
    final direction = _effectiveDirection;
    final isBuy = direction == 'BUY';
    final color = isBuy ? AppColors.up : AppColors.down;
    const lot = AppConfig.demoLot;
    final pointValueUsd = AppConfig.pointValueUsd(
      info.id,
      q?.price ?? 0,
      info.pointValuePerLot,
    );
    final valuePerPoint = pointValueUsd * lot;
    final spread = AppConfig.spreadOf(info.id);
    final spreadPoints = spread / AppConfig.pointSizeOf(info.id);
    // BUY pakai ask, SELL pakai bid — bukan harga mid yang sama.
    if (_type != 'MARKET' && _limitCtrl.text.trim().isEmpty) {
      final suggestion = _suggestedLimit(q);
      if (suggestion != null) {
        _limitCtrl.text = suggestion.toStringAsFixed(decimals);
      }
    }
    final limitPrice = double.tryParse(_limitCtrl.text.replaceAll(',', '.'));
    final price = _type == 'MARKET'
        ? (q == null ? null : Pricing.entry(direction, q, info.id))
        : limitPrice;

    // Estimasi biaya transaksi sesuai Spesifikasi Kontrak BBJ (1 lot).
    final spreadCost = spreadPoints * pointValueUsd * lot;
    final facilityFee = AppConfig.bbjFacilityFeePerSide * 2 * lot;
    final vatFee = facilityFee * AppConfig.bbjVatPct;
    final totalCost = spreadCost + facilityFee + vatFee;
    final marginNeeded = AppConfig.marginDayOf(info.id) * lot;

    // Info penumpukan posisi (stacking) pada instrumen ini.
    final open = ref.watch(activeDemoTradesProvider(info.id));
    final equityDemo = ref.watch(settingsProvider).demoBalance;
    // Margin harian instrumen ini setelah order masuk. Posisi berlawanan arah
    // pada instrumen yang sama di-netting seperti e-trade (locking + net).
    final marginAfter = EtradeMargin.dayOf([
      for (final t in open)
        MarginPosition(
          instrument: t.instrument,
          direction: t.direction,
          lot: t.lot,
        ),
      MarginPosition(
        instrument: info.id,
        direction: _effectiveDirection,
        lot: lot,
      ),
    ], info.id);
    final marginExceeds = marginAfter > equityDemo;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '$direction ${info.label}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const Spacer(),
                TintedPill(text: 'DEMO', color: BrandColors.orange),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                _typeChip(context, 'MARKET', 'Market', Icons.bolt),
                _typeChip(context, 'BUY_LIMIT', 'Buy Limit', Icons.arrow_downward),
                _typeChip(context, 'SELL_LIMIT', 'Sell Limit', Icons.arrow_upward),
              ],
            ),
            if (_type != 'MARKET') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _limitCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Harga Limit',
                  border: const OutlineInputBorder(),
                  suffixText: _type == 'BUY_LIMIT' ? 'ask ≤ harga' : 'bid ≥ harga',
                  helperText: _type == 'BUY_LIMIT'
                      ? 'Beli saat harga turun sampai ke level ini'
                      : 'Jual saat harga naik sampai ke level ini',
                ),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.up,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _type == 'MARKET'
                                ? (isBuy ? 'HARGA ASK · BUY' : 'HARGA BID · SELL')
                                : 'HARGA LIMIT · ${isBuy ? 'BUY LIMIT' : 'SELL LIMIT'}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.outline,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        price == null
                            ? '—'
                            : Fmt.price(price, decimals: decimals),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (q != null)
                    ChangePill(
                      change: q.change,
                      changePct: q.changePct,
                      decimals: decimals,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'Mid ${q == null ? '—' : Fmt.price(q.price, decimals: decimals)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Spread ${Fmt.price(spread, decimals: decimals)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'Biaya est. ${Fmt.money(totalCost)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Margin ${Fmt.money(marginNeeded)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
                const Spacer(),
                Text(
                  'Nilai ${Fmt.money(valuePerPoint)}/point',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
            if (open.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Sudah ada ${open.length} posisi terbuka di instrumen ini.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: BrandColors.greenDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (marginExceeds) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: AppColors.down,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Total margin ${Fmt.money(marginAfter)} melebihi Equity Demo '
                      '${Fmt.money(equityDemo)}.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.down,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: price == null
                    ? null
                    : () => _confirm(context, ref, price),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${_type == 'MARKET' ? direction : (_type == 'BUY_LIMIT' ? 'BUY LIMIT' : 'SELL LIMIT')} '
                      '${AppConfig.demoLotText} Lot',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isBuy ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      Fmt.price(price, decimals: decimals),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typeChip(BuildContext context, String value, String label, IconData icon) {
    final selected = _type == value;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Text(label),
        ],
      ),
      selected: selected,
      onSelected: (_) => setState(() => _type = value),
    );
  }

  Future<void> _confirm(
    BuildContext context,
    WidgetRef ref,
    double shownPrice,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final info = widget.info;
    final direction = _effectiveDirection;
    final decimals = ref.read(liveQuoteProvider(info.id))?.decimals ?? 2;

    if (_type == 'MARKET') {
      // Baca quote TERBARU, lalu hitung harga sisi sesuai arah order.
      final fresh = ref.read(liveQuoteProvider(info.id));
      final entryPrice = fresh == null
          ? shownPrice
          : Pricing.entry(direction, fresh, info.id);

      // e-trade memotong facility fee + VAT sisi entry di saat buka.
      final entryFee = AppConfig.bbjSideCost(AppConfig.demoLot);
      final settings = ref.read(settingsProvider);
      await ref.read(settingsProvider.notifier).update(
            settings.copyWith(demoBalance: settings.demoBalance - entryFee),
          );
      await ref.read(demoTradesProvider.notifier).add(
            DemoTrade(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              instrument: info.id,
              direction: direction,
              entryPrice: entryPrice,
              lot: AppConfig.demoLot,
              pointValue: info.pointValuePerLot,
              openedAt: DateTime.now(),
              entryFeePaid: entryFee,
            ),
          );

      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '$direction ${AppConfig.demoLotText} lot '
            '${direction == 'BUY' ? '↗' : '↘'} '
            '${Fmt.price(entryPrice, decimals: decimals)} · '
            'Fee ${Fmt.money(entryFee)}',
          ),
        ),
      );
      return;
    }

    final limit = double.tryParse(_limitCtrl.text.replaceAll(',', '.'));
    if (limit == null || limit <= 0) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Harga limit belum valid')),
      );
      return;
    }

    ref.read(pendingOrdersProvider.notifier).add(
          PendingOrder(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            instrument: info.id,
            type: _type,
            price: limit,
            lot: AppConfig.demoLot,
            pointValue: info.pointValuePerLot,
            createdAt: DateTime.now(),
          ),
        );

    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '$_type ${AppConfig.demoLotText} lot dipasang di '
          '${Fmt.price(limit, decimals: decimals)}',
        ),
      ),
    );
  }
}

/// Label tab: ikon + teks dalam satu baris. Warnanya ikut TabBar
/// (labelColor oranye saat aktif, unselectedLabelColor putih saat tidak).
class _TabLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  const _TabLabel({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15),
        const SizedBox(width: 4),
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

/// Strip ringkas di atas chart: jumlah posisi + floating P/L gabungan.
/// Tap untuk lompat ke tab "Posisi" (daftar lengkap gaya MT5).
class _PositionsStrip extends ConsumerWidget {
  final String instrumentId;
  final VoidCallback onTap;

  /// Tema gelap khusus tab Chart, supaya menyatu dengan area chart.
  final bool dark;
  const _PositionsStrip({
    required this.instrumentId,
    required this.onTap,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trades = ref.watch(activeDemoTradesProvider(instrumentId));
    if (trades.isEmpty) return const SizedBox.shrink();

    var lots = 0.0;
    var pnl = 0.0;
    for (final t in trades) {
      lots += t.lot;
      final q = ref.watch(liveQuoteProvider(t.instrument));
      final exit = q == null
          ? t.entryPrice
          : Pricing.exit(t.direction, q, t.instrument);
      pnl += t.calculatePnl(exit);
    }
    final profit = pnl >= 0;

    // Tema gelap hanya dipakai di tab Chart; tab lain tetap terang.
    final bg = dark
        ? const Color.fromARGB(255, 35, 45, 54)
        : BrandColors.greenDark.withValues(alpha: 0.08);
    final radius = BorderRadius.circular(14);
    final titleColor = dark ? Colors.white : BrandColors.greenDark;
    final labelColor = dark
        ? Colors.white.withValues(alpha: 0.55)
        : AppColors.muted;
    final pnlColor = profit
        ? (dark ? const Color(0xFF4ADE80) : AppColors.up)
        : (dark ? const Color(0xFFF87171) : AppColors.down);

    // Bentuk ikon dibuat sama di Chart & Analisa, hanya warnanya yang beda.
    final icon = Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: dark
            ? const Color(0xFF4ADE80).withValues(alpha: 0.12)
            : BrandColors.greenDark.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        Icons.layers_outlined,
        size: 14,
        color: dark ? const Color(0xFF4ADE80) : BrandColors.greenDark,
      ),
    );

    final pnlWidget = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: pnlColor.withValues(alpha: dark ? 0.12 : 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        Fmt.signed(pnl),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: pnlColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    final card = InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: Border.all(
            color: dark
                ? Colors.white.withValues(alpha: 0.06)
                : BrandColors.greenDark.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: dark
                  ? Colors.black.withValues(alpha: 0.35)
                  : BrandColors.greenDark.withValues(alpha: 0.07),
              blurRadius: dark ? 10 : 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 9),
            Text(
              '${trades.length} posisi • ${lots.toStringAsFixed(2)} lot',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
            const Spacer(),
            Text(
              'Floating ',
              style: TextStyle(fontSize: 10.5, color: labelColor),
            ),
            pnlWidget,
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: dark
                  ? Colors.white.withValues(alpha: 0.38)
                  : AppColors.muted,
            ),
          ],
        ),
      ),
    );

    // Di tab Chart, celah di sekitar kartu ikut digelapkan supaya tidak ada
    // garis putih yang memisahkan banner harga dan area chart.
    if (dark) {
      return Container(
        width: double.infinity,
        color: const Color.fromARGB(255, 0, 0, 0),
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
        child: card,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      child: card,
    );
  }
}

/// Tab "Posisi": daftar posisi terbuka pada instrumen ini, disusun seperti
/// panel Trade di MetaTrader 5 tapi dengan kartu yang lebih rapi.
class _PositionsTab extends ConsumerWidget {
  final String instrumentId;
  const _PositionsTab({required this.instrumentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final trades = ref.watch(activeDemoTradesProvider(instrumentId));
    final pending = ref.watch(activePendingOrdersProvider(instrumentId));

    final emptyState = Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: BrandColors.greenDark.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.layers_outlined,
                size: 30,
                color: BrandColors.greenDark,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Belum ada posisi terbuka',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Tekan BUY atau SELL di bawah, atau pasang Buy Limit / Sell '
              'Limit. Lot tetap 1.00 dan posisi boleh ditumpuk.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );

    if (trades.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        children: [
          if (pending.isNotEmpty) _pendingOrdersCard(context, ref, pending),
          emptyState,
        ],
      );
    }

    var lots = 0.0;
    var pnl = 0.0;
    for (final t in trades) {
      lots += t.lot;
      final q = ref.watch(liveQuoteProvider(t.instrument));
      final exit = q == null
          ? t.entryPrice
          : Pricing.exit(t.direction, q, t.instrument);
      pnl += t.calculatePnl(exit);
    }
    // Margin per instrumen, bukan angka global: XUL10 1.000 harian /
    // 3.000 overnight, instrumen lain 1.000 / 2.000. Posisi berlawanan arah
    // pada instrumen yang sama dipecah jadi `net` + `locking` seperti e-trade;
    // sisi locking hanya kena USD 300/lot.
    final account = [
      for (final t in ref.watch(demoTradesProvider))
        if (t.isOpen)
          MarginPosition(
            instrument: t.instrument,
            direction: t.direction,
            lot: t.lot,
          ),
    ];
    final ownLots = EtradeMargin.effectiveLots(account, instrumentId);
    final margin = EtradeMargin.dayOf(account, instrumentId);
    final profit = pnl >= 0;
    final balance = ref.watch(settingsProvider).demoBalance;
    final equity = balance + pnl;
    final effectiveMargin = equity - margin;
    final equityRatio = margin > 0 ? (equity / margin) * 100 : 0.0;
    final code = (AppConfig.bbjCode[instrumentId] ?? instrumentId.toUpperCase())
        .replaceAll(' BBJ', '');

    // Call margin & auto liquidation memakai rumus e-trade (diverifikasi
    // 2026-12-04 dari field `cm`/`al` accountsummary):
    //   CM = entry - (balance - margin_lain - 0.70 x dtm) / (lot x pointValue)
    //   AL = entry - (balance - 0.30 x ntm) / (lot x pointValue)
    // AL memakai margin OVERNIGHT total akun; CM memakai margin HARIAN dan
    // mengecualikan margin posisi lain yang ikut menahan akun.
    final first = trades.first;
    final sameDirection =
        trades.every((t) => t.direction == first.direction);
    final avgEntry =
        trades.fold<double>(0, (s, t) => s + t.entryPrice * t.lot) / lots;
    final currentQ = ref.watch(liveQuoteProvider(instrumentId));
    final perLotValue = AppConfig.pointValueUsd(
      instrumentId,
      currentQ?.price ?? avgEntry,
      first.pointValue,
    );
    final adverse = first.direction == 'BUY' ? -1.0 : 1.0;
    final callDistance = EtradeMargin.callDistance(
      balance: balance,
      lots: ownLots,
      perLotValue: perLotValue,
      dayTotal: EtradeMargin.dayTotal(account),
      ownDay: margin,
    );
    final liqDistance = EtradeMargin.liquidationDistance(
      balance: balance,
      lots: ownLots,
      perLotValue: perLotValue,
      nightTotal: EtradeMargin.nightTotal(account),
    );
    // callDistance/liqDistance dihitung dalam pip/poin, bukan harga mentah.
    // Tanpa dikali pointSize, forex (0.0001), JPY & BCO10 (0.01) salah ratusan.
    final pointSize = AppConfig.pointSizeOf(instrumentId);
    final decimals = currentQ?.decimals ?? 2;
    final callText = sameDirection
        ? Fmt.price(avgEntry + adverse * callDistance * pointSize,
            decimals: decimals)
        : '--';
    final liqText = sameDirection
        ? Fmt.price(avgEntry + adverse * liqDistance * pointSize,
            decimals: decimals)
        : '--';

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      children: [
        if (pending.isNotEmpty) ...[
          _pendingOrdersCard(context, ref, pending),
          const SizedBox(height: 10),
        ],
        // Ringkasan saldo & margin, disusun 4 : 4 seperti temporary statement.
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: BrandColors.greenDark.withValues(alpha: 0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: BrandColors.greenDark.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: BrandColors.greenDark.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 16,
                      color: BrandColors.greenDark,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'RINGKASAN POSISI',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: BrandColors.greenDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${trades.length} posisi • '
                          '${lots.toStringAsFixed(2)} lot • $code',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async => await _closeAll(context, ref, trades),
                    icon: const Icon(Icons.close, size: 13),
                    label: const Text(
                      'Tutup',
                      style: TextStyle(fontSize: 10.5),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.down,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 28),
                    ),
                  ),
                ],
              ),
              const Divider(height: 18),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1.05,
                children: [
                  _metricTile('New Balance', Fmt.money(balance)),
                  _metricTile(
                    'Floating P/L',
                    Fmt.signed(pnl),
                    color: profit ? AppColors.up : AppColors.down,
                  ),
                  _metricTile('Equity', Fmt.money(equity), bold: true),
                  _metricTile('Margin', Fmt.money(margin)),
                  _metricTile('Eff. Margin', Fmt.money(effectiveMargin)),
                  _metricTile('Call Margin', callText),
                  _metricTile('Auto Liq.', liqText),
                  _metricTile(
                    'Eq. Ratio',
                    '${equityRatio.toStringAsFixed(2)}%',
                    color: equityRatio >= 100 ? AppColors.up : AppColors.down,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final t in trades) ...[
          _PositionCard(trade: t),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        Text(
          'PnL memakai harga live: BUY ditutup di bid, SELL ditutup di ask. '
          'Menutup posisi menambah Equity Demo dan mencatat jurnal.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.muted,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }

  /// Satu kotak metrik ringkasan: label kecil di atas, nilai tebal di bawah.
  Widget _metricTile(
    String label,
    String value, {
    Color? color,
    bool bold = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: BrandColors.greenDark.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: bold ? 12 : 11,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
                color: color ?? const Color(0xFF1F2937),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingOrdersCard(
    BuildContext context,
    WidgetRef ref,
    List<PendingOrder> orders,
  ) {
    final q = ref.watch(liveQuoteProvider(instrumentId));
    final decimals = q?.decimals ?? 2;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandColors.orange.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.schedule,
                size: 16,
                color: BrandColors.orange,
              ),
              const SizedBox(width: 6),
              Text(
                'Pending order (${orders.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final o in orders)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(
                    o.type == 'BUY_LIMIT'
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                    size: 15,
                    color: o.type == 'BUY_LIMIT'
                        ? AppColors.up
                        : AppColors.down,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${o.type.replaceAll('_', ' ')} • ${o.lot.toStringAsFixed(2)} lot',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          Fmt.price(o.price, decimals: decimals),
                          style: const TextStyle(
                            fontSize: 12,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        ref.read(pendingOrdersProvider.notifier).cancel(o.id),
                    icon: const Icon(Icons.close, size: 16),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Batalkan',
                  ),
                ],
              ),
            ),
          Text(
            'BUY_LIMIT jalan saat ask ≤ harga, SELL_LIMIT saat bid ≥ harga.',
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _closeAll(
    BuildContext context,
    WidgetRef ref,
    List<DemoTrade> trades,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final list = List<DemoTrade>.from(trades);
    var total = 0.0;
    for (final t in list) {
      final q = ref.read(liveQuoteProvider(t.instrument));
      final exit = q == null
          ? t.entryPrice
          : Pricing.exit(t.direction, q, t.instrument);
      total += t.calculatePnl(exit);
      await _closeDemoTrade(context, t, exit, notify: false);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${list.length} posisi ditutup • total PnL ${Fmt.signed(total)}',
        ),
      ),
    );
  }
}

/// Kartu satu posisi: arah, lot, harga entry vs harga kini, margin, PnL.
class _PositionCard extends ConsumerWidget {
  final DemoTrade trade;
  const _PositionCard({required this.trade});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final q = ref.watch(liveQuoteProvider(trade.instrument));
    final decimals = q?.decimals ?? 2;
    final isBuy = trade.direction == 'BUY';
    final accent = isBuy ? AppColors.up : AppColors.down;
    // BUY ditutup di bid, SELL ditutup di ask — persis seperti broker.
    final exitPrice = q == null
        ? trade.entryPrice
        : Pricing.exit(trade.direction, q, trade.instrument);
    final pnl = trade.calculatePnl(exitPrice);
    final profit = pnl >= 0;
    final margin = AppConfig.marginDayOf(trade.instrument) * trade.lot;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Icon(
                      isBuy ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 12,
                      color: accent,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      trade.direction,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${trade.lot.toStringAsFixed(2)} lot',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                Fmt.signed(pnl),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: profit ? AppColors.up : AppColors.down,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                onPressed: () async =>
                    await _closeDemoTrade(context, trade, exitPrice),
                tooltip: 'Tutup posisi',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: _PriceFlow(
                  entry: trade.entryPrice,
                  current: exitPrice,
                  decimals: decimals,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _PosMetric(
                  label: 'Margin',
                  value: Fmt.money(margin, decimals: 0),
                  rightAlign: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Dibuka ${Fmt.timeLocal(trade.openedAt, withDate: true)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.muted,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

/// Alur harga Entry → Harga kini.
/// Panah hanya penunjuk arah baca ("mengarah ke harga kini"), BUKAN indikator
/// naik/turun — warna hijau/merah tetap dipakai khusus untuk angka P/L.
class _PriceFlow extends StatelessWidget {
  final double entry;
  final double current;
  final int decimals;
  const _PriceFlow({
    required this.entry,
    required this.current,
    required this.decimals,
  });

  @override
  Widget build(BuildContext context) {
    const arrowColor = BrandColors.orangeDark;

    // Row dengan batas lebar jelas (bukan FittedBox) agar tidak memicu assertion
    // '_dependents.isEmpty' saat harga live rebuild. Tiap harga punya label
    // sendiri di atasnya; panah di tengah diberi jarak lebih lega.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Entry',
                style: TextStyle(fontSize: 9.5, color: AppColors.muted),
              ),
              const SizedBox(height: 2),
              Text(
                Fmt.price(entry, decimals: decimals),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: arrowColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward,
              size: 13,
              color: arrowColor,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'Current price',
                style: TextStyle(fontSize: 9.5, color: AppColors.muted),
              ),
              const SizedBox(height: 2),
              Text(
                Fmt.price(current, decimals: decimals),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: arrowColor,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PosMetric extends StatelessWidget {
  final String label;
  final String value;
  final bool rightAlign;
  const _PosMetric({
    required this.label,
    required this.value,
    this.rightAlign = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          rightAlign ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: rightAlign ? TextAlign.right : TextAlign.left,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF111827),
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Tutup satu posisi demo: PnL masuk ke Equity Demo dan dicatat ke jurnal.
/// Dipakai tombol tutup per posisi maupun tombol "Tutup semua".
Future<void> _closeDemoTrade(
  BuildContext context,
  DemoTrade trade,
  double exitPrice, {
  bool notify = true,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  // Pakai container dari ProviderScope, bukan WidgetRef milik kartu posisi:
  // kartu langsung dihapus dari tree begitu posisi ditutup, jadi ref-nya bisa
  // tidak lagi valid saat saldo & jurnal ditulis setelah await.
  final container = ProviderScope.containerOf(context);
  final closed = await container
      .read(demoTradesProvider.notifier)
      .close(trade.id, exitPrice: exitPrice);
  if (closed == null) return;

  // Saldo dan jurnal harus memakai angka yang sama: net P/L setelah
  // facility fee, VAT, dan swap. Sebelumnya saldo memakai P/L kotor.
  final entry = JournalEntry(
    id: closed.id,
    instrument: closed.instrument,
    direction: closed.direction,
    entry: closed.entryPrice,
    exit: exitPrice,
    lot: closed.lot,
    pointValue: closed.pointValue,
    createdAt: closed.openedAt,
    closedAt: DateTime.now(),
    notes: 'Auto-closed Demo Trade',
  );
  double pnl;
  try {
    pnl = entry.netPnl;
  } catch (e) {
    // Fallback kalau perhitungan fee/swap gagal pada data lama: tetap
    // realisasikan transaksi dengan P/L kotor dikurangi fee tetap.
    debugPrint('Gagal hitung net PnL: $e');
    pnl = closed.calculatePnl(exitPrice) -
        AppConfig.bbjFacilityFeePerSide *
            2 *
            closed.lot *
            (1 + AppConfig.bbjVatPct);
  }

  // Fee sisi entry sudah dipotong saat buka, jadi tidak dikurangi lagi di sini.
  // Posisi lama punya entryFeePaid = 0, sehingga tetap memakai net P/L penuh.
  final credit = pnl + closed.entryFeePaid;

  final settings = container.read(settingsProvider);
  await container
      .read(settingsProvider.notifier)
      .update(settings.copyWith(demoBalance: settings.demoBalance + credit));

  await container.read(journalProvider.notifier).add(entry);

  if (!notify) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        '${closed.direction} ${closed.lot.toStringAsFixed(2)} lot ditutup '
        '${closed.direction == 'BUY' ? '↗' : '↘'} '
        '${Fmt.price(exitPrice, decimals: 2)} • PnL ${Fmt.signed(pnl)}',
      ),
    ),
  );
}

class _QuoteHeader extends StatelessWidget {
  final InstrumentInfo info;
  const _QuoteHeader({required this.info});

  @override
  Widget build(BuildContext context) {
    final q = info.quote;
    final decimals = q?.decimals ?? 2;
    final change = q?.change ?? 0;
    final changePct = q?.changePct ?? 0;
    final rising = change >= 0;
    final statusOpen = info.market.open;

    // Harga utama putih netral (tidak berubah warna saat naik/turun).
    // Hijau/merah tetap dipakai pada pill perubahan di bawahnya.
    const upGreen = Color(0xFF8CF2B4);
    final downRed = AppColors.down;
    final marketColor = rising ? upGreen : downRed;
    // Status pasar: hijau terang saat BUKA, abu-abu saat TUTUP (dibaca di banner).
    final statusColor = statusOpen ? upGreen : const Color(0xFFC7CED6);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandColors.greenDark, BrandColors.greenDeep],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(22),
          bottomRight: Radius.circular(22),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q == null ? '-' : Fmt.price(q.price, decimals: decimals),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: BrandColors.white,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                if (q != null) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      // Warna + panah mengikuti arah pasar (hijau naik / merah turun).
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: marketColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              rising
                                  ? Icons.arrow_upward
                                  : Icons.arrow_downward,
                              size: 12,
                              color: marketColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${Fmt.signed(change, decimals: decimals)} • '
                              '${Fmt.pct(changePct)}',
                              style: TextStyle(
                                color: marketColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          info.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: BrandColors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    info.market.label,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
            ],
          ),
        );
  }
}

class _SignalTab extends ConsumerWidget {
  final String instrumentId;
  final String interval;
  final String mode;
  const _SignalTab({
    required this.instrumentId,
    required this.interval,
    required this.mode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final req = AnalysisRequest(
      instrument: instrumentId,
      interval: interval,
      mode: mode,
    );
    final async = ref.watch(analysisProvider(req));

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Gagal memuat analisis:\n$e', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(analysisProvider(req)),
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
      data: (a) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(analysisProvider(req));
          ref.invalidate(aiAnalysisProvider(req));
        },
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (a.news?.warning == true) ...[
              NewsWarningBanner(warning: a.news!),
              const SizedBox(height: 10),
            ],
            SignalCard(signal: a.signal, label: a.label, interval: a.interval),
            const SizedBox(height: 10),
            _AiSection(req: req),
            const SizedBox(height: 10),
            IndicatorsTable(ind: a.indicators, pivots: a.pivots),
            const SizedBox(height: 10),
            Text(
              'Diperbarui: ${Fmt.timeLocal(a.generatedAt, withDate: true)} • sumber data: ${a.source}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

/// Kartu AI yang memuat sendiri.
///
/// Indikator, sinyal, dan pivot sudah tampil lebih dulu; teks AI menyusul
/// (2–3 dtk saat LLM dipanggil, ~0,4 dtk bila cache server masih berlaku).
/// Dengan begitu pengguna tidak lagi menunggu di layar kosong.
class _AiSection extends ConsumerWidget {
  final AnalysisRequest req;
  const _AiSection({required this.req});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(aiAnalysisProvider(req));
    return async.when(
      loading: () => const _AiLoadingCard(),
      error: (e, _) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                Icons.smart_toy_outlined,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Analisis AI belum bisa dimuat.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              TextButton(
                onPressed: () => ref.invalidate(aiAnalysisProvider(req)),
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
      data: (ai) => AiCard(ai: ai),
    );
  }
}

class _AiLoadingCard extends StatelessWidget {
  const _AiLoadingCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'AI sedang menyusun analisis…',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
