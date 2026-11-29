import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'core.dart';
import 'extra.dart';
import 'motion.dart';
import 'api_service.dart';
import 'midtrans_snap_screen.dart';

Widget _check(bool v, VoidCallback onTap) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4), // area sentuh lebih besar
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: v ? C.navy : Colors.white,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: v ? C.navy : C.sky, width: 1.5),
          ),
          child: AnimatedScale(
            scale: v ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: const Icon(Icons.check, size: 14, color: Colors.white),
          ),
        ),
      ),
    );

Widget _stepper(BuildContext context, Fish f, {bool interactive = true}) {
  final q = cart.items[f] ?? 1;
  Widget b(IconData i, VoidCallback? onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: interactive && onTap == null ? .35 : 1,
          child: Container(
            width: 26,
            height: 26,
            decoration:
                BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(8)),
            child: Icon(i, size: 14, color: C.navy),
          ),
        ),
      );
  return Row(mainAxisSize: MainAxisSize.min, children: [
    // jumlah minimal 1; hapus item lewat ikon tempat sampah
    b(Icons.remove, interactive && q > 1 ? () {
      HapticFeedback.selectionClick();
      cart.dec(f);
    } : null),
    SizedBox(
      width: 30,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (c, a) =>
            ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
        child: Text('$q',
            key: ValueKey(q),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      ),
    ),
    // tombol + nonaktif saat stok habis
    b(Icons.add, interactive && q < f.stock ? () {
      HapticFeedback.selectionClick();
      cart.add(f);
    } : null),
  ]);
}

Widget _sectionTitle(IconData i, String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(children: [
        Icon(i, size: 16, color: C.amberDark),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      ]),
    );

Widget _bottomBar(Widget child) => Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [BoxShadow(color: C.shadow, blurRadius: 14)],
      ),
      child: SafeArea(top: false, child: child),
    );

