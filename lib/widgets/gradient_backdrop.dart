import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Satu bercak gradient radial. Offset boleh negatif supaya bercak "keluar"
/// layar dan tepinya tidak terlihat sebagai garis keras.
class GradientBlob {
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double size;
  final Color color;
  final double opacity;

  const GradientBlob({
    this.top,
    this.bottom,
    this.left,
    this.right,
    required this.size,
    required this.color,
    required this.opacity,
  });
}

/// Latar putih dengan bercak gradient hijau & oranye.
/// Pakai di dalam `Positioned.fill` pada Stack halaman.
/// Tiap halaman punya preset posisi berbeda supaya tidak monoton.
class GradientBackdrop extends StatelessWidget {
  final List<GradientBlob> blobs;

  const GradientBackdrop({super.key, required this.blobs});

  /// Watchlist: hijau kuat di kanan atas, oranye di kiri.
  static const watchlist = <GradientBlob>[
    GradientBlob(
      top: -60,
      right: -110,
      size: 300,
      color: BrandColors.greenDark,
      opacity: 0.52,
    ),
    GradientBlob(
      top: 100,
      left: -120,
      size: 260,
      color: BrandColors.orange,
      opacity: 0.34,
    ),
    GradientBlob(
      bottom: -120,
      right: -80,
      size: 280,
      color: BrandColors.greenDark,
      opacity: 0.16,
    ),
  ];

  /// Detail market: SALINAN mandiri dari [watchlist].
  /// Bebas diubah posisi & opacity-nya tanpa memengaruhi halaman utama.
  static const detail = <GradientBlob>[
    GradientBlob(
      top: 100,
      left: -120,
      size: 300,
      color: BrandColors.greenDark,
      opacity: 0.52,
    ),
    GradientBlob(
      top: 0,
      right: -110,    
      size: 260,
      color: BrandColors.orange,
      opacity: 0.54,
    ),
    GradientBlob(
      bottom: -120,
      right: -80,
      size: 280,
      color: BrandColors.greenDark,
      opacity: 0.26,
    ),
  ];

  /// Kalender: oranye besar di kiri atas, hijau di kanan tengah.
  static const calendar = <GradientBlob>[
    GradientBlob(
      top: -90,
      left: -130,
      size: 300,
      color: BrandColors.orange,
      opacity: 0.42,
    ),
    GradientBlob(
      top: 140,
      right: -120,
      size: 300,
      color: BrandColors.greenDark,
      opacity: 0.34,
    ),
    GradientBlob(
      bottom: -150,
      left: -110,
      size: 280,
      color: BrandColors.greenDark,
      opacity: 0.18,
    ),
  ];

  /// News: hijau di kiri atas, oranye di kanan bawah.
  static const news = <GradientBlob>[
    GradientBlob(
      top: -80,
      left: -130,
      size: 320,
      color: BrandColors.greenDark,
      opacity: 0.45,
    ),
    GradientBlob(
      top: 60,
      right: -90,
      size: 220,
      color: BrandColors.orange,
      opacity: 0.16,
    ),
    GradientBlob(
      bottom: -140,
      right: -120,
      size: 300,
      color: BrandColors.orange,
      opacity: 0.30,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Dasar putih supaya bercak tidak menumpuk warna scaffold.
          const ColoredBox(color: Colors.white),
          for (final b in blobs)
            Positioned(
              top: b.top,
              bottom: b.bottom,
              left: b.left,
              right: b.right,
              child: Container(
                width: b.size,
                height: b.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      b.color.withValues(alpha: b.opacity),
                      b.color.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
