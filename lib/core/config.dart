/// Konfigurasi dasar aplikasi
class AppConfig {
  /// URL backend (hosting Render). Berlaku untuk web, emulator, dan HP fisik —
  /// tidak lagi pakai localhost / 10.0.2.2. Socket.IO otomatis membuang '/api'.
  static const defaultBaseUrl = 'https://demotrade-backend.onrender.com/api';

  /// App key publik untuk menyaring bot di backend. Bukan rahasia — ikut
  /// terpasang di APK/web, jadi jangan dipakai sebagai auth pengguna.
  static const appKey = 'jospips-app-v1';

  /// Build internal (QA) — tanpa masa uji, untuk karyawan yang mengecek
  /// aplikasi secara berkala. Hanya aktif bila dibangun dengan
  /// `--dart-define=INTERNAL=true`; APK publik yang dibangun tanpa flag itu
  /// bernilai `false` dan tidak punya jalur pembuka kunci apa pun.
  static const bool internalBuild = bool.fromEnvironment('INTERNAL');

  /// Interval refresh harga otomatis (live view)
  static const refreshInterval = Duration(seconds: 1);

  /// Saldo awal akun demo pada instalasi pertama (USD).
  /// Setelah itu saldo berjalan mengikuti P/L dan biaya transaksi.
  static const demoBalanceSeed = 50000.0;

  /// Kontak perpanjangan masa uji. Nomor dalam format internasional tanpa
  /// "+" (mis. 628123456789). Selama masih kosong, tombol WhatsApp di layar
  /// "Masa uji berakhir" disembunyikan dan hanya ID perangkat yang ditampilkan.
  static const trialContactWa = '6285707210207';
  static const trialContactName = 'Tim EquityWorld Futures';

  /// Teks pesan WhatsApp yang otomatis terisi saat calon nasabah menghubungi.
  static const trialContactMessage =
      'Halo, masa uji aplikasi PipSim di perangkat saya sudah berakhir. '
      'Saya ingin memperpanjang akses. ID perangkat: ';

  /// Demo trading: ukuran posisi DIKUNCI 1.00 lot (tidak ada pilihan lot),
  /// tapi posisi boleh ditumpuk — tiap order jadi posisi baru 1 lot.
  static const demoLot = 1.0;
  static const demoLotText = '1.00';

  /// Spread demo dalam satuan harga TOTAL (jarak bid-ask), bukan per sisi.
  /// XAUUSD memakai Spesifikasi Kontrak BBJ: `USD 0.40 / Troy Ounce / Side`
  /// untuk XUL10, jadi total dua sisi = 0.80.
  /// Instrumen lain mengikuti harga live yang teramati di demo e-trade EW
  /// Futures (file spreadsheet hanya contoh awal / batas minimum):
  ///   HKK50 22772/22788     -> 16
  ///   JPK50 60535/60575     -> 40
  ///   BCO10 91.66/91.86     -> 0.20
  ///   Forex GU/EU/AU/UC     -> 0.0008 ; USDJPY -> 0.08
  /// US30, NAS100, US500 tidak ada di platform -> angka sementara.
  static const demoSpread = {
    'xauusd': 0.80,
    'bco10': 0.20,
    'jpn225': 40.0,
    'hk50': 16.0,
    'us30': 2.0,
    'nas100': 1.5,
    'us500': 0.5,
    'gbpusd': 0.0008,
    'eurusd': 0.0008,
    'audusd': 0.0008,
    'usdchf': 0.0008,
    'usdjpy': 0.08,
  };

  static double spreadOf(String instrumentId) =>
      demoSpread[instrumentId.toLowerCase()] ?? 0.0;

  /// Ukuran 1 pip/poin dalam SATUAN HARGA mentah. Dipakai untuk mengubah
  /// selisih harga (mis. 0.0008 pada GBP/USD) jadi jumlah pip sebelum dikali
  /// [defaultPointValue] / `pointValuePerLot` (yang berarti $ per pip).
  ///
  /// - XAU & indeks: `pointValuePerLot` = $ per 1.0 harga -> 1.0 
  /// - Forex non-JPY: $ per pip 0.0001 -> 0.0001
  /// - USDJPY: $ per pip 0.01 -> 0.01
  static double pointSizeOf(String instrumentId) {
    final id = instrumentId.toLowerCase();
    if (id == 'usdjpy' || id == 'bco10') return 0.01;
    if (id == 'gbpusd' ||
        id == 'eurusd' ||
        id == 'audusd' ||
        id == 'usdchf') {
      return 0.0001;
    }
    return 1.0;
  }

