import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import '../core/trial.dart';
import '../models/demo_trade.dart';
import '../models/user_data.dart';

/// Penyimpanan lokal (SharedPreferences): pengaturan, jurnal, alert, demo trades
class StorageService {
  static const _kSettings = 'settings_v1';
  static const _kJournal = 'journal_v1';
  static const _kAlerts = 'alerts_v1';
  static const _kDemoTrades = 'demo_trades_v1';
  static const _kPendingOrders = 'pending_orders_v1';
  static const _kFavorites = 'favorites_v1';
  static const _kClientId = 'client_id_v1';
  static const _kTrialStart = 'trial_start_v1';
  static const _kTrialSeen = 'trial_last_seen_v1';
  static const _kTrialServerExpired = 'trial_server_expired_v1';
  static const _kTrialServerExpires = 'trial_server_expires_v1';
  static const _kBalanceSeed = 'balance_seed_50k_v1';

  final SharedPreferences _prefs;
  StorageService._(this._prefs);

  static Future<StorageService> init() async =>
      StorageService._(await SharedPreferences.getInstance());

  /// Identitas instalasi untuk kuota AI di backend. Tanpa ini semua user
  /// di balik satu NAT/WiFi berbagi kuota harian yang sama.
  String get clientId {
    final saved = _prefs.getString(_kClientId);
    if (saved != null && saved.isNotEmpty) return saved;
    final id = 'c-${DateTime.now().microsecondsSinceEpoch}-'
        '${Random().nextInt(1 << 32).toRadixString(16)}';
    _prefs.setString(_kClientId, id);
    return id;
  }

  // ----- Pengaturan -----

  AppSettings loadSettings() {
    final raw = _prefs.getString(_kSettings);
    if (raw == null) return AppSettings.defaults(AppConfig.defaultBaseUrl);
    try {
      var s = AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      // Migrasi: instal lama menyimpan localhost/10.0.2.2/192.168.x. Sekarang
      // backend pakai hosting Render — paksa URL baru tanpa menghapus setting
      // lain.
      if (s.baseUrl.contains('localhost') ||
          s.baseUrl.contains('10.0.2.2') ||
          s.baseUrl.contains('192.168.')) {
        s = s.copyWith(baseUrl: AppConfig.defaultBaseUrl);
        saveSettings(s);
      }
      // Seed saldo demo: 10.000 -> 50.000. Hanya instalasi yang saldonya masih
      // persis nilai default lama yang ikut naik; saldo yang sudah berubah
      // karena trading tidak disentuh. Ditandai supaya tidak berulang.
      if (!(_prefs.getBool(_kBalanceSeed) ?? false)) {
        _prefs.setBool(_kBalanceSeed, true);
        if (s.demoBalance == 10000) {
          s = s.copyWith(demoBalance: AppConfig.demoBalanceSeed);
          saveSettings(s);
        }
      }
      return s;
    } catch (_) {
      return AppSettings.defaults(AppConfig.defaultBaseUrl);
    }
  }

  Future<void> saveSettings(AppSettings s) async =>
      _prefs.setString(_kSettings, jsonEncode(s.toJson()));

  // ----- Jurnal -----