// ───────────── Keranjang ─────────────
class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  // Item yang sedang animasi keluar sebelum benar-benar dihapus dari keranjang.
  final Set<Fish> _leaving = {};

  void _delete(Fish f) {
    if (_leaving.contains(f)) return;
    final qty = cart.items[f] ?? 1;
    final wasSelected = cart.selected.contains(f);
    HapticFeedback.lightImpact();
    setState(() => _leaving.add(f));
    Future.delayed(const Duration(milliseconds: 340), () {
      if (_leaving.remove(f)) cart.remove(f); // false bila sudah di-undo
    });
    final othersLeft = cart.items.length - _leaving.length > 0;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, othersLeft ? 130 : 16),
        content: Text('${f.name} dihapus dari keranjang'),
        action: SnackBarAction(
          label: 'Urungkan',
          textColor: C.amber,
          onPressed: () {
            if (_leaving.remove(f)) {
              if (mounted) setState(() {}); // masih animasi → batalkan saja
            } else {
              cart.restore(f, qty, wasSelected);
            }
          },
        ),
      ));
  }

  Widget _item(Fish f) => Collapse(
        key: ValueKey('item-${f.id}'),
        visible: !_leaving.contains(f),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            _check(cart.selected.contains(f), () => cart.toggle(f)),
            const SizedBox(width: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(width: 64, height: 64, child: FishThumb(f, compact: true)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(f.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Text('Grade ${f.grade} · ${f.type}',
                    style: const TextStyle(fontSize: 11, color: C.mute)),
                const SizedBox(height: 4),
                Text(rp(f.price),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: C.navy, fontSize: 12)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _delete(f),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.delete_outline, size: 18, color: Colors.red),
                ),
              ),
              const SizedBox(height: 6),
              _stepper(context, f),
            ]),
          ]),
        ),
      );

  Widget _group(String s, int index) {
    final fs = [for (final f in cart.items.keys) if (f.seller == s) f];
    final allSel = fs.every(cart.selected.contains);
    final gone = fs.every(_leaving.contains);
    return Collapse(
      key: ValueKey('seller-$s'),
      visible: !gone,
      child: Reveal(
        index: index,
        child: Box(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [
              _check(allSel, () => cart.toggleSeller(s, !allSel)),
              const SizedBox(width: 4),
              const Icon(Icons.storefront_outlined, size: 16, color: C.blue),
              const SizedBox(width: 6),
              Text(s, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
            const Divider(height: 18, color: C.line),
            for (final f in fs) _item(f),
          ]),
        ),
      ),
    );
  }

  Widget _empty() => Center(
        key: const ValueKey('empty'),
        child: Reveal(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(color: C.field, shape: BoxShape.circle),
                child: const Icon(Icons.shopping_cart_outlined, size: 44, color: C.blue),
              ),
              const SizedBox(height: 16),
              const Text('Keranjang masih kosong',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 4),
              const Text('Yuk cari cupang favoritmu dan masukkan ke keranjang.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: C.mute)),
              const SizedBox(height: 18),
              SizedBox(
                width: 190,
                child: Btn('Mulai Belanja',
                    gold: true,
                    height: 44,
                    onTap: () => Navigator.maybePop(context)),
              ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final sellers = <String>[];
          for (final f in cart.items.keys) {
            if (!sellers.contains(f.seller)) sellers.add(f.seller);
          }
          final empty = cart.items.isEmpty;
          return Scaffold(
            body: Column(children: [
              WaveHeader(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Row(children: [
                      const RoundBack(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Keranjang',
                              style: TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                          Text('${cart.items.length} produk',
                              style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ]),
                      ),
                      if (!empty)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => cart.toggleAll(!cart.allSelected),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                            child: Text(cart.allSelected ? 'Batal Pilih' : 'Pilih Semua',
                                style: const TextStyle(
                                    color: C.amber, fontWeight: FontWeight.w700, fontSize: 12)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOut,
                  child: empty
                      ? _empty()
                      : ListView(
                          key: const ValueKey('list'),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          children: [
                            for (var i = 0; i < sellers.length; i++) _group(sellers[i], i),
                          ],
                        ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: empty
                    ? const SizedBox(width: double.infinity)
                    : _bottomBar(Column(mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          Text('${cart.chosenCount} barang dipilih',
                              style: const TextStyle(fontSize: 11, color: C.mute)),
                          const Spacer(),
                          CountUp(
                            value: cart.subtotal,
                            format: rp,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 18, color: C.navy),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        Btn('Checkout Sekarang',
                            onTap: cart.chosen.isEmpty
                                ? null
                                : () => push(context, const CheckoutScreen())),
                      ])),
              ),
            ]),
          );
        },
      );
}

// ───────────── Checkout ─────────────
class _ShippingOption {
  final String title;
  final String courierName;
  final String desc;
  final String badge;
  final int shippingCost;
  final int guaranteeFee;

  const _ShippingOption({
    required this.title,
    required this.courierName,
    required this.desc,
    required this.badge,
    required this.shippingCost,
    required this.guaranteeFee,
  });

  int get totalFee => shippingCost + guaranteeFee;
}

const _shippingOptions = [
  _ShippingOption(
    title: 'Live Fish Safe Delivery (Garansi 100%)',
    courierName: 'Ekspres 1 Hari Khusus Ikan',
    desc: 'Ikan dikemas double packing dengan oksigen & heat/cool pack. Garansi penuh jika ikan mati di perjalanan (DOA). Estimasi 1 hari.',
    badge: '100% Aman',
    shippingCost: 35000,
    guaranteeFee: 15000,
  ),
  _ShippingOption(
    title: 'Reguler Fish Cargo (2-3 Hari)',
    courierName: 'Kargo Reguler Standar',
    desc: 'Pengiriman standar antar kota dengan tabung oksigen & styrofoam box bergaransi dasar. Estimasi 2-3 hari.',
    badge: 'Hemat',
    shippingCost: 20000,
    guaranteeFee: 10000,
  ),
  _ShippingOption(
    title: 'Instant / Sameday Courier (3-6 Jam)',
    courierName: 'Kurir Motor Instant Lokal',
    desc: 'Pengiriman kurir motor langsung untuk wilayah terdekat. Ikan cepat sampai tanpa stres di perjalanan.',
    badge: 'Tercepat',
    shippingCost: 25000,
    guaranteeFee: 5000,
  ),
];

class CheckoutScreen extends StatefulWidget {
  final Draft? initialDraft;
  final int? existingOrderId;
  const CheckoutScreen({super.key, this.initialDraft, this.existingOrderId});
  @override
  State<CheckoutScreen> createState() => _CheckoutState();
}

class _CheckoutState extends State<CheckoutScreen> {
  late String recipientName = ApiService.currentBuyerName;
  late String recipientPhone = ApiService.currentBuyerPhone;
  late String shippingAddress = ApiService.currentBuyerAddress;
  List<Map<String, dynamic>> _savedAddresses = [];
  int selectedShippingIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    final list = await ApiService.getAddresses();
    if (!mounted) return;
    setState(() {
      _savedAddresses = list;
      if (list.isNotEmpty && shippingAddress.trim().isEmpty) {
        final def = list.firstWhere(
          (a) => a['isDefault'] == true,
          orElse: () => list.first,
        );
        recipientName = def['recipientName']?.toString() ?? recipientName;
        recipientPhone = def['phoneNumber']?.toString() ?? recipientPhone;
        final parts = [
          def['fullAddress']?.toString() ?? '',
          if ((def['city']?.toString() ?? '').isNotEmpty && def['city'] != '-')
            def['city'].toString(),
          if ((def['province']?.toString() ?? '').isNotEmpty && def['province'] != '-')
            def['province'].toString(),
          if ((def['postalCode']?.toString() ?? '').isNotEmpty && def['postalCode'] != '-')
            def['postalCode'].toString(),
        ].where((s) => s.trim().isNotEmpty);
        shippingAddress = parts.join(', ');
        ApiService.currentBuyerName = recipientName;
        ApiService.currentBuyerPhone = recipientPhone;
        ApiService.currentBuyerAddress = shippingAddress;
      }
    });
  }

  void _editAddressDialog() {
    final nameCtrl = TextEditingController(text: recipientName);
    final phoneCtrl = TextEditingController(text: recipientPhone);
    final addrCtrl = TextEditingController(text: shippingAddress);
    bool savingAddr = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Alamat Pengiriman',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                if (_savedAddresses.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  const Text('Alamat Tersimpan',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: C.mute)),
                  const SizedBox(height: 6),
                  for (final addr in _savedAddresses)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: C.field,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: C.line),
                      ),
                      child: ListTile(
                        dense: true,
                        onTap: () {
                          final full = [
                            addr['fullAddress']?.toString() ?? '',
                            if ((addr['city']?.toString() ?? '').isNotEmpty && addr['city'] != '-')
                              addr['city'].toString(),
                            if ((addr['province']?.toString() ?? '').isNotEmpty && addr['province'] != '-')
                              addr['province'].toString(),
                            if ((addr['postalCode']?.toString() ?? '').isNotEmpty && addr['postalCode'] != '-')
                              addr['postalCode'].toString(),
                          ].where((s) => s.trim().isNotEmpty).join(', ');
                          setState(() {
                            recipientName = addr['recipientName']?.toString() ?? recipientName;
                            recipientPhone = addr['phoneNumber']?.toString() ?? recipientPhone;
                            shippingAddress = full;
                            ApiService.currentBuyerName = recipientName;
                            ApiService.currentBuyerPhone = recipientPhone;
                            ApiService.currentBuyerAddress = shippingAddress;
                          });
                          Navigator.pop(ctx);
                        },
                        title: Text(
                          '${addr['label'] ?? 'Alamat'} · ${addr['recipientName'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                        subtitle: Text(
                          '${addr['phoneNumber'] ?? ''}\n${addr['fullAddress'] ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: C.mute),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                          onPressed: () async {
                            final id = (addr['id'] as num?)?.toInt();
                            if (id == null) return;
                            final ok = await ApiService.deleteAddress(id);
                            if (ok) {
                              final fresh = await ApiService.getAddresses();
                              if (ctx.mounted) {
                                setSheetState(() => _savedAddresses = fresh);
                              }
                              if (mounted) {
                                setState(() => _savedAddresses = fresh);
                              }
                            }
                          },
                        ),
                      ),
                    ),
                  const Divider(height: 18),
                ],
                const SizedBox(height: 4),
                const Text('Simpan Alamat Baru',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: C.mute)),
                const SizedBox(height: 6),
                fieldLabel('Nama Penerima', required: true),
                TextField(
                  controller: nameCtrl,
                  decoration: fieldDec(
                    'Masukkan nama lengkap penerima',
                    prefix: const Icon(Icons.person_outline, size: 20, color: C.blue),
                  ),
                ),
                const SizedBox(height: 6),
                fieldLabel('Nomor Telepon / WhatsApp', required: true),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: fieldDec(
                    'Contoh: 085843490028',
                    prefix: const Icon(Icons.phone_outlined, size: 20, color: C.blue),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 4, left: 2),
                  child: Text(
                    'Pastikan nomor aktif untuk konfirmasi kurir saat pesanan dikirim.',
                    style: TextStyle(fontSize: 11, color: C.mute),
                  ),
                ),
                const SizedBox(height: 6),
                fieldLabel('Alamat Lengkap Pengiriman', required: true),
                TextField(
                  controller: addrCtrl,
                  maxLines: 3,
                  decoration: fieldDec(
                    'Contoh: Jl. Merdeka No. 45, RT 03/RW 02, Sumber Rejeki, Malang, Jawa Timur 65162',
                    prefix: const Padding(
                      padding: EdgeInsets.only(bottom: 38),
                      child: Icon(Icons.location_on_outlined, size: 20, color: C.blue),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Btn(
                  savingAddr ? 'Menyimpan...' : 'Simpan & Gunakan Alamat',
                  onTap: savingAddr
                      ? null
                      : () async {
                          final rName = nameCtrl.text.trim();
                          final rPhone = phoneCtrl.text.trim();
                          final rAddr = addrCtrl.text.trim();
                          if (rName.length < 2 || rPhone.length < 8 || rAddr.length < 5) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Isi nama, no. HP (min 8 digit), dan alamat lengkap.')),
                            );
                            return;
                          }
                          setSheetState(() => savingAddr = true);
                          await ApiService.addAddress(
                            recipientName: rName,
                            phoneNumber: rPhone,
                            fullAddress: rAddr,
                            isDefault: true,
                          );
                          final fresh = await ApiService.getAddresses();
                          if (!mounted) return;
                          setState(() {
                            _savedAddresses = fresh;
                            recipientName = rName;
                            recipientPhone = rPhone;
                            shippingAddress = rAddr;
                            ApiService.currentBuyerName = recipientName;
                            ApiService.currentBuyerPhone = recipientPhone;
                            ApiService.currentBuyerAddress = shippingAddress;
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String l, int v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Text(l,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
                  fontSize: bold ? 14 : 13,
                  color: bold ? C.ink : C.mute)),
          const Spacer(),
          Text(rp(v),
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  fontSize: bold ? 20 : 13,
                  color: color ?? (bold ? C.navy : C.ink))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final curOpt = _shippingOptions[selectedShippingIndex];
    final d = (widget.initialDraft ?? cart.draft()).copyWith(
          recipientName: recipientName,
          recipientPhone: recipientPhone,
          shippingAddress: shippingAddress,
          ship: curOpt.shippingCost,
          guarantee: curOpt.guaranteeFee,
        );
    return Scaffold(
      body: Column(children: [
        const AppHeader('Checkout'),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
            _sectionTitle(Icons.location_on_outlined, 'Alamat Pengiriman'),
            Box(
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.location_on_outlined, color: C.blue),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      recipientName.trim().isNotEmpty
                          ? '$recipientName · ${recipientPhone.trim().isNotEmpty ? recipientPhone : '-'}'
                          : 'Belum ada penerima',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shippingAddress.trim().isNotEmpty
                          ? shippingAddress
                          : 'Alamat pengiriman belum diatur — ketuk Ubah untuk mengisi',
                      style: const TextStyle(fontSize: 11, color: C.mute, height: 1.3),
                    ),
                  ]),
                ),
                OutlinedButton(
                  onPressed: _editAddressDialog,
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: C.navy),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      padding: const EdgeInsets.symmetric(horizontal: 14)),
                  child: const Text('Ubah',
                      style: TextStyle(color: C.navy, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ]),
            ),
            _sectionTitle(Icons.inventory_2_outlined, 'Ringkasan Produk'),
            for (final l in d.lines)
              Box(
                margin: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(width: 52, height: 52, child: FishThumb(l.$1, compact: true)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.$1.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('Grade ${l.$1.grade} · ${l.$1.type}',
                          style: const TextStyle(fontSize: 11, color: C.mute)),
                      const SizedBox(height: 4),
                      ListenableBuilder(
                          listenable: cart,
                          builder: (_, __) => _stepper(context, l.$1, interactive: false)),
                    ]),
                  ),
                  Text(rp(l.$1.price * l.$2),
                      style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 13)),
                ]),
              ),
            _sectionTitle(Icons.local_shipping_outlined, 'Opsi Pengiriman'),
            for (var i = 0; i < _shippingOptions.length; i++) ...[
              () {
                final opt = _shippingOptions[i];
                final isSelected = selectedShippingIndex == i;
                return GestureDetector(
                  onTap: () => setState(() => selectedShippingIndex = i),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFF3F7FC) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? C.navy : C.line,
                        width: isSelected ? 1.6 : 1,
                      ),
                      boxShadow: isSelected
                          ? const [
                              BoxShadow(
                                color: Color(0x140B3558),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              )
                            ]
                          : null,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                            color: isSelected ? C.navy : C.sky,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      opt.title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: isSelected ? C.navy : C.ink,
                                      ),
                                    ),
                                  ),
                                  Pill(
                                    opt.badge,
                                    bg: isSelected ? C.amber : C.field,
                                    fg: isSelected ? C.ink : C.mute,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Text(
                                    opt.courierName,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: C.blue,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    rp(opt.totalFee),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: isSelected ? C.navy : C.ink,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                opt.desc,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: C.mute,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }(),
            ],
            _sectionTitle(Icons.receipt_long_outlined, 'Rincian Biaya'),
            Box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _row('Harga Ikan', d.subtotal),
                _row('Ongkir (${curOpt.courierName})', d.ship),
                _row('Biaya Garansi & Packing Oksigen', d.guarantee),
                const Divider(color: C.line),
                _row('Total Pembayaran', d.total, bold: true),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFFF6DD),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: C.amber)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.verified_user_outlined, size: 13, color: C.amberDark),
                    const SizedBox(width: 6),
                    Text(
                      curOpt.guaranteeFee >= 15000
                          ? 'Garansi penuh jika ikan mati saat tiba (DOA 100%)'
                          : 'Garansi standar ikan hidup eCupFish',
                      style: const TextStyle(fontSize: 10, color: C.amberDark, fontWeight: FontWeight.w600),
                    ),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
        _bottomBar(Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Text('Total Pembayaran', style: TextStyle(fontSize: 11, color: C.mute)),
            const Spacer(),
            Text(rp(d.total),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.navy)),
          ]),
          const SizedBox(height: 10),
          Btn('Konfirmasi Pesanan & Bayar',
              onTap: d.lines.isEmpty
                  ? null
                  : () {
                      if (recipientName.trim().length < 2 ||
                          recipientPhone.trim().length < 8 ||
                          shippingAddress.trim().length < 5) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lengkapi alamat pengiriman terlebih dahulu.'),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                        _editAddressDialog();
                        return;
                      }
                      push(
                        context,
                        PaymentScreen(
                          draft: d,
                          existingOrderId: widget.existingOrderId,
                        ),
                      );
                    }),
        ])),
      ]),
    );
  }
}

