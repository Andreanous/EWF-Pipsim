import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/analysis.dart';

// ---------------- Sinyal ----------------

class SignalCard extends StatelessWidget {
  final Signal signal;
  final String label;
  final String interval;
  const SignalCard({
    super.key,
    required this.signal,
    required this.label,
    required this.interval,
  });

  Color get _arahColor => switch (signal.arah) {
        'BUY' => AppColors.up,
        'SELL' => AppColors.down,
        _ => BrandColors.orange,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: _arahColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    signal.arah,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$label • $interval • ${signal.modeDescLabel}',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: _arahColor.withValues(alpha: 0.12),
                  side: BorderSide.none,
                  label: Text(
                    'Skor ${signal.skor > 0 ? '+' : ''}${signal.skor}/${signal.ambang}',
                    style: TextStyle(color: _arahColor, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ],
            ),
            if (signal.entry != null) ...[
              const SizedBox(height: 12),
              _LevelsGrid(signal: signal, color: _arahColor),
            ],
            if (signal.alasan.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Alasan:', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              for (final a in signal.alasan)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•  ', style: TextStyle(color: _arahColor)),
                      Expanded(child: Text(a, style: theme.textTheme.bodySmall)),
                    ],
                  ),
                ),
            ],
            if (signal.konfluensi.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final k in signal.konfluensi)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      side: BorderSide.none,
                      backgroundColor: k.bobot > 0
                          ? Colors.green.withValues(alpha: 0.1)
                          : k.bobot < 0
                              ? Colors.red.withValues(alpha: 0.1)
                              : Colors.grey.withValues(alpha: 0.12),
                      label: Text(
                        '${k.faktor.trim()}: ${k.hasil}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

extension on Signal {
  String get modeDescLabel => switch (mode) {
        'scalping' => 'Scalping',
        'swing' => 'Swing',
        _ => 'Intraday',
      };
}

class _LevelsGrid extends StatelessWidget {
  final Signal signal;
  final Color color;
  const _LevelsGrid({required this.signal, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cells = <_LevelCell>[
      _LevelCell('Entry', '${Fmt.price(signal.entry?.harga)} (${signal.entry?.tipe == 'limit_koreksi' ? 'koreksi' : 'market'})', color),
      _LevelCell('Stop Loss', Fmt.price(signal.stopLoss), AppColors.down),
      _LevelCell('TP 1', Fmt.price(signal.takeProfit1), AppColors.up),
      _LevelCell('TP 2', Fmt.price(signal.takeProfit2), BrandColors.greenDark),
      _LevelCell('Risk:Reward', signal.rr == null ? '-' : '1:${signal.rr}', theme.colorScheme.primary),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in cells)
          Container(
            width: 150,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: c.color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline)),
                Text(
                  c.value,
                  style: TextStyle(fontWeight: FontWeight.bold, color: c.color, fontSize: 13),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _LevelCell {
  final String label;
  final String value;
  final Color color;
  const _LevelCell(this.label, this.value, this.color);
}

// ---------------- Analisis AI ----------------

class AiCard extends StatelessWidget {
  final AiAnalysis ai;
  const AiCard({super.key, required this.ai});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!ai.aktif) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.smart_toy_outlined, color: theme.colorScheme.outline),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  ai.pesan ?? 'Analisis AI nonaktif.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final keyakinan = (ai.keyakinan ?? 0).clamp(0, 100);
    final arahColor = ai.arahPeluang == 'BULLISH'
        ? AppColors.up
        : ai.arahPeluang == 'BEARISH'
            ? AppColors.down
            : BrandColors.orange;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.smart_toy, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Analisis AI', style: theme.textTheme.titleMedium),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: arahColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    ai.arahPeluang ?? '-',
                    style: TextStyle(color: arahColor, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (ai.kesimpulan != null) Text(ai.kesimpulan!, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: Text('Keyakinan', style: theme.textTheme.labelMedium)),
                Text('${keyakinan.toStringAsFixed(0)}%', style: theme.textTheme.labelMedium),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: keyakinan / 100,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(arahColor),
              ),
            ),
            if (ai.faktorPendukung.isNotEmpty || ai.faktorRisiko.isNotEmpty) ...[
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  final half = c.maxWidth / 2 - 6;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: half,
                        child: _FactorList(
                          title: 'Faktor Pendukung',
                          items: ai.faktorPendukung,
                          color: AppColors.up,
                          icon: Icons.add_circle_outline,
                        ),
                      ),
                      SizedBox(
                        width: half,
                        child: _FactorList(
                          title: 'Faktor Risiko',
                          items: ai.faktorRisiko,
                          color: AppColors.down,
                          icon: Icons.warning_amber_outlined,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
            if (ai.rekomendasi != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rekomendasi AI: ${ai.rekomendasi!.aksi}',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Entry ${Fmt.price(ai.rekomendasi!.entry)} • '
                      'SL ${Fmt.price(ai.rekomendasi!.stopLoss)} • '
                      'TP ${Fmt.price(ai.rekomendasi!.takeProfit)}',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (ai.rekomendasi!.catatan.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(ai.rekomendasi!.catatan, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Model: ${ai.model ?? '-'} • Bukan nasihat keuangan',
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _FactorList extends StatelessWidget {
  final String title;
  final List<String> items;
  final Color color;
  final IconData icon;
  const _FactorList({
    required this.title,
    required this.items,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        for (final f in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Expanded(child: Text(f, style: theme.textTheme.bodySmall)),
              ],
            ),
          ),
      ],
    );
  }
}

// ---------------- Peringatan berita ----------------

class NewsWarningBanner extends StatelessWidget {
  final NewsWarning warning;
  const NewsWarningBanner({super.key, required this.warning});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.campaign, color: AppColors.down),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PERINGATAN BERITA',
                  style: TextStyle(
                    color: AppColors.down,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(warning.pesan ?? '', style: const TextStyle(fontSize: 13)),
                if (warning.events.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (final e in warning.events)
                    Text(
                      '• ${Fmt.flag('${e['country']}')} ${e['title']} — ${Fmt.timeLocal(DateTime.tryParse('${e['date']}'), withDate: true)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- Tabel indikator + pivot ----------------

class IndicatorsTable extends StatelessWidget {
  final Indicators ind;
  final PivotPoints? pivots;
  const IndicatorsTable({super.key, required this.ind, this.pivots});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = <(String, String)>[
      ('EMA${ind.emaFast.period}', Fmt.price(ind.emaFast.value)),
      ('EMA${ind.emaMid.period}', Fmt.price(ind.emaMid.value)),
      ('EMA${ind.emaSlow.period}', Fmt.price(ind.emaSlow.value)),
      ('RSI(14)', ind.rsi?.toStringAsFixed(1) ?? '-'),
      ('MACD hist', ind.macdHist?.toStringAsFixed(4) ?? '-'),
      ('ATR', ind.atr == null ? '-' : '${Fmt.price(ind.atr)} (${ind.atrPct?.toStringAsFixed(2)}%)'),
      ('BB atas', Fmt.price(ind.bbUpper)),
      ('BB bawah', Fmt.price(ind.bbLower)),
      ('Support', ind.sr.support.isEmpty ? '-' : ind.sr.support.map((e) => Fmt.price(e)).join('  ')),
      ('Resistance', ind.sr.resistance.isEmpty ? '-' : ind.sr.resistance.map((e) => Fmt.price(e)).join('  ')),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Indikator Teknikal', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(width: 110, child: Text(r.$1, style: theme.textTheme.bodySmall)),
                    Expanded(
                      child: Text(
                        r.$2,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            if (pivots != null) ...[
              const Divider(height: 24),
              Text('Pivot Point (dari D1 sebelumnya)', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _pivotChip(context, 'R3', pivots!.r3, Colors.red.shade400),
                  _pivotChip(context, 'R2', pivots!.r2, Colors.red.shade500),
                  _pivotChip(context, 'R1', pivots!.r1, AppColors.down),
                  _pivotChip(context, 'P', pivots!.p, theme.colorScheme.primary),
                  _pivotChip(context, 'S1', pivots!.s1, AppColors.up),
                  _pivotChip(context, 'S2', pivots!.s2, Colors.green.shade500),
                  _pivotChip(context, 'S3', pivots!.s3, Colors.green.shade400),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _pivotChip(BuildContext context, String label, double? value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$label ${Fmt.price(value)}',
        style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
