# analisis_market (Flutter)

Aplikasi analisis entry **XAUUSD, JPN225 & HK50**: harga live, chart,
indikator teknikal, sinyal entry (BUY/SELL/WAIT + SL/TP), analisis AI (Gemini),
kalkulator risiko/lot, kalender ekonomi, sesi trading, alert harga, dan jurnal trading.

Backend terpisah: lihat folder **`analisis_market_api`**.

## Menjalankan

```bash
# 1. Nyalakan backend dulu (folder analisis_market_api)
npm start

# 2. Jalankan aplikasi
cd analisis_market
flutter pub get
flutter run -d chrome        # web (chart memakai chart native)
flutter run -d windows       # desktop (chart native)
flutter run -d android       # HP/emulator (chart TradingView WebView aktif)
```

Penting: atur **URL backend** di menu **Atur**:
- Emulator Android: `http://10.0.2.2:5080/api`
- HP fisika: `http://<IP-LAN-KOMPUTER>:5080/api` (mis. `http://192.168.1.10:5080/api`)
- Web/desktop di komputer yang sama: `http://localhost:5080/api`

> Catatan Windows: fitur plugin Flutter (WebView) membutuhkan **Developer Mode** aktif.

## Fitur

| Layar | Isi |
|---|---|
| Watchlist | Harga live 3 instrumen, % perubahan, status buka/tutup pasar, sesi aktif, refresh otomatis 30 dtk |
| Detail | Tab **Chart** (TradingView di Android/iOS; chart candlestick native di web/desktop) + tab **Sinyal** (sinyal entry + level SL/TP + alasan, analisis AI, indikator, pivot, peringatan berita) |
| Kalender | Event ekonomi (ForexFactory), filter High/Medium/impact & negara relevan (USD/JPY/HKD/CNY) |
| Sesi | Jam sesi Tokyo/HK/London/NY/Sydney + status pasar & sesi terbaik per instrumen |
| Risiko | Kalkulator lot: equity × risiko% ÷ (jarak SL × nilai per point per lot) |
| Jurnal | Catat entry/exit/lot/catatan; statistik win rate, avg RR, profit factor, net P/L |
| Atur | URL backend, timeframe & strategi default, mode gelap, default kalkulator, tes koneksi |
| Alert | Alert harga (naik ke / turun ke) — dipantau tiap 30 dtk, notifikasi in-app |

## Strategi sinyal

- **Scalping** (M5/M15): EMA 9/21/50, SL 1×ATR, RR 1:1.5
- **Intraday** (H1/H4): EMA 20/50/200, SL 1.5×ATR, RR 1:1.5
- **Swing** (H4/D1): EMA 50/100/200, SL 2×ATR, RR 1:2

Sinyal AI (Gemini) tampil sebagai pendamping terstruktur (kesimpulan, keyakinan,
faktor pendukung/risiko, rekomendasi) — bukan pengganti sinyal aturan.
Nonaktif otomatis bila API key belum diisi di backend.

## Struktur kode

```
lib/
  main.dart               # ProviderScope + tema (terang/gelap)
  core/                   # config & formatter
  models/                 # instrumen, analisis, kalender, sesi, jurnal, alert, settings
  services/               # api_service (REST), storage_service (shared_preferences)
  providers/              # Riverpod: instruments, analysis, calendar, sessions, journal, alerts, settings
  screens/                # watchlist, detail, kalender, sesi, risiko, jurnal, alert, pengaturan
  widgets/                # tradingview_webview, native_candle_chart, kartu analisis
```

## Disclaimer

Sinyal (termasuk AI) bukan nasihat keuangan. Data publik bisa tertunda/tidak
akurat dibanding broker. Selalu verifikasi & pakai manajemen risiko sendiri.

## Langkah berikutnya (ide)

- Push notification (Firebase Cloud Messaging) untuk alert & sinyal baru
- Multi-timeframe confluence (H4 searah H1) & screenshot chart → AI
- Ekspor/backup jurnal (CSV/JSON), riwayat akurasi sinyal
- Login (Firebase Auth) & sinkronisasi jurnal
