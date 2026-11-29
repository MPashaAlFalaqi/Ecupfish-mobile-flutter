import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'account.dart';
import 'core.dart';
import 'order.dart';
import 'api_service.dart';

// ───────────── Status Pengiriman ─────────────
class StatusPengirimanScreen extends StatelessWidget {
  final Order o;
  const StatusPengirimanScreen(this.o, {super.key});

  Widget _notice(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6DD),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF2D58A)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline, size: 18, color: C.amberDark),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 11, height: 1.35))),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListenableBuilder(
          listenable: cart,
          builder: (context, _) {
            final step = o.step;
            final cur = step >= 3 ? 4 : (step < 1 ? 1 : step); // tahap yang sedang berjalan
            final show = cur <= 1 ? [0, 1, 2] : [1, 2, 3];
            final shipped = step >= 2;
            final chip = step >= 3 ? 'Selesai' : (shipped ? 'Dalam Pengiriman' : 'Diproses');

            String title(int i) => switch (i) {
                  0 => 'Pesanan Dikonfirmasi',
                  1 => 'Diproses',
                  2 => (cur >= 2 ? 'Dalam Pengiriman' : 'Dikirim'),
                  _ => 'Tiba',
                };
            String desc(int i) => switch (i) {
                  0 => 'Pembayaran berhasil, menunggu peternak memproses',
                  1 => 'Peternak sedang menyiapkan & mengemas ikan Anda',
                  2 => (cur >= 2
                      ? 'Paket dalam perjalanan menuju alamat Anda'
                      : 'Menunggu paket diserahkan ke kurir'),
                  _ => (step >= 3 ? 'Pesanan telah diterima. Terima kasih!' : 'Menunggu konfirmasi diterima'),
                };
            IconData icon(int i) => switch (i) {
                  0 => Icons.check,
                  1 => Icons.inventory_2_outlined,
                  2 => Icons.local_shipping_outlined,
                  _ => Icons.home_outlined,
                };

            return Column(children: [
              WaveHeader(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const RoundBack(),
                        const SizedBox(width: 12),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Status Pengiriman',
                              style: TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                          Text(o.id, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ]),
                      ]),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                            color: const Color(0x22FFFFFF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: C.sky)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const CircleAvatar(radius: 3, backgroundColor: C.sky),
                          const SizedBox(width: 6),
                          Text(chip,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                  Box(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      for (final i in show)
                        IntrinsicHeight(
                          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            SizedBox(
                              width: 36,
                              child: Column(children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundColor: i < cur
                                      ? C.navy
                                      : (i == cur ? const Color(0xFFFFF0C2) : C.field),
                                  child: i < cur
                                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                                      : Icon(icon(i),
                                          size: 16, color: i == cur ? C.amberDark : C.sky),
                                ),
                                if (i != show.last)
                                  Expanded(
                                      child: Container(
                                          width: 2, color: i < cur ? C.navy : C.line)),
                              ]),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: i == show.last ? 0 : 18),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(title(i),
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                          color: i > cur ? C.mute : C.ink)),
                                  const SizedBox(height: 2),
                                  Text(desc(i),
                                      style: const TextStyle(fontSize: 12, color: C.mute)),
                                  if (i <= cur && i < 4) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                        tgl(o.at.add(Duration(hours: i == 0 ? 0 : (i * 26) ~/ 2))),
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: i == cur ? C.amberDark : C.blue)),
                                  ],
                                  if (i == cur && i == 1) ...[
                                    const SizedBox(height: 6),
                                    const Pill('Estimasi dikirim 1x24 jam'),
                                  ],
                                  if (i == cur && i == 2) ...[
                                    const SizedBox(height: 6),
                                    const Pill('Estimasi tiba besok'),
                                  ],
                                ]),
                              ),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                  _sectionTitleExtra(Icons.inventory_2_outlined, 'Informasi Kurir'),
                  Box(
                    child: Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                            color: C.field, borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.local_shipping_outlined, color: C.blue),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: shipped
                            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(o.courier ?? 'JNE YES',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                Text(
                                    o.trackingNumber != null && o.trackingNumber!.isNotEmpty
                                        ? 'Resi ${o.trackingNumber}'
                                        : 'Resi sedang diinput penjual',
                                    style: const TextStyle(fontSize: 12, color: C.mute)),
                              ])
                            : const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('Belum Tersedia',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: C.blue)),
                                Text('Nomor resi muncul setelah pesanan dikirim',
                                    style: TextStyle(fontSize: 11, color: C.mute)),
                              ]),
                      ),
                      if (shipped && o.trackingNumber != null && o.trackingNumber!.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18, color: C.blue),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: o.trackingNumber!));
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(content: Text('Nomor resi disalin')));
                          },
                        ),
                    ]),
                  ),
                  if (!shipped)
                    _notice(
                        'Pesanan masih bisa dibatalkan selama berstatus Diproses dan belum diserahkan ke kurir. Setelah dikirim, pembatalan tidak dapat dilakukan.')
                  else
                    _notice(
                        'Estimasi tiba dalam 1-2 hari kerja. Harap pastikan seseorang tersedia untuk menerima paket guna menjaga kesehatan ikan.'),
                  if (!shipped) ...[
                    GoldOutlineBtn('Hubungi Penjual',
                        onTap: () => push(context, const ChatScreen())),
                    Center(
                      child: TextButton(
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: const Text('Batalkan pesanan?'),
                              content: const Text('Pesanan yang dibatalkan tidak dapat dikembalikan.'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Tidak')),
                                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ya, batalkan')),
                              ],
                            ),
                          );
                          if (ok == true && context.mounted) {
                            if (o.backendOrderId != null) {
                              final cancelled = await ApiService.cancelOrder(o.backendOrderId!);
                              if (!context.mounted) return;
                              if (!cancelled) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ApiService.lastError ?? 'Gagal membatalkan pesanan.',
                                    ),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                                return;
                              }
                            }
                            o.statusPayment = 'CANCELLED';
                            o.cancelledReason = 'Dibatalkan oleh pembeli.';
                            cart.refresh();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Pesanan berhasil dibatalkan.'),
                                backgroundColor: Color(0xFF2EAD5B),
                              ),
                            );
                            Navigator.popUntil(context, (r) => r.isFirst);
                          }
                        },
                        child: const Text('Batalkan Pesanan',
                            style: TextStyle(color: C.amberDark, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ] else ...[
                    if (step == 2)
                      Btn(
                        'Pesanan Diterima',
                        onTap: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: const Text('Konfirmasi Diterima'),
                              content: const Text(
                                  'Apakah Anda yakin paket ikan cupang telah tiba dan diterima dengan baik?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
                                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ya, Diterima')),
                              ],
                            ),
                          );
                          if (ok == true && context.mounted) {
                            if (o.backendOrderId != null) {
                              await ApiService.confirmDelivery(o.backendOrderId!);
                            }
                            cart.setOrderStep(o, 3);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text('Pesanan berhasil dikonfirmasi diterima!'),
                                backgroundColor: Color(0xFF2EAD5B),
                              ));
                            }
                          }
                        },
                      ),
                    if (step == 2) const SizedBox(height: 10),
                    GoldOutlineBtn('Ajukan Klaim Garansi', onTap: () => push(context, const ClaimScreen())),
                    const SizedBox(height: 8),
                    const Text('*Pastikan melakukan video unboxing tanpa jeda untuk klaim garansi',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 10, color: C.mute)),
                  ],
                ]),
              ),
            ]);
          },
        ),
      );
}

