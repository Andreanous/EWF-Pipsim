/// Headline berita dari endpoint /news (RSS The Guardian via backend).
class NewsItem {
  final String title;
  final String abstract;
  final String url;
  final String section;
  final DateTime? publishedAt;
  final String? image;
  final List<String> topics;
  final List<String> instruments;

  const NewsItem({
    required this.title,
    required this.abstract,
    required this.url,
    required this.section,
    this.publishedAt,
    this.image,
    this.topics = const [],
    this.instruments = const [],
  });

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        title: j['title'] as String? ?? '-',
        abstract: j['abstract'] as String? ?? '',
        url: j['url'] as String? ?? '',
        section: j['section'] as String? ?? '',
        publishedAt: j['publishedAt'] == null
            ? null
            : DateTime.tryParse(j['publishedAt'] as String),
        image: j['image'] as String?,
        topics: (j['topics'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        instruments: (j['instruments'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}