// ───────────── Metode Pembayaran ─────────────
class _Pm {
  final String name, note, logo;
  const _Pm(this.name, this.note, this.logo);
}

const _midtrans = [
  _Pm(
    'Midtrans Snap (Semua Metode)',
    'QRIS, GoPay, BCA/BNI/BRI/Mandiri VA, Kartu Kredit',
    'MID',
  ),
];

const _wallet = [
  _Pm('GoPay (via Midtrans)', 'Bayar instan dengan QR / aplikasi GoPay', 'G'),
  _Pm('QRIS (via Midtrans)', 'Scan QRIS bank atau e-wallet manapun', 'QR'),
];
const _bank = [
  _Pm('BCA Virtual Account', 'Verifikasi otomatis lewat Midtrans Snap', 'BCA'),
  _Pm('BNI Virtual Account', 'Verifikasi otomatis lewat Midtrans Snap', 'BNI'),
  _Pm('BRI / Mandiri VA', 'Verifikasi otomatis lewat Midtrans Snap', 'VA'),
];

class PaymentScreen extends StatefulWidget {
  final Draft draft;
  final int? existingOrderId;
  const PaymentScreen({super.key, required this.draft, this.existingOrderId});
  @override
  State<PaymentScreen> createState() => _PaymentState();
}

