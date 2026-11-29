import 'package:flutter/material.dart';
import 'motion.dart';

/// Warna utama eCupFish (diambil dari logo)
class C {
  static const navy = Color(0xFF0F3A63);
  static const blue = Color(0xFF1E6AA8);
  static const sky = Color(0xFF8DB8E8);
  static const skySoft = Color(0x598DB8E8);
  static const field = Color(0xFFEAF2FD);
  static const line = Color(0xFFD5E3F5);
  static const amber = Color(0xFFF5B400);
  static const amberDark = Color(0xFFC98F00);
  static const orange = Color(0xFFFF914D);
  static const bg = Color(0xFFF1F6FD);
  static const ink = Color(0xFF14283D);
  static const mute = Color(0xFF6B7F95);
  static const shadow = Color(0x1A0F3A63);
}

const headerGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [C.navy, C.blue],
);

const darkCard = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0F3A63), Color(0xFF1B5E96)],
);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
        seedColor: C.blue, primary: C.blue, secondary: C.amber),
    scaffoldBackgroundColor: C.bg,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final p in TargetPlatform.values) p: const SmoothPageTransitions(),
    }),
  );
}

Future<T?> push<T>(BuildContext c, Widget w) => Navigator.push<T>(c, smoothRoute<T>(w));

String rp(int v) =>
    'Rp ${v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}';

// ───────────────────────── DATA ─────────────────────────

class Fish {
  final String id, name, seller, type, grade, cat, desc;
  final int price, reviews, stock;
  final double rating;
  final String? photoUrl;
  final int? ageMonths;
  const Fish(this.id, this.name, this.seller, this.type, this.grade, this.cat,
      this.price, this.rating, this.reviews, this.desc,
      {this.stock = 5, this.photoUrl, this.ageMonths});

  String get ageText => '${ageMonths ?? 4} Bulan';
}

class FishStore extends ChangeNotifier {
  List<Fish> _items = [];
  bool _loading = true;
  String? _error;
  List<String> _categories = ['All'];

  List<Fish> get items => _items;
  bool get loading => _loading;
  String? get error => _error;
  List<String> get categories => _categories;

  void setItems(List<Fish> newItems) {
    _items = List.of(newItems);
    final Set<String> types = {'All'};
    for (final f in newItems) {
      if (f.type.isNotEmpty) types.add(f.type);
    }
    _categories = types.toList();
    _error = null;
    _loading = false;
    notifyListeners();
  }

  void setLoading(bool val) {
    _loading = val;
    notifyListeners();
  }
}

final fishStore = FishStore();

List<Fish> get fishes => fishStore.items;

/// Rincian pesanan sebelum dibayar (dari keranjang atau dari lelang).
class Draft {
  final List<(Fish, int)> lines;
  final List<String> names;
  final int subtotal, ship, guarantee, discount;
  final String recipientName;
  final String recipientPhone;
  final String shippingAddress;

  const Draft(
    this.lines,
    this.names,
    this.subtotal, {
    this.ship = 35000,
    this.guarantee = 15000,
    this.discount = 0,
    this.recipientName = '',
    this.recipientPhone = '',
    this.shippingAddress = '',
  });

  Draft copyWith({
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
    int? ship,
    int? guarantee,
    int? discount,
  }) =>
      Draft(
        lines,
        names,
        subtotal,
        ship: ship ?? this.ship,
        guarantee: guarantee ?? this.guarantee,
        discount: discount ?? this.discount,
        recipientName: recipientName ?? this.recipientName,
        recipientPhone: recipientPhone ?? this.recipientPhone,
        shippingAddress: shippingAddress ?? this.shippingAddress,
      );

  int get total => subtotal + ship + guarantee - discount;
}