Widget _sectionTitleExtra(IconData i, String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(children: [
        Icon(i, size: 16, color: C.amberDark),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      ]),
    );

// ───────────── Menang Lelang ─────────────
class MenangLelangScreen extends StatefulWidget {
  final int amount;
  final int? orderId;
  final int? productId;
  final String? grade;
  final String? category;
  final String? title;
  final String? seller;
  final String? photoUrl;
  const MenangLelangScreen({
    super.key,
    required this.amount,
    this.orderId,
    this.productId,
    this.grade,
    this.category,
    this.title,
    this.seller,
    this.photoUrl,
  });
  @override
  State<MenangLelangScreen> createState() => _MenangState();
}

class _MenangState extends State<MenangLelangScreen> {
  late final Timer _t;
  int secs = 86400; // 24:00:00 (sesuai paymentDueAt 24 jam backend)

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (secs > 0 && mounted) setState(() => secs--);
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  String get clock {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(secs ~/ 3600)}:${two(secs % 3600 ~/ 60)}:${two(secs % 60)}';
  }

  void _bayarLelang() {
    final itemName = widget.title ?? 'Ikan Cupang Lelang';
    final sellerLabel =
        (widget.seller != null && widget.seller!.trim().isNotEmpty)
            ? widget.seller!.split('·').first.trim()
            : ApiService.storeName;
    final g = (widget.grade != null && widget.grade!.isNotEmpty)
        ? widget.grade!
        : 'A';
    final auctionFish = Fish(
      (widget.productId ?? 1).toString(),
      itemName,
      sellerLabel,
      widget.category ?? 'Cupang',
      g,
      'Grade $g',
      widget.amount,
      5.0,
      0,
      'Item pemenang lelang eCupFish.',
      stock: 1,
      photoUrl: (widget.photoUrl != null && widget.photoUrl!.isNotEmpty)
          ? ApiService.resolveUrl(widget.photoUrl!)
          : null,
    );
    final auctionDraft = Draft(
      [(auctionFish, 1)],
      [itemName],
      widget.amount,
    );
    push(
      context,
      CheckoutScreen(
        initialDraft: auctionDraft,
        existingOrderId: widget.orderId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0B2E50), Color(0xFF1B5E96)])),
          child: Column(children: [
            Expanded(
              child: SafeArea(
                child: ListView(padding: const EdgeInsets.all(24), children: [
                  Align(alignment: Alignment.centerLeft, child: const RoundBack()),
                  const SizedBox(height: 24),
                  Center(
                    child: Container(
                      width: 118,
                      height: 118,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x33F5B400),
                        border: Border.all(color: C.amber, width: 2),
                      ),
                      child: ClipOval(
                        child: Container(
                          color: Colors.white,
                          child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text('Selamat, Anda Menang!',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22)),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                      'Anda memenangkan lelang untuk item di bawah ini.\nSegera selesaikan pembayaran sebelum waktu habis.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: const Color(0x22FFFFFF),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white24)),
                    child: Row(children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                            gradient: darkCard, borderRadius: BorderRadius.circular(10)),
                        clipBehavior: Clip.antiAlias,
                        child: (widget.photoUrl != null && widget.photoUrl!.isNotEmpty)
                            ? Image.network(
                                ApiService.resolveUrl(widget.photoUrl!),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.set_meal, color: C.orange),
                              )
                            : const Icon(Icons.set_meal, color: C.orange),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(widget.title ?? 'Halfmoon Multi Copper Galaxy',
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                          Text(widget.seller ?? '${ApiService.storeName} · Lot #12',
                              style: const TextStyle(color: Colors.white60, fontSize: 11)),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        const Text('Bid Akhir', style: TextStyle(color: Colors.white60, fontSize: 9)),
                        Text(rp(widget.amount).replaceFirst('Rp ', 'Rp. '),
                            style: const TextStyle(
                                color: C.amber, fontWeight: FontWeight.w800, fontSize: 14)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.schedule, size: 14, color: Colors.white70),
                      const SizedBox(width: 6),
                      const Text('Selesaikan pembayaran dalam ',
                          style: TextStyle(color: Colors.white70, fontSize: 11)),
                      Text(clock,
                          style: const TextStyle(
                              color: C.amber, fontWeight: FontWeight.w800, fontSize: 12)),
                    ]),
                  ),
                ]),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: SafeArea(
                top: false,
                child: Btn(
                  'Bayar Sekarang',
                  onTap: _bayarLelang,
                ),
              ),
            ),
          ]),
        ),
      );
}
