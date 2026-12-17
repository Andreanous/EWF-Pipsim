// Model instrumen, quote, dan status pasar

class MarketStatus {
  final bool open;
  final String label;
  final DateTime? nextChangeAt;
  final String nextAction;

  const MarketStatus({
    required this.open,
    required this.label,
    this.nextChangeAt,
    required this.nextAction,
  });

  factory MarketStatus.fromJson(Map<String, dynamic> j) => MarketStatus(
        open: j['open'] as bool? ?? false,
        label: j['label'] as String? ?? '-',
        nextChangeAt: j['nextChangeAt'] != null
            ? DateTime.tryParse(j['nextChangeAt'] as String)
            : null,
        nextAction: j['nextAction'] as String? ?? '-',
      );
}

class Quote {
  final String instrument;
  final String label;
  final String name;
  final double price;
  final double prevClose;
  final double change;
  final double changePct;
  final int decimals;
  final String source;
  /// Waktu quote DITERIMA server (bukan waktu tick pasar).
  final DateTime? time;
  /// Waktu TICK PASAR asli dari TradingView (`lp_time`). Bisa beda dengan [time].
  /// Tersedia hanya saat backend memakai WebSocket streaming.
  final DateTime? tickTime;
  /// `streaming` / `delayed_streaming_900` / dll. Opsional (sumber REST lama
  /// tidak mengirim field ini).
  final String? updateMode;
  /// Bid/ask ASLI dari feed TradingView (bukan spread simulasi BBJ yang dipakai
  /// untuk harga order demo). Hanya tersedia saat backend memakai WebSocket
  /// streaming, dan beberapa simbol memang tidak mengirim dua field ini.
  final double? bid;
  final double? ask;

  const Quote({
    required this.instrument,
    required this.label,
    required this.name,
    required this.price,
    required this.prevClose,
    required this.change,
    required this.changePct,
    required this.decimals,
    required this.source,
    this.time,
    this.tickTime,
    this.updateMode,
    this.bid,
    this.ask,
  });

  bool get isUp => change >= 0;

  /// Spread asli milik feed chart, untuk perbandingan dengan spread demo BBJ.
  /// Null bila feed tidak menyediakan bid/ask.
  double? get marketSpread =>
      (bid != null && ask != null) ? ask! - bid! : null;

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
        instrument: j['instrument'] as String,
        label: j['label'] as String,
        name: j['name'] as String? ?? '',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        prevClose: (j['prevClose'] as num?)?.toDouble() ?? 0,
        change: (j['change'] as num?)?.toDouble() ?? 0,
        changePct: (j['changePct'] as num?)?.toDouble() ?? 0,
        decimals: j['decimals'] as int? ?? 2,
        source: j['source'] as String? ?? '-',
        time: j['time'] != null ? DateTime.tryParse(j['time'] as String) : null,
        tickTime: j['tickTime'] != null
            ? DateTime.tryParse(j['tickTime'] as String)
            : null,
        updateMode: j['updateMode'] as String?,
        bid: (j['bid'] as num?)?.toDouble(),
        ask: (j['ask'] as num?)?.toDouble(),
      );
}

class InstrumentInfo {
  final String id;
  final String label;
  final String name;
  final String tradingview;
  final double contractSize;
  final String contractUnit;
  final double pointValuePerLot;
  final List<String> bestSessions;
  final List<String> activeBestSessions;
  final MarketStatus market;
  final Quote? quote;
  final String? error;

  const InstrumentInfo({
    required this.id,
    required this.label,
    required this.name,
    required this.tradingview,
    required this.contractSize,
    required this.contractUnit,
    required this.pointValuePerLot,
    required this.bestSessions,
    required this.activeBestSessions,
    required this.market,
    this.quote,
    this.error,
  });

  factory InstrumentInfo.fromJson(Map<String, dynamic> j) => InstrumentInfo(
        id: j['id'] as String,
        label: j['label'] as String,
        name: j['name'] as String? ?? '',
        tradingview: j['tradingview'] as String? ?? '',
        contractSize: (j['contractSize'] as num?)?.toDouble() ?? 1,
        contractUnit: j['contractUnit'] as String? ?? 'contract',
        pointValuePerLot: (j['pointValuePerLot'] as num?)?.toDouble() ?? 1,
        bestSessions: (j['bestSessions'] as List?)?.cast<String>() ?? const [],
        activeBestSessions:
            (j['activeBestSessions'] as List?)?.cast<String>() ?? const [],
        market: MarketStatus.fromJson(j['market'] as Map<String, dynamic>? ?? {}),
        quote: j['quote'] != null
            ? Quote.fromJson(j['quote'] as Map<String, dynamic>)
            : null,
        error: j['error'] as String?,
      );
}

class Candle {
  final int time; // epoch detik
  final double open;
  final double high;
  final double low;
  final double close;

  const Candle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
  });

  factory Candle.fromJson(Map<String, dynamic> j) => Candle(
        time: j['time'] as int,
        open: (j['open'] as num).toDouble(),
        high: (j['high'] as num).toDouble(),
        low: (j['low'] as num).toDouble(),
        close: (j['close'] as num).toDouble(),
      );
}