class _PaymentState extends State<PaymentScreen> {
  _Pm? picked = _midtrans.first;
  bool _loadingMidtrans = false;

  int get grand => widget.draft.total;

  Future<void> _handleMidtransCheckout() async {
    setState(() => _loadingMidtrans = true);
    try {
      final methodLabel = picked?.name ?? 'Midtrans Snap';
      List<Map<String, dynamic>> items = [];
      for (final l in widget.draft.lines) {
        final pid = int.tryParse(l.$1.id);
        final validId = (pid != null && pid > 0) ? pid : 12;
        items.add({
          'productId': validId,
          'quantity': l.$2 > 0 ? l.$2 : 1,
          'price': l.$1.price,
          'productName': l.$1.name,
        });
      }
      if (items.isEmpty) {
        items = [
          {
            'productId': 12,
            'quantity': 1,
            'price': widget.draft.subtotal,
            'productName': widget.draft.names.isNotEmpty
                ? widget.draft.names.first
                : 'Ikan Cupang Pilihan',
          }
        ];
      }

      int? orderId = widget.existingOrderId;
      String? orderCode;

      if (orderId != null) {
        final updated = await ApiService.updateBuyerPendingOrder(
          orderId: orderId,
          recipientName: widget.draft.recipientName.isNotEmpty
              ? widget.draft.recipientName
              : ApiService.currentBuyerName,
          recipientPhone: widget.draft.recipientPhone.isNotEmpty
              ? widget.draft.recipientPhone
              : ApiService.currentBuyerPhone,
          shippingAddress: widget.draft.shippingAddress.isNotEmpty
              ? widget.draft.shippingAddress
              : ApiService.currentBuyerAddress,
          paymentMethod: methodLabel,
          shippingCost: widget.draft.ship,
          guaranteeFee: widget.draft.guarantee,
        );
        if (updated == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ApiService.lastError ?? 'Gagal memperbarui pesanan lelang.'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        orderCode = updated['orderCode']?.toString();
      } else {
        final res = await ApiService.checkoutDirect(
          recipientName: widget.draft.recipientName.isNotEmpty
              ? widget.draft.recipientName
              : ApiService.currentBuyerName,
          recipientPhone: widget.draft.recipientPhone.isNotEmpty
              ? widget.draft.recipientPhone
              : ApiService.currentBuyerPhone,
          shippingAddress: widget.draft.shippingAddress.isNotEmpty
              ? widget.draft.shippingAddress
              : ApiService.currentBuyerAddress,
          buyerEmail: ApiService.currentBuyerEmail,
          paymentMethod: methodLabel,
          shippingCost: widget.draft.ship,
          guaranteeFee: widget.draft.guarantee,
          items: items,
        );

        if (res == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ApiService.lastError ?? 'Gagal membuat pesanan di backend.'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }

        orderId = (res['id'] as num?)?.toInt();
        orderCode = res['orderCode']?.toString();
      }

      if (orderId == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ID pesanan tidak valid dari server.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final snapRes = await ApiService.createMidtransPayment(orderId);
      if (snapRes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ApiService.lastError ?? 'Gagal menghubungi Midtrans Snap.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final data = (snapRes['data'] as Map<String, dynamic>?) ?? snapRes;
      final token = data['token']?.toString() ?? snapRes['token']?.toString() ?? '';
      final redirectUrl = data['redirectUrl']?.toString() ?? snapRes['redirectUrl']?.toString() ?? '';
      final paymentId = (data['paymentId'] as num?)?.toInt() ?? (snapRes['paymentId'] as num?)?.toInt() ?? 0;

      final o = cart.place(
        widget.draft,
        methodLabel,
        customId: orderCode,
        backendOrderId: orderId,
        paymentId: paymentId,
        snapRedirectUrl: redirectUrl,
        snapToken: token,
        statusPayment: 'PENDING',
      );

      if (!mounted) return;
      push(
        context,
        MidtransSnapScreen(
          order: o,
          redirectUrl: redirectUrl,
          snapToken: token,
          paymentId: paymentId,
        ),
      );
      return;
    } catch (e) {
      debugPrint('Midtrans checkout error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingMidtrans = false);
    }
  }

  Widget _tile(_Pm m) {
    final sel = identical(picked, m);
    return GestureDetector(
      onTap: () => setState(() => picked = m),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? C.navy : C.line, width: sel ? 1.6 : 1),
          boxShadow: sel ? const [BoxShadow(color: C.shadow, blurRadius: 10)] : null,
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(10)),
            child: Text(m.logo,
                style: const TextStyle(
                    color: C.blue, fontWeight: FontWeight.w800, fontSize: 11)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              Text(m.note, style: const TextStyle(fontSize: 10, color: C.mute)),
            ]),
          ),
          Icon(sel ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: sel ? C.navy : C.sky),
        ]),
      ),
    );
  }

  Widget _group(IconData i, String t, List<_Pm> l, {String? tag}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _sectionTitle(i, t)),
          if (tag != null)
            Text(tag, style: const TextStyle(color: C.blue, fontWeight: FontWeight.w700, fontSize: 11)),
        ]),
        for (final m in l) _tile(m),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          AppHeader('Metode Pembayaran',
              bottom: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                    color: const Color(0x22FFFFFF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24)),
                child: Row(children: [
                  const Text('Total Tagihan',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const Spacer(),
                  Text(rp(grand),
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                ]),
              )),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
              _group(Icons.verified_user_outlined, 'Payment Gateway Resmi', _midtrans, tag: 'Midtrans Snap'),
              _group(Icons.account_balance_wallet_outlined, 'E-Wallet & QRIS', _wallet),
              _group(Icons.account_balance_outlined, 'Transfer Bank (Virtual Account)', _bank, tag: 'Gratis'),
            ]),
          ),
          _bottomBar(
            Btn(
              _loadingMidtrans
                  ? 'Menghubungkan ke Midtrans...'
                  : (picked == null ? 'Pilih Metode Pembayaran' : 'Bayar via Midtrans'),
              gold: picked == null,
              onTap: (picked == null || _loadingMidtrans)
                  ? null
                  : _handleMidtransCheckout,
            ),
          ),
        ]),
      );
}

