import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Chart TradingView (Advanced Chart widget) lewat WebView.
/// Hanya berjalan di Android/iOS.
class TradingViewWebView extends StatefulWidget {
  final String symbol; // contoh: OANDA:XAUUSD
  final String interval; // M5, M15, H1, H4, D1

  const TradingViewWebView({
    super.key,
    required this.symbol,
    required this.interval,
  });

  @override
  State<TradingViewWebView> createState() => _TradingViewWebViewState();
}

class _TradingViewWebViewState extends State<TradingViewWebView> {
  WebViewController? _controller;
  String _loadedKey = '';

  @override
  void initState() {
    super.initState();
    _configure();
  }

  @override
  void didUpdateWidget(covariant TradingViewWebView old) {
    super.didUpdateWidget(old);
    if (old.symbol != widget.symbol || old.interval != widget.interval) {
      _configure();
    }
  }

  void _configure() {
    final key = '${widget.symbol}|${widget.interval}';
    if (key == _loadedKey) return;
    _loadedKey = key;

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..loadHtmlString(_html(widget.symbol, widget.interval));
    _controller = controller;
    if (mounted) setState(() {});
  }

  static String _tvInterval(String interval) {
    switch (interval) {
      case 'M5':
        return '5';
      case 'M15':
        return '15';
      case 'H1':
        return '60';
      case 'H4':
        return '240';
      case 'D1':
        return 'D';
      default:
        return '60';
    }
  }

  static String _html(String symbol, String interval) {
    final config = jsonEncode({
      'autosize': true,
      'symbol': symbol,
      'interval': _tvInterval(interval),
      'timezone': 'Etc/UTC',
      'theme': 'dark',
      'style': '1',
      'locale': 'id',
      'allow_symbol_change': false,
      'hide_top_toolbar': false,
      'hide_legend': false,
      'save_image': false,
      'calendar': false,
      'support_host': 'https://www.tradingview.com',
    });
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    html, body, .tradingview-widget-container__widget { margin: 0; padding: 0; height: 100%; width: 100%; background: #131722; }
  </style>
</head>
<body>
  <div class="tradingview-widget-container" style="height:100%;width:100%">
    <div class="tradingview-widget-container__widget" style="height:100%;width:100%"></div>
    <script src="https://s3.tradingview.com/external-embedding/embed-widget-advanced-chart.js" async>$config</script>
  </div>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return const Center(child: CircularProgressIndicator());
    return WebViewWidget(controller: controller);
  }
}