class Order {
  final String id, payment;
  final List<String> names;
  final List<(Fish, int)> lines;
  final int subtotal, ship, guarantee, discount, total;
  final DateTime at;
  int step; // 0 dibayar/diproses, 1 diproses, 2 dikirim, 3 tiba
  int? backendOrderId;
  int? paymentId;
  String? snapRedirectUrl;
  String? snapToken;
  String statusPayment; // 'PENDING' | 'PAID' | 'CANCELLED'
  String? recipientName;
  String? recipientPhone;
  String? shippingAddress;
  String? courier;
  String? trackingNumber;
  String? cancelledReason;

  Order(
    this.id,
    this.payment,
    this.names,
    this.lines,
    this.subtotal,
    this.ship,
    this.guarantee,
    this.discount,
    this.total,
    this.at, {
    this.step = 0,
    this.backendOrderId,
    this.paymentId,
    this.snapRedirectUrl,
    this.snapToken,
    this.statusPayment = 'PAID',
    this.recipientName,
    this.recipientPhone,
    this.shippingAddress,
    this.courier,
    this.trackingNumber,
    this.cancelledReason,
  });
}

class Cart extends ChangeNotifier {
  final Map<Fish, int> items = {};
  final Set<Fish> selected = {};
  final List<Order> orders = [];

  int get count => items.values.fold(0, (a, b) => a + b);
  List<Fish> get chosen => items.keys.where(selected.contains).toList();
  int get chosenCount => chosen.fold(0, (a, f) => a + items[f]!);
  int get subtotal => chosen.fold(0, (a, f) => a + f.price * items[f]!);
  bool get allSelected => items.isNotEmpty && items.keys.every(selected.contains);

  /// Tambah 1 ke keranjang. Mengembalikan false bila stok sudah habis.
  bool add(Fish f) {
    final q = items[f] ?? 0;
    if (q >= f.stock) return false;
    items[f] = q + 1;
    selected.add(f);
    notifyListeners();
    return true;
  }

  /// Kurangi jumlah, minimal 1. Untuk menghapus item pakai [remove].
  void dec(Fish f) {
    final q = items[f] ?? 0;
    if (q <= 1) return;
    items[f] = q - 1;
    notifyListeners();
  }

  void remove(Fish f) {
    items.remove(f);
    selected.remove(f);
    notifyListeners();
  }

  /// Dipakai tombol "Beli Sekarang": pastikan ikan ada di keranjang & terpilih
  /// tanpa menambah jumlahnya setiap kali ditekan.
  void buyNow(Fish f) {
    if (items.containsKey(f)) {
      selected.add(f);
      notifyListeners();
    } else {
      add(f);
    }
  }

  /// Mengembalikan item yang baru dihapus (tombol "Urungkan").
  void restore(Fish f, int qty, bool wasSelected) {
    items[f] = qty.clamp(1, f.stock).toInt();
    if (wasSelected) selected.add(f);
    notifyListeners();
  }

  void toggle(Fish f) {
    selected.contains(f) ? selected.remove(f) : selected.add(f);
    notifyListeners();
  }

  void toggleAll(bool v) {
    v ? selected.addAll(items.keys) : selected.clear();
    notifyListeners();
  }

  void toggleSeller(String seller, bool v) {
    for (final f in items.keys.where((f) => f.seller == seller)) {
      v ? selected.add(f) : selected.remove(f);
    }
    notifyListeners();
  }

  Draft draft({int discount = 0}) => Draft(
        [for (final f in chosen) (f, items[f]!)],
        [for (final f in chosen) f.name],
        subtotal,
        discount: discount,
      );

  // Draft yang sudah dibuat jadi pesanan (cegah pesanan ganda saat tombol
  // "Konfirmasi Pembayaran" ditekan dua kali).
  final Map<Draft, Order> _placed = {};