  /// Nilai USD per point/pip untuk instrumen yang kuotasinya bukan USD.
  ///
  /// Spesifikasi BBJ:
  /// - UJ1010: 1 pip (0.01) = JPY 1.000 -> USD = 1000 / harga USDJPY
  /// - UC1010: 1 pip (0.0001) = CHF 10 -> USD = 10 / harga USDCHF
  ///
  /// Instrumen lain memakai [fallback] apa adanya.
  /// Kurs acuan hanya dipakai saat harga belum tersedia, supaya kalkulator
  /// risiko tidak memakai $10/pip untuk JPY yang sebenarnya ~$6,25/pip.
  static const referenceUsdjpy = 160.0;
  static const referenceUsdchf = 0.84;

  static double pointValueUsd(
    String instrumentId,
    double price,
    double fallback,
  ) {
    final id = instrumentId.toLowerCase();
    if (id == 'usdjpy') {
      return 1000.0 / (price > 0 ? price : referenceUsdjpy);
    }
    if (id == 'usdchf') {
      return 10.0 / (price > 0 ? price : referenceUsdchf);
    }
    if (price <= 0) return fallback;
    return fallback;
  }

  static const disclaimer =
      'DISCLAIMER: Sinyal (termasuk sinyal AI) bukan nasihat keuangan. '
      'Analisis bisa salah — jangan jadikan satu-satunya dasar entry. '
      'Selalu gunakan manajemen risiko Anda sendiri.';

  static const instruments = [
    'xauusd',
    'bco10',
    'jpn225',
    'hk50',
    'us30',
    'nas100',
    'us500',
    'gbpusd',
    'eurusd',
    'audusd',
    'usdchf',
    'usdjpy',
  ];

  /// Navigasi watchlist: kiri = Favorit (personal), kanan = Semua market.
  static const watchlistFavorites = 'favorites';
  static const watchlistAll = 'all';
  static const watchlistLabels = {
    watchlistFavorites: 'Favorit',
    watchlistAll: 'Semua',
  };

  /// Favorit bawaan saat pertama install. XAUUSD dan BCO10 yang otomatis
  /// di-like (BCO10 mengikuti pasar yang tersedia di demo e-trade EW).
  /// Pengguna tetap bebas like/unlike market lain dari tab "Semua".
  static const favoriteSeed = ['xauusd', 'bco10'];

  /// Instrumen yang bisa muncul di berita (mengikuti pemetaan backend
  /// `INSTRUMENT_ORDER` di `src/services/news.js`).
  static const newsInstruments = [
    'xauusd',
    'bco10',
    'jpn225',
    'hk50',
    'us30',
    'nas100',
    'us500',
  ];

  /// Mata uang yang mempengaruhi tiap instrumen — dipakai Kalender untuk
  /// memfilter event sesuai favorit. Sinkron dengan `CURRENCY_BY_INSTRUMENT`
  /// di `analisis_market_api/src/services/calendar.js`.
  static const calendarCurrencies = {
    'xauusd': ['USD'],
    'bco10': ['USD'],
    'jpn225': ['JPY', 'USD'],
    'hk50': ['HKD', 'CNY', 'USD'],
    'us30': ['USD'],
    'nas100': ['USD'],
    'us500': ['USD'],
    'gbpusd': ['GBP', 'USD'],
    'eurusd': ['EUR', 'USD'],
    'audusd': ['AUD', 'USD'],
    'usdchf': ['CHF', 'USD'],
    'usdjpy': ['JPY', 'USD'],
  };

  /// Gabungan mata uang relevan dari sekumpulan instrumen favorit.
  static Set<String> currenciesFor(Iterable<String> instrumentIds) {
    final out = <String>{};
    for (final id in instrumentIds) {
      out.addAll(calendarCurrencies[id.toLowerCase()] ?? const <String>[]);
    }
    return out;
  }

  static String labelOf(String instrumentId) =>
      instrumentLabels[instrumentId.toLowerCase()] ??
      instrumentId.toUpperCase();

  /// Label tampilan tiap instrumen (dropdown Risiko/Jurnal/Alert)
  static const instrumentLabels = {
    'xauusd': 'XAUUSD',
    'bco10': 'BCO10',
    'jpn225': 'JPN225',
    'hk50': 'HK50',
    'us30': 'US30',
    'nas100': 'NAS100',
    'us500': 'US500',
    'gbpusd': 'GBP/USD',
    'eurusd': 'EUR/USD',
    'audusd': 'AUD/USD',
    'usdchf': 'USD/CHF',
    'usdjpy': 'USD/JPY',
  };

