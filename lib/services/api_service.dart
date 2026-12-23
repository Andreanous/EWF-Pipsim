import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/config.dart';
import '../core/trial.dart';
import '../models/analysis.dart';
import '../models/instrument.dart';
import '../models/market_meta.dart';
import '../models/news_item.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  const ApiException(this.message, [this.status]);

  @override
  String toString() => message;
}

/// Klien REST backend analisis_market
class ApiService {
  final String baseUrl;
  final String clientId;
  ApiService(this.baseUrl, this.clientId);

  Uri _uri(String path, [Map<String, String>? q]) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$base$path').replace(queryParameters: q);
  }

  Future<Map<String, dynamic>> _get(String path,
          [Map<String, String>? q, Duration? timeout]) =>
      _request(path, query: q, timeout: timeout);

  /// Inti semua permintaan GET.
  ///
  /// [trialExempt] dipakai hanya oleh pengecekan masa uji itu sendiri: kalau
  /// gerbang ikut memblokir, aplikasi tidak akan pernah tahu status terbaru
  /// dari server dan tidak bisa membuka diri setelah lisensi diperpanjang.
  Future<Map<String, dynamic>> _request(
    String path, {
    Map<String, String>? query,
    Duration? timeout,
    Map<String, String>? extraHeaders,
    bool trialExempt = false,
  }) async {
    // Masa uji habis = backend diputus total. Dicek di sini (bukan hanya di
    // layar) supaya tidak ada jalur lain yang masih bisa mengambil data.
    if (!trialExempt && TrialGate.expired) {
      throw const ApiException(TrialGate.message);
    }
    final url = _uri(path, query);
    final headers = {
      'Accept': 'application/json',
      'X-App-Key': AppConfig.appKey,
      'X-Client-Id': clientId,
      ...?extraHeaders,
    };
    final perTry = timeout ?? const Duration(seconds: 90);

    // Backend Render free tier tidur setelah 15 menit idle dan butuh belasan
    // detik untuk bangun; saat bangun/redeploy, sesekali balasannya 502/503
    // atau halaman HTML. Dulu satu kegagalan seperti itu langsung tampil
    // sebagai "Tidak bisa terhubung ke backend" padahal sebentar lagi normal.
    // Sekarang dicoba ulang otomatis (maks 3 kali) sebelum menyerah.
    ApiException? lastErr;
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final res = await http.get(url, headers: headers).timeout(perTry);
        Map<String, dynamic>? body;
        try {
          body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        } catch (_) {
          body = null;
        }
        if (res.statusCode >= 400) {
          final msg = body?['error'] as String?;
          // 429 dengan body JSON = pembatas kita sendiri (kuota/limit) → jangan ulang.
          // 429/5xx dengan body HTML (halaman challenge Cloudflare "Just a moment..."
          // saat Render bangun) → gangguan sementara, layak diulang.
          final challenge = body == null &&
              (res.statusCode == 429 || res.statusCode >= 500);
          if (challenge || res.statusCode >= 500) {
            lastErr = ApiException(
              msg ?? 'Tidak bisa terhubung ke backend: server sedang bangun (HTTP ${res.statusCode})',
              res.statusCode,
            );
          } else {
            // 4xx = permintaan ditolak (kuota, limit, app key) — jangan ulang.
            throw ApiException(msg ?? 'HTTP ${res.statusCode}', res.statusCode);
          }
        } else if (body == null) {
          lastErr = const ApiException(
            'Tidak bisa terhubung ke backend: respons tidak valid',
          );
        } else {
          return body;
        }
      } on ApiException {
        rethrow;
      } catch (e) {
        final retryable = e is http.ClientException ||
            e is FormatException ||
            e.toString().contains('SocketException') ||
            e.toString().contains('TimeoutException');
        if (!retryable) rethrow;
        lastErr = ApiException('Tidak bisa terhubung ke backend: $e');
      }
      if (attempt < 3) {
        await Future<void>.delayed(Duration(milliseconds: 1500 * attempt));
      }
    }
    throw lastErr!;
  }

  /// Status masa uji perangkat menurut server.
  ///
  /// Panggilan pertama untuk sebuah perangkat menandai awal masa uji, jadi
  /// reinstall tidak mengulang 30 hari. Melempar [ApiException] bila backend
  /// belum punya endpoint ini (versi lama) — pemanggil memakai status lokal.
  Future<TrialCheck> checkTrial(String deviceId) async {
    final b = await _request(
      '/trial/check',
      timeout: const Duration(seconds: 8),
      extraHeaders: {'X-Device-Id': deviceId},
      trialExempt: true,
    );
    return TrialCheck.fromJson(b);
  }

  Future<bool> health() async {
    try {
      final b = await _get('/health');
      return b['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<List<InstrumentInfo>> fetchInstruments() async {
    final b = await _get('/instruments');
    return (b['instruments'] as List)
        .map((e) => InstrumentInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Candle>> fetchCandles(String id, String interval, {int size = 200}) async {
    final b = await _get('/candles/$id', {'interval': interval, 'size': '$size'});
    return (b['candles'] as List)
        .map((e) => Candle.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Bagian cepat analisa: indikator, sinyal, pivot, peringatan berita.
  ///
  /// Dengan [withAi] = false (dipakai aplikasi sekarang) server tidak memanggil
  /// LLM sama sekali — respons ~0,4 dtk, bukan 2–20 dtk. Kartu AI diambil
  /// terpisah lewat [fetchAnalysisAi] supaya layar tidak menunggu model.
  Future<AnalysisResponse> fetchAnalysis(
    String id, {
    String interval = 'H1',
    String mode = 'intraday',
    String provider = 'gemini',
    bool withAi = true,
  }) async {
    final q = <String, String>{
      'interval': interval,
      'mode': mode,
      'provider': provider,
    };
    if (!withAi) q['noai'] = '1';
    // Tanpa AI permintaan hanya menyentuh cache candle — tidak perlu 4 menit.
    final timeout = withAi
        ? const Duration(seconds: 240)
        : const Duration(seconds: 45);
    final b = await _get('/analysis/$id', q, timeout);
    return AnalysisResponse.fromJson(b);
  }

  /// Analisis AI saja (kartu AI memuat sendiri setelah indikator tampil).
  Future<AiAnalysis> fetchAnalysisAi(
    String id, {
    String interval = 'H1',
    String mode = 'intraday',
    String provider = 'gemini',
  }) async {
    // Server kini membatasi tiap provider 20 dtk dan pindah ke provider lain
    // bila gagal, jadi 60 dtk sudah cukup. Dulu 240 dtk membuat kartu AI bisa
    // "buffering" sampai 4 menit saat Gemini menggantung.
    final b = await _get(
      '/analysis/$id/ai',
      {'interval': interval, 'mode': mode, 'provider': provider},
      const Duration(seconds: 60),
    );
    return AiAnalysis.fromJson(b['ai'] as Map<String, dynamic>? ?? {});
  }

  Future<(List<CalendarEvent>, Map<String, dynamic>?)> fetchCalendar({
    int days = 7,
    String? impact,
    String? countries,
  }) async {
    final q = <String, String>{'days': '$days'};
    if (impact != null) q['impact'] = impact;
    if (countries != null) q['countries'] = countries;
    final b = await _get('/calendar', q);
    final events = (b['events'] as List)
        .map((e) => CalendarEvent.fromJson(e as Map<String, dynamic>))
        .toList();
    final nextHigh = b['nextHighImpact'] as Map<String, dynamic>?;
    return (events, nextHigh);
  }

  /// Feed tab News — GET /news (RSS The Guardian via backend).
  Future<List<NewsItem>> fetchNews() async {
    final b = await _get('/news');
    final items = (b['items'] as List? ?? const [])
        .map((e) => NewsItem.fromJson(e as Map<String, dynamic>))
        .toList();
    if (items.isEmpty && b['aktif'] == false) {
      throw ApiException(b['pesan'] as String? ?? 'Feed berita nonaktif');
    }
    return items;
  }

  /// Teks lengkap artikel — GET /news/detail?url=
  Future<List<String>> fetchArticleBody(String url) async {
    final b = await _get('/news/detail?url=${Uri.encodeQueryComponent(url)}');
    return (b['paragraphs'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
  }
}
