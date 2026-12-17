import '../core/config.dart';

/// Order pending demo: BUY_LIMIT / SELL_LIMIT.
/// BUY_LIMIT tereksekusi saat ask <= price; SELL_LIMIT saat bid >= price.
class PendingOrder {
  final String id;
  final String instrument;
  final String type; // BUY_LIMIT / SELL_LIMIT
  final double price;
  final double lot;
  final double pointValue;
  final DateTime createdAt;

  const PendingOrder({
    required this.id,
    required this.instrument,
    required this.type,
    required this.price,
    required this.lot,
    required this.pointValue,
    required this.createdAt,
  });

  String get direction => type == 'BUY_LIMIT' ? 'BUY' : 'SELL';

  Map<String, dynamic> toJson() => {
        'id': id,
        'instrument': instrument,
        'type': type,
        'price': price,
        'lot': lot,
        'pointValue': pointValue,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PendingOrder.fromJson(Map<String, dynamic> j) => PendingOrder(
        id: j['id'] as String,
        instrument: j['instrument'] as String,
        type: j['type'] as String,
        price: (j['price'] as num).toDouble(),
        lot: (j['lot'] as num).toDouble(),
        pointValue: (j['pointValue'] as num).toDouble(),
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class DemoTrade {
  final String id;
  final String instrument;
  final String direction; // BUY / SELL
  final double entryPrice;
  final double lot;
  final double pointValue;
  final double? stopLoss;
  final double? takeProfit;
  final DateTime openedAt;

  /// Facility fee + VAT sisi ENTRY yang sudah dipotong dari demoBalance saat
  /// posisi dibuka (e-trade: $15/lot + 11% per sisi). Dipakai supaya saat
  /// tutup tidak dipotong dua kali. 0.00 = posisi lama sebelum aturan ini.
  final double entryFeePaid;

  final bool isOpen;
  final double? exitPrice;
  final DateTime? closedAt;

  const DemoTrade({
    required this.id,
    required this.instrument,
    required this.direction,
    required this.entryPrice,
    required this.lot,
    required this.pointValue,
    this.stopLoss,
    this.takeProfit,
    required this.openedAt,
    this.entryFeePaid = 0.0,
    this.isOpen = true,
    this.exitPrice,
    this.closedAt,
  });

  double calculatePnl(double currentPrice) {
    final dir = direction == 'BUY' ? 1 : -1;
    // Selisih harga mentah -> jumlah pip/poin dulu, baru dikali nilai per pip.
    // XAU & indeks pointSize=1 (tidak berubah); forex 0.0001/0.01 (dulu PnL
    // nyangkut di ~0.01 karena 0.0008 * 10 = 0.008, padahal 8 pip * $10 = $80).
    final points = (currentPrice - entryPrice) / AppConfig.pointSizeOf(instrument);
    final pv = AppConfig.pointValueUsd(instrument, currentPrice, pointValue);
    return points * dir * lot * pv;
  }

  DemoTrade copyWith({
    String? id,
    String? instrument,
    String? direction,
    double? entryPrice,
    double? lot,
    double? pointValue,
    double? stopLoss,
    double? takeProfit,
    DateTime? openedAt,
    double? entryFeePaid,
    bool? isOpen,
    double? exitPrice,
    DateTime? closedAt,
  }) =>
      DemoTrade(
        id: id ?? this.id,
        instrument: instrument ?? this.instrument,
        direction: direction ?? this.direction,
        entryPrice: entryPrice ?? this.entryPrice,
        lot: lot ?? this.lot,
        pointValue: pointValue ?? this.pointValue,
        stopLoss: stopLoss ?? this.stopLoss,
        takeProfit: takeProfit ?? this.takeProfit,
        openedAt: openedAt ?? this.openedAt,
        entryFeePaid: entryFeePaid ?? this.entryFeePaid,
        isOpen: isOpen ?? this.isOpen,
        exitPrice: exitPrice ?? this.exitPrice,
        closedAt: closedAt ?? this.closedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'instrument': instrument,
        'direction': direction,
        'entryPrice': entryPrice,
        'lot': lot,
        'pointValue': pointValue,
        'stopLoss': stopLoss,
        'takeProfit': takeProfit,
    'openedAt': openedAt.toIso8601String(),
    'entryFeePaid': entryFeePaid,
    'isOpen': isOpen,
        'exitPrice': exitPrice,
        'closedAt': closedAt?.toIso8601String(),
      };

  factory DemoTrade.fromJson(Map<String, dynamic> j) => DemoTrade(
        id: j['id'] as String,
        instrument: j['instrument'] as String,
        direction: j['direction'] as String,
        entryPrice: (j['entryPrice'] as num).toDouble(),
        lot: (j['lot'] as num).toDouble(),
        pointValue: (j['pointValue'] as num).toDouble(),
        stopLoss: (j['stopLoss'] as num?)?.toDouble(),
        takeProfit: (j['takeProfit'] as num?)?.toDouble(),
        openedAt: DateTime.parse(j['openedAt'] as String),
        entryFeePaid: (j['entryFeePaid'] as num?)?.toDouble() ?? 0.0,
        isOpen: j['isOpen'] as bool? ?? true,
        exitPrice: (j['exitPrice'] as num?)?.toDouble(),
        closedAt: j['closedAt'] != null ? DateTime.tryParse(j['closedAt'] as String) : null,
      );
}
