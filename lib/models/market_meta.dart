// Model kalender ekonomi

class CalendarEvent {
  final String title;
  final String country;
  final DateTime date;
  final String impact; // High / Medium / Low / Holiday
  final String? forecast;
  final String? previous;
  final String? actual;
  final List<String> instruments;

  const CalendarEvent({
    required this.title,
    required this.country,
    required this.date,
    required this.impact,
    this.forecast,
    this.previous,
    this.actual,
    this.instruments = const [],
  });

  factory CalendarEvent.fromJson(Map<String, dynamic> j) => CalendarEvent(
        title: j['title'] as String? ?? '-',
        country: j['country'] as String? ?? '-',
        date: DateTime.parse(j['date'] as String),
        impact: j['impact'] as String? ?? 'Low',
        forecast: j['forecast'] as String?,
        previous: j['previous'] as String?,
        actual: j['actual'] as String?,
        instruments: (j['instruments'] as List?)
                ?.map((e) => e.toString())
                .toList(growable: false) ??
            const [],
      );

  bool get isHigh => impact == 'High';
  bool get isPast => date.isBefore(DateTime.now());
}