  Order place(
    Draft d,
    String payment, {
    String? customId,
    int? backendOrderId,
    int? paymentId,
    String? snapRedirectUrl,
    String? snapToken,
    String statusPayment = 'PAID',
  }) {
    final done = _placed[d];
    if (done != null) return done;
    final o = Order(
      customId ?? '#ECF-${DateTime.now().millisecondsSinceEpoch % 100000000}',
      payment,
      d.names,
      d.lines,
      d.subtotal,
      d.ship,
      d.guarantee,
      d.discount,
      d.total,
      DateTime.now(),
      backendOrderId: backendOrderId,
      paymentId: paymentId,
      snapRedirectUrl: snapRedirectUrl,
      snapToken: snapToken,
      statusPayment: statusPayment,
      recipientName: d.recipientName,
      recipientPhone: d.recipientPhone,
      shippingAddress: d.shippingAddress,
    );
    orders.insert(0, o);
    _placed[d] = o;
    for (final l in d.lines) {
      items.remove(l.$1);
      selected.remove(l.$1);
    }
    notifyListeners();
    return o;
  }

  void cancel(Order o) {
    orders.remove(o);
    notifyListeners();
  }

  void advance(Order o) {
    if (o.step < 3) o.step++;
    notifyListeners();
  }

  void setOrderStep(Order o, int step) {
    o.step = step;
    notifyListeners();
  }

  void refresh() {
    notifyListeners();
  }
}

final cart = Cart();
final ValueNotifier<int> ordersRefreshTick = ValueNotifier<int>(0);
final ValueNotifier<int> unreadNotifCount = ValueNotifier<int>(0);

// ───────────────────────── HEADER GELOMBANG ─────────────────────────

Path _wave(Size s, double dy) {
  final h = s.height - 8 + dy;
  return Path()
    ..moveTo(0, 0)
    ..lineTo(0, h - 14)
    ..quadraticBezierTo(s.width * .24, h - 34, s.width * .52, h - 16)
    ..quadraticBezierTo(s.width * .8, h + 2, s.width, h - 18)
    ..lineTo(s.width, 0)
    ..close();
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _wave(size, 0);
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _GoldWave extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gold = Paint()..color = C.amber;
    canvas.drawPath(_wave(size, 7), gold);
    final band = Paint()..color = const Color(0xFF3F86C7);
    canvas.drawPath(_wave(size, 3), band);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Latar navy dengan tepi bergelombang dan garis emas (sesuai desain).
class WaveHeader extends StatelessWidget {
  final Widget child;
  const WaveHeader({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _GoldWave())),
        ClipPath(
          clipper: _WaveClipper(),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.only(bottom: 48),
            decoration: const BoxDecoration(gradient: headerGradient),
            child: child,
          ),
        ),
      ]);
}

class RoundBack extends StatelessWidget {
  const RoundBack({super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.maybePop(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
              color: Color(0x33FFFFFF), shape: BoxShape.circle),
          child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
        ),
      );
}

/// Header halaman: tombol kembali + judul (+ konten opsional di bawahnya).
class AppHeader extends StatelessWidget {
  final String title;
  final Widget? bottom;
  final bool back;
  final List<Widget> actions;
  const AppHeader(this.title,
      {super.key, this.bottom, this.back = true, this.actions = const []});

  @override
  Widget build(BuildContext context) => WaveHeader(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(children: [
              Row(children: [
                if (back) ...[const RoundBack(), const SizedBox(width: 12)],
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 18)),
                ),
                ...actions,
              ]),
              if (bottom != null) ...[const SizedBox(height: 12), bottom!],
            ]),
          ),
        ),
      );
}

/// AppBar polos bergaris emas, untuk layar sekunder.
PreferredSizeWidget gradAppBar(String title,
        {List<Widget> actions = const [], bool back = true}) =>
    AppBar(
      automaticallyImplyLeading: back,
      title: Text(title,
          style: const TextStyle(
              fontWeight: FontWeight.w700, color: Colors.white, fontSize: 17)),
      centerTitle: false,
      foregroundColor: Colors.white,
      actions: actions,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(3),
        child: SizedBox(height: 3, width: double.infinity, child: ColoredBox(color: C.amber)),
      ),
      flexibleSpace:
          Container(decoration: const BoxDecoration(gradient: headerGradient)),
    );