  static const instrumentLogos = {
    'xauusd': 'assets/logos/xau.png',
    'bco10': 'assets/logos/bco10.png',
    'jpn225': 'assets/logos/nikkei.png',
    'hk50': 'assets/logos/hanseng.png',
    'us30': 'assets/logos/dowjones.jpeg',
    'nas100': 'assets/logos/nasdaq.jpeg',
    'us500': 'assets/logos/snp500.png',
    'gbpusd': 'assets/logos/gbpusd.png',
    'eurusd': 'assets/logos/eurusd.png',
    'audusd': 'assets/logos/audusd.png',
    'usdchf': 'assets/logos/usdchf.svg',
    'usdjpy': 'assets/logos/usdjpy.png',
  };

  static const topicLabels = {
    'inflasi': 'Inflasi',
    'suku_bunga': 'Suku Bunga',
    'tenaga_kerja': 'Tenaga Kerja',
    'pertumbuhan': 'Pertumbuhan',
    'emas': 'Emas',
    'minyak': 'Minyak',
    'energi': 'Energi',
    'komoditas': 'Komoditas',
    'dolar': 'Dolar',
    'saham_as': 'Saham AS',
    'jepang': 'Jepang',
    'hong_kong': 'Hong Kong',
    'china': 'China',
    'kripto': 'Kripto',
    'perang_dagang': 'Perang Dagang',
  };

  /// Nilai per point per lot (USD). Sumber: Spesifikasi Kontrak BBJ,
  /// kolom "Contract Size" untuk indeks ditulis dalam USD/Point.
  static const defaultPointValue = {
    'xauusd': 100.0, // XUL10: 100 Troy Ounce; $1 = $100
    // BCO10: terverifikasi dari statement demo EW (1 lot, gerak 0,14 =
    // P/L $140) -> 1,00 harga = $1.000, jadi 0,01 = $10.
    'bco10': 10.0,
    'jpn225': 5.0, // JPK50: 5 USD / Point
    'hk50': 5.0, // HKK50: 5 USD / Point
    // US30/NAS100/US500: instrumen TAMBAHAN. Tidak ada di e-trade demo dan
    // tidak ada di Spesifikasi Kontrak BBJ, jadi nilainya indikatif saja.
    // User memutuskan (6 Des 2026) tiga instrumen ini TIDAK perlu akurat —
    // jangan buang waktu reverse-engineering angkanya lagi.
    'us30': 1.0,
    'nas100': 1.0,
    'us500': 1.0,
    'gbpusd': 10.0, // GU1010: 100.000 GBP; 1 pip (0.0001) = $10
    'eurusd': 10.0, // EU1010: 100.000 EUR; 1 pip (0.0001) = $10
    'audusd': 10.0, // AU1010: 100.000 AUD; 1 pip (0.0001) = $10
    // UC1010: CHF 10 per 0.0001 -> $10/0.84 ~ $11,90 pada kurs acuan.
    'usdchf': 11.90,
    // UJ1010: JPY 1.000 per 0.01 -> $1000/160 = $6,25 pada kurs acuan.
    'usdjpy': 6.25,
  };

  /// Kode kontrak BBJ per instrumen (untuk referensi biaya & margin).
  static const bbjCode = {
    'xauusd': 'XUL10 BBJ',
    'bco10': 'BCO10 BBJ',
    'jpn225': 'JPK50 BBJ',
    'hk50': 'HKK50 BBJ',
    'us30': '-',
    'nas100': '-',
    'us500': '-',
    'gbpusd': 'GU1010 BBJ',
    'eurusd': 'EU1010 BBJ',
    'audusd': 'AU1010 BBJ',
    'usdchf': 'UC1010 BBJ',
    'usdjpy': 'UJ1010 BBJ',
  };

  /// Biaya & margin per lot. Default mengikuti Spesifikasi Kontrak BBJ.
  ///
  /// Angka di bawah direkonstruksi langsung dari e-trade demo
  /// (`/etrade/accountsummary`, field `dtm`/`ntm`) pada 2026-12-04 dengan
  /// menambah/mengurangi satu lot per instrumen lalu membaca selisihnya.
  ///
  /// Model e-trade yang terverifikasi:
  ///
  ///   margin = |net lot| x rate + locking lot x USD 300
  ///
  /// `net` = selisih BUY dan SELL pada instrumen yang sama, `locking` = sisi
  /// yang saling menutup. Contoh terukur (JPK50 BUY 10 / SELL 15):
  /// net 5, locking 10 -> 5 x 1.000 + 10 x 300 = 8.000 (harian),
  /// 5 x 2.000 + 10 x 300 = 13.000 (overnight). Cocok dengan dtm/ntm.
  static const bbjMarginDay = 1000.0; // Initial Margin Day Trade
  static const bbjMarginOvernight = 2000.0; // Initial Margin Overnight
  static const bbjMarginDayById = {
    'hk50': 1000.0, // HKK50: terukur 4 Des (dulu diasumsikan 500)
    'jpn225': 1000.0, // JPK50: terukur 4 Des (angka 300 adalah tarif locking)
    'bco10': 1000.0,
    'audusd': 1000.0,
    'eurusd': 1000.0,
    'gbpusd': 1000.0,
    'usdchf': 1000.0,
    'usdjpy': 1000.0,
  };
  static const bbjMarginOvernightById = {
    'xauusd': 3000.0, // XUL10: 3x lipat margin harian
    'hk50': 2000.0, // HKK50: terukur 4 Des
    'jpn225': 2000.0, // JPK50: terukur 4 Des
    'bco10': 2000.0,
    'audusd': 2000.0,
    'eurusd': 2000.0,
    'gbpusd': 2000.0,
    'usdchf': 2000.0,
    'usdjpy': 2000.0,
  };