// ───────────── Detail Pesanan ─────────────
class DetailPesananScreen extends StatelessWidget {
  final Order o;
  final bool justPaid;
  const DetailPesananScreen(this.o, {super.key, this.justPaid = false});

  static const _steps = [
    (Icons.check, 'Dibayar'),
    (Icons.inventory_2_outlined, 'Diproses'),
    (Icons.local_shipping_outlined, 'Dikirim'),
    (Icons.home_outlined, 'Diterima'),
  ];

  Widget _row(String l, int v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(l,
              style: TextStyle(
                  fontSize: bold ? 13 : 12,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
                  color: bold ? C.ink : C.mute)),
          const Spacer(),
          Text(rp(v),
              style: TextStyle(
                  fontSize: bold ? 16 : 12,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: bold ? C.navy : C.ink)),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListenableBuilder(
          listenable: cart,
          builder: (context, _) {
            final cur = o.step.clamp(0, 3);
            return Column(children: [
              WaveHeader(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Column(children: [
                      const Row(children: [
                        RoundBack(),
                        SizedBox(width: 12),
                        Text('Detail Pesanan',
                            style: TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                      ]),
                      const SizedBox(height: 10),
                      if (o.statusPayment == 'CANCELLED') ...[
                        const CircleAvatar(
                            radius: 24,
                            backgroundColor: Color(0xFFFDECEC),
                            child: Icon(Icons.cancel_outlined, size: 28, color: Colors.red)),
                        const SizedBox(height: 6),
                        const Text('Pesanan Dibatalkan',
                            style: TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                      ] else if (o.statusPayment == 'PENDING') ...[
                        const CircleAvatar(
                            radius: 24,
                            backgroundColor: C.amber,
                            child: Icon(Icons.access_time, size: 28, color: C.ink)),
                        const SizedBox(height: 6),
                        const Text('Menunggu Pembayaran',
                            style: TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                      ] else ...[
                        const CircleAvatar(
                            radius: 24,
                            backgroundColor: C.amber,
                            child: Icon(Icons.check, size: 28, color: C.ink)),
                        const SizedBox(height: 6),
                        const Text('Pembayaran Berhasil',
                            style: TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                      ],
                      Text(tgl(o.at),
                          style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ]),
                  ),
                ),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                  if (o.statusPayment == 'CANCELLED')
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDECEC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(Icons.info_outline, color: Colors.red.shade700, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Pesanan Dibatalkan',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: Colors.red.shade800)),
                            const SizedBox(height: 2),
                            Text(
                              o.cancelledReason != null && o.cancelledReason!.trim().isNotEmpty
                                  ? o.cancelledReason!
                                  : 'Pesanan ini telah dibatalkan oleh penjual.',
                              style: TextStyle(fontSize: 11, color: Colors.red.shade900),
                            ),
                          ]),
                        ),
                      ]),
                    )
                  else if (o.statusPayment == 'PENDING' && o.snapRedirectUrl != null)
                    Box(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [
                            Icon(Icons.payment, color: C.blue, size: 20),
                            SizedBox(width: 8),
                            Text('Pembayaran Belum Selesai',
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                          ]),
                          const SizedBox(height: 6),
                          const Text(
                            'Selesaikan pembayaran pesanan Anda melalui Midtrans Snap Sandbox.',
                            style: TextStyle(fontSize: 11, color: C.mute),
                          ),
                          const SizedBox(height: 12),
                          Btn('Bayar Sekarang (Midtrans Snap)',
                              onTap: () => push(
                                    context,
                                    MidtransSnapScreen(
                                      order: o,
                                      redirectUrl: o.snapRedirectUrl!,
                                      snapToken: o.snapToken ?? '',
                                      paymentId: o.paymentId ?? 0,
                                    ),
                                  )),
                        ],
                      ),
                    ),
                  Box(
                    child: Row(children: [
                      const Text('NO. PESANAN',
                          style: TextStyle(fontSize: 10, color: C.mute, letterSpacing: .5)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(o.id,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                      OutlinedButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: o.id));
                          ScaffoldMessenger.of(context)
                              .showSnackBar(const SnackBar(content: Text('Nomor pesanan disalin')));
                        },
                        style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                        child: const Text('Salin', style: TextStyle(fontSize: 11)),
                      ),
                    ]),
                  ),
                  if (o.statusPayment != 'CANCELLED') ...[
                    _sectionTitle(Icons.timeline, 'Status Pesanan'),
                    Box(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (var i = 0; i < _steps.length; i++) ...[
                          if (i > 0)
                            Expanded(
                                child: Padding(
                              padding: const EdgeInsets.only(top: 13),
                              child: Container(height: 2, color: i <= cur ? C.navy : C.line),
                            )),
                          Column(children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: i <= cur ? C.navy : C.field,
                              child: Icon(_steps[i].$1,
                                  size: 14, color: i <= cur ? Colors.white : C.sky),
                            ),
                            const SizedBox(height: 4),
                            Text(_steps[i].$2, style: const TextStyle(fontSize: 10)),
                          ]),
                        ],
                      ]),
                    ),
                  ],
                  _sectionTitle(Icons.inventory_2_outlined, 'Produk Dipesan'),
                  for (final l in o.lines)
                    Box(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(width: 48, height: 48, child: FishThumb(l.$1, compact: true)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(l.$1.name,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            Text('${l.$2}x · Grade ${l.$1.grade} · ${l.$1.type}',
                                style: const TextStyle(fontSize: 11, color: C.mute)),
                          ]),
                        ),
                        Text(rp(l.$1.price * l.$2),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                      ]),
                    ),
                  if (o.lines.isEmpty)
                    for (final n in o.names)
                      Box(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Text(n, style: const TextStyle(fontWeight: FontWeight.w700))),
                  _sectionTitle(Icons.location_on_outlined, 'Dikirim ke'),
                  Box(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.location_on_outlined, color: C.blue, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                            '${o.recipientName ?? (ApiService.currentBuyerName.isNotEmpty ? ApiService.currentBuyerName : "Pembeli")} · ${o.recipientPhone ?? (ApiService.currentBuyerPhone.isNotEmpty ? ApiService.currentBuyerPhone : "-")}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            o.shippingAddress ??
                                (ApiService.currentBuyerAddress.isNotEmpty
                                    ? ApiService.currentBuyerAddress
                                    : 'Alamat pengiriman pembeli'),
                            style: const TextStyle(fontSize: 11, color: C.mute),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                  Box(
                    child: Column(children: [
                      _row('Harga Ikan', o.subtotal),
                      _row('Ongkir (Live Fish Safe Delivery)', o.ship),
                      _row('Biaya Garansi', o.guarantee),
                      if (o.discount > 0) _row('Diskon Promo', -o.discount),
                      const Divider(color: C.line),
                      _row('Total Pembayaran', o.total, bold: true),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.account_balance_wallet_outlined, size: 14, color: C.mute),
                          const SizedBox(width: 6),
                          Text('Dibayar via ${o.payment}',
                              style: const TextStyle(fontSize: 11, color: C.mute)),
                        ]),
                      ),
                    ]),
                  ),
                  if (o.statusPayment != 'CANCELLED') ...[
                    Btn('Lacak Pesanan', onTap: () => push(context, StatusPengirimanScreen(o))),
                    const SizedBox(height: 10),
                  ],
                  GoldOutlineBtn('Unduh Invoice', onTap: () async {
                    final targetId = o.backendOrderId?.toString() ??
                        o.id.replaceAll(RegExp(r'\D'), '');
                    final url = Uri.parse(
                        '${ApiService.dashboardUrl}/invoice/$targetId');
                    try {
                      if (await canLaunchUrl(url)) {
                        await launchUrl(url, mode: LaunchMode.externalApplication);
                      } else {
                        await launchUrl(url);
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('Buka URL invoice: $url'),
                        ));
                      }
                    }
                  }),
                ]),
              ),
            ]);
          },
        ),
      );
}