// ───────────────────────── WIDGET UMUM ─────────────────────────

class Box extends StatelessWidget {
  final Widget child;
  final EdgeInsets margin;
  final EdgeInsets padding;
  const Box(
      {super.key,
      required this.child,
      this.margin = const EdgeInsets.only(bottom: 12),
      this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(color: C.shadow, blurRadius: 12, offset: Offset(0, 4))
          ],
        ),
        child: child,
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const Pill(this.text, {super.key, this.bg = C.amber, this.fg = C.ink});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: TextStyle(
                color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

class Btn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool gold;
  final IconData? icon;
  final double height;
  const Btn(this.label,
      {super.key, this.onTap, this.gold = false, this.icon, this.height = 50});

  @override
  Widget build(BuildContext context) {
    final small = height < 40;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: onTap == null ? .5 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          width: double.infinity,
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(small ? 10 : 14),
            gradient: gold
                ? const LinearGradient(colors: [Color(0xFFE0A100), C.amber, Color(0xFFE0A100)])
                : const LinearGradient(colors: [C.navy, C.blue]),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(small ? 10 : 14),
            onTap: onTap,
            child: Center(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(label,
                    style: TextStyle(
                        color: gold ? C.ink : Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: small ? 12 : 15)),
                if (icon != null) ...[
                  const SizedBox(width: 6),
                  Icon(icon, size: small ? 14 : 18, color: gold ? C.ink : Colors.white)
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol garis emas (mis. "Google").
class GoldOutlineBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const GoldOutlineBtn(this.label, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: C.amber, width: 1.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(label,
              style: const TextStyle(
                  color: C.amberDark, fontWeight: FontWeight.w700, fontSize: 15)),
        ),
      );
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});
  @override
  Widget build(BuildContext context) => const Row(children: [
        Expanded(child: Divider(color: C.line)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 10),
          child: Text('ATAU MASUK DENGAN',
              style: TextStyle(fontSize: 10, color: C.mute, letterSpacing: 1)),
        ),
        Expanded(child: Divider(color: C.line)),
      ]);
}

/// Teks "Belum punya akun? Daftar di sini." dengan tautan emas.
class LinkLine extends StatelessWidget {
  final String text, link;
  final VoidCallback onTap;
  const LinkLine(this.text, this.link, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Center(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$text ', style: const TextStyle(color: C.mute)),
              TextSpan(
                  text: link,
                  style: const TextStyle(
                      color: C.amberDark, fontWeight: FontWeight.w700)),
            ]), style: const TextStyle(fontSize: 12)),
          ),
        ),
      );
}

InputDecoration fieldDec(String hint,
        {Widget? suffix, Widget? prefix, String? error, Color fill = Colors.white}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9AAABC), fontSize: 13),
      errorText: error,
      suffixIcon: suffix,
      prefixIcon: prefix,
      filled: true,
      fillColor: fill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: C.blue, width: 1.5)),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: C.line)),
    );

Widget fieldLabel(String t, {bool required = false}) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: t),
        if (required)
          const TextSpan(text: ' *', style: TextStyle(color: Colors.red)),
      ]), style: const TextStyle(fontWeight: FontWeight.w600, color: C.navy, fontSize: 14)),
    );

/// Kolom isian berlabel. [password] menambah ikon gembok + tombol mata.
class LField extends StatefulWidget {
  final String label, hint;
  final TextEditingController? controller;
  final bool password, required;
  final String? helper, prefixText;
  final TextInputType? keyboard;
  final IconData? icon;
  final Color fill;
  final ValueChanged<String>? onChanged;
  const LField(this.label,
      {super.key,
      this.hint = '',
      this.controller,
      this.password = false,
      this.required = false,
      this.helper,
      this.prefixText,
      this.keyboard,
      this.icon,
      this.fill = Colors.white,
      this.onChanged});

