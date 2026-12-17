import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import '../models/analysis.dart';
import '../models/instrument.dart';
import '../models/market_meta.dart';
import '../models/news_item.dart';
import '../models/user_data.dart';
import '../models/demo_trade.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../services/socket_service.dart';

/// Storage diinisialisasi di main() lalu di-override pada ProviderScope
final storageProvider = Provider<StorageService>(
  (ref) =>
      throw UnimplementedError('storageProvider harus di-override di main()'),
);

// ---------------- Pengaturan ----------------

class SettingsNotifier extends StateNotifier<AppSettings> {
  final StorageService storage;
  SettingsNotifier(this.storage) : super(storage.loadSettings());

  Future<void> update(AppSettings s) async {
    // State dulu supaya UI langsung konsisten. Kegagalan menulis ke disk
    // tidak boleh membatalkan transaksi yang sudah terjadi di memori.
    state = s;
    try {
      await storage.saveSettings(s);
    } catch (e) {
      debugPrint('Gagal simpan settings: $e');
    }
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>(
  (ref) => SettingsNotifier(ref.watch(storageProvider)),
);

/// Klien API - mengikuti baseUrl dari pengaturan
/// Hanya bergantung pada baseUrl (bukan seluruh objek settings) supaya
/// mengubah ekuitas/nama di Pengaturan tidak memutus koneksi harga.
final apiProvider = Provider<ApiService>(
  (ref) => ApiService(
    ref.watch(settingsProvider.select((s) => s.baseUrl)),
    ref.watch(storageProvider).clientId,
  ),
);

// ---------------- Instrumen & harga ----------------

final socketProvider = Provider<SocketService>((ref) {
  final service = SocketService();
  service.connect(ref.watch(settingsProvider.select((s) => s.baseUrl)));
  ref.onDispose(() => service.disconnect());
  return service;
});

class InstrumentsNotifier
    extends StateNotifier<AsyncValue<List<InstrumentInfo>>> {
  final ApiService api;
  final SocketService socket;

  InstrumentsNotifier(this.api, this.socket)
    : super(const AsyncValue.loading()) {
    refresh();
  }

  Future<void> refresh() async {
    try {
      final data = await api.fetchInstruments();
      state = AsyncValue.data(data);

      // Setup listeners for all instruments
      for (final inst in data) {
        socket.onPriceUpdate(inst.id, (data) {
          // Tick harga tidak boleh menimpa state error: itu menyembunyikan
          // kegagalan refresh dan membuat user melihat harga lama.
          final current = state.valueOrNull;
          if (current == null) return;
          state = AsyncValue.data(
            current.map((i) {
              if (i.id == inst.id) {
                return InstrumentInfo(
                  id: i.id,
                  label: i.label,
                  name: i.name,
                  tradingview: i.tradingview,
                  contractSize: i.contractSize,
                  contractUnit: i.contractUnit,
                  pointValuePerLot: i.pointValuePerLot,
                  bestSessions: i.bestSessions,
                  activeBestSessions: i.activeBestSessions,
                  market: i.market,
                  quote: Quote.fromJson(data), // Update quote
                  error: i.error,
                );
              }
              return i;
            }).toList(),
          );
        });
      }
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final instrumentsProvider =
    StateNotifierProvider<
      InstrumentsNotifier,
      AsyncValue<List<InstrumentInfo>>
    >(
      (ref) => InstrumentsNotifier(
        ref.watch(apiProvider),
        ref.watch(socketProvider),
      ),
    );

/// Tab watchlist yang sedang aktif: 'favorites' (default) atau 'all'.
final selectedWatchlistProvider = StateProvider<String>(
  (ref) => AppConfig.watchlistFavorites,
);

/// Market favorit milik pengguna (personalisasi). Disimpan lokal, jadi
/// watchlist, Kalender, dan News mengikuti selera masing-masing pengguna.
class FavoritesNotifier extends StateNotifier<List<String>> {
  final StorageService storage;
  FavoritesNotifier(this.storage)
    : super(
        storage.loadFavorites() ?? List<String>.from(AppConfig.favoriteSeed),
      );

  bool isLiked(String id) => state.contains(id.toLowerCase());

  Future<void> toggle(String id) async {
    final key = id.toLowerCase();
    final next = state.contains(key)
        ? state.where((e) => e != key).toList()
        : [...state, key];
    state = next;
    await storage.saveFavorites(next);
  }

  Future<void> add(String id) async {
    final key = id.toLowerCase();
    if (state.contains(key)) return;
    state = [...state, key];
    await storage.saveFavorites(state);
  }

  Future<void> remove(String id) async {
    final key = id.toLowerCase();
    if (!state.contains(key)) return;
    state = state.where((e) => e != key).toList();
    await storage.saveFavorites(state);
  }
}

final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, List<String>>(
      (ref) => FavoritesNotifier(ref.watch(storageProvider)),
    );

/// Favorit yang benar-benar punya feed berita di backend (saat ini 6 indeks
/// + XAUUSD). Forex belum dipetakan ke berita, jadi jangan sampai tab News
/// kosong hanya karena pengguna me-like EUR/USD.
final newsFavoritesProvider = Provider<List<String>>((ref) {
  final favs = ref.watch(favoritesProvider);
  return favs.where(AppConfig.newsInstruments.contains).toList();
});

/// Quote live satu instrumen, ikut ter-update tiap tick Socket.IO (±2 detik).
/// Dipakai tombol BUY/SELL dan panel order supaya angka yang tampil dan angka
/// yang dieksekusi selalu yang terbaru — bukan snapshot saat tombol ditekan.
final liveQuoteProvider = Provider.family<Quote?, String>((ref, instrumentId) {
  final list = ref.watch(instrumentsProvider).valueOrNull;
  if (list == null) return null;
  for (final i in list) {
    if (i.id == instrumentId) return i.quote;
  }
  return null;
});

/// Sparkline mini kartu watchlist — tutup 30 candle H1, diambil sekali per sesi.
final sparklineProvider = FutureProvider.family<List<double>, String>((
  ref,
  id,
) async {
  final candles = await ref.watch(apiProvider).fetchCandles(id, 'H1', size: 30);
  return candles.map((c) => c.close).toList();
});

// ---------------- Analisis (indikator + sinyal + AI) ----------------

final analysisProvider =
    FutureProvider.family<AnalysisResponse, AnalysisRequest>((ref, req) {
      // Model AI diambil dari Settings — ganti dropdown → refetch otomatis
      final aiProvider = ref.watch(
        settingsProvider.select((s) => s.aiProvider),
      );
      // Hanya bagian cepat: indikator + sinyal + pivot. Kartu AI memuat sendiri
      // lewat [aiAnalysisProvider], jadi layar tidak pernah menunggu LLM.
      return ref
          .watch(apiProvider)
          .fetchAnalysis(
            req.instrument,
            interval: req.interval,
            mode: req.mode,
            provider: aiProvider,
            withAi: false,
          );
    });

/// Analisis AI terpisah dari indikator/sinyal.
///
/// Dipisah supaya tab Analisa tampil dalam ~0,4 dtk; teks AI menyusul di
/// kartunya sendiri. Tidak autoDispose: hasil per instrumen/timeframe/mode
/// tetap tersimpan selama sesi, jadi bolak-balik instrumen tidak memanggil
/// LLM lagi.
final aiAnalysisProvider =
    FutureProvider.family<AiAnalysis, AnalysisRequest>((ref, req) {
      final aiProvider = ref.watch(
        settingsProvider.select((s) => s.aiProvider),
      );
      return ref.watch(apiProvider).fetchAnalysisAi(
            req.instrument,
            interval: req.interval,
            mode: req.mode,
            provider: aiProvider,
          );
    });

// ---------------- Kalender ekonomi ----------------

class CalendarQuery {
  final int days;
  final String? impact;
  final String? countries;
  const CalendarQuery({this.days = 7, this.impact, this.countries});

  @override
  bool operator ==(Object other) =>
      other is CalendarQuery &&
      other.days == days &&
      other.impact == impact &&
      other.countries == countries;

  @override
  int get hashCode => Object.hash(days, impact, countries);
}

class CalendarResult {
  final List<CalendarEvent> events;
  final Map<String, dynamic>? nextHighImpact;
  const CalendarResult(this.events, this.nextHighImpact);
}

final calendarProvider = FutureProvider.family<CalendarResult, CalendarQuery>((
  ref,
  q,
) async {
  final (events, nextHigh) = await ref
      .watch(apiProvider)
      .fetchCalendar(days: q.days, impact: q.impact, countries: q.countries);
  return CalendarResult(events, nextHigh);
});

// ---------------- News (tab News) ----------------

final newsProvider = FutureProvider<List<NewsItem>>(
  (ref) => ref.watch(apiProvider).fetchNews(),
);

// ---------------- Jurnal trading ----------------

class JournalNotifier extends StateNotifier<List<JournalEntry>> {
  final StorageService storage;
  JournalNotifier(this.storage) : super(storage.loadJournal());

  Future<void> add(JournalEntry e) async {
    state = [e, ...state];
    try {
      await storage.saveJournal(state);
    } catch (err) {
      debugPrint('Gagal simpan jurnal: $err');
    }
  }

  Future<void> remove(String id) async {
    state = state.where((e) => e.id != id).toList();
    await storage.saveJournal(state);
  }
}

final journalProvider =
    StateNotifierProvider<JournalNotifier, List<JournalEntry>>(
      (ref) => JournalNotifier(ref.watch(storageProvider)),
    );

final journalStatsProvider = Provider<JournalStats>(
  (ref) => JournalStats.fromEntries(ref.watch(journalProvider)),
);

// ---------------- Alert harga ----------------

class AlertsNotifier extends StateNotifier<List<PriceAlert>> {
  final StorageService storage;
  AlertsNotifier(this.storage) : super(storage.loadAlerts());

  Future<void> add(PriceAlert a) async {
    state = [...state, a];
    await storage.saveAlerts(state);
  }

  Future<void> remove(String id) async {
    state = state.where((a) => a.id != id).toList();
    await storage.saveAlerts(state);
  }

  /// Cek semua alert aktif terhadap harga terkini.
  /// Mengembalikan daftar alert yang baru saja tersentuh.
  List<PriceAlert> checkAgainst(List<InstrumentInfo> infos) {
    final triggered = <PriceAlert>[];
    var changed = false;
    final updated = state.map((a) {
      if (a.isTriggered) return a;
      InstrumentInfo? info;
      for (final i in infos) {
        if (i.id == a.instrument) {
          info = i;
          break;
        }
      }
      final price = info?.quote?.price;
      if (price == null) return a;
      final hit = a.kondisi == 'above' ? price >= a.value : price <= a.value;
      if (hit) {
        final na = a.copyWith(triggeredAt: DateTime.now());
        triggered.add(na);
        changed = true;
        return na;
      }
      return a;
    }).toList();
    if (changed) {
      state = updated;
      storage.saveAlerts(state);
    }
    return triggered;
  }
}

final alertsProvider = StateNotifierProvider<AlertsNotifier, List<PriceAlert>>(
  (ref) => AlertsNotifier(ref.watch(storageProvider)),
);

final activeAlertsCountProvider = Provider<int>(
  (ref) => ref.watch(alertsProvider).where((a) => !a.isTriggered).length,
);

// ---------------- Demo Trades ----------------

class DemoTradesNotifier extends StateNotifier<List<DemoTrade>> {
  final StorageService storage;
  DemoTradesNotifier(this.storage) : super(storage.loadDemoTrades());

  Future<void> add(DemoTrade t) async {
    // Ukuran posisi dikunci 1.00 lot; tiap order tetap jadi posisi baru
    // (boleh ditumpuk), bukan menimpa posisi yang sudah ada.
    state = [t.copyWith(lot: AppConfig.demoLot), ...state];
    try {
      await storage.saveDemoTrades(state);
    } catch (e) {
      debugPrint('Gagal simpan demo trades saat buka: $e');
    }
  }

  /// Menutup trade dan mengembalikan data trade yang ditutup.
  /// [exitPrice] diisi harga live saat tombol close ditekan, supaya PnL yang
  /// tersimpan sama dengan yang dihitung di UI.
  Future<DemoTrade?> close(String id, {double? exitPrice}) async {
    DemoTrade? closedTrade;
    state = state.map((t) {
      if (t.id == id) {
        closedTrade = DemoTrade(
          id: t.id,
          instrument: t.instrument,
          direction: t.direction,
          entryPrice: t.entryPrice,
          lot: t.lot,
          pointValue: t.pointValue,
          stopLoss: t.stopLoss,
          takeProfit: t.takeProfit,
          openedAt: t.openedAt,
          entryFeePaid: t.entryFeePaid,
          isOpen: false,
          exitPrice: exitPrice ?? 0,
          closedAt: DateTime.now(),
        );
        return closedTrade!;
      }
      return t;
    }).toList();

    // Hapus dari daftar aktif. Supaya kegagalan save TIDAK membatalkan
    // realisasi saldo + jurnal, error penyimpanan ditelan di sini.
    state = state.where((t) => t.isOpen).toList();
    try {
      await storage.saveDemoTrades(state);
    } catch (e) {
      debugPrint('Gagal simpan demo trades: $e');
    }
    return closedTrade;
  }
}

final demoTradesProvider =
    StateNotifierProvider<DemoTradesNotifier, List<DemoTrade>>(
      (ref) => DemoTradesNotifier(ref.watch(storageProvider)),
    );

final activeDemoTradesProvider = Provider.family<List<DemoTrade>, String>(
  (ref, instrumentId) => ref
      .watch(demoTradesProvider)
      .where((t) => t.isOpen && t.instrument == instrumentId)
      .toList(),
);

// ---------------- Pending Orders (Buy Limit / Sell Limit) ----------------

class PendingOrdersNotifier extends StateNotifier<List<PendingOrder>> {
  final StorageService storage;
  PendingOrdersNotifier(this.storage) : super(storage.loadPendingOrders());

  Future<void> add(PendingOrder o) async {
    state = [
      PendingOrder(
        id: o.id,
        instrument: o.instrument,
        type: o.type,
        price: o.price,
        lot: AppConfig.demoLot,
        pointValue: o.pointValue,
        createdAt: o.createdAt,
      ),
      ...state,
    ];
    await storage.savePendingOrders(state);
  }

  Future<void> cancel(String id) async {
    state = state.where((o) => o.id != id).toList();
    await storage.savePendingOrders(state);
  }

  /// BUY_LIMIT terkena saat ask <= price, SELL_LIMIT saat bid >= price.
  /// Order yang terkena dihapus dari daftar lalu dikembalikan untuk dibuka.
  Future<List<({PendingOrder order, double fillPrice})>> checkTriggers(
    String instrumentId,
    double ask,
    double bid,
  ) async {
    final hit = <({PendingOrder order, double fillPrice})>[];
    for (final o in state) {
      if (o.instrument != instrumentId) continue;
      final triggered = o.type == 'BUY_LIMIT'
          ? ask <= o.price
          : o.type == 'SELL_LIMIT'
              ? bid >= o.price
              : false;
      if (!triggered) continue;
      // Harga yang benar-benar tersedia saat order terkena, bukan harga
      // limit. Bisa lebih bagus / lebih buruk kalau terjadi gap.
      hit.add((order: o, fillPrice: o.type == 'BUY_LIMIT' ? ask : bid));
    }
    if (hit.isEmpty) return hit;

    final ids = hit.map((h) => h.order.id).toSet();
    state = state.where((o) => !ids.contains(o.id)).toList();
    await storage.savePendingOrders(state);
    return hit;
  }
}

final pendingOrdersProvider =
    StateNotifierProvider<PendingOrdersNotifier, List<PendingOrder>>(
  (ref) => PendingOrdersNotifier(ref.watch(storageProvider)),
);

final activePendingOrdersProvider = Provider.family<List<PendingOrder>, String>(
  (ref, instrumentId) => ref
      .watch(pendingOrdersProvider)
      .where((o) => o.instrument == instrumentId)
      .toList(),
);
