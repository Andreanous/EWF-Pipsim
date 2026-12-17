import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../core/formatters.dart';
import '../models/user_data.dart';
import '../providers/providers.dart';
import '../widgets/common.dart';

/// Jurnal trading: catat entry/exit + statistik (win rate, RR, profit factor).
class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(journalProvider);
    final stats = ref.watch(journalStatsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Jurnal Trading',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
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
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Catat Trade'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 100),
        children: [
          _StatsCard(stats: stats),
          const SizedBox(height: 18),
          Row(
            children: [
              Icon(Icons.history_rounded, size: 18, color: BrandColors.greenDark),
              const SizedBox(width: 8),
              Text(
                'Riwayat Trade',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              if (entries.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: BrandColors.greenDark.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${entries.length}',
                    style: const TextStyle(
                      color: BrandColors.greenDark,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                child: Column(
                  children: [
                    Icon(
                      Icons.insights_outlined,
                      size: 44,
                      color: BrandColors.orange,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada trade tercatat',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tekan "Catat Trade" untuk mulai mencatat entry, exit, '
                      'dan hasil trading Anda.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final e in entries)
              _EntryTile(
                entry: e,
                onDeleted: () => _delete(context, ref, e),
                onDetail: () => _showDetail(context, e),
              ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, JournalEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: Text('Trade ${e.instrument} ${e.direction} pada ${Fmt.timeLocal(e.createdAt, withDate: true)} akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) ref.read(journalProvider.notifier).remove(e.id);
  }

  void _showDetail(BuildContext context, JournalEntry e) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TransactionStatement(entry: e),
    );
  }

  void _showForm(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _JournalForm(),
    );
  }
}

class _StatsCard extends StatelessWidget {
  final JournalStats stats;
  const _StatsCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final netColor = stats.netPnl > 0
        ? const Color(0xFF8CF2B4)
        : stats.netPnl < 0
            ? const Color.fromARGB(255, 255, 103, 103)
            : Colors.white;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandColors.greenDark, BrandColors.greenDeep],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: BrandColors.greenDeep.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 17, color: Colors.white70),
              const SizedBox(width: 8),
              Text(
                'Ringkasan Performa',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            Fmt.money(stats.netPnl),
            style: TextStyle(
              color: netColor,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Net P/L',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _StatBox(label: 'Total trade', value: '${stats.total}'),
                _StatBox(
                  label: 'Win rate',
                  value: '${stats.winRate.toStringAsFixed(0)}%',
                ),
                _StatBox(
                  label: 'Menang/Kalah',
                  value: '${stats.wins}/${stats.losses}',
                ),
                _StatBox(
                  label: 'Profit factor',
                  value: stats.profitFactor?.toStringAsFixed(2) ?? '-',
                ),
                _StatBox(
                  label: 'Avg RR',
                  value: stats.avgRR?.toStringAsFixed(2) ?? '-',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final JournalEntry entry;
  final VoidCallback onDeleted;
  final VoidCallback onDetail;
  const _EntryTile({
    required this.entry,
    required this.onDeleted,
    required this.onDetail,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pnl = entry.pnl;
    final color = pnl > 0
        ? AppColors.up
        : pnl < 0
            ? AppColors.down
            : theme.colorScheme.outline;
    final isBuy = entry.direction == 'BUY';
    final label = AppConfig.instruments.contains(entry.instrument)
        ? entry.instrument.toUpperCase()
        : entry.instrument;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onDetail,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Panah arah: naik untuk BUY, turun untuk SELL.
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    isBuy ? Icons.arrow_upward : Icons.arrow_downward,
                    color: color,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${isBuy ? 'BUY' : 'SELL'} • '
                        '${Fmt.timeLocal(entry.createdAt, withDate: true)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TintedPill(
                      text: Fmt.signed(pnl, decimals: 2),
                      color: color,
                      fontSize: 12,
                    ),
                    if (entry.rr != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'RR ${entry.rr!.toStringAsFixed(2)}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ],
                ),
                IconButton(
                  onPressed: onDeleted,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 30,
                    height: 30,
                  ),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.muted.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F7F4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  // Entry mepet kiri; kolomnya sedikit lebih sempit supaya
                  // panah & Exit bergeser kiri ~5px tanpa mengubah Lot.
                  Expanded(
                    flex: 9,
                    child: _miniValue('Entry', Fmt.price(entry.entry)),
                  ),
                  const SizedBox(width: 0),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: BrandColors.orange,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 10,
                    child: _miniValue(
                      'Exit',
                      Fmt.price(entry.exit),
                      align: TextAlign.center,
                      // Exit hijau saat trade untung.
                      valueColor: entry.pnl > 0 ? AppColors.up : null,
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 10,
                    child: _miniValue('Lot', entry.lot.toStringAsFixed(2)),
                  ),
                ],
              ),
            ),
            if (entry.notes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.sticky_note_2_outlined,
                    size: 14,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      entry.notes,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
          ),
        ),
      ),
    );
  }

  Widget _miniValue(
    String label,
    String value, {
    TextAlign align = TextAlign.left,
    Color? valueColor,
  }) {
    final cross = align == TextAlign.right
        ? CrossAxisAlignment.end
        : align == TextAlign.center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start;
    return Column(
      crossAxisAlignment: cross,
      children: [
        Text(
          label,
          textAlign: align,
          style: const TextStyle(fontSize: 10, color: AppColors.muted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          textAlign: align,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

/// Rincian transaksi bergaya rekening koran: satu kolom jumlah, pajak, spread,
/// PPN, dan saldo akhir. Dipakai dari tombol "Detail transaksi" tiap entri.
class _TransactionStatement extends ConsumerWidget {
  final JournalEntry entry;
  const _TransactionStatement({required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final balance = ref.watch(settingsProvider).demoBalance;
    final net = entry.netPnl;
    final previous = balance - net;
    final newBalance = previous + net;
    final code = AppConfig.bbjCodeOf(entry.instrument);
    final isBuy = entry.direction == 'BUY';
    final buyPrice = isBuy ? entry.entry : entry.exit;
    final sellPrice = isBuy ? entry.exit : entry.entry;
    final buyDate = isBuy ? entry.createdAt : (entry.closedAt ?? entry.createdAt);
    final sellDate = isBuy ? (entry.closedAt ?? entry.createdAt) : entry.createdAt;
    final netColor = net > 0
        ? AppColors.up
        : net < 0
            ? AppColors.down
            : theme.colorScheme.outline;
    final refNo = entry.id.length > 8
        ? entry.id.substring(entry.id.length - 8)
        : entry.id;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: EdgeInsets.fromLTRB(
        18,
        10,
        18,
        20 + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9E2DC),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 19,
                  color: BrandColors.greenDark,
                ),
                const SizedBox(width: 8),
                Text(
                  'Detail Transaksi',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 19),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F7F4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        entry.instrument.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TintedPill(
                        text: isBuy ? 'BUY' : 'SELL',
                        color: isBuy ? AppColors.up : AppColors.down,
                        fontSize: 11,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _meta('No. Ref', '#$refNo'),
                  _meta(
                    'Tanggal',
                    Fmt.timeLocal(entry.createdAt, withDate: true),
                  ),
                  _meta('Lot', entry.lot.toStringAsFixed(2)),
                  _meta('Entry → Exit',
                      '${Fmt.price(entry.entry)} → ${Fmt.price(entry.exit)}'),
                  _meta('Status', 'CLOSED'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Keterangan',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                SizedBox(
                  width: 176,
                  child: Text(
                    'Jumlah',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 12),
            _section(context, 'RINGKASAN STATEMENT'),
            _infoRow(context, 'Previous Balance', Fmt.money(previous)),
            _infoRow(context, 'Margin In/Out', '0.00 / -0.00'),
            _infoRow(context, 'Storage / Rollover', Fmt.money(entry.swap)),
            _row(context, 'Profit / Loss', entry.grossPnl,
                isCredit: entry.grossPnl >= 0),
            _row(context, 'Facility Fee', entry.facilityFee),
            _row(context, 'V.A.T.', entry.vat),
            _infoRow(context, 'Premium / Discount', '--'),
            _infoRow(context, 'Interest', '--'),
            _infoRow(context, 'Adjustment', '--'),
            const Divider(height: 12),
            _section(context, 'SALDO & MARGIN'),
            _infoRow(context, 'New Balance', Fmt.money(newBalance)),
            _infoRow(context, 'Floating P/L', Fmt.money(0)),
            _infoRow(context, 'Equity', Fmt.money(newBalance)),
            _infoRow(context, 'Margin Required', Fmt.money(0)),
            _infoRow(context, 'Effective Margin', Fmt.money(newBalance)),
            _infoRow(context, 'Call Margin Price', '--'),
            _infoRow(context, 'Auto Liquidation Price', '--'),
            _infoRow(context, 'Equity Ratio', '0.00%'),
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              decoration: BoxDecoration(
                color: netColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: _row(
                context,
                'Net P/L',
                net,
                isCredit: net >= 0,
                bold: true,
                highlightColor: netColor,
              ),
            ),
            const Divider(height: 12),
            _section(context, 'POSISI SETTLED'),
            _infoRow(context, 'Item', code),
            _infoRow(context, 'Quantity', entry.lot.toStringAsFixed(2)),
            _infoRow(context, 'Sell Price', Fmt.price(sellPrice)),
            _infoRow(context, 'Sell Date', Fmt.timeLocal(sellDate, withDate: true)),
            _infoRow(context, 'Buy Price', Fmt.price(buyPrice)),
            _infoRow(context, 'Buy Date', Fmt.timeLocal(buyDate, withDate: true)),
            _infoRow(context, 'Liquidate Price', Fmt.price(entry.exit)),
            _infoRow(context, 'Facility Fee', '-${Fmt.money(entry.facilityFee)}'),
            _infoRow(context, 'V.A.T.', '-${Fmt.money(entry.vat)}'),
            _row(context, 'Profit / Loss', entry.grossPnl,
                isCredit: entry.grossPnl >= 0,
                bold: true,
                highlightColor: netColor),
            const SizedBox(height: 12),
            Text(
              'Format mengikuti Temporary Statement EW Futures: facility fee '
              'USD 15/lot/sisi dan V.A.T. 11% dari fee. Angka di sini simulasi '
              'berdasarkan catatan jurnal, bukan tagihan nyata.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.muted,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _meta(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Text(
                label,
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 4),
        child: Text(
          title,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: BrandColors.greenDark,
                letterSpacing: 0.6,
              ),
        ),
      );

  /// Baris keterangan tanpa angka (nilai belum tersedia).
  Widget _infoRow(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
            SizedBox(
              width: 176,
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _row(
    BuildContext context,
    String label,
    double amount, {
    bool isCredit = false,
    bool bold = false,
    Color? highlightColor,
  }) {
    final theme = Theme.of(context);
    final color = bold && highlightColor != null
        ? highlightColor
        : (isCredit ? AppColors.up : AppColors.down);
    final valueStyle = TextStyle(
      fontSize: bold ? 14 : 12.5,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final text = amount.abs() < 0.005
        ? '-'
        : '${isCredit ? '+' : '-'}${Fmt.money(amount.abs())}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          SizedBox(
            width: 176,
            child: Text(
              text,
              textAlign: TextAlign.right,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }
}

class _JournalForm extends ConsumerStatefulWidget {
  const _JournalForm();

  @override
  ConsumerState<_JournalForm> createState() => _JournalFormState();
}

class _JournalFormState extends ConsumerState<_JournalForm> {
  final _key = GlobalKey<FormState>();
  String _instrument = 'xauusd';
  String _direction = 'BUY';
  final _entryCtrl = TextEditingController();
  final _exitCtrl = TextEditingController();
  final _lotCtrl = TextEditingController(text: AppConfig.demoLotText);
  final _riskCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _entryCtrl.dispose();
    _exitCtrl.dispose();
    _lotCtrl.dispose();
    _riskCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double _pointValue() {
    final infos = ref.read(instrumentsProvider).valueOrNull ?? [];
    for (final i in infos) {
      if (i.id == _instrument) return i.pointValuePerLot;
    }
    return AppConfig.defaultPointValue[_instrument] ?? 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _key,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Catat Trade', style: theme.textTheme.titleLarge),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _instrument,
                    decoration: const InputDecoration(labelText: 'Instrumen', border: OutlineInputBorder()),
                    items: [
                      for (final e in AppConfig.instrumentLabels.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                      onChanged: (v) => setState(() => _instrument = v ?? 'xauusd'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'BUY', label: Text('BUY')),
                        ButtonSegment(value: 'SELL', label: Text('SELL')),
                      ],
                      selected: {_direction},
                      onSelectionChanged: (s) => setState(() => _direction = s.first),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _numField(_entryCtrl, 'Harga entry')),
                  const SizedBox(width: 12),
                  Expanded(child: _numField(_exitCtrl, 'Harga exit')),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _numField(_lotCtrl, 'Lot')),
                  const SizedBox(width: 12),
                  Expanded(child: _numField(_riskCtrl, 'Risiko direncanakan (\$)', optional: true)),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan (setup, screenshot, dsb)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
                  child: const Text('Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numField(TextEditingController c, String label, {bool optional = false}) {
    return TextFormField(
      controller: c,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      validator: (v) {
        if (optional) return null;
        if (v == null || v.isEmpty || double.tryParse(v.replaceAll(',', '')) == null) {
          return 'Wajib diisi';
        }
        return null;
      },
    );
  }

  void _save() {
    if (!_key.currentState!.validate()) return;
    final entry = JournalEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      instrument: _instrument,
      direction: _direction,
      entry: double.parse(_entryCtrl.text.replaceAll(',', '')),
      exit: double.parse(_exitCtrl.text.replaceAll(',', '')),
      lot: double.parse(_lotCtrl.text.replaceAll(',', '')),
      pointValue: _pointValue(),
      riskPlanned: double.tryParse(_riskCtrl.text.replaceAll(',', '')),
      notes: _notesCtrl.text.trim(),
      createdAt: DateTime.now(),
      closedAt: DateTime.now(),
    );
    ref.read(journalProvider.notifier).add(entry);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Trade dicatat')),
    );
  }
}
