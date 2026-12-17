import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Warna brand aplikasi (hijau tua + oranye).
class BrandColors {
  static const orange = Color(0xFFFF980E);
  static const orangeDark = Color(0xFFFA6B00);
  static const orangeMedium = Color(0xFFFE9233);
  static const orangeLight = Color(0xFFF8AE71);

  static const greenDark = Color(0xFF135E38);
  static const greenDeep = Color(0xFF0C4621);
  static const greenMedium = Color(0xFF235B37);
  static const greenMuted = Color(0xFF31583D);

  static const white = Color(0xFFFFFFFF);
}

/// Warna semantik pergerakan harga (terang, kontras di atas putih).
class AppColors {
  static const up = Color(0xFF16A34A); // hijau — harga naik / profit
  static const down = Color(0xFFDC2626); // merah — harga turun / loss
  static const neutral = Color(0xFF9CA3AF);
  static const muted = Color(0xFF6B7280); // teks sekunder
}

/// Tema terang aplikasi (satu-satunya mode — mode gelap dihapus).
class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: BrandColors.greenDark,
      brightness: Brightness.light,
    ).copyWith(
      primary: BrandColors.greenDark,
      onPrimary: BrandColors.white,
      primaryContainer: BrandColors.greenDark.withValues(alpha: 0.12),
      onPrimaryContainer: BrandColors.greenDark,
      secondary: BrandColors.orange,
      onSecondary: BrandColors.white,
      secondaryContainer: BrandColors.orange.withValues(alpha: 0.15),
      onSecondaryContainer: BrandColors.orangeDark,
      surface: BrandColors.white,
      outline: const Color(0xFF6B7280),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: GoogleFonts.montserrat().fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF7FAF8),
      // App bar dibuat menyatu dengan latar (bukan strip hijau) supaya bagian
      // atas terasa lega. Judul & ikon tetap ada, hanya warnanya digelapkan.
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF7FAF8),
        foregroundColor: Color(0xFF111827),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Color(0xFF111827),
        ),
        iconTheme: IconThemeData(color: Color(0xFF111827)),
        actionsIconTheme: IconThemeData(color: Color(0xFF111827)),
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: BrandColors.white,
        indicatorColor: BrandColors.greenDark.withValues(alpha: 0.14),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final on = states.contains(WidgetState.selected);
          return IconThemeData(
            color: on ? BrandColors.greenDark : const Color(0xFF6B7280),
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final on = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: on ? FontWeight.w600 : FontWeight.w500,
            color: on ? BrandColors.greenDark : const Color(0xFF6B7280),
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: BrandColors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        surfaceTintColor: Colors.transparent,
        shadowColor: BrandColors.greenDark.withValues(alpha: 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: BrandColors.greenDark.withValues(alpha: 0.10)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: BrandColors.orange,
          foregroundColor: BrandColors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: BrandColors.orange,
        foregroundColor: BrandColors.white,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return BrandColors.orange;
            return BrandColors.white;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return BrandColors.white;
            return const Color(0xFF374151);
          }),
          side: WidgetStateProperty.all(
            BorderSide(color: BrandColors.orange.withValues(alpha: 0.55)),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: BrandColors.orange.withValues(alpha: 0.12),
        side: BorderSide.none,
        labelStyle: const TextStyle(
          color: BrandColors.orangeDark,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: BrandColors.greenDeep,
        contentTextStyle: const TextStyle(color: BrandColors.white),
      ),
      textTheme: const TextTheme(
        titleMedium: TextStyle(fontWeight: FontWeight.w600),
        titleSmall: TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
