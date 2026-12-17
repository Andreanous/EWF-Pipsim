import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../core/formatters.dart';
import '../models/market_meta.dart';
import '../providers/providers.dart';
import '../widgets/calendar_popup.dart';
import '../widgets/date_strip.dart';
import '../widgets/gradient_backdrop.dart';

/// Kalender ekonomi: event terdekat, filter impact & negara,
/// peringatan rilis berita besar.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  String _impact = '';
  String _countries = 'USD,JPY,HKD,CNY';

  /// Personalisasi: default hanya event yang relevan dengan market favorit.
  bool _onlyFavorites = true;

  DateTime _selectedDate = DateTime.now();
  DateTime _previousDate = DateTime.now();

  static const _countryOptions = {
    'USD,JPY,HKD,CNY': 'Relevan',
    'USD': 'USD',
    'JPY': 'JPY',
    'HKD,CNY': 'HK/CN',
    '': 'Semua',
  };

  @override
  Widget build(BuildContext context) {
    final query = CalendarQuery(
      days: 30,
      impact: _impact.isEmpty ? null : _impact,
      countries: _countries.isEmpty ? null : _countries,
    );
    final async = ref.watch(calendarProvider(query));
    final favorites = ref.watch(favoritesProvider);
    final theme = Theme.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        const GradientBackdrop(blobs: GradientBackdrop.calendar),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 8.0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat(
                                'MMMM yyyy',
                                'id_ID',
                              ).format(_selectedDate),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                            IconButton(
                              onPressed: () => showModalBottomSheet(
                                context: context,
                                builder: (_) => CalendarPopup(
                                  initialStartDate: _selectedDate,
                                  onApplyClick: (start, end) => setState(() {
                                    _previousDate = _selectedDate;
                                    _selectedDate = start;
                                  }),
                                ),
                              ),
                              icon: const Icon(Icons.calendar_month),
                            ),
                          ],
                        ),
                      ),
                      DateStrip(
                        selectedDate: _selectedDate,
                        onDateSelected: (d) => setState(() {
                          _previousDate = _selectedDate;
                          _selectedDate = d;
                        }),
                      ),
                    ],
                  ),
                ),
                // Personalisasi: event disaring sesuai market favorit pengguna.
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                  child: Row(
                    children: [
                      FilterChip(
                        selected: _onlyFavorites,
                        onSelected: (v) => setState(() => _onlyFavorites = v),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: _onlyFavorites
                              ? BrandColors.orange
                              : AppColors.muted,
                        ),
                        label: const Text('Favorit'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          favorites.isEmpty
                              ? 'Belum ada favorit — menampilkan semua event'
                              : _onlyFavorites
                              ? 'Event untuk ${favorites.map(AppConfig.labelOf).join(', ')}'
                              : 'Semua event',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SegmentedButton<String>(
                            showSelectedIcon: false,
                            style: SegmentedButton.styleFrom(
                              selectedBackgroundColor: BrandColors.orange,
                              selectedForegroundColor: Colors.white,
                            ),
                            segments: const [
                              ButtonSegment(
                                value: 'High',
                                label: FittedBox(child: Text('High')),
                              ),
                              ButtonSegment(
                                value: 'Medium',
                                label: FittedBox(child: Text('Med')),
                              ),
                              ButtonSegment(
                                value: '',
                                label: FittedBox(child: Text('Semua')),
                              ),
                            ],
                            selected: {_impact},
                            onSelectionChanged: (s) =>
                                setState(() => _impact = s.first),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: DropdownButton<String>(
                          value: _countryOptions.containsKey(_countries)
                              ? _countries
                              : '',
                          underline: const SizedBox.shrink(),
                          items: [
                            for (final e in _countryOptions.entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(
                                  e.value,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _countries = v ?? ''),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: async.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('$e')),
                    data: (result) =>
                        _buildList(theme, result.events, favorites),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(
    ThemeData theme,
    List<CalendarEvent> events,
    List<String> favorites,
  ) {
    // Mata uang yang relevan dengan favorit (mis. XAUUSD -> USD).
    final favCurrencies = AppConfig.currenciesFor(favorites);
    final useFavFilter = _onlyFavorites && favCurrencies.isNotEmpty;

    // Filter events by selected day (+ favorit bila aktif).
    // Backend mengirim ISO UTC, jadi bandingkan setelah dikonversi ke waktu
    // lokal — kalau tidak, event dini hari (00:00–06:59 WIB) jatuh ke tanggal
    // sebelumnya karena tanggal UTC-nya masih hari kemarin.
    final filtered = events.where((e) {
      final local = e.date.toLocal();
      final sameDay =
          local.year == _selectedDate.year &&
          local.month == _selectedDate.month &&
          local.day == _selectedDate.day;
      if (!sameDay) return false;
      if (!useFavFilter) return true;
      // `country` dari backend berisi kode mata uang (USD/JPY/HKD/...).
      if (favCurrencies.contains(e.country)) return true;
      // Jaga-jaga bila suatu saat backend mengirim id instrumen langsung.
      return e.instruments.any(favorites.contains);
    }).toList();

    // Arah transisi
    final forward = _selectedDate.isAfter(_previousDate);

    // Urutan: event yang belum lewat naik dari jam terdekat, lalu yang sudah
    // lewat ditaruh paling bawah (terbaru dulu) dan ditampilkan pudar.
    // Fade berlaku untuk tanggal mana pun; pengurutan "lewat di bawah" hanya
    // saat hari ini, karena di tanggal lampau semua event memang sudah lewat
    // sehingga urutan kronologis lebih masuk akal.
    final now = DateTime.now();
    final isToday =
        _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
    int impactRank(String impact) => switch (impact) {
      'High' => 0,
      'Medium' => 1,
      _ => 2,
    };
    final items =
        [for (final e in filtered) (event: e, past: e.date.isBefore(now))]
          ..sort((a, b) {
            if (isToday && a.past != b.past) return a.past ? 1 : -1;
            final byTime = a.event.date.compareTo(b.event.date);
            if (byTime != 0) return isToday && a.past ? -byTime : byTime;
            return impactRank(
              a.event.impact,
            ).compareTo(impactRank(b.event.impact));
          });

    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        transitionBuilder: (Widget child, Animation<double> animation) {
          final incoming =
              child.key == ValueKey(_selectedDate.toIso8601String());

          final slideIn = Tween<Offset>(
            begin: Offset(forward ? 1.0 : -1.0, 0.0),
            end: Offset.zero,
          );
          final slideOut = Tween<Offset>(
            begin: Offset(forward ? -1.0 : 1.0, 0.0),
            end: Offset.zero,
          );

          return SlideTransition(
            position: (incoming ? slideIn : slideOut).animate(animation),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: Container(
          key: ValueKey(_selectedDate.toIso8601String()),
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    useFavFilter
                        ? 'Tidak ada event favorit untuk tanggal ini'
                        : 'Tidak ada event untuk tanggal ini',
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  itemCount: items.length,
                  itemBuilder: (_, i) => Opacity(
                    opacity: items[i].past ? 0.4 : 1,
                    child: EventTile(event: items[i].event),
                  ),
                ),
        ),
      ),
    );
  }
}

class EventTile extends StatelessWidget {
  final CalendarEvent event;
  const EventTile({super.key, required this.event});

  Color get _impactColor => switch (event.impact) {
    'High' => AppColors.down,
    'Medium' => BrandColors.orange,
    _ => AppColors.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: _impactColor, width: 4)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _impactColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  Fmt.flag(event.country),
                  style: const TextStyle(fontSize: 20),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (event.instruments.isNotEmpty)
                      Text(
                        'Market: ${event.instruments.map((e) => e.toUpperCase()).join(' · ')}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (event.forecast != null &&
                            event.forecast!.isNotEmpty)
                          'Fc: ${event.forecast}',
                        if (event.actual != null && event.actual!.isNotEmpty)
                          'Akt: ${event.actual}',
                      ].join(' • '),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.timeLocal(event.date),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    event.impact.toUpperCase(),
                    style: TextStyle(
                      color: _impactColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
