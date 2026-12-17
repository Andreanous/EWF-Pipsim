// Model jurnal trading, alert harga, dan pengaturan aplikasi

import '../core/config.dart';

class JournalEntry {
  final String id;
  final String instrument; // xauusd / jpn225 / hk50
  final String direction; // BUY / SELL
  final double entry;
  final double exit;
  final double lot;
  final double pointValue; // nilai per point per lot saat dicatat
  final double? riskPlanned; // risiko yang direncanakan (USD)
  final String notes;
  final DateTime createdAt;
  final DateTime? closedAt;

  const JournalEntry({
    required this.id,
    required this.instrument,
    required this.direction,
    required this.entry,
    required this.exit,
    required this.lot,
    required this.pointValue,
    this.riskPlanned,
    this.notes = '',
    required this.createdAt,
    this.closedAt,
  });

  /// P/L = (exit - entry) / ukuran pip x arah x lot x nilai per pip.
  /// Selisih harga forex (0.0008) harus diubah ke pip (8) dulu sebelum
  /// dikali nilai per pip ($10), kalau tidak PnL nyangkut di ~0.01.
  double get pnl {
    final dir = direction == 'BUY' ? 1 : -1;
    final points = (exit - entry) / AppConfig.pointSizeOf(instrument);
    final pv = AppConfig.pointValueUsd(instrument, exit, pointValue);
    return points * dir * lot * pv;
  }

  bool get isWin => pnl > 0;

  /// Rincian transaksi bergaya rekening koran.
  /// P/L mentah aka "kotor" sebelum biaya.
  double get grossPnl => pnl;

  /// Facility fee mengikuti EW Futures / BBJ: USD 15 per lot per sisa,
  /// jadi sekali buka-tutup = 2 sisi = USD 30 per lot.
  double get facilityFee => AppConfig.bbjFacilityFeePerSide * 2 * lot;

  /// Jumlah malam posisi menginap. Dihitung dari pergantian tanggal lokal,
  /// jadi buka 23.00 lalu tutup 01.00 tetap kena 1 malam.
  int get nightsHeld {
    final end = closedAt;
    if (end == null) return 0;
    final startDate = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final endDate = DateTime(end.year, end.month, end.day);
    final days = endDate.difference(startDate).inDays;
    return days < 0 ? 0 : days;
  }

  /// Storage / rollover: rate per lot per malam, dibedakan sisi BUY/SELL.
  /// Daily Statement EW Futures menulis kolom Storage SUDAH termasuk VAT
  /// 11% (mis. rate $5 -> $5,55), jadi di sini VATnya ikut dihitung.
  double get swap {
    final rate = direction == 'BUY'
        ? AppConfig.bbjRolloverBuy[instrument]
        : AppConfig.bbjRolloverSell[instrument];
    return (rate ?? 0) *
        lot *
        nightsHeld *
        (1 + AppConfig.bbjVatPct);
  }

  /// V.A.T. 11% dari facility fee, sama seperti kolom V.A.T. di statement.
  double get vat => facilityFee * AppConfig.bbjVatPct;

  /// Spread sudah tercermin pada harga entry/exit, jadi tidak dipotong lagi.
  double get totalFees => facilityFee + swap + vat;

  /// Saldo akhir setelah seluruh biaya.
  double get netPnl => grossPnl - totalFees;

  /// RR aktual dibanding risiko yang direncanakan (jika diisi)
  double? get rr {
    if (riskPlanned == null || riskPlanned! <= 0 || netPnl <= 0) return null;
    return netPnl / riskPlanned!;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'instrument': instrument,
    'direction': direction,
    'entry': entry,
    'exit': exit,
    'lot': lot,
    'pointValue': pointValue,
    'riskPlanned': riskPlanned,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'closedAt': closedAt?.toIso8601String(),
  };

  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
    id: j['id'] as String,
    instrument: j['instrument'] as String,
    direction: j['direction'] as String,
    entry: (j['entry'] as num).toDouble(),
    exit: (j['exit'] as num).toDouble(),
    lot: (j['lot'] as num).toDouble(),
    pointValue: (j['pointValue'] as num).toDouble(),
    riskPlanned: (j['riskPlanned'] as num?)?.toDouble(),
    notes: j['notes'] as String? ?? '',
    createdAt: DateTime.parse(j['createdAt'] as String),
    closedAt: j['closedAt'] != null
        ? DateTime.tryParse(j['closedAt'] as String)
        : null,
  );
}

/// Statistik jurnal
class JournalStats {
  final int total;
  final int wins;
  final int losses;
  final double winRate;
  final double netPnl;
  final double grossWin;
  final double grossLoss;
  final double? profitFactor;
  final double? avgRR;

  const JournalStats({
    required this.total,
    required this.wins,
    required this.losses,
    required this.winRate,
    required this.netPnl,
    required this.grossWin,
    required this.grossLoss,
    this.profitFactor,
    this.avgRR,
  });