  /// Decode satu per satu: satu baris rusak tidak boleh menghapus seluruh
  /// daftar. Baris yang gagal dilewati, sisanya tetap dipakai.
  List<T> _decodeList<T>(
    String? raw,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw == null) return <T>[];
    late final List list;
    try {
      list = jsonDecode(raw) as List;
    } catch (_) {
      return <T>[];
    }
    final out = <T>[];
    for (final e in list) {
      try {
        out.add(fromJson(e as Map<String, dynamic>));
      } catch (_) {
        // Lewati hanya baris yang rusak.
      }
    }
    return out;
  }

  List<JournalEntry> loadJournal() {
    final out = _decodeList(
      _prefs.getString(_kJournal),
      JournalEntry.fromJson,
    );
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  Future<void> saveJournal(List<JournalEntry> entries) async =>
      _prefs.setString(_kJournal, jsonEncode(entries.map((e) => e.toJson()).toList()));

  // ----- Alert harga -----

  List<PriceAlert> loadAlerts() => _decodeList(
        _prefs.getString(_kAlerts),
        PriceAlert.fromJson,
      );

  Future<void> saveAlerts(List<PriceAlert> alerts) async =>
      _prefs.setString(_kAlerts, jsonEncode(alerts.map((e) => e.toJson()).toList()));

  // ----- Demo Trades -----

  List<DemoTrade> loadDemoTrades() => _decodeList(
        _prefs.getString(_kDemoTrades),
        DemoTrade.fromJson,
      );

  Future<void> saveDemoTrades(List<DemoTrade> trades) async =>
      _prefs.setString(_kDemoTrades, jsonEncode(trades.map((e) => e.toJson()).toList()));

  // ----- Pending orders (buy limit / sell limit) -----

  List<PendingOrder> loadPendingOrders() => _decodeList(
        _prefs.getString(_kPendingOrders),
        PendingOrder.fromJson,
      );

  Future<void> savePendingOrders(List<PendingOrder> orders) async =>
      _prefs.setString(
        _kPendingOrders,
        jsonEncode(orders.map((e) => e.toJson()).toList()),
      );

  // ----- Favorit (personalisasi watchlist/kalender/news) -----

  /// `null` = belum pernah disimpan -> pakai [AppConfig.favoriteSeed].
  /// List kosong = pengguna sengaja meng-unlike semua.
  List<String>? loadFavorites() {
    final raw = _prefs.getString(_kFavorites);
    if (raw == null) return null;
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => e.toString()).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveFavorites(List<String> ids) async =>
      _prefs.setString(_kFavorites, jsonEncode(ids));

  // ----- Masa uji (trial) -----

  /// Tanggal aplikasi pertama kali dijalankan. Dibuat sekali dan tidak pernah
  /// ditimpa, jadi masa uji tidak bisa "direset" dengan install ulang aplikasi
  /// selama data aplikasi tidak dibersihkan.
  DateTime trialStartAt() {
    final raw = _prefs.getString(_kTrialStart);
    final saved = raw == null ? null : DateTime.tryParse(raw);
    if (saved != null) return saved;
    final now = DateTime.now();
    _prefs.setString(_kTrialStart, now.toIso8601String());
    _prefs.setString(_kTrialSeen, now.toIso8601String());
    return now;
  }

  /// Waktu "sekarang" yang tidak bisa dimundurkan.
  ///
  /// Tanpa ini, memundurkan jam perangkat akan memperpanjang masa uji tanpa
  /// batas. Nilai tertinggi yang pernah terlihat selalu disimpan, sehingga
  /// jam yang dimundurkan tetap dihitung dari titik terakhir.
  DateTime _trialNow() {
    final raw = _prefs.getString(_kTrialSeen);
    final lastSeen = raw == null ? null : DateTime.tryParse(raw);
    final now = DateTime.now();
    if (lastSeen != null && now.isBefore(lastSeen)) return lastSeen;
    _prefs.setString(_kTrialSeen, now.toIso8601String());
    return now;
  }

  TrialStatus loadTrial() => TrialStatus(
        startAt: trialStartAt(),
        checkedAt: _trialNow(),
        serverExpiresAt: trialServerExpiresAt,
      );

  /// Tanggal berakhir versi server (null bila belum pernah menerima jawaban).
  DateTime? get trialServerExpiresAt {
    final raw = _prefs.getString(_kTrialServerExpires);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> setTrialServerExpiresAt(DateTime? value) async {
    if (value == null) {
      await _prefs.remove(_kTrialServerExpires);
    } else {
      await _prefs.setString(_kTrialServerExpires, value.toIso8601String());
    }
  }

  /// Server pernah menyatakan masa uji perangkat ini habis.
  ///
  /// Disimpan lokal supaya aplikasi tetap terkunci saat offline — kalau hanya
  /// mengandalkan jawaban server, mematikan internet akan membuka kembali
  /// akses. Penanda ini dihapus hanya bila server menyatakan sebaliknya
  /// (mis. setelah lisensi diperpanjang).
  bool get trialServerExpired => _prefs.getBool(_kTrialServerExpired) ?? false;

  Future<void> markTrialServerExpired() async =>
      _prefs.setBool(_kTrialServerExpired, true);

  Future<void> clearTrialServerExpired() async =>
      _prefs.setBool(_kTrialServerExpired, false);
}
