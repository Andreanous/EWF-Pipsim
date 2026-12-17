import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../core/formatters.dart';
import '../core/trial.dart';
import '../models/user_data.dart';
import '../providers/providers.dart';
import '../widgets/top_up_dialogs.dart';

import 'alerts_screen.dart';
import 'journal_screen.dart';
import 'risk_calculator_screen.dart';

/// Pengaturan bergaya halaman akun: kartu profil di atas, ringkasan ekuitas
/// (donut), lalu daftar parameter & tools yang bisa diubah lewat ikon pensil.
/// Semua perubahan disimpan langsung (tanpa tombol simpan global).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _checking = false;

  /// Status masa uji dibaca sekali per kunjungan layar; tanggalnya tidak
  /// berubah selama layar terbuka.
  late final TrialStatus _trial;

  @override
  void initState() {
    super.initState();
    _trial = ref.read(storageProvider).loadTrial();
  }

  // ---------------- Aksi simpan ----------------

  Future<void> _update(AppSettings s) async {
    await ref.read(settingsProvider.notifier).update(s);
    if (mounted) _toast('Pengaturan disimpan');
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppColors.down : BrandColors.greenDeep,
      ),
    );
  }

  // ---------------- Dialog editor ----------------

  Future<String?> _promptText({
    required String title,
    required String initial,
    String? hint,
    String? helper,
    TextInputType? keyboardType,
  }) async {
    final ctrl = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: keyboardType,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: hint,
            helperText: helper,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }

  Future<void> _editName() async {
    final s = ref.read(settingsProvider);
    final v = await _promptText(
      title: 'Nama panggilan',
      initial: s.userName,
      hint: 'Trader',
      helper: 'Tampil di sapaan Watchlist dan kartu profil',
    );
    if (v == null) return;
    await _update(s.copyWith(userName: v.trim().isEmpty ? 'Trader' : v.trim()));
  }

  Future<void> _editNumber({
    required String title,
    required String label,
    required double value,
    required AppSettings Function(AppSettings, double) apply,
    bool percent = false,
  }) async {
    final s = ref.read(settingsProvider);
    final v = await _promptText(
      title: title,
      initial: percent ? value.toStringAsFixed(2) : value.toStringAsFixed(0),
      hint: '0',
      helper: label,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    );
    if (v == null) return;
    final parsed = double.tryParse(v.trim().replaceAll(',', ''));
    if (parsed == null || parsed < 0) {
      _toast('Angka tidak valid', error: true);
      return;
    }
    final clamped = percent ? parsed.clamp(0.01, 100).toDouble() : parsed;
    await _update(apply(s, clamped));
  }

  Future<void> _editRisk() => _editNumber(
    title: 'Risiko per trade',
    label: 'Persentase Equity Demo yang siap dirisikokan',
    value: ref.read(settingsProvider).riskPct,
    percent: true,
    apply: (s, v) => s.copyWith(riskPct: v),
  );

  Future<void> _editDemoBalance() => _editNumber(
    title: 'Equity Demo',
    label: 'Modal acuan untuk kalkulator risiko',
    value: ref.read(settingsProvider).demoBalance,
    apply: (s, v) => s.copyWith(demoBalance: v),
  );

  Future<void> _editBaseUrl() async {
    final s = ref.read(settingsProvider);
    final v = await _promptText(
      title: 'URL backend API',
      initial: s.baseUrl,
      hint: AppConfig.defaultBaseUrl,
      helper: 'Contoh: https://api.kamu.dev/api',
      keyboardType: TextInputType.url,
    );
    if (v == null) return;
    await _update(
      s.copyWith(
        baseUrl: v.trim().isEmpty ? AppConfig.defaultBaseUrl : v.trim(),
      ),
    );
  }

  Future<void> _pickProvider() async {
    final s = ref.read(settingsProvider);
    const labels = {
      'gemini': 'Gemini',
      'groq': 'Groq (GPT-OSS)',
      'nim': 'NVIDIA NIM (GLM)',
    };
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Model AI'),
        children: [
          for (final e in labels.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, e.key),
              child: Row(
                children: [
                  Icon(
                    s.aiProvider == e.key
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 20,
                    color: s.aiProvider == e.key
                        ? BrandColors.greenDark
                        : AppColors.muted,
                  ),
                  const SizedBox(width: 10),
                  Text(e.value),
                ],
              ),
            ),
        ],
      ),
    );
    if (v == null || v == s.aiProvider) return;
    await _update(s.copyWith(aiProvider: v));
  }

  Future<void> _checkBackend() async {
    setState(() => _checking = true);
    final ok = await ref.read(apiProvider).health();
    if (!mounted) return;
    setState(() => _checking = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Backend terhubung ✓' : 'Backend TIDAK terjangkau'),
        backgroundColor: ok ? AppColors.up : AppColors.down,
      ),
    );
  }

  Future<void> _topUp() async {
    final s = ref.read(settingsProvider);
    await showTopUpDialog(context, (amount) {
      final trxId = 'TRX-${DateTime.now().millisecondsSinceEpoch}';
      ref
          .read(settingsProvider.notifier)
          .update(s.copyWith(demoBalance: s.demoBalance + amount));
      showReceiptDialog(context, amount, trxId);
    });
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final stats = ref.watch(journalStatsProvider);
    const providers = {
      'gemini': 'Gemini',
      'groq': 'Groq (GPT-OSS)',
      'nim': 'NVIDIA NIM (GLM)',
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF8),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _ProfileHeader(name: s.userName, onEditName: _editName),

          const SizedBox(height: 20),

          // Ringkasan equity demo + komposisi hasil jurnal.
          _EquityAnalytics(
            demoBalance: s.demoBalance,
            riskPct: s.riskPct,
            stats: stats,
          ),

          const _SectionLabel('Parameter Analitik'),
          _Card(
            rows: [
              _SettingRow(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Equity Demo',
                value: Fmt.money(s.demoBalance, decimals: 0),
                onEdit: _editDemoBalance,
                editTooltip: 'Ubah Equity Demo',
              ),
              _SettingRow(
                icon: Icons.percent,
                title: 'Risiko per trade',
                value:
                    '${s.riskPct.toStringAsFixed(s.riskPct % 1 == 0 ? 0 : 2)}%'
                    '  •  ${Fmt.money(s.demoBalance * s.riskPct / 100, decimals: 0)}',
                onEdit: _editRisk,
                editTooltip: 'Ubah risiko per trade',
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: OutlinedButton.icon(
              onPressed: _topUp,
              icon: const Icon(Icons.add_card_outlined, size: 18),
              label: const Text('Top Up Saldo Demo'),
              style: OutlinedButton.styleFrom(
                foregroundColor: BrandColors.greenDark,
                side: BorderSide(
                  color: BrandColors.greenDark.withValues(alpha: 0.30),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const _SectionLabel('Profil'),
          _Card(
            rows: [
              _SettingRow(
                icon: Icons.person_outline,
                title: 'Nama panggilan',
                value: s.userName,
                onEdit: _editName,
                editTooltip: 'Ubah nama',
              ),
              _SettingRow(
                icon: Icons.auto_awesome_outlined,
                title: 'Model AI',
                value: providers[s.aiProvider] ?? s.aiProvider,
                onEdit: _pickProvider,
                editTooltip: 'Ubah model AI',
              ),
            ],
          ),

          const _SectionLabel('Tools'),
          _Card(
            rows: [
              _SettingRow(
                icon: Icons.menu_book_outlined,
                title: 'Jurnal Trading',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const JournalScreen()),
                ),
              ),
              _SettingRow(
                icon: Icons.calculate_outlined,
                title: 'Kalkulator Risiko',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RiskCalculatorScreen(),
                  ),
                ),
              ),
              _SettingRow(
                icon: Icons.notifications_active_outlined,
                title: 'Alert Harga',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AlertsScreen()),
                ),
              ),
            ],
          ),

          const _SectionLabel('Lisensi'),
          _Card(
            rows: AppConfig.internalBuild
                ? const [
                    _SettingRow(
                      icon: Icons.verified_user_outlined,
                      title: 'Mode aplikasi',
                      value: 'Build internal (QA)',
                    ),
                    _SettingRow(
                      icon: Icons.timer_outlined,
                      title: 'Masa uji',
                      value: 'Tidak dibatasi',
                    ),
                  ]
                : [
                    _SettingRow(
                      icon: Icons.timer_outlined,
                      title: 'Sisa masa uji',
                      value: _trial.isExpired
                          ? 'Masa uji berakhir'
                          : '${_trial.daysLeft} hari lagi',
                    ),
                    _SettingRow(
                      icon: Icons.event_available_outlined,
                      title: 'Masa uji berakhir',
                      value: _trial.expiryLabel,
                    ),
                  ],
          ),

          const _SectionLabel('Koneksi'),
          _Card(
            rows: [
              _SettingRow(
                icon: Icons.cloud_outlined,
                title: 'URL backend API',
                value: s.baseUrl,
                onEdit: _editBaseUrl,
                editTooltip: 'Ubah URL backend',
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: OutlinedButton.icon(
              onPressed: _checking ? null : _checkBackend,
              icon: _checking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering, size: 18),
              label: const Text('Tes koneksi backend'),
              style: OutlinedButton.styleFrom(
                foregroundColor: BrandColors.greenDark,
                side: BorderSide(
                  color: BrandColors.greenDark.withValues(alpha: 0.30),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            child: Text(
              AppConfig.disclaimer,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- Header profil ----------------

class _ProfileHeader extends StatelessWidget {
  final String name;
  final VoidCallback onEditName;
  const _ProfileHeader({required this.name, required this.onEditName});

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return 'T';
    final list = parts.toList();
    if (list.length == 1) return list.first.substring(0, 1).toUpperCase();
    return (list[0].substring(0, 1) + list[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return Container(
      padding: EdgeInsets.fromLTRB(20, topInset + 14, 20, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandColors.greenDark, BrandColors.greenDeep],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(34),
          bottomRight: Radius.circular(34),
        ),
      ),
      child: Column(
        children: [
          const Text(
            'Pengaturan',
            style: TextStyle(
              color: BrandColors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 20),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: BrandColors.white.withValues(alpha: 0.16),
                  border: Border.all(
                    color: BrandColors.white.withValues(alpha: 0.55),
                    width: 2.5,
                  ),
                ),
                child: Text(
                  _initials,
                  style: const TextStyle(
                    color: BrandColors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: Material(
                  color: BrandColors.orange,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onEditName,
                    child: const Padding(
                      padding: EdgeInsets.all(7),
                      child: Icon(
                        Icons.edit_outlined,
                        size: 15,
                        color: BrandColors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            name,
            style: const TextStyle(
              color: BrandColors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Akun lokal • tanpa login',
            style: TextStyle(
              color: BrandColors.white.withValues(alpha: 0.72),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- Kartu analitik equity demo ----------------

/// Donut ring berisi komposisi hasil jurnal (Menang / Kalah / Seri) dengan
/// angka utama Equity Demo di tengahnya.
class _EquityAnalytics extends StatelessWidget {
  final double demoBalance;
  final double riskPct;
  final JournalStats stats;
  const _EquityAnalytics({
    required this.demoBalance,
    required this.riskPct,
    required this.stats,
  });

  @override
  Widget build(BuildContext context) {
    final wins = stats.wins;
    final losses = stats.losses;
    final breakeven = (stats.total - wins - losses).clamp(0, stats.total);
    final total = wins + losses + breakeven;
    double pct(int n) => total <= 0 ? 0 : n / total * 100;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: BrandColors.greenDark.withValues(alpha: 0.10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Analitik Equity Demo',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: BrandColors.greenDark.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Risiko ${riskPct.toStringAsFixed(riskPct % 1 == 0 ? 0 : 2)}%',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.greenDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: SizedBox(
              width: 176,
              height: 176,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size.square(176),
                    painter: _DonutPainter(
                      values: [
                        wins.toDouble(),
                        losses.toDouble(),
                        breakeven.toDouble(),
                      ],
                      colors: const [
                        BrandColors.greenDark,
                        AppColors.down,
                        AppColors.neutral,
                      ],
                      stroke: 18,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        Fmt.money(demoBalance, decimals: 0),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 1),
                      const Text(
                        'Equity Demo',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _LegendItem(
                  color: BrandColors.greenDark,
                  label: 'Menang',
                  pct: pct(wins),
                  note: '$wins trade',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _LegendItem(
                  color: AppColors.down,
                  label: 'Kalah',
                  pct: pct(losses),
                  note: '$losses trade',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _LegendItem(
                  color: AppColors.neutral,
                  label: 'Seri',
                  pct: pct(breakeven),
                  note: '$breakeven trade',
                ),
              ),
            ],
          ),
          if (total == 0) ...[
            const SizedBox(height: 12),
            const Text(
              'Belum ada trade di jurnal — catat lewat Tools → Jurnal Trading.',
              style: TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          ] else ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: Color(0xFFEDF1EE)),
            const SizedBox(height: 12),
            Row(
              children: [
                _MiniStat(
                  label: 'Net P/L',
                  value:
                      '${stats.netPnl >= 0 ? '+' : '-'}'
                      '${Fmt.money(stats.netPnl.abs(), decimals: 0)}',
                  color: stats.netPnl >= 0 ? AppColors.up : AppColors.down,
                ),
                _MiniStat(
                  label: 'Profit factor',
                  value: stats.profitFactor?.toStringAsFixed(2) ?? '—',
                ),
                _MiniStat(
                  label: 'Rata-rata RR',
                  value: stats.avgRR?.toStringAsFixed(2) ?? '—',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final double pct;
  final String note;
  const _LegendItem({
    required this.color,
    required this.label,
    required this.pct,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${pct.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
              TextSpan(
                text: '  $note',
                style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _MiniStat({required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color ?? const Color(0xFF111827),
            ),
          ),
        ],
      ),
    );
  }
}

/// Donut ring dengan celah antar segmen (gaya "Your Spending").
class _DonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final double stroke;
  _DonutPainter({
    required this.values,
    required this.colors,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = const Color(0xFFEDF1EE);
    canvas.drawCircle(center, radius, track);

    final total = values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return;

    const gap = 0.055;
    var start = -math.pi / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final active = values.where((v) => v > 0).length;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v <= 0) continue;
      final full = v / total * 2 * math.pi;
      final sweep = active > 1 ? math.max(full - gap, 0.02) : full;
      paint.color = colors[i % colors.length];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        paint,
      );
      start += full;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.stroke != stroke ||
      !_same(old.values, values) ||
      !_sameColors(old.colors, colors);

  bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _sameColors(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

// ---------------- Blok layout ----------------

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
      child: Row(
        children: [
          const Expanded(child: Divider(height: 1, color: Color(0xFFE3EAE5))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const Expanded(child: Divider(height: 1, color: Color(0xFFE3EAE5))),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final List<Widget> rows;
  const _Card({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: BrandColors.greenDark.withValues(alpha: 0.10),
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 64,
                endIndent: 16,
                color: Color(0xFFEDF1EE),
              ),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final String? editTooltip;
  const _SettingRow({
    required this.icon,
    required this.title,
    this.value,
    this.onTap,
    this.onEdit,
    this.editTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: BrandColors.greenDark.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: BrandColors.greenDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: hasValue ? 11 : 13.5,
                      fontWeight: hasValue ? FontWeight.w500 : FontWeight.w600,
                      color: hasValue
                          ? AppColors.muted
                          : const Color(0xFF111827),
                    ),
                  ),
                  if (hasValue) ...[
                    const SizedBox(height: 2),
                    Text(
                      value!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Tanpa tooltip: pada web, tap pada ikon memicu gelembung teks
            // ("Ubah ...") yang mengganggu. Label tetap ada untuk aksesibilitas.
            if (onEdit != null)
              Semantics(
                label: editTooltip ?? 'Ubah',
                child: IconButton(
                  onPressed: onEdit,
                  visualDensity: VisualDensity.compact,
                  icon: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: BrandColors.orange.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.edit_outlined,
                      size: 15,
                      color: BrandColors.orangeDark,
                    ),
                  ),
                ),
              )
            else if (onTap != null)
              const Icon(Icons.chevron_right, size: 22, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