// ───────────── Pesanan (tab) ─────────────
class OrdersScreen extends StatefulWidget {
  final bool back;
  const OrdersScreen({super.key, this.back = false});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    ordersRefreshTick.addListener(_onRefreshTick);
    _fetchOrders();
  }

  @override
  void dispose() {
    ordersRefreshTick.removeListener(_onRefreshTick);
    super.dispose();
  }

  void _onRefreshTick() {
    _fetchOrders();
  }

  Future<void> _fetchOrders() async {
    if (mounted) setState(() => _loading = true);
    final list = await ApiService.getBuyerOrders();
    if (ApiService.lastOrdersFetchOk) {
      cart.orders
        ..clear()
        ..addAll(list);
      cart.refresh();
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          AppHeader(
            'Pesanan Saya',
            back: widget.back,
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                tooltip: 'Segarkan',
                onPressed: _fetchOrders,
              ),
            ],
          ),
          Expanded(
            child: _loading && cart.orders.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(color: C.navy),
                  )
                : RefreshIndicator(
                    onRefresh: _fetchOrders,
                    color: C.navy,
                    child: ListenableBuilder(
                      listenable: cart,
                      builder: (context, _) {
                        if (cart.orders.isEmpty) {
                          return Center(
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.receipt_long_outlined, size: 48, color: C.mute),
                                  const SizedBox(height: 12),
                                  const Text('Belum ada pesanan',
                                      style: TextStyle(fontWeight: FontWeight.w700, color: C.mute)),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: _fetchOrders,
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: const Text('Segarkan Data'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: C.navy,
                                      side: const BorderSide(color: C.navy),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            for (final o in cart.orders)
                              GestureDetector(
                                onTap: () => push(context, DetailPesananScreen(o)),
                                child: Box(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Text(o.id, style: const TextStyle(fontWeight: FontWeight.w800)),
                                      const Spacer(),
                                      if (o.statusPayment == 'CANCELLED')
                                        const Pill('DIBATALKAN',
                                            bg: Color(0xFFFDECEC), fg: Colors.red)
                                      else if (o.statusPayment == 'PENDING')
                                        const Pill('MENUNGGU BAYAR', bg: C.amber, fg: C.ink)
                                      else
                                        Pill(TrackStepper.labels[o.step].toUpperCase()),
                                    ]),
                                    const SizedBox(height: 6),
                                    Text(o.names.join(', '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: C.mute, fontSize: 12)),
                                    const SizedBox(height: 12),
                                    if (o.statusPayment == 'CANCELLED')
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFDECEC),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          o.cancelledReason != null &&
                                                  o.cancelledReason!.trim().isNotEmpty
                                              ? 'Dibatalkan: ${o.cancelledReason}'
                                              : 'Pesanan dibatalkan oleh penjual.',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.red.shade700),
                                        ),
                                      )
                                    else
                                      TrackStepper(o.step),
                                    const SizedBox(height: 8),
                                    Row(children: [
                                      Text(rp(o.total),
                                          style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy)),
                                      const Spacer(),
                                      if (o.statusPayment == 'PENDING')
                                        Padding(
                                          padding: const EdgeInsets.only(right: 6),
                                          child: TextButton(
                                            onPressed: () async {
                                              if (o.snapRedirectUrl != null && o.paymentId != null) {
                                                await Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) => MidtransSnapScreen(
                                                      order: o,
                                                      redirectUrl: o.snapRedirectUrl!,
                                                      snapToken: o.snapToken ?? '',
                                                      paymentId: o.paymentId!,
                                                    ),
                                                  ),
                                                );
                                                _fetchOrders();
                                              } else if (o.backendOrderId != null) {
                                                final pRes = await ApiService.createMidtransPayment(o.backendOrderId!);
                                                if (pRes != null && pRes['redirectUrl'] != null) {
                                                  o.snapRedirectUrl = pRes['redirectUrl']?.toString();
                                                  o.snapToken = pRes['token']?.toString();
                                                  o.paymentId = (pRes['paymentId'] as num?)?.toInt();
                                                  if (context.mounted) {
                                                    await Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) => MidtransSnapScreen(
                                                          order: o,
                                                          redirectUrl: o.snapRedirectUrl!,
                                                          snapToken: o.snapToken ?? '',
                                                          paymentId: o.paymentId ?? 0,
                                                        ),
                                                      ),
                                                    );
                                                    _fetchOrders();
                                                  }
                                                }
                                              }
                                            },
                                            style: TextButton.styleFrom(
                                              backgroundColor: C.amber,
                                              foregroundColor: C.ink,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            child: const Text('Cek Status / Bayar',
                                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                          ),
                                        ),
                                      if (o.statusPayment != 'CANCELLED')
                                        TextButton(
                                            onPressed: () => push(context, StatusPengirimanScreen(o)),
                                            child: const Text('Lacak')),
                                    ]),
                                  ]),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ]),
      );
}

