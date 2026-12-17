import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import '../core/formatters.dart';
import '../providers/providers.dart';

/// Kalkulator risiko & ukuran lot.
/// lots = risikoUSD / (jarakSL x nilaiPerPointPerLot)
class RiskCalculatorScreen extends ConsumerStatefulWidget {
  const RiskCalculatorScreen({super.key});

  @override
  ConsumerState<RiskCalculatorScreen> createState() =>
      _RiskCalculatorScreenState();
}

class _RiskCalculatorScreenState extends ConsumerState<RiskCalculatorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _equityCtrl;
  late final TextEditingController _riskCtrl;
  late final TextEditingController _slCtrl;
  late final TextEditingController _tpCtrl;
  String _instrument = 'xauusd';
  double? _pointValueOverride;

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    // Modal acuan tunggal: Equity Demo (saldo demo di Pengaturan).
    _equityCtrl = TextEditingController(text: s.demoBalance.toStringAsFixed(0));
    _riskCtrl = TextEditingController(text: s.riskPct.toString());
    _slCtrl = TextEditingController();
    _tpCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _equityCtrl.dispose();
    _riskCtrl.dispose();
    _slCtrl.dispose();
    _tpCtrl.dispose();
    super.dispose();
  }

  double get _pointValue =>
      _pointValueOverride ?? AppConfig.defaultPointValue[_instrument] ?? 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Nilai per point dari backend jika tersedia (lebih akurat)
    final infos = ref.watch(instrumentsProvider).valueOrNull ?? [];
    double? backendPointValue;
    String? backendUnit;
    for (final i in infos) {
      if (i.id == _instrument) {
        backendPointValue = i.pointValuePerLot;
        backendUnit = i.contractUnit;
        break;
      }
    }
    final q = ref.watch(liveQuoteProvider(_instrument));
    final effectivePointValue = _pointValueOverride ??
        AppConfig.pointValueUsd(
          _instrument,
          q?.price ?? 0,
          backendPointValue ?? _pointValue,
        );

    final equity = double.tryParse(_equityCtrl.text.replaceAll(',', '')) ?? 0;
    final riskPct = double.tryParse(_riskCtrl.text) ?? 0;
    final slDist = double.tryParse(_slCtrl.text) ?? 0;
    final tpDist = double.tryParse(_tpCtrl.text) ?? 0;

    final riskUsd = equity * riskPct / 100;
    final lot = (slDist > 0 && effectivePointValue > 0)
        ? riskUsd / (slDist * effectivePointValue)
        : null;
    final riskPerLot = slDist * effectivePointValue;
    final rr = (tpDist > 0 && slDist > 0) ? tpDist / slDist : null;

    // ---- Biaya & margin BBJ (per lot, lihat AppConfig) ----
    final spreadRaw = AppConfig.spreadOf(_instrument);
    final spreadPts = spreadRaw / AppConfig.pointSizeOf(_instrument);
    final marginDay =
        lot == null ? null : AppConfig.marginDayOf(_instrument) * lot;
    final marginOvernight = lot == null
        ? null
        : AppConfig.marginOvernightOf(_instrument) * lot;
    final facilityFee = lot == null
        ? null
        : AppConfig.bbjFacilityFeePerSide * 2 * lot;
    final vat = facilityFee == null ? null : facilityFee * AppConfig.bbjVatPct;
    final spreadCost = lot == null
        ? null
        : spreadPts * effectivePointValue * lot;
    final totalCost = (facilityFee != null && vat != null && spreadCost != null)
        ? facilityFee + vat + spreadCost
        : null;
    final rolloverSell = AppConfig.bbjRolloverSell[_instrument] ?? 0.0;
    final rolloverBuy = AppConfig.bbjRolloverBuy[_instrument] ?? 0.0;
    final actualRiskAtMinLot = riskPerLot; // 1 lot = riskPerLot
    final showMinLotWarning = lot != null && lot > 0 && lot < 1 && equity > 0;

    // Maintenance & auto-liquidation (persentase dari initial margin).
    final maintenance = marginDay == null
        ? null
        : marginDay * AppConfig.bbjMaintenancePct;
    final autoLiqLevel = marginDay == null
        ? null
        : marginDay * AppConfig.bbjAutoLiquidationPct;
    // Sisa margin yang boleh tergerus sebelum auto-liq, dikonversi ke jarak harga.
    final autoLiqPoints =
        (marginDay != null &&
            autoLiqLevel != null &&
            lot != null &&
            lot > 0 &&
            effectivePointValue > 0)
        ? (marginDay - autoLiqLevel) / (effectivePointValue * lot)
        : null;
    final slBeyondAutoLiq =
        slDist > 0 && autoLiqPoints != null && slDist > autoLiqPoints;

    return Scaffold(
      appBar: AppBar(title: const Text('Kalkulator Risiko & Lot')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _instrument,
                      decoration: const InputDecoration(
                        labelText: 'Instrumen',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final e in AppConfig.instrumentLabels.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (v) => setState(() {
                        _instrument = v ?? 'xauusd';
                        _pointValueOverride = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _equityCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Equity Demo (USD)',
                              border: OutlineInputBorder(),
                              prefixText: r'$ ',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _riskCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Risiko per trade (%)',
                              border: OutlineInputBorder(),
                              suffixText: '%',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _slCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Jarak Stop Loss (point)',
                              border: OutlineInputBorder(),
                              helperText: 'Selisih harga entry → SL',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _tpCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Jarak TP (point, opsional)',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            // key berubah saat instrumen/nilai backend berubah,
                            // supaya initialValue ikut ter-reset (bukan nilai lama)
                            key: ValueKey('pv-$_instrument-$backendPointValue'),
                            initialValue: effectivePointValue.toString(),
                            decoration: InputDecoration(
                              labelText: 'Nilai per point per lot',
                              border: const OutlineInputBorder(),
                              helperText: backendUnit == 'oz'
                                  ? 'XAUUSD: 1 lot = 100 oz'
                                  : 'Sesuaikan dengan broker',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            onChanged: (v) => setState(
                              () => _pointValueOverride = double.tryParse(
                                v.replaceAll(',', ''),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _ResultCard(
            title: 'Hasil',
            rows: [
              ('Risiko per trade', Fmt.money(riskUsd)),
              (
                'Nilai 1 lot (SL)',
                riskUsd > 0 && lot != null ? Fmt.money(riskPerLot) : '-',
              ),
              if (rr != null) ('Risk : Reward', '1 : ${rr.toStringAsFixed(2)}'),
            ],
            highlight: (
              'UKURAN LOT',
              lot == null || lot <= 0 ? '-' : lot.toStringAsFixed(2),
            ),
          ),
          const SizedBox(height: 12),
          _ResultCard(
            title: 'Biaya & Margin (BBJ)',
            highlight: (
              'TOTAL BIAYA BUKA + TUTUP',
              totalCost == null ? '-' : Fmt.money(totalCost),
            ),
            rows: [
              ('Kontrak', AppConfig.bbjCode[_instrument] ?? '-'),
              (
                'Margin day trade',
                marginDay == null ? '-' : Fmt.money(marginDay),
              ),
              (
                'Margin overnight',
                marginOvernight == null ? '-' : Fmt.money(marginOvernight),
              ),
              (
                'Maintenance (70%)',
                maintenance == null ? '-' : Fmt.money(maintenance),
              ),
              (
                'Auto-liq (30%)',
                autoLiqLevel == null ? '-' : Fmt.money(autoLiqLevel),
              ),
              (
                'Auto-liq setelah gerak',
                autoLiqPoints == null
                    ? '-'
                    : '${Fmt.price(autoLiqPoints, decimals: 2)} poin',
              ),
              (
                'Facility fee 2 sisi',
                facilityFee == null ? '-' : Fmt.money(facilityFee),
              ),
              ('VAT 11%', vat == null ? '-' : Fmt.money(vat)),
              (
                'Biaya spread (${Fmt.price(spreadPts, decimals: 2)} poin)',
                spreadCost == null ? '-' : Fmt.money(spreadCost),
              ),
              (
                'Rollover / malam / lot',
                'jual ${Fmt.money(rolloverSell)} · beli ${Fmt.money(rolloverBuy)}',
              ),
            ],
          ),
          if (showMinLotWarning) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              color: Theme.of(
                context,
              ).colorScheme.errorContainer.withValues(alpha: 0.5),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'BBJ memperdagangkan lot bulat, minimum 1 lot. '
                        'Dengan 1 lot, risiko jadi ${Fmt.money(actualRiskAtMinLot)} '
                        '(${(actualRiskAtMinLot / equity * 100).toStringAsFixed(1)}% equity), '
                        'bukan ${Fmt.money(riskUsd)}. Perkecil jarak SL kalau ingin risiko sesuai rencana.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (slBeyondAutoLiq) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              color: Theme.of(
                context,
              ).colorScheme.errorContainer.withValues(alpha: 0.5),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.flash_on_outlined, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'SL ${Fmt.price(slDist, decimals: 2)} poin lebih jauh dari batas auto-liquidation '
                        '(${Fmt.price(autoLiqPoints, decimals: 2)} poin). Posisi kena auto-liq BBJ '
                        'sebelum SL kamu tersentuh — perkecil lot atau dekatkan SL.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Cara hitung: lot = risiko USD ÷ (jarak SL × nilai per point per lot). '
                'XAUUSD 1 lot standar = 100 oz (\$1 per \$1/oz per lot). '
                'Nilai per point, spread, facility fee (USD 15/lot/sisi + VAT 11%) '
                'dan rollover mengikuti Spesifikasi Kontrak BBJ. Margin memakai '
                'angka e-trade demo per instrumen (XUL10 USD 3.000/lot overnight). '
                'US30, NAS100 & US500 belum ada di spesifikasi '
                'tersebut, jadi angkanya masih perkiraan — sesuaikan dengan broker Anda.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final String title;
  final List<(String, String)> rows;
  final (String, String) highlight;
  const _ResultCard({
    required this.title,
    required this.rows,
    required this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    highlight.$1,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    highlight.$2,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(r.$1, style: theme.textTheme.bodyMedium),
                    ),
                    Text(
                      r.$2,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
