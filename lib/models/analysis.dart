// Model analisis lengkap: indikator, sinyal, AI, peringatan berita

class EmaVal {
  final int period;
  final double? value;
  final List<double?>? series;
  const EmaVal({required this.period, this.value, this.series});
  factory EmaVal.fromJson(Map<String, dynamic> j) => EmaVal(
        period: j['period'] as int? ?? 0,
        value: (j['value'] as num?)?.toDouble(),
        series: j['series'] != null
            ? (j['series'] as List).map((e) => (e as num?)?.toDouble()).toList()
            : null,
      );
}

class SrLevels {
  final List<double> support;
  final List<double> resistance;
  const SrLevels({this.support = const [], this.resistance = const []});
  factory SrLevels.fromJson(Map<String, dynamic> j) => SrLevels(
        support: (j['support'] as List?)?.map((e) => (e as num).toDouble()).toList() ?? const [],
        resistance: (j['resistance'] as List?)?.map((e) => (e as num).toDouble()).toList() ?? const [],
      );
}

class Indicators {
  final double? price;
  final EmaVal emaFast;
  final EmaVal emaMid;
  final EmaVal emaSlow;
  final bool emaCrossRecent;
  final double? rsi;
  final double? macdValue;
  final double? macdSignal;
  final double? macdHist;
  final double? macdPrevHist;
  final double? atr;
  final double? atrPct;
  final double? bbUpper;
  final double? bbMid;
  final double? bbLower;
  final double? bbWidthPct;
  final SrLevels sr;

  const Indicators({
    this.price,
    required this.emaFast,
    required this.emaMid,
    required this.emaSlow,
    this.emaCrossRecent = false,
    this.rsi,
    this.macdValue,
    this.macdSignal,
    this.macdHist,
    this.macdPrevHist,
    this.atr,
    this.atrPct,
    this.bbUpper,
    this.bbMid,
    this.bbLower,
    this.bbWidthPct,
    required this.sr,
  });

  factory Indicators.fromJson(Map<String, dynamic> j) {
    final ema = j['ema'] as Map<String, dynamic>? ?? {};
    final rsi = j['rsi'] as Map<String, dynamic>? ?? {};
    final macd = j['macd'] as Map<String, dynamic>? ?? {};
    final atr = j['atr'] as Map<String, dynamic>? ?? {};
    final bb = j['bollinger'] as Map<String, dynamic>? ?? {};
    return Indicators(
      price: (j['price'] as num?)?.toDouble(),
      emaFast: EmaVal.fromJson(ema['fast'] as Map<String, dynamic>? ?? {}),
      emaMid: EmaVal.fromJson(ema['mid'] as Map<String, dynamic>? ?? {}),
      emaSlow: EmaVal.fromJson(ema['slow'] as Map<String, dynamic>? ?? {}),
      emaCrossRecent: ema['crossRecent'] as bool? ?? false,
      rsi: (rsi['value'] as num?)?.toDouble(),
      macdValue: (macd['value'] as num?)?.toDouble(),
      macdSignal: (macd['signal'] as num?)?.toDouble(),
      macdHist: (macd['hist'] as num?)?.toDouble(),
      macdPrevHist: (macd['prevHist'] as num?)?.toDouble(),
      atr: (atr['value'] as num?)?.toDouble(),
      atrPct: (atr['pct'] as num?)?.toDouble(),
      bbUpper: (bb['upper'] as num?)?.toDouble(),
      bbMid: (bb['mid'] as num?)?.toDouble(),
      bbLower: (bb['lower'] as num?)?.toDouble(),
      bbWidthPct: (bb['width'] as num?)?.toDouble(),
      sr: SrLevels.fromJson(j['sr'] as Map<String, dynamic>? ?? {}),
    );
  }
}

class PivotPoints {
  final double? p, r1, r2, r3, s1, s2, s3;
  const PivotPoints({this.p, this.r1, this.r2, this.r3, this.s1, this.s2, this.s3});
  factory PivotPoints.fromJson(Map<String, dynamic> j) => PivotPoints(
        p: (j['P'] as num?)?.toDouble(),
        r1: (j['R1'] as num?)?.toDouble(),
        r2: (j['R2'] as num?)?.toDouble(),
        r3: (j['R3'] as num?)?.toDouble(),
        s1: (j['S1'] as num?)?.toDouble(),
        s2: (j['S2'] as num?)?.toDouble(),
        s3: (j['S3'] as num?)?.toDouble(),
      );
}

class EntryLevel {
  final double harga;
  final String tipe;
  const EntryLevel({required this.harga, required this.tipe});
  factory EntryLevel.fromJson(Map<String, dynamic> j) => EntryLevel(
        harga: (j['harga'] as num).toDouble(),
        tipe: j['tipe'] as String? ?? 'market',
      );
}

class Konfluensi {
  final String faktor;
  final int bobot;
  final String hasil;
  const Konfluensi({required this.faktor, required this.bobot, required this.hasil});
  factory Konfluensi.fromJson(Map<String, dynamic> j) => Konfluensi(
        faktor: j['faktor'] as String,
        bobot: j['bobot'] as int? ?? 0,
        hasil: j['hasil'] as String? ?? '-',
      );
}

class Signal {
  final String mode;
  final String arah; // BUY / SELL / WAIT
  final int skor;
  final int ambang;
  final EntryLevel? entry;
  final double? stopLoss;
  final double? takeProfit1;
  final double? takeProfit2;
  final double? rr;
  final List<String> alasan;
  final List<Konfluensi> konfluensi;

  const Signal({
    required this.mode,
    required this.arah,
    required this.skor,
    required this.ambang,
    this.entry,
    this.stopLoss,
    this.takeProfit1,
    this.takeProfit2,
    this.rr,
    this.alasan = const [],
    this.konfluensi = const [],
  });

