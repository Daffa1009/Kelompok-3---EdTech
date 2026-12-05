import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Halaman WebView penuh untuk pembayaran Midtrans di Android/iOS.
Future<bool> openPaymentWebView(
  BuildContext context, {
  required String redirectUrl,
  required String finishUrl,
}) async {
  final finished = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) =>
          _PaymentWebViewScreen(redirectUrl: redirectUrl, finishUrl: finishUrl),
    ),
  );

  return finished ?? false;
}

class _PaymentWebViewScreen extends StatefulWidget {
  final String redirectUrl;
  final String finishUrl;

  const _PaymentWebViewScreen({
    required this.redirectUrl,
    required this.finishUrl,
  });

  @override
  State<_PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends State<_PaymentWebViewScreen> {
  late final WebViewController _controller;
  bool _finished = false;
  bool _openingDeeplink = false;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.background)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onNavigationRequest,
          onUrlChange: _onUrlChange,
          onWebResourceError: _onWebResourceError,
        ),
      )
      ..loadRequest(Uri.parse(widget.redirectUrl));
  }

  Future<NavigationDecision> _onNavigationRequest(
    NavigationRequest request,
  ) async {
    final uri = Uri.tryParse(request.url);
    if (uri == null) {
      return NavigationDecision.navigate;
    }

    if (_isDeeplink(uri)) {
      await _openDeeplink(uri);
      return NavigationDecision.prevent;
    }

    if (_isFinishUrl(uri)) {
      _finish();
      return NavigationDecision.prevent;
    }

    return NavigationDecision.navigate;
  }

  void _onUrlChange(UrlChange change) {
    final rawUrl = change.url;
    if (rawUrl == null || rawUrl.isEmpty) {
      return;
    }

    final uri = Uri.tryParse(rawUrl);
    if (uri != null && _isFinishUrl(uri)) {
      _finish();
    }
  }

  void _onWebResourceError(WebResourceError error) {
    if (error.isForMainFrame != true || !mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Gagal memuat halaman pembayaran. ${error.description}'),
      ),
    );
  }

  bool _isDeeplink(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme.isEmpty) {
      return false;
    }

    return scheme != 'http' &&
        scheme != 'https' &&
        scheme != 'about' &&
        scheme != 'data' &&
        scheme != 'javascript' &&
        scheme != 'blob' &&
        scheme != 'file';
  }

  bool _isFinishUrl(Uri uri) {
    final finish = Uri.tryParse(widget.finishUrl);
    if (finish != null &&
        uri.host.isNotEmpty &&
        uri.host == finish.host &&
        uri.path == finish.path) {
      return true;
    }

    final query = uri.queryParameters;
    if (query.containsKey('status_code') &&
        query.containsKey('transaction_status')) {
      return true;
    }

    final path = uri.path.toLowerCase();
    return path.endsWith('/finish') ||
        path.endsWith('/unfinished') ||
        path.endsWith('/error');
  }

  Future<void> _openDeeplink(Uri uri) async {
    if (_openingDeeplink) {
      return;
    }

    _openingDeeplink = true;

    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    } finally {
      _openingDeeplink = false;
    }

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Aplikasi ${_walletName(uri.scheme)} tidak ditemukan. '
            'Pilih metode pembayaran lain di halaman ini.',
          ),
        ),
      );
    }
  }

  String _walletName(String scheme) {
    switch (scheme.toLowerCase()) {
      case 'gojek':
        return 'Gojek';
      case 'gopay':
        return 'GoPay';
      case 'shopeepay':
      case 'shopeepayid':
        return 'ShopeePay';
      default:
        return 'pembayaran';
    }
  }

  void _finish() {
    if (_finished) {
      return;
    }

    _finished = true;

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.black),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Text('PEMBAYARAN', style: AppText.headlineMd),
        centerTitle: true,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