// ───────────── Notifikasi ─────────────
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});
  @override
  State<NotificationScreen> createState() => _NotifState();
}

class _NotifState extends State<NotificationScreen> {
  static const tabs = ['Semua', 'Lelang', 'Pesanan'];
  // (id, grup, kategori, ikon, warna, judul, isi, waktu)
  List<(int?, String, String, IconData, Color, String, String, String)> items = [];
  String tab = 'Semua';
  final read = <int>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLiveNotifications();
  }

  (String, String) _formatTimeGroup(String? rawIso) {
    if (rawIso == null || rawIso.isEmpty) return ('HARI INI', 'Baru saja');
    final dt = DateTime.tryParse(rawIso)?.toLocal();
    if (dt == null) return ('HARI INI', 'Baru saja');

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(dt.year, dt.month, dt.day);
    final dayDiff = today.difference(targetDay).inDays;

    final group = dayDiff <= 0
        ? 'HARI INI'
        : dayDiff == 1
            ? 'KEMARIN'
            : 'SEBELUMNYA';

    final diff = now.difference(dt);
    final timeStr = diff.inMinutes < 1
        ? 'Baru saja'
        : diff.inMinutes < 60
            ? '${diff.inMinutes} mnt'
            : diff.inHours < 24
                ? '${diff.inHours} jam'
                : '${diff.inDays} hr';

    return (group, timeStr);
  }

  Future<void> _loadLiveNotifications() async {
    if (mounted) setState(() => _loading = true);
    final live = await ApiService.getNotifications();
    if (!mounted) return;

    final List<(int?, String, String, IconData, Color, String, String, String)> liveItems = [];
    final readIdx = <int>{};

    for (final n in live) {
      final category = n['category']?.toString().toUpperCase() ?? 'ORDER';
      if (category == 'PROMO') continue;

      final title = n['title']?.toString() ?? 'Notifikasi Baru';
      final body = n['body']?.toString() ?? '';
      final id = (n['id'] as num?)?.toInt();
      final isRead = n['isRead'] == true;
      final (group, timeLabel) = _formatTimeGroup(n['createdAt']?.toString());

      final catClean = category == 'AUCTION' ? 'Lelang' : 'Pesanan';

      final icon = category == 'AUCTION'
          ? Icons.gavel
          : category == 'CLAIM' || title.toLowerCase().contains('klaim')
              ? (title.toLowerCase().contains('ditolak')
                  ? Icons.cancel_outlined
                  : Icons.verified_outlined)
              : Icons.inventory_2_outlined;

      final color = title.toLowerCase().contains('disetujui')
          ? const Color(0xFF2EAD5B)
          : title.toLowerCase().contains('ditolak') || title.toLowerCase().contains('dibatalkan')
              ? Colors.redAccent
              : C.blue;

      if (isRead) {
        readIdx.add(liveItems.length);
      }

      liveItems.add((
        id,
        group,
        catClean,
        icon,
        color,
        title,
        body,
        timeLabel,
      ));
    }

    setState(() {
      items = liveItems;
      read
        ..clear()
        ..addAll(readIdx);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final shown = [for (var i = 0; i < items.length; i++) if (tab == 'Semua' || items[i].$3 == tab) i];
    String? last;
    return Scaffold(
      body: Column(children: [
        AppHeader('Notifikasi',
            actions: [
              GestureDetector(
                onTap: () {
                  setState(() => read.addAll(List.generate(items.length, (i) => i)));
                  unreadNotifCount.value = 0;
                  ApiService.markAllNotificationsRead();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(8)),
                  child: const Text('Tandai Dibaca',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
            bottom: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final t in tabs)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => tab = t),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                        decoration: BoxDecoration(
                          color: tab == t ? C.amber : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: tab == t ? C.amber : Colors.white54),
                        ),
                        child: Text(t,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: tab == t ? C.ink : Colors.white)),
                      ),
                    ),
                  ),
              ]),
            )),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadLiveNotifications,
            child: _loading && items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : shown.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(32),
                        children: const [
                          SizedBox(height: 60),
                          Icon(Icons.notifications_none, size: 48, color: C.mute),
                          SizedBox(height: 12),
                          Text(
                            'Belum ada notifikasi',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: C.navy),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Notifikasi pesanan, klaim, dan lelang Anda akan muncul di sini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: C.mute),
                          ),
                        ],
                      )
                    : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                        for (final i in shown) ...[
                          if (items[i].$2 != last) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 10, bottom: 8),
                              child: Text(last = items[i].$2,
                                  style: const TextStyle(
                                      fontSize: 10, fontWeight: FontWeight.w800, color: C.mute, letterSpacing: 1)),
                            ),
                          ],
                          GestureDetector(
                            onTap: () {
                              final wasUnread = !read.contains(i);
                              setState(() => read.add(i));
                              if (wasUnread && unreadNotifCount.value > 0) {
                                unreadNotifCount.value = unreadNotifCount.value - 1;
                              }
                              final nid = items[i].$1;
                              if (nid != null) {
                                ApiService.markNotificationRead(nid);
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: read.contains(i) ? Colors.white : const Color(0xFFE6F0FC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: read.contains(i) ? C.line : C.sky),
                              ),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Stack(clipBehavior: Clip.none, children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                        color: items[i].$5, borderRadius: BorderRadius.circular(12)),
                                    child: Icon(items[i].$4, color: Colors.white, size: 20),
                                  ),
                                  if (!read.contains(i))
                                    const Positioned(
                                        left: -4, top: -4, child: CircleAvatar(radius: 4, backgroundColor: C.amber)),
                                ]),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(items[i].$6,
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                    const SizedBox(height: 2),
                                    Text(items[i].$7,
                                        style: const TextStyle(fontSize: 11, color: C.mute, height: 1.3)),
                                  ]),
                                ),
                                const SizedBox(width: 8),
                                Text(items[i].$8, style: const TextStyle(fontSize: 10, color: C.mute)),
                              ]),
                            ),
                          ),
                        ],
                      ]),
          ),
        ),
      ]),
    );
  }
}