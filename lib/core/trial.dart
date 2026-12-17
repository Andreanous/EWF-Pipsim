import 'package:intl/intl.dart';

/// Kebijakan masa uji (trial) aplikasi.
///
/// Aplikasi ini dipakai sebagai alat prospek calon nasabah, bukan produk
/// gratis: setiap instalasi mendapat [days] hari sejak pertama dijalankan.
/// Setelah habis, seluruh akses ke backend diputus (lihat [TrialGate]).
class TrialPolicy {
  const TrialPolicy._();

  /// "Satu bulan" dihitung 30 hari agar tanggal berakhirnya pasti, tidak
  /// ikut berubah tergantung bulan berjalan (28–31 hari).
  static const int days = 30;
}

/// Status masa uji pada satu titik waktu.
///
/// Sengaja murni (tanpa I/O) supaya bisa diuji tanpa SharedPreferences:
/// pemanggil mengisi [startAt] dan [checkedAt].
class TrialStatus {
  final DateTime startAt;
  final DateTime checkedAt;

  /// Panjang masa uji. Normalnya [TrialPolicy.days], tetapi server boleh
  /// mengirim nilai lain (mis. perpanjangan khusus satu nasabah).
  final int days;

  /// Tanggal berakhir versi server. Dipakai bila lebih longgar dari hitungan
  /// lokal, sehingga perpanjangan dari admin langsung berlaku.
  final DateTime? serverExpiresAt;

  const TrialStatus({
    required this.startAt,
    required this.checkedAt,
    this.days = TrialPolicy.days,
    this.serverExpiresAt,
  });

  DateTime get localExpiresAt => startAt.add(Duration(days: days));

  DateTime get expiresAt {
    final fromServer = serverExpiresAt;
    if (fromServer == null) return localExpiresAt;
    return fromServer.isAfter(localExpiresAt) ? fromServer : localExpiresAt;
  }

  bool get isExpired => !checkedAt.isBefore(expiresAt);

  /// Sisa hari, dibulatkan ke atas (kurang dari 1 hari dihitung 1 hari).
  int get daysLeft {
    if (isExpired) return 0;
    final left = expiresAt.difference(checkedAt).inSeconds;
    return (left / Duration.secondsPerDay).ceil();
  }

  /// 0.0 = baru mulai, 1.0 = habis. Dipakai untuk indikator progres.
  double get progress {
    final total = expiresAt.difference(startAt).inSeconds;
    if (total <= 0) return 1;
    final used = checkedAt.difference(startAt).inSeconds;
    return (used / total).clamp(0.0, 1.0);
  }

  String get expiryLabel => _fmt.format(expiresAt);

  String get startLabel => _fmt.format(startAt);

  static final _fmt = DateFormat('d MMMM yyyy', 'id_ID');
}

/// Keputusan akhir apakah aplikasi terkunci.
///
/// Build internal (karyawan) tidak pernah terkunci: masa uji hanya berlaku
/// untuk APK publik. Dipisah sebagai fungsi murni supaya bisa diuji.
bool resolveTrialLocked({
  required bool internalBuild,
  required bool localExpired,
  required bool serverExpired,
}) => !internalBuild && (localExpired || serverExpired);

/// Gerbang global masa uji.
///
/// Diisi sekali saat aplikasi start (lihat `main.dart`), lalu dibaca oleh
/// [ApiService] dan [SocketService] sebagai lapis kedua: meskipun pengguna
/// berhasil melewati layar splash, tidak ada satu pun permintaan ke backend
/// yang lolos setelah masa uji habis.
class TrialGate {
  const TrialGate._();

  static bool expired = false;

  static const String message =
      'Masa uji aplikasi sudah berakhir. Hubungi admin untuk perpanjangan.';
}

/// Hasil pengecekan masa uji di server (GET /trial/check).
///
/// Server yang menyimpan tanggal "pertama kali terlihat" per perangkat, jadi
/// nilai ini tetap benar walaupun aplikasi sudah di-uninstall dan dipasang
/// ulang.
class TrialCheck {
  final bool expired;
  final int daysLeft;
  final DateTime? expiresAt;

  const TrialCheck({
    required this.expired,
    required this.daysLeft,
    this.expiresAt,
  });

  factory TrialCheck.fromJson(Map<String, dynamic> json) => TrialCheck(
        expired: json['expired'] == true,
        daysLeft: (json['daysLeft'] as num?)?.toInt() ?? 0,
        expiresAt: json['expiresAt'] == null
            ? null
            : DateTime.tryParse('${json['expiresAt']}'),
      );
}
