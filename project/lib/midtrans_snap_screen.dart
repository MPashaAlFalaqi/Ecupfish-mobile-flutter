import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'core.dart';
import 'api_service.dart';
import 'order.dart';

class MidtransSnapScreen extends StatefulWidget {
  final Order order;
  final String redirectUrl;
  final String snapToken;
  final int paymentId;

  const MidtransSnapScreen({
    super.key,
    required this.order,
    required this.redirectUrl,
    required this.snapToken,
    required this.paymentId,
  });

  @override
  State<MidtransSnapScreen> createState() => _MidtransSnapScreenState();
}

class _MidtransSnapScreenState extends State<MidtransSnapScreen> {
  WebViewController? _webController;
  bool _checkingStatus = false;
  bool _webViewSupported = false;

  @override
  void initState() {
    super.initState();
    _initPlatformView();
  }

  void _initPlatformView() {
    // webview_flutter mendukung mobile (Android & iOS)
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      _webViewSupported = true;
      _webController = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) {
              final url = request.url.toLowerCase();
              if (url.contains('finish') ||
                  url.contains('status_code=200') ||
                  url.contains('transaction_status=settlement')) {
                _checkStatus(showFeedback: true, autoRedirect: true);
                return NavigationDecision.prevent;
              }
              if (url.contains('unfinish') ||
                  url.contains('pending') ||
                  url.contains('status_code=201')) {
                _checkStatus(showFeedback: true, autoRedirect: false);
                return NavigationDecision.prevent;
              }
              if (url.contains('error') || url.contains('status_code=202')) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Pembayaran gagal atau dibatalkan di Midtrans.'),
                    backgroundColor: Colors.red,
                  ),
                );
                return NavigationDecision.prevent;
              }
              return NavigationDecision.navigate;
            },
          ),
        )
        ..loadRequest(Uri.parse(widget.redirectUrl));
    } else {
      // Pada Web / Windows Desktop, otomatis buka di tab browser eksternal
      _launchExternalUrl();
    }
  }

  Future<void> _launchExternalUrl() async {
    if (widget.redirectUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('URL pembayaran Midtrans kosong.')),
        );
      }
      return;
    }
    final uri = Uri.parse(widget.redirectUrl);
    try {
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
    } catch (e) {
      debugPrint('Launch URL error: $e');
    }
  }

  Future<void> _checkStatus({bool showFeedback = true, bool autoRedirect = false}) async {
    setState(() => _checkingStatus = true);

    try {
      final res = await ApiService.getPaymentStatus(widget.paymentId);
      final status = res?['status']?.toString().toUpperCase();
      final orderStatus = res?['order']?['status']?.toString().toUpperCase();

      if (status == 'PAID' || orderStatus == 'PAID' || orderStatus == 'PACKING' || orderStatus == 'SHIPPED' || orderStatus == 'COMPLETED') {
        widget.order.statusPayment = 'PAID';
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran Berhasil Diverifikasi! Status: PAID (Lunas)'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => DetailPesananScreen(widget.order, justPaid: true),
          ),
          (r) => r.isFirst,
        );
        return;
      } else if (status == 'PENDING') {
        if (showFeedback && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Status: Menunggu Pembayaran. Silakan selesaikan pembayaran di Midtrans.'),
              backgroundColor: C.amberDark,
            ),
          );
        }
      } else if (status == 'EXPIRED' || status == 'CANCELLED' || status == 'FAILED') {
        widget.order.statusPayment = status!;
        if (showFeedback && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Status: Pembayaran $status.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Check status error: $e');
    } finally {
      if (mounted) setState(() => _checkingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Midtrans Snap (${widget.order.id})',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        backgroundColor: C.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Buka di Browser',
            icon: const Icon(Icons.open_in_browser),
            onPressed: _launchExternalUrl,
          ),
        ],
      ),
      body: Column(
        children: [
          // Banner Info
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFFF0F4F8),
            child: Row(
              children: [
                const Icon(Icons.security, size: 18, color: C.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Midtrans Sandbox: ${widget.order.names.join(', ')} • ${rp(widget.order.total)}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: C.navy),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: _launchExternalUrl,
                  child: const Text('Buka Ulang', style: TextStyle(fontSize: 12, color: C.blue)),
                ),
              ],
            ),
          ),

          // Area WebView atau Info Card di Desktop/Web
          Expanded(
            child: _webViewSupported && _webController != null
                ? WebViewWidget(controller: _webController!)
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F1FA),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(Icons.payment, size: 36, color: C.navy),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Halaman Pembayaran Midtrans',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Jendela pembayaran Midtrans Snap Sandbox telah dibuka di browser Anda. Selesaikan pembayaran dengan QRIS / Virtual Account simulator.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: C.mute, height: 1.4),
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed: _launchExternalUrl,
                            icon: const Icon(Icons.launch, size: 16),
                            label: const Text('Buka Halaman Snap Midtrans'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: C.navy,
                              side: const BorderSide(color: C.navy),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => launchUrl(
                              Uri.parse('https://simulator.sandbox.midtrans.com/'),
                              mode: LaunchMode.externalApplication,
                            ),
                            icon: const Icon(Icons.science_outlined, size: 16),
                            label: const Text('Buka Midtrans Simulator Sandbox'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: C.amberDark,
                              side: const BorderSide(color: C.amber),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),

          // Bottom Bar Verifikasi Status
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0x140B3558),
                  blurRadius: 10,
                  offset: Offset(0, -2),
                )
              ],
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Btn(
                    _checkingStatus ? 'Memeriksa Status...' : 'Saya Sudah Bayar (Cek Status)',
                    onTap: _checkingStatus ? null : () => _checkStatus(showFeedback: true),
                    gold: false,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '*Status akan otomatis berubah setelah pembayaran dikonfirmasi Midtrans',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: C.mute),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