  @override
  State<LField> createState() => _LFieldState();
}

class _LFieldState extends State<LField> {
  bool hide = true;

  @override
  Widget build(BuildContext context) {
    final icon = widget.icon ?? (widget.password ? Icons.lock_outline : null);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      fieldLabel(widget.label, required: widget.required),
      TextField(
        controller: widget.controller,
        obscureText: widget.password && hide,
        keyboardType: widget.keyboard,
        onChanged: widget.onChanged,
        decoration: fieldDec(
          widget.hint,
          fill: widget.fill,
          prefix: icon != null
              ? Icon(icon, size: 18, color: C.navy)
              : (widget.prefixText != null
                  ? Padding(
                      padding: const EdgeInsets.only(left: 14, right: 6),
                      child: Center(
                          widthFactor: 1,
                          child: Text(widget.prefixText!,
                              style: const TextStyle(color: C.mute))))
                  : null),
          suffix: widget.password
              ? IconButton(
                  icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      size: 18, color: C.mute),
                  onPressed: () => setState(() => hide = !hide),
                )
              : null,
        ),
      ),
      if (widget.helper != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            const Icon(Icons.info, size: 13, color: C.blue),
            const SizedBox(width: 6),
            Text(widget.helper!, style: const TextStyle(fontSize: 11, color: C.mute)),
          ]),
        ),
    ]);
  }
}

Widget errorBanner(String msg) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFFDECEC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.shade200)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.error_outline, color: Colors.red, size: 20),
        const SizedBox(width: 8),
        Expanded(
            child: Text(msg,
                style: const TextStyle(fontSize: 12, color: Color(0xFFB3261E)))),
      ]),
    );

/// Placeholder foto ikan (ganti dengan Image.asset / Image.network foto asli).
class FishThumb extends StatelessWidget {
  final Fish f;
  final bool compact;
  final double? height;
  final String? badge;
  const FishThumb(this.f, {super.key, this.compact = false, this.height, this.badge});

  Widget _defaultThumb() => Center(
        child: compact
            ? const Icon(Icons.set_meal, size: 26, color: C.orange)
            : const FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.set_meal, size: 40, color: C.orange),
                  SizedBox(height: 4),
                  Text('Foto Ikan',
                      style: TextStyle(color: Color(0x99FFFFFF), fontSize: 11)),
                ]),
              ),
      );

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        width: double.infinity,
        decoration: const BoxDecoration(gradient: darkCard),
        child: Stack(children: [
          Positioned.fill(
            child: f.photoUrl != null && f.photoUrl!.isNotEmpty
                ? (f.photoUrl!.startsWith('http://') || f.photoUrl!.startsWith('https://')
                    ? Image.network(
                        f.photoUrl!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        errorBuilder: (_, __, ___) => _defaultThumb(),
                      )
                    : Image.asset(
                        f.photoUrl!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        errorBuilder: (_, __, ___) => _defaultThumb(),
                      ))
                : _defaultThumb(),
          ),
          if (!compact && badge != null)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(8)),
                child: Text(badge!,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      );
}

class TrackStepper extends StatelessWidget {
  final int step;
  const TrackStepper(this.step, {super.key});
  static const labels = ['Dibayar', 'Diproses', 'Dikirim', 'Tiba'];

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Expanded(
                  child: Padding(
                padding: const EdgeInsets.only(top: 11),
                child: Container(
                    height: 2, color: i <= step ? C.amber : Colors.black12),
              )),
            Column(children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: i <= step ? C.amber : Colors.black12,
                child: const Icon(Icons.check, size: 14, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(labels[i], style: const TextStyle(fontSize: 10)),
            ]),
          ],
        ],
      );
}

String tgl(DateTime d, {bool jam = true}) {
  const bln = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  final t = '${d.day} ${bln[d.month - 1]} ${d.year}';
  if (!jam) return t;
  return '$t, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
