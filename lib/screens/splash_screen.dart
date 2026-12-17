import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../core/trial.dart';
import '../providers/providers.dart';
import '../services/device_id.dart';
import 'home_shell.dart';
import 'trial_expired_screen.dart';

/// Splash screen bergaya "discord splash": ikon di tengah, judul + sub judul,
/// lalu batang-batang chart vertikal (merah & hijau) di bawah slogan yang
/// naik-turun seperti denyut pasar.
class SplashScreen extends ConsumerStatefulWidget {
  /// Bila masa uji sudah habis, splash berakhir di layar "Masa uji berakhir"
  /// alih-alih membuka watchlist.
  final bool trialExpired;

  const SplashScreen({super.key, this.trialExpired = false});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entry;
  late final AnimationController _lines;
  late final Future<bool> _trialCheck;

  static const _showHomeAfter = Duration(milliseconds: 2900);

  @override
  void initState() {
    super.initState();

    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..forward();

    // Loop untuk garis chart: arah animasi ke atas.
    _lines = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    // Cek masa uji ke server berjalan bersamaan dengan animasi splash, jadi
    // tidak menambah waktu tunggu bila backend responsif.
    _trialCheck = _resolveTrial();

    Future<void>.delayed(_showHomeAfter, _goNext);
  }

  /// Tentukan tujuan setelah splash: watchlist atau layar masa uji habis.
  Future<void> _goNext() async {
    final expired = await _trialCheck;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            expired ? const TrialExpiredScreen() : const HomeShell(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
          opacity: animation,
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 450),
      ),
    );
  }

  /// Gabungan status lokal + status server.
  ///
  /// Server yang mencatat awal masa uji per perangkat, sehingga reinstall
  /// (yang menghapus SharedPreferences) tidak mengulang 30 hari. Bila backend
  /// tidak terjangkau atau belum punya endpoint `/trial/check`, aplikasi tetap
  /// memakai hitungan lokal supaya tidak mengunci pengguna yang sah.
  Future<bool> _resolveTrial() async {
    // Build internal (karyawan/QA): tidak pernah terkunci dan tidak
    // mendaftarkan perangkat ke ledger masa uji.
    if (AppConfig.internalBuild) {
      TrialGate.expired = false;
      return false;
    }
    final storage = ref.read(storageProvider);
    try {
      final deviceId = await DeviceId.get() ?? storage.clientId;
      final check = await ref
          .read(apiProvider)
          .checkTrial(deviceId)
          // Singkat: splash berjalan 2,9 dtk. Bila backend dingin/tidak
          // terjangkau, jangan sampai aplikasi terasa menggantung.
          .timeout(const Duration(seconds: 3));
      await storage.setTrialServerExpiresAt(check.expiresAt);
      if (check.expired) {
        await storage.markTrialServerExpired();
        TrialGate.expired = true;
        return true;
      }
      // Server menyatakan masih aktif — termasuk setelah lisensi diperpanjang.
      // Penanda kunci lokal dilepas supaya keputusan server yang berlaku.
      await storage.clearTrialServerExpired();
      TrialGate.expired = false;
      return false;
    } catch (e) {
      // Backend tidak terjangkau atau versi lama: pakai status lokal terakhir.
      debugPrint('Cek masa uji ke server gagal: $e');
      return widget.trialExpired || storage.trialServerExpired;
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    _lines.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF8),
      body: Stack(
        children: [
          // Bercak halus mengikuti palet aplikasi (hijau + oranye).
          const Positioned.fill(child: _SplashBlobs()),
          SafeArea(
            child: Column(
              children: [
                // Ikon, judul, dan sub judul di tengah-atas.
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildIcon(),
                          const SizedBox(height: 30),
                          _buildTitle(),
                          const SizedBox(height: 8),
                          _buildSubtitle(),
                        ],
                      ),
                    ),
                  ),
                ),
                // Batang chart menempel di dasar layar, tumbuh ke atas.
                _buildChartBars(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIcon() {
    return ScaleTransition(
      scale: CurvedAnimation(
        parent: _entry,
        curve: const Interval(0, 0.62, curve: Curves.easeOutBack),
      ),
      child: FadeTransition(
        opacity: CurvedAnimation(
          parent: _entry,
          curve: const Interval(0, 0.45, curve: Curves.easeOut),
        ),
        child: Image.asset(
          'assets/logos/equity_globe.png',
          width: 156,
          height: 156,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }

  Widget _buildTitle() {
    return _RisingText(
      controller: _entry,
      intervalStart: 0.30,
      child: Text(
        'EquityWorld future',
        textAlign: TextAlign.center,
        style: GoogleFonts.montserrat(
          fontSize: 27,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: BrandColors.greenDark,
        ),
      ),
    );
  }

  Widget _buildSubtitle() {
    return _RisingText(
      controller: _entry,
      intervalStart: 0.44,
      child: Text(
        'Strive for solid future',
        textAlign: TextAlign.center,
        style: GoogleFonts.montserrat(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 1.1,
          color: AppColors.muted,
        ),
      ),
    );
  }

  /// Batang chart yang menempel di dasar layar, tumbuh ke atas.
  /// Lebarnya dibatasi (tidak full layar) dan berada di tengah.
  Widget _buildChartBars() {
    return AnimatedBuilder(
      animation: Listenable.merge([_entry, _lines]),
      builder: (context, _) => SizedBox(
        width: double.infinity,
        height: 150,
        child: Center(
          child: SizedBox(
            width: 220,
            height: 150,
            child: CustomPaint(
              painter: _ChartBarsPainter(
                progress: _lines.value,
                entrance: _entry.value,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Teks yang muncul naik dari bawah saat entry animation berjalan.
class _RisingText extends StatelessWidget {
  const _RisingText({
    required this.controller,
    required this.intervalStart,
    required this.child,
  });

  final AnimationController controller;
  final double intervalStart;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(
      parent: controller,
      curve: Interval(intervalStart, 1, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.35),
          end: Offset.zero,
        ).animate(curve),
        child: child,
      ),
    );
  }
}

/// Bercak radial halus: hijau di kiri atas, oranye di kanan bawah.
class _SplashBlobs extends StatelessWidget {
  const _SplashBlobs();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: -120,
          top: -110,
          child: _blob(280, BrandColors.greenDark.withValues(alpha: 0.10)),
        ),
        Positioned(
          right: -130,
          bottom: -130,
          child: _blob(300, BrandColors.orange.withValues(alpha: 0.13)),
        ),
        Positioned(
          left: -40,
          bottom: -150,
          child: _blob(250, BrandColors.greenDark.withValues(alpha: 0.06)),
        ),
      ],
    );
  }

  Widget _blob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
          stops: const [0.15, 1],
        ),
      ),
    );
  }
}

/// Batang chart vertikal merah & hijau yang naik-turun berurutan.
///
/// Meniru splash "Wave Sync": 5 batang berjajar, masing-masing berdenyut
/// dengan fase berbeda sehingga terbentuk gelombang berjalan dari kiri ke
/// kanan. Warna selang-seling hijau (naik) dan merah (turun) agar sesuai
/// identitas pasar aplikasi.
class _ChartBarsPainter extends CustomPainter {
  const _ChartBarsPainter({required this.progress, required this.entrance});

  /// 0..1, terus berulang — menggerakkan tinggi batang.
  final double progress;

  /// 0..1 — animasi masuk, batang tumbuh berurutan dari kiri.
  final double entrance;

  static const _barCount = 9;
  static const _green = Color(0xFF16A34A); // hijau — naik
  static const _red = Color(0xFFDC2626); // merah — turun
  static const _minHeight = 18.0;
  static const _maxHeight = 92.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    // Batang menempel tepat di tepi bawah layar.
    final baseline = size.height;
    final slot = w / _barCount;
    final barWidth = math.min(11.0, slot * 0.30);

    for (var i = 0; i < _barCount; i++) {
      final centerX = slot * i + slot / 2;

      // Gelombang berjalan: tiap batang bergeser fase sedikit.
      final t = (progress + i / _barCount * 0.55) % 1.0;
      final wave = (math.sin(t * math.pi * 2) + 1) / 2; // 0..1
      final targetHeight =
          _minHeight + (_maxHeight - _minHeight) * wave;

      // Animasi masuk bertahap: batang kiri muncul lebih dulu.
      final stagger = i * 0.09;
      final local = ((entrance - stagger) / (1 - stagger)).clamp(0.0, 1.0);
      final eased = Curves.easeOutCubic.transform(local);

      final barHeight = targetHeight * eased;
      if (barHeight <= 0.5) continue;

      final isGreen = i.isEven;
      final base = isGreen ? _green : _red;

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          centerX - barWidth / 2,
          baseline - barHeight,
          barWidth,
          barHeight,
        ),
        // Hanya sudut atas yang membulat — pangkalnya menempel di dasar layar.
        topLeft: Radius.circular(barWidth / 2),
        topRight: Radius.circular(barWidth / 2),
      );

      // Bayangan halus supaya batang terlihat "menyala" di latar terang.
      canvas.drawRRect(
        rect.inflate(2.5),
        Paint()
          ..color = base.withValues(alpha: 0.13 * eased)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );

      canvas.drawRRect(
        rect,
        Paint()
          ..color = base.withValues(alpha: (isGreen ? 0.92 : 0.86) * eased),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChartBarsPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.entrance != entrance;
}