  factory Signal.fromJson(Map<String, dynamic> j) => Signal(
        mode: j['mode'] as String? ?? '-',
        arah: j['arah'] as String? ?? 'WAIT',
        skor: j['skor'] as int? ?? 0,
        ambang: j['ambang'] as int? ?? 3,
        entry: j['entry'] != null
            ? EntryLevel.fromJson(j['entry'] as Map<String, dynamic>)
            : null,
        stopLoss: (j['stopLoss'] as num?)?.toDouble(),
        takeProfit1: (j['takeProfit1'] as num?)?.toDouble(),
        takeProfit2: (j['takeProfit2'] as num?)?.toDouble(),
        rr: (j['rr'] as num?)?.toDouble(),
        alasan: (j['alasan'] as List?)?.cast<String>() ?? const [],
        konfluensi: (j['konfluensi'] as List?)
                ?.map((e) => Konfluensi.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class AiRekomendasi {
  final String aksi;
  final double? entry;
  final double? stopLoss;
  final double? takeProfit;
  final String catatan;
  const AiRekomendasi({
    required this.aksi,
    this.entry,
    this.stopLoss,
    this.takeProfit,
    required this.catatan,
  });
  factory AiRekomendasi.fromJson(Map<String, dynamic> j) => AiRekomendasi(
        aksi: j['aksi'] as String? ?? 'WAIT',
        entry: (j['entry'] as num?)?.toDouble(),
        stopLoss: (j['stopLoss'] as num?)?.toDouble(),
        takeProfit: (j['takeProfit'] as num?)?.toDouble(),
        catatan: j['catatan'] as String? ?? '',
      );
}

class AiAnalysis {
  final bool aktif;
  final String? pesan;
  final String? model;
  final String? kesimpulan;
  final String? arahPeluang;
  final double? keyakinan;
  final List<String> faktorPendukung;
  final List<String> faktorRisiko;
  final AiRekomendasi? rekomendasi;

  const AiAnalysis({
    required this.aktif,
    this.pesan,
    this.model,
    this.kesimpulan,
    this.arahPeluang,
    this.keyakinan,
    this.faktorPendukung = const [],
    this.faktorRisiko = const [],
    this.rekomendasi,
  });

  factory AiAnalysis.fromJson(Map<String, dynamic> j) => AiAnalysis(
        aktif: j['aktif'] as bool? ?? false,
        pesan: j['pesan'] as String?,
        model: j['model'] as String?,
        kesimpulan: j['kesimpulan'] as String?,
        arahPeluang: j['arah_peluang'] as String?,
        keyakinan: (j['keyakinan'] as num?)?.toDouble(),
        faktorPendukung: (j['faktor_pendukung'] as List?)?.cast<String>() ?? const [],
        faktorRisiko: (j['faktor_risiko'] as List?)?.cast<String>() ?? const [],
        rekomendasi: j['rekomendasi'] != null
            ? AiRekomendasi.fromJson(j['rekomendasi'] as Map<String, dynamic>)
            : null,
      );
}

class NewsWarning {
  final bool warning;
  final int? minutesToNearest;
  final String? pesan;
  final List<Map<String, dynamic>> events;
  const NewsWarning({
    required this.warning,
    this.minutesToNearest,
    this.pesan,
    this.events = const [],
  });
  factory NewsWarning.fromJson(Map<String, dynamic> j) => NewsWarning(
        warning: j['warning'] as bool? ?? false,
        minutesToNearest: j['minutesToNearest'] as int?,
        pesan: j['pesan'] as String?,
        events: (j['events'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            const [],
      );
}

class AnalysisResponse {
  final String instrument;
  final String label;
  final String interval;
  final String mode;
  final String source;
  final Indicators indicators;
  final PivotPoints? pivots;
  final Signal signal;
  final AiAnalysis ai;
  final NewsWarning? news;
  final DateTime? generatedAt;

  const AnalysisResponse({
    required this.instrument,
    required this.label,
    required this.interval,
    required this.mode,
    required this.source,
    required this.indicators,
    this.pivots,
    required this.signal,
    required this.ai,
    this.news,
    this.generatedAt,
  });

  factory AnalysisResponse.fromJson(Map<String, dynamic> j) => AnalysisResponse(
        instrument: j['instrument'] as String,
        label: j['label'] as String? ?? '',
        interval: j['interval'] as String? ?? '-',
        mode: j['mode'] as String? ?? '-',
        source: j['source'] as String? ?? '-',
        indicators: Indicators.fromJson(j['indicators'] as Map<String, dynamic>? ?? {}),
        pivots: j['pivots'] != null
            ? PivotPoints.fromJson(j['pivots'] as Map<String, dynamic>)
            : null,
        signal: Signal.fromJson(j['signal'] as Map<String, dynamic>? ?? {}),
        ai: AiAnalysis.fromJson(j['ai'] as Map<String, dynamic>? ?? {}),
        news: j['news'] != null
            ? NewsWarning.fromJson(j['news'] as Map<String, dynamic>)
            : null,
        generatedAt: j['generatedAt'] != null
            ? DateTime.tryParse(j['generatedAt'] as String)
            : null,
      );
}

/// Permintaan analisis (untuk provider family)
class AnalysisRequest {
  final String instrument;
  final String interval;
  final String mode;
  final String provider;
  const AnalysisRequest({
    required this.instrument,
    required this.interval,
    required this.mode,
    this.provider = 'gemini',
  });

  @override
  bool operator ==(Object other) =>
      other is AnalysisRequest &&
      other.instrument == instrument &&
      other.interval == interval &&
      other.mode == mode &&
      other.provider == provider;

  @override
  int get hashCode => Object.hash(instrument, interval, mode, provider);
}