  /// Margin per lot untuk sisi yang saling menutup (hedged/locking).
  ///
  /// Terukur sama untuk harian maupun overnight, dan **sama di semua kelas
  /// instrumen**: gold (XUL10), forex (AU1010), energi (BCO10), serta indeks
  /// (JPK50 & HKK50). Semuanya menghasilkan selisih yang persis:
  /// +1 lot locking = -rate + 300 pada dtm, dan -rateOvernight + 300 pada ntm.
  static const bbjMarginLocking = 300.0;

  static double marginDayOf(String id) =>
      bbjMarginDayById[id.toLowerCase()] ?? bbjMarginDay;
  static double marginOvernightOf(String id) =>
      bbjMarginOvernightById[id.toLowerCase()] ?? bbjMarginOvernight;
  static const bbjMaintenancePct = 0.70; // Maintenance = 70% initial margin
  static const bbjAutoLiquidationPct = 0.30; // Auto liquidation = 30% initial
  static const bbjFacilityFeePerSide = 15.0; // USD / lot / side
  static const bbjVatPct = 0.11; // 11% dari facility fee

  /// Biaya satu sisi (entry atau exit) = facility fee + VAT, sudah dipotong
  /// dari demoBalance saat posisi dibuka / ditutup mengikuti e-trade.
  static double bbjSideCost(double lot) =>
      bbjFacilityFeePerSide * lot * (1 + bbjVatPct);

  static String bbjCodeOf(String instrumentId) =>
      bbjCode[instrumentId.toLowerCase()] ?? '-';

  /// Rollover facility per lot per malam (USD, BELUM termasuk VAT 11%).
  /// Sumber: Daily Statement EW Futures 2026/12/01, kolom Storage.
  /// Angka di statement sudah termasuk VAT, jadi dibagi 1,11:
  ///   5.55 -> 5.00, 2.22 -> 2.00, 3.33 -> 3.00.
  /// Terukur: semua BUY; SELL terukur di HKK50 = 3.00, sama dengan BUY.
  /// User memutuskan sisi SELL dan BUY dianggap sama untuk semua kontrak,
  /// jadi tidak diambil posisi uji tambahan.
  ///
  /// Catatan tabel broker (6 Des 2026): ada tabel rollover "hasil generate AI"
  /// yang terbaca 2/3 (HKK50, JPK50) dan 1/5 (XUL10). Angka itu **artefak
  /// salah baca kolom**, bukan data broker — bertentangan dengan pengukuran
  /// (HKK50 3/3, JPK50 2/2) dan user mengonfirmasi forex & XUL10 memang 5/5.
  /// Jangan pakai tabel itu sebagai sumber.
  ///
  /// US30/NAS100/US500 hanya instrumen tambahan — angkanya indikatif dan
  /// sengaja tidak dikejar akurasinya (keputusan user, 6 Des 2026).
  static const bbjRolloverSell = {
    'xauusd': 5.0, // disamakan dengan BUY
    'bco10': 5.0,
    'jpn225': 2.0,
    'hk50': 3.0, // terukur: 3.33 termasuk VAT
    'us30': 5.0,
    'nas100': 5.0,
    'us500': 5.0,
    'gbpusd': 5.0,
    'eurusd': 5.0,
    'audusd': 5.0,
    'usdchf': 5.0,
    'usdjpy': 5.0,
  };
  static const bbjRolloverBuy = {
    'xauusd': 5.0, // terukur: 5.55 termasuk VAT
    'bco10': 5.0, // terukur: 5.55 termasuk VAT
    'jpn225': 2.0, // terukur: 2.22 termasuk VAT
    'hk50': 3.0, // terukur: 3.33 termasuk VAT
    'us30': 5.0,
    'nas100': 5.0,
    'us500': 5.0,
    'gbpusd': 5.0,
    'eurusd': 5.0,
    'audusd': 5.0,
    'usdchf': 5.0,
    'usdjpy': 5.0,
  };
}