  factory JournalStats.fromEntries(List<JournalEntry> entries) {
    var wins = 0, losses = 0;
    double grossWin = 0, grossLoss = 0, net = 0;
    double rrSum = 0;
    int rrCount = 0;
    for (final e in entries) {
      // Statistik "net" benar-benar memakai net P/L, bukan P/L kotor.
      final p = e.netPnl;
      net += p;
      if (p > 0) {
        wins++;
        grossWin += p;
      } else if (p < 0) {
        losses++;
        grossLoss += p.abs();
      }
      final rr = e.rr;
      if (rr != null) {
        rrSum += rr;
        rrCount++;
      }
    }
    final total = entries.length;
    return JournalStats(
      total: total,
      wins: wins,
      losses: losses,
      winRate: total > 0 ? wins / total * 100 : 0,
      netPnl: net,
      grossWin: grossWin,
      grossLoss: grossLoss,
      profitFactor: grossLoss > 0 ? grossWin / grossLoss : null,
      avgRR: rrCount > 0 ? rrSum / rrCount : null,
    );
  }
}

class PriceAlert {
  final String id;
  final String instrument;
  final String kondisi; // above / below
  final double value;
  final DateTime createdAt;
  final DateTime? triggeredAt;

  const PriceAlert({
    required this.id,
    required this.instrument,
    required this.kondisi,
    required this.value,
    required this.createdAt,
    this.triggeredAt,
  });

  bool get isTriggered => triggeredAt != null;

  PriceAlert copyWith({DateTime? triggeredAt}) => PriceAlert(
    id: id,
    instrument: instrument,
    kondisi: kondisi,
    value: value,
    createdAt: createdAt,
    triggeredAt: triggeredAt ?? this.triggeredAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'instrument': instrument,
    'kondisi': kondisi,
    'value': value,
    'createdAt': createdAt.toIso8601String(),
    'triggeredAt': triggeredAt?.toIso8601String(),
  };

  factory PriceAlert.fromJson(Map<String, dynamic> j) => PriceAlert(
    id: j['id'] as String,
    instrument: j['instrument'] as String,
    kondisi: j['kondisi'] as String,
    value: (j['value'] as num).toDouble(),
    createdAt: DateTime.parse(j['createdAt'] as String),
    triggeredAt: j['triggeredAt'] != null
        ? DateTime.tryParse(j['triggeredAt'] as String)
        : null,
  );
}

class AppSettings {
  final String baseUrl;
  final String defaultInterval;
  final String defaultMode;
  final String aiProvider; // gemini | groq | nim

  /// Saldo akun demo — satu-satunya acuan modal. Dipakai untuk sapaan hero
  /// card, donut analitik, dan prefill Kalkulator Risiko (dulu ada field
  /// `equity` terpisah, sekarang disatukan ke sini).
  final double demoBalance;
  final double riskPct;
  final bool disclaimerAccepted;

  /// Nama yang ditampilkan di sapaan header watchlist ("Selamat pagi, ...").
  /// Belum ada sistem akun, jadi ini diisi manual di Pengaturan.
  final String userName;

  const AppSettings({
    required this.baseUrl,
    required this.defaultInterval,
    required this.defaultMode,
    required this.aiProvider,
    required this.demoBalance,
    required this.riskPct,
    required this.disclaimerAccepted,
    this.userName = 'Trader',
  });

  AppSettings copyWith({
    String? baseUrl,
    String? defaultInterval,
    String? defaultMode,
    String? aiProvider,
    double? demoBalance,
    double? riskPct,
    bool? disclaimerAccepted,
    String? userName,
  }) => AppSettings(
    baseUrl: baseUrl ?? this.baseUrl,
    defaultInterval: defaultInterval ?? this.defaultInterval,
    defaultMode: defaultMode ?? this.defaultMode,
    aiProvider: aiProvider ?? this.aiProvider,
    demoBalance: demoBalance ?? this.demoBalance,
    riskPct: riskPct ?? this.riskPct,
    disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
    userName: userName ?? this.userName,
  );

  Map<String, dynamic> toJson() => {
    'baseUrl': baseUrl,
    'defaultInterval': defaultInterval,
    'defaultMode': defaultMode,
    'aiProvider': aiProvider,
    'demoBalance': demoBalance,
    'riskPct': riskPct,
    'disclaimerAccepted': disclaimerAccepted,
    'userName': userName,
  };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    baseUrl: j['baseUrl'] as String,
    defaultInterval: j['defaultInterval'] as String? ?? 'H1',
    defaultMode: j['defaultMode'] as String? ?? 'intraday',
    aiProvider: j['aiProvider'] as String? ?? 'gemini',
    // `equity` lama diabaikan: sekarang modal acuan = saldo demo.
    demoBalance: (j['demoBalance'] as num?)?.toDouble() ??
        AppConfig.demoBalanceSeed,
    riskPct: (j['riskPct'] as num?)?.toDouble() ?? 1,
    disclaimerAccepted: j['disclaimerAccepted'] as bool? ?? false,
    userName: (j['userName'] as String?)?.trim().isNotEmpty == true
        ? (j['userName'] as String).trim()
        : 'Trader',
  );

  factory AppSettings.defaults(String baseUrl) => AppSettings(
    baseUrl: baseUrl,
    defaultInterval: 'H1',
    defaultMode: 'intraday',
    aiProvider: 'gemini',
    demoBalance: AppConfig.demoBalanceSeed,
    riskPct: 1,
    disclaimerAccepted: false,
  );
}
