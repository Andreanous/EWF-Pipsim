import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/config.dart';
import '../widgets/common.dart';
import '../models/news_item.dart';
import '../providers/providers.dart';

/// Detail berita: teks lengkap artikel dari backend (scrape Guardian),
/// fallback ke ringkasan RSS bila gagal. Tombol buka artikel di browser.
class NewsDetailScreen extends ConsumerStatefulWidget {
  final NewsItem item;
  const NewsDetailScreen({super.key, required this.item});

  @override
  ConsumerState<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends ConsumerState<NewsDetailScreen> {
  List<String>? _body;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final paras = await ref.read(apiProvider).fetchArticleBody(widget.item.url);
      if (mounted) setState(() { _body = paras; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _open() async {
    final uri = Uri.tryParse(widget.item.url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak bisa membuka link artikel')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final paras = _body;

    return Scaffold(
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.zero,
            children: [
              if (item.image != null)
                Stack(
                  children: [
                    Image.network(item.image!, height: 320, width: double.infinity, fit: BoxFit.cover),
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, const Color.fromARGB(255, 24, 115, 69).withValues(alpha: 0.1), const Color.fromARGB(255, 16, 77, 47)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              Transform.translate(
                offset: const Offset(0, -32),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
// Kategori & Sektor yang terdampak
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...[
                          for (final t in item.topics) (label: AppConfig.topicLabels[t] ?? t, color: BrandColors.orangeDark),
                          for (final i in item.instruments) (label: AppConfig.instrumentLabels[i] ?? i.toUpperCase(), color: AppColors.muted),
                        ].take(2).map((e) => TintedPill(text: e.label, color: e.color, fontSize: 11)),
                        if (item.topics.length + item.instruments.length > 2)
                          TintedPill(
                            text: '+${item.topics.length + item.instruments.length - 2}',
                            color: AppColors.muted,
                            fontSize: 11,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(item.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 20),
                      if (_loading)
                        const Center(child: CircularProgressIndicator())
                      else if (paras != null && paras.isNotEmpty) ...[
                        for (final p in paras) ...[
                          Text(p, style: theme.textTheme.bodyMedium?.copyWith(height: 1.6, fontSize: 15)),
                          const SizedBox(height: 16),
                        ],
                      ] else ...[
                        Text(item.abstract, style: theme.textTheme.bodyMedium?.copyWith(height: 1.6)),
                      ],
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _open,
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Buka artikel lengkap'),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            top: 40, left: 16,
            child: CircleAvatar(
              backgroundColor: Colors.black.withValues(alpha: 0.3),
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

}
