import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../models/news_item.dart';
import '../providers/providers.dart';
import '../widgets/common.dart';
import '../widgets/gradient_backdrop.dart';
import 'news_detail_screen.dart';

/// News: headline pasar dari endpoint /news (RSS The Guardian via backend).
class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key});

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends ConsumerState<NewsScreen> {
  /// Sentinel chip "Favorit" (bukan id instrumen).
  static const _favoritesKey = '__favorites__';

  String? _selectedInstrument;

  @override
  void initState() {
    super.initState();
    // Personalisasi: kalau pengguna punya favorit yang punya feed berita,
    // langsung tampilkan berita favorit sebagai default.
    final favs = ref.read(newsFavoritesProvider);
    _selectedInstrument = favs.isEmpty ? null : _favoritesKey;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(newsProvider);
    final newsFavorites = ref.watch(newsFavoritesProvider);
    final theme = Theme.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        const GradientBackdrop(blobs: GradientBackdrop.news),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('News'),
            backgroundColor: Colors.transparent,
          ),
          body: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$e', textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: () => ref.invalidate(newsProvider),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const Center(child: Text('Belum ada berita pasar'));
              }

              final favoriteItems = newsFavorites.isEmpty
                  ? const <NewsItem>[]
                  : items
                        .where((n) => n.instruments.any(newsFavorites.contains))
                        .toList();

              final filtered = switch (_selectedInstrument) {
                // Fallback ke semua berita kalau belum ada yang cocok, supaya
                // layar tidak kosong hanya karena feed belum menyebut favorit.
                _favoritesKey => favoriteItems.isEmpty ? items : favoriteItems,
                null => items,
                final id =>
                  items.where((n) => n.instruments.contains(id)).toList(),
              };

              // Headline ikut personalisasi.
              final highlights = (filtered.isEmpty ? items : filtered)
                  .take(3)
                  .toList();

              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(newsProvider),
                child: ListView(
                  padding: EdgeInsets.zero,
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 16),
                    _NewsCarousel(items: highlights),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Text(
                            'Filter Market',
                            style: theme.textTheme.titleSmall,
                          ),
                          const Spacer(),
                          if (_selectedInstrument == _favoritesKey)
                            Text(
                              newsFavorites.isEmpty
                                  ? 'Belum ada favorit — menampilkan semua'
                                  : newsFavorites
                                        .map(AppConfig.labelOf)
                                        .join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          _filterChip(
                            'Favorit',
                            _favoritesKey,
                            icon: Icons.star_rounded,
                          ),
                          _filterChip('Semua', null),
                          ...AppConfig.instrumentLabels.entries.map(
                            (e) => _filterChip(e.value, e.key),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'Belum ada berita untuk filter ini',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                    for (final n in filtered)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: _NewsTile(item: n),
                      ),
                    const SizedBox(height: 16),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, String? id, {IconData? icon}) {
    final selected = _selectedInstrument == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _selectedInstrument = id),
        child: TintedPill(
          text: label,
          icon: icon,
          color: selected
              ? BrandColors.greenDark
              : icon != null
              ? BrandColors.orange
              : AppColors.muted,
        ),
      ),
    );
  }
}

class _NewsCarousel extends StatefulWidget {
  final List<NewsItem> items;
  const _NewsCarousel({required this.items});

  @override
  State<_NewsCarousel> createState() => _NewsCarouselState();
}

class _NewsCarouselState extends State<_NewsCarousel> {
  int _curr = 0;
  late PageController _controller;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 0.98);
    _startTimer();
  }

  void _startTimer() {
    // onPanCancel dan onPanEnd bisa sama-sama terpicu; batalkan dulu supaya
    // tidak ada beberapa timer yang menggeser carousel bersamaan.
    _timer?.cancel();
    if (widget.items.isEmpty) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_controller.hasClients) {
        final next = (_curr + 1) % widget.items.length;
        _controller.animateToPage(
          next,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 180,
          child: GestureDetector(
            onPanDown: (_) => _timer?.cancel(),
            onPanCancel: () => _startTimer(),
            onPanEnd: (_) => _startTimer(),
            child: PageView.builder(
              controller: _controller,
              onPageChanged: (i) => setState(() => _curr = i),
              itemCount: widget.items.length,
              itemBuilder: (context, i) {
                final item = widget.items[i];
                return AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    double value = 1.0;
                    if (_controller.position.haveDimensions) {
                      value = _controller.page! - i;
                      value = (1 - (value.abs() * 0.2)).clamp(0.0, 1.0);
                    }
                    return Transform.scale(
                      scale: value,
                      child: Opacity(opacity: value, child: child),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => NewsDetailScreen(item: item),
                          ),
                        ),
                        child: Stack(
                          children: [
                            if (item.image != null)
                              CachedNetworkImage(
                                imageUrl: item.image!,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                errorWidget: (context, url, error) {
                                  debugPrint(
                                    'Carousel - Gagal memuat gambar: $url, error: $error',
                                  );
                                  return const Icon(Icons.broken_image);
                                },
                              ),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.8),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 12,
                              top: 12,
                              child: TintedPill(
                                text: item.section,
                                color: Colors.white,
                                fontSize: 10,
                                uppercase: true,
                              ),
                            ),
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 12,
                              child: Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            widget.items.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _curr == i ? 16 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _curr == i ? BrandColors.greenDark : AppColors.neutral,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NewsTile extends StatelessWidget {
  final NewsItem item;
  const _NewsTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => NewsDetailScreen(item: item))),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 102,
                  height: 98,
                  child: item.image == null
                      ? Container(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.newspaper,
                            color: theme.colorScheme.outline,
                          ),
                        )
                      : CachedNetworkImage(
                          imageUrl: item.image!,
                          fit: BoxFit.cover,
                          errorWidget: (context, url, error) {
                            debugPrint(
                              'Tile - Gagal memuat gambar: $url, error: $error',
                            );
                            return Container(
                              color: theme.colorScheme.surfaceContainerHighest,
                              child: Icon(
                                Icons.newspaper,
                                color: theme.colorScheme.outline,
                              ),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (item.section.isNotEmpty)
                          TintedPill(
                            text: item.section,
                            color: BrandColors.greenDark,
                            fontSize: 10,
                            uppercase: true,
                          ),
                        const Spacer(),
                        if (item.publishedAt != null)
                          Text(
                            DateFormat(
                              'dd MMM yyyy',
                            ).format(item.publishedAt!.toLocal()),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (item.topics.isNotEmpty ||
                        item.instruments.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...[
                                for (final t in item.topics)
                                  (
                                    label: AppConfig.topicLabels[t] ?? t,
                                    color: BrandColors.orangeDark,
                                  ),
                                for (final i in item.instruments)
                                  (
                                    label:
                                        AppConfig.instrumentLabels[i] ??
                                        i.toUpperCase(),
                                    color: AppColors.muted,
                                  ),
                              ]
                              .take(2)
                              .map(
                                (e) => TintedPill(
                                  text: e.label,
                                  color: e.color,
                                  fontSize: 10,
                                ),
                              ),
                          if (item.topics.length + item.instruments.length > 2)
                            TintedPill(
                              text:
                                  '+${item.topics.length + item.instruments.length - 2}',
                              color: AppColors.muted,
                              fontSize: 10,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
