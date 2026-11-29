import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';
import 'package:video_player/video_player.dart';
import 'account.dart';
import 'api_service.dart';
import 'core.dart';
import 'extra.dart';
import 'motion.dart';
import 'order.dart';

// ───────────── Tambah ke keranjang (dengan umpan balik) ─────────────
void addToCart(BuildContext context, Fish f) {
  final ok = cart.add(f);
  final nav = Navigator.of(context);
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 2),
    content: Text(ok ? '${f.name} masuk keranjang' : 'Stok ${f.name} hanya ${f.stock}'),
    action: ok
        ? SnackBarAction(
            label: 'Lihat',
            textColor: C.amber,
            onPressed: () =>
                nav.push(MaterialPageRoute(builder: (_) => const CartScreen())))
        : null,
  ));
  if (ok) HapticFeedback.lightImpact();
}

// ───────────── Ikon keranjang dengan badge ─────────────
class CartIcon extends StatelessWidget {
  final Color color;
  const CartIcon({super.key, this.color = Colors.white});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cart,
        builder: (context, _) => GestureDetector(
          onTap: () => push(context, const CartScreen()),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(Icons.shopping_cart_outlined, color: color, size: 24),
                if (cart.count > 0)
                  Positioned(
                    top: -4,
                    right: -6,
                    child: Bump(
                      trigger: cart.count,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: Colors.white, width: 1.2),
                        ),
                        child: Center(
                          child: Text(
                            '${cart.count}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final int badge;
  const _RoundIcon(this.icon, this.onTap, {this.badge = 0});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Pressable(
          onTap: onTap,
          scale: .9,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: C.line),
                    boxShadow: const [
                      BoxShadow(
                        color: C.shadow,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      )
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 20, color: C.navy),
                ),
                if (badge > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Bump(
                      trigger: badge,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$badge',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

// ───────────── Banner Promo / Hero Cupang ─────────────
class _HomeBanner extends StatelessWidget {
  const _HomeBanner();

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: .98,
      onTap: () => push(context, const SearchScreen()),
      child: Container(
        height: 165,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF071E3D),
              Color(0xFF0F3A63),
              Color(0xFF1B5E96),
            ],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x330F3A63),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Gambar Ikan Cupang di sisi kanan dengan fade gradien lembut
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 190,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/banner_betta.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    errorBuilder: (_, __, ___) => const SizedBox(),
                  ),
                  // Gradien lembut menyatu dengan warna navy di sebelah kiri
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            const Color(0xFF071E3D),
                            const Color(0xFF071E3D).withValues(alpha: 0.65),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.35, 0.85],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Konten teks di sebelah kiri
            Positioned(
              left: 18,
              top: 16,
              bottom: 16,
              right: 165,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: C.amber,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'KOLEKSI SPESIAL',
                      style: TextStyle(
                        color: C.ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cupang Hias\nBerkualitas',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Grade A & B Pilihan Terbaik',
                        style: TextStyle(
                          color: Color(0xFFD3E4F8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: 124,
                    height: 32,
                    child: Btn(
                      'Lihat Katalog',
                      gold: true,
                      height: 32,
                      icon: Icons.arrow_forward_rounded,
                      onTap: () => push(context, const SearchScreen()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────── Beranda ─────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  static const _whiteGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.white, Colors.white]);
  String cat = 'All';
  Timer? _notifTimer;

  @override
  void initState() {
    super.initState();
    _fetchData();
    _notifTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => ApiService.refreshUnreadNotifications(),
    );
  }

  @override
  void dispose() {
    _notifTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchData() async {
    fishStore.setLoading(true);
    final res = await ApiService.getProducts();
    if (mounted) {
      fishStore.setItems(res);
    }
    await ApiService.refreshUnreadNotifications();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: fishStore,
      builder: (context, _) {
        final cats = fishStore.categories;
        final list = fishes
            .where((f) =>
                cat == 'All' ||
                f.type.toLowerCase() == cat.toLowerCase() ||
                f.grade.toUpperCase() == cat.toUpperCase())
            .toList();

        return RefreshIndicator(
          color: C.amber,
          onRefresh: _fetchData,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                16, MediaQuery.of(context).padding.top + 8, 16, 24),
            children: [
              Reveal(
                child: Row(children: [
                  Image.asset('assets/images/logo.png', height: 56),
                  const Spacer(),
                  ListenableBuilder(
                    listenable: cart,
                    builder: (_, __) => _RoundIcon(Icons.shopping_cart_outlined,
                        () => push(context, const CartScreen()),
                        badge: cart.count),
                  ),
                  _RoundIcon(Icons.chat_bubble_outline,
                      () => push(context, const MessagesScreen())),
                  ValueListenableBuilder<int>(
                    valueListenable: unreadNotifCount,
                    builder: (_, unread, __) => _RoundIcon(
                      Icons.notifications_none,
                      () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotificationScreen(),
                          ),
                        );
                        ApiService.refreshUnreadNotifications();
                      },
                      badge: unread,
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Reveal(
                index: 1,
                child: Pressable(
                  scale: .98,
                  onTap: () => push(context, const SearchScreen()),
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: C.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Row(children: [
                      const SizedBox(width: 12),
                      const Icon(Icons.search, color: C.mute),
                      const SizedBox(width: 8),
                      const Expanded(
                          child: Text('Cari Cupang, Grade A/B/C, dll...',
                              style: TextStyle(
                                  color: Color(0xFF9AAABC), fontSize: 13))),
                      Container(
                        width: 72,
                        height: double.infinity,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            gradient: LinearGradient(
                                colors: [Color(0xFFE0A100), C.amber])),
                        child: const Text('Cari',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, color: C.ink)),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Reveal(index: 2, child: _HomeBanner()),
              const SizedBox(height: 12),
              Reveal(
                index: 3,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final c in cats)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Pressable(
                          scale: .93,
                          onTap: () {
                            if (cat != c) {
                              HapticFeedback.selectionClick();
                              setState(() => cat = c);
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: cat == c ? headerGradient : _whiteGradient,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: cat == c ? C.navy : C.line),
                            ),
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 280),
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: cat == c ? Colors.white : C.navy),
                              child: Text(c),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Reveal(
                index: 4,
                child: Row(children: [
                  const Text('Katalog Cupang',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const Spacer(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => push(context, const SearchScreen()),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text('Lihat Semua →',
                          style: TextStyle(
                              color: C.amberDark,
                              fontWeight: FontWeight.w700,
                              fontSize: 12)),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              // Tinggi grid berubah halus saat kategori diganti; kartu muncul bergantian.
              if (fishStore.loading && fishes.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator(color: C.navy)),
                )
              else if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: Text(
                      'Belum ada ikan di katalog saat ini.',
                      style: TextStyle(color: C.mute, fontWeight: FontWeight.w600),
                    ),
                  ),
                )
              else
                AnimatedSize(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: .7,
                    children: [
                      for (var i = 0; i < list.length; i++)
                        Reveal(
                          key: ValueKey('$cat-${list[i].id}'),
                          index: 5 + i,
                          child: FishCard(list[i]),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class FishCard extends StatelessWidget {
  final Fish f;
  const FishCard(this.f, {super.key});

  @override
  Widget build(BuildContext context) {
    void open() => push(context, ProductDetailScreen(f));
    return Pressable(
      scale: .97,
      onTap: open,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(color: C.shadow, blurRadius: 12, offset: Offset(0, 4))
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Hero(tag: 'fish-${f.id}', child: FishThumb(f)))),
          const SizedBox(height: 8),
          Text(f.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 2),
          Text(rp(f.price),
              style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 13)),
          const SizedBox(height: 6),
          // sebelumnya tanpa onTap sehingga tampak pudar (seperti nonaktif)
          Btn('Lihat', gold: true, height: 30, onTap: open),
        ]),
      ),
    );
  }
}

// ───────────── Pencarian + Filter ─────────────
class SearchScreen extends StatefulWidget {
  final String initial;
  const SearchScreen({super.key, this.initial = ''});
  @override
  State<SearchScreen> createState() => _SearchState();
}

class _SearchState extends State<SearchScreen> {
  static const maxPrice = 1000000.0;
  late final TextEditingController qc = TextEditingController(text: widget.initial);
  final minC = TextEditingController();
  final maxC = TextEditingController();
  RangeValues price = const RangeValues(0, maxPrice);
  String? cat;
  bool open = true;

  @override
  void dispose() {
    qc.dispose();
    minC.dispose();
    maxC.dispose();
    super.dispose();
  }

  void _syncFields() {
    minC.text = price.start > 0 ? price.start.round().toString() : '';
    maxC.text = price.end < maxPrice ? price.end.round().toString() : '';
  }

  void _fromFields() {
    final lo = (int.tryParse(minC.text) ?? 0).clamp(0, 1000000).toDouble();
    final hi = (int.tryParse(maxC.text) ?? 1000000).clamp(0, 1000000).toDouble();
    setState(() => price = lo <= hi ? RangeValues(lo, hi) : RangeValues(hi, lo));
  }

  void _reset() => setState(() {
        price = const RangeValues(0, maxPrice);
        cat = null;
        minC.clear();
        maxC.clear();
      });

  Widget _priceField(String hint, TextEditingController c) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          onChanged: (_) => _fromFields(),
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 10, right: 6),
              child: Center(
                  widthFactor: 1,
                  child: Text('Rp',
                      style: TextStyle(color: C.amber, fontWeight: FontWeight.w800, fontSize: 12))),
            ),
            isDense: true,
            filled: true,
            fillColor: const Color(0x22FFFFFF),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0x33FFFFFF))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0x33FFFFFF))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final q = qc.text.toLowerCase();
    final res = fishes
        .where((f) =>
            (f.name.toLowerCase().contains(q) || f.seller.toLowerCase().contains(q)) &&
            f.price >= price.start &&
            (price.end >= maxPrice || f.price <= price.end) &&
            (cat == null || f.grade == cat || f.cat.contains(cat!)))
        .toList();
    return Scaffold(
      body: Column(children: [
        WaveHeader(
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                const RoundBack(),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: qc,
                    autofocus: widget.initial.isEmpty,
                    onChanged: (_) => setState(() {}),
                    decoration: fieldDec('Cari cupang, peternak...',
                        prefix: const Icon(Icons.search, size: 20, color: C.mute)),
                  ),
                ),
              ]),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  gradient: darkCard, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  GestureDetector(
                    onTap: () => setState(() => open = !open),
                    child: Row(children: [
                      const Icon(Icons.tune, color: C.amber, size: 18),
                      const SizedBox(width: 6),
                      const Text('Filter',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      Icon(open ? Icons.expand_less : Icons.expand_more, color: Colors.white),
                    ]),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _reset,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white54)),
                      child: const Text('Reset Filter',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ]),
                if (open) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    const Text('Rentang Harga',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const Spacer(),
                    Text(
                        'Rp ${(price.start / 1000).round()}rb – ${price.end >= maxPrice ? 'Rp 1 jt+' : 'Rp ${(price.end / 1000).round()}rb'}',
                        style: const TextStyle(
                            color: C.amber, fontWeight: FontWeight.w700, fontSize: 12)),
                  ]),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: C.amber,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: C.amber,
                      overlayColor: const Color(0x33F5B400),
                    ),
                    child: RangeSlider(
                      values: price,
                      min: 0,
                      max: maxPrice,
                      divisions: 100,
                      onChanged: (v) {
                        setState(() => price = v);
                        _syncFields();
                      },
                    ),
                  ),
                  Row(children: [
                    _priceField('Min', minC),
                    const SizedBox(width: 10),
                    _priceField('Max', maxC),
                  ]),
                  const SizedBox(height: 12),
                  const Text('Grade', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  Row(children: [
                    for (final g in ['A', 'B', 'C'])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => cat = cat == g ? null : g),
                          child: Container(
                            height: 36,
                            margin: EdgeInsets.only(right: g == 'C' ? 0 : 8),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: cat == g ? C.amber : const Color(0x22FFFFFF),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0x44FFFFFF)),
                            ),
                            child: Text('Grade $g',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: cat == g ? C.ink : Colors.white)),
                          ),
                        ),
                      ),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 14),
            Row(children: [
              const Text('Hasil Pencarian',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const Spacer(),
              Pill('${res.length} Ditemukan', bg: C.field, fg: C.blue),
            ]),
            const SizedBox(height: 10),
            if (res.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Tidak ada ikan yang cocok')),
              ),
            for (final f in res)
              GestureDetector(
                onTap: () => push(context, ProductDetailScreen(f)),
                child: Box(
                  padding: const EdgeInsets.all(8),
                  child: Row(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                          width: 76,
                          height: 92,
                          child: FishThumb(f, badge: 'GRADE ${f.grade}')),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 92,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(f.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          const SizedBox(height: 4),
                          Text('Grade ${f.grade} · ${f.type}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: C.mute)),
                          const Spacer(),
                          Row(children: [
                            Expanded(
                              child: Text(rp(f.price),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800, color: C.navy, fontSize: 14)),
                            ),
                            GestureDetector(
                              onTap: () => addToCart(context, f),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  gradient: const LinearGradient(
                                      colors: [Color(0xFFE0A100), C.amber]),
                                ),
                                child: const Icon(Icons.shopping_cart_outlined,
                                    size: 18, color: C.ink),
                              ),
                            ),
                          ]),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ───────────── Detail Produk ─────────────
class FishHealthInfo {
  final int overall;
  final String statusLabel;
  final String statusFull;
  final Color color;
  final double fin;
  final double scale;
  final double motion;

  const FishHealthInfo({
    required this.overall,
    required this.statusLabel,
    required this.statusFull,
    required this.color,
    required this.fin,
    required this.scale,
    required this.motion,
  });

  static FishHealthInfo fromFish(Fish f) {
    final g = f.grade.toUpperCase();
    if (g == 'C') {
      return const FishHealthInfo(
        overall: 38,
        statusLabel: 'Kritis',
        statusFull: 'Kurang Sehat (38%)',
        color: Color(0xFFFF5252),
        fin: 0.35,
        scale: 0.42,
        motion: 0.36,
      );
    } else if (g == 'B') {
      return const FishHealthInfo(
        overall: 78,
        statusLabel: 'Cukup',
        statusFull: 'Cukup Sehat (78%)',
        color: Color(0xFF4FC3F7),
        fin: 0.76,
        scale: 0.82,
        motion: 0.78,
      );
    } else {
      return const FishHealthInfo(
        overall: 98,
        statusLabel: 'Sehat',
        statusFull: 'Sehat (98%)',
        color: C.amber,
        fin: 0.97,
        scale: 0.99,
        motion: 0.98,
      );
    }
  }
}

class ProductDetailScreen extends StatelessWidget {
  final Fish f;
  const ProductDetailScreen(this.f, {super.key});

  Widget _bar(String label, double v, {Color color = C.amber}) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          SizedBox(
              width: 104,
              child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  color: color,
                  backgroundColor: Colors.white24),
            ),
          ),
          SizedBox(
              width: 38,
              child: Text('${(v * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11))),
        ]),
      );

  Widget _info(String k, String v) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: const TextStyle(fontSize: 10, color: C.mute)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final health = FishHealthInfo.fromFish(f);
    return Scaffold(
        body: ListView(padding: EdgeInsets.zero, children: [
          SizedBox(
            height: 320,
            child: Stack(children: [
              Positioned.fill(
                child: Hero(
                  tag: 'fish-${f.id}',
                  child: f.photoUrl != null && f.photoUrl!.isNotEmpty
                      ? Image.network(
                          f.photoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const DecoratedBox(
                              decoration: BoxDecoration(gradient: darkCard)),
                        )
                      : const DecoratedBox(
                          decoration: BoxDecoration(gradient: darkCard)),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x66000000),
                        Colors.transparent,
                        Colors.transparent,
                        Color(0x59000000),
                      ],
                      stops: [0.0, 0.25, 0.75, 1.0],
                    ),
                  ),
                ),
              ),
              if (f.photoUrl == null || f.photoUrl!.isEmpty)
                const Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.set_meal, size: 70, color: C.orange),
                  SizedBox(height: 4),
                  Text('Foto Ikan', style: TextStyle(color: Colors.white54)),
                ])),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
                  child: Row(children: [
                    const RoundBack(),
                    const Spacer(),
                    const CartIcon(),
                  ]),
                ),
              ),
            ]),
          ),
          Transform.translate(
            offset: const Offset(0, -24),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
              decoration: const BoxDecoration(
                color: C.bg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, children: [
                  Pill('GRADE ${f.grade}',
                      bg: health.color,
                      fg: f.grade.toUpperCase() == 'C' ? Colors.white : C.ink),
                  Pill(f.type.toUpperCase(), bg: C.field, fg: C.blue),
                  const Pill('MALE', bg: C.field, fg: C.blue),
                ]),
                const SizedBox(height: 10),
                Text('${f.name} – Grade ${f.grade}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Row(children: [
                  Text(rp(f.price),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w800, color: C.navy)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: const Color(0xFFFFF6DD),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: C.amber)),
                    child: Text('Stock: ${f.stock}',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: C.amberDark)),
                  ),
                ]),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      gradient: darkCard, borderRadius: BorderRadius.circular(20)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                            color: C.amber, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.memory, size: 18, color: C.ink),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('AI Health & Grade\nScanner',
                            style: TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: const Color(0x22FFFFFF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white24)),
                        child: const Text('✓ Terverifikasi',
                            style: TextStyle(color: Colors.white, fontSize: 9)),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Row(children: [
                      SizedBox(
                        width: 88,
                        height: 88,
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox.expand(
                              child: CircularProgressIndicator(
                                  value: health.overall / 100,
                                  strokeWidth: 8,
                                  color: health.color,
                                  backgroundColor: Colors.white24)),
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            Text('${health.overall}%',
                                style: const TextStyle(
                                    color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
                            Text(health.statusLabel,
                                style: const TextStyle(color: Colors.white70, fontSize: 9)),
                          ]),
                        ]),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Health Status:',
                              style: TextStyle(color: Colors.white70, fontSize: 11)),
                          Text(health.statusFull,
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                          const SizedBox(height: 6),
                          const Text('Grade Assessment:',
                              style: TextStyle(color: Colors.white70, fontSize: 11)),
                          const SizedBox(height: 3),
                          Pill('GRADE ${f.grade}',
                              bg: health.color,
                              fg: f.grade.toUpperCase() == 'C' ? Colors.white : C.ink),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    _bar('Pola Sirip', health.fin, color: health.color),
                    _bar('Kebersihan Sisik', health.scale, color: health.color),
                    _bar('Keaktifan Gerak', health.motion, color: health.color),
                    const SizedBox(height: 10),
                    const Text(
                        '*Analisis berdasarkan pola sirip, kebersihan sisik, dan keaktifan gerakan pada video terbaru.',
                        style: TextStyle(color: Colors.white54, fontSize: 9, fontStyle: FontStyle.italic)),
                  ]),
                ),
                const SizedBox(height: 16),
                const Text('Deskripsi', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(f.desc, style: const TextStyle(color: C.mute, fontSize: 13, height: 1.4)),
                const SizedBox(height: 12),
                Row(children: [
                  _info('Umur', f.ageText),
                  const SizedBox(width: 8),
                  _info('Ukuran', 'medium'),
                ]),
                const SizedBox(height: 16),
              ]),
            ),
          ),
        ]),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: [BoxShadow(color: C.shadow, blurRadius: 14)],
          ),
          child: SafeArea(
            top: false,
            child: Row(children: [
              GestureDetector(
                onTap: () => push(context, ChatScreen(seller: f.seller, initials: 'PB')),
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: C.line)),
                  child: const Icon(Icons.chat_bubble_outline, color: C.navy),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Btn('Beli Sekarang',
                    icon: Icons.arrow_forward,
                    onTap: () {
                      // tidak menambah jumlah lagi bila sudah ada di keranjang
                      cart.buyNow(f);
                      push(context, const CartScreen());
                    }),
              ),
            ]),
          ),
        ),
      );
  }
}

// ───────────── Lelang Live ─────────────
class AuctionScreen extends StatefulWidget {
  final bool tab;
  const AuctionScreen({super.key, this.tab = false});
  @override
  State<AuctionScreen> createState() => _AuctionState();
}

class _AuctionState extends State<AuctionScreen> {
  late final Timer _timer;
  Timer? _pollTimer;
  int secs = 300;
  int current = 0;
  int minStep = 2000;
  int selectedStep = 2000;
  bool isEndedStatus = false;
  bool resultShown = false;
  int? auctionId;
  int? auctionOrderId;
  int? auctionProductId;
  String auctionGrade = 'A';
  String auctionCategory = 'Cupang';
  String lotTitle = 'Lelang Cupang Hias';
  String lotSeller = 'Peternak eCupFish · Lot #1';
  String? productPhoto;
  String? productVideo;
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isVideoMuted = true;
  String? _loadedVideoUrl;
  final bids = <MapEntry<String, int>>[];

  PusherChannelsFlutter? _pusher;
  String? _subscribedChannel;

  bool get ended => isEndedStatus || secs == 0;

  @override
  void initState() {
    super.initState();
    _loadAuctionFromBackend();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || ended) return;
      setState(() => secs--);
      if (secs == 0) {
        _pollAuctionState();
      }
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || ended || auctionId == null) return;
      _pollAuctionState();
    });
  }

  bool _isCurrentUser({int? userId, String? name}) {
    if (userId != null && ApiService.currentBuyerId != null) {
      return userId == ApiService.currentBuyerId;
    }
    if (name != null && name.isNotEmpty) {
      return name.toLowerCase() == ApiService.currentBuyerName.toLowerCase() ||
          name == 'Anda';
    }
    return false;
  }

  void _onAuctionEnded({
    int? winnerId,
    String? winnerName,
    required int finalPrice,
    int? orderId,
  }) {
    if (!mounted) return;
    if (orderId != null) auctionOrderId = orderId;

    final isMe = _isCurrentUser(userId: winnerId, name: winnerName) ||
        (winnerId == null &&
            (winnerName == null || winnerName.isEmpty) &&
            bids.isNotEmpty &&
            bids.first.key == 'Anda');

    setState(() {
      isEndedStatus = true;
      secs = 0;
      current = finalPrice;
      if (winnerName != null && winnerName.isNotEmpty) {
        final displayName = isMe ? 'Anda' : winnerName;
        if (bids.isEmpty || bids.first.key != displayName) {
          bids.insert(0, MapEntry(displayName, finalPrice));
        }
      }
    });

    if (resultShown) return;
    resultShown = true;

    if (isMe) {
      push(
        context,
        MenangLelangScreen(
          amount: finalPrice,
          orderId: auctionOrderId,
          productId: auctionProductId,
          grade: auctionGrade,
          category: auctionCategory,
          title: lotTitle,
          seller: lotSeller,
          photoUrl: productPhoto,
        ),
      );
    } else {
      final hasWinner = winnerName != null && winnerName.isNotEmpty;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(children: [
            Icon(Icons.gavel_rounded, color: C.navy),
            SizedBox(width: 8),
            Text('Lelang Berakhir', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          ]),
          content: Text(
            hasWinner
                ? 'Sesi lelang telah ditutup oleh penjual.\nPemenang: $winnerName dengan tawaran ${rp(finalPrice)}.'
                : 'Sesi lelang telah ditutup tanpa ada pemenang.',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _pollAuctionState() async {
    final id = auctionId;
    if (id == null) return;
    final a = await ApiService.getAuctionById(id);
    if (!mounted || a == null) return;

    final status = a['status']?.toString() ?? 'LIVE';
    final cur = (a['currentPrice'] as num?)?.toInt() ?? current;
    final rawBids = a['bids'] as List<dynamic>? ?? [];
    final loadedBids = <MapEntry<String, int>>[];
    for (final b in rawBids) {
      final bidderId = (b['bidder']?['id'] as num?)?.toInt();
      final rawName = b['bidder']?['name']?.toString() ?? 'Pembeli';
      final displayName = _isCurrentUser(userId: bidderId, name: rawName) ? 'Anda' : rawName;
      final amt = (b['amount'] as num?)?.toInt() ?? cur;
      loadedBids.add(MapEntry(displayName, amt));
    }

    int nextSecs = secs;
    if (a['endsAt'] != null) {
      final end = DateTime.tryParse(a['endsAt'].toString());
      if (end != null) {
        final s = end.difference(DateTime.now()).inSeconds;
        nextSecs = s > 0 ? s : 0;
      }
    }

    setState(() {
      current = cur;
      secs = status == 'ENDED' || status == 'CANCELLED' ? 0 : nextSecs;
      if (a['orderId'] != null) {
        auctionOrderId = (a['orderId'] as num?)?.toInt();
      }
      if (loadedBids.isNotEmpty) {
        bids
          ..clear()
          ..addAll(loadedBids);
      }
    });

    if (status == 'ENDED' || status == 'CANCELLED') {
      final winnerId = (a['winnerId'] as num?)?.toInt() ?? (a['winner']?['id'] as num?)?.toInt();
      final winnerName = a['winner']?['name']?.toString();
      _onAuctionEnded(
        winnerId: winnerId,
        winnerName: winnerName,
        finalPrice: cur,
        orderId: (a['orderId'] as num?)?.toInt(),
      );
    }
  }

  Future<void> _initVideo(String rawUrl) async {
    final fullUrl = ApiService.resolveUrl(rawUrl);
    if (_loadedVideoUrl == fullUrl && _videoController != null) return;
    _loadedVideoUrl = fullUrl;

    try {
      final old = _videoController;
      final uri = Uri.parse(fullUrl);
      final ctrl = VideoPlayerController.networkUrl(uri);
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(0);
      await ctrl.play();

      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _videoController = ctrl;
        _isVideoInitialized = true;
        _isVideoMuted = true;
      });
      await old?.dispose();
    } catch (e) {
      debugPrint('Error init auction video: $e');
    }
  }

  Future<void> _initPusher(int id) async {
    final chName = 'auction-$id';
    if (_subscribedChannel == chName) return;

    try {
      _pusher = PusherChannelsFlutter.getInstance();
      await _pusher!.init(
        apiKey: '806a72be37ea010e55cd',
        cluster: 'ap1',
        useTLS: true,
        onEvent: (event) {
          if (event.channelName == chName) {
            _handleIncomingAuctionEvent(event.eventName, event.data);
          }
        },
      );
      await _pusher!.subscribe(channelName: chName);
      await _pusher!.connect();
      _subscribedChannel = chName;
    } catch (e) {
      debugPrint('Error init pusher for auction: $e');
    }
  }

  void _handleIncomingAuctionEvent(String eventName, dynamic rawData) {
    try {
      Map<String, dynamic> data;
      if (rawData is String) {
        data = jsonDecode(rawData);
      } else if (rawData is Map) {
        data = Map<String, dynamic>.from(rawData);
      } else {
        return;
      }

      if (eventName == 'auction:bid') {
        final newPrice = (data['currentPrice'] as num?)?.toInt();
        final rawBid = data['bid'];
        if (newPrice != null && mounted) {
          setState(() {
            current = newPrice;
            if (rawBid != null) {
              final rawBidder = rawBid['bidder'];
              final bidderId = (rawBidder?['id'] as num?)?.toInt();
              final bidderName = rawBidder?['name']?.toString() ?? 'Penawar';
              final isMe = _isCurrentUser(userId: bidderId, name: bidderName);
              final displayName = isMe ? 'Anda' : bidderName;
              final amt = (rawBid['amount'] as num?)?.toInt() ?? newPrice;

              if (bids.isEmpty || bids.first.value != amt || bids.first.key != displayName) {
                if (bids.isNotEmpty && bids.first.value == amt) {
                  bids[0] = MapEntry(displayName, amt);
                } else {
                  bids.insert(0, MapEntry(displayName, amt));
                }
              }
            }
            if (data['endsAt'] != null) {
              final end = DateTime.tryParse(data['endsAt'].toString());
              if (end != null) {
                final s = end.difference(DateTime.now()).inSeconds;
                secs = s > 0 ? s : 0;
              }
            }
          });
        }
      } else if (eventName == 'auction:ended') {
        if (!mounted) return;
        final finalPrice = (data['finalPrice'] as num?)?.toInt() ?? current;
        final winnerId = (data['winnerId'] as num?)?.toInt() ??
            (data['winner']?['id'] as num?)?.toInt();
        final winnerName = data['winner']?['name']?.toString() ?? '';
        final orderId = (data['orderId'] as num?)?.toInt();
        _onAuctionEnded(
          winnerId: winnerId,
          winnerName: winnerName,
          finalPrice: finalPrice,
          orderId: orderId,
        );
      }
    } catch (e) {
      debugPrint('Error handle auction event: $e');
    }
  }

  Future<void> _loadAuctionFromBackend() async {
    final list = await ApiService.getAuctions();
    if (!mounted || list.isEmpty) return;

    final a = list.firstWhere(
      (item) => item['status'] == 'LIVE',
      orElse: () => list.first,
    );

    final prod = a['product'];
    final grade = ApiService.resolveGrade(prod?['tier'], prod?['grade']);
    final cur = (a['currentPrice'] as num?)?.toInt() ?? (a['startPrice'] as num?)?.toInt() ?? 0;
    final stp = (a['bidIncrement'] as num?)?.toInt() ?? 2000;

    int s = 300;
    if (a['endsAt'] != null) {
      final end = DateTime.tryParse(a['endsAt'].toString());
      if (end != null) {
        s = end.difference(DateTime.now()).inSeconds;
        if (s < 0) s = 0;
      }
    }

    String? photo;
    String? video;
    if (prod != null && prod['media'] is List && (prod['media'] as List).isNotEmpty) {
      final mediaList = prod['media'] as List;
      for (final m in mediaList) {
        if (m['type'] == 'VIDEO' && video == null) {
          video = m['url']?.toString();
        } else if (m['type'] == 'PHOTO' && m['isCover'] == true) {
          photo = m['url']?.toString();
        }
      }
      if (photo == null) {
        for (final m in mediaList) {
          if (m['type'] == 'PHOTO') {
            photo = m['url']?.toString();
            break;
          }
        }
      }
      if (photo == null && mediaList[0]['type'] != 'VIDEO') {
        photo = mediaList[0]['url']?.toString();
      }
    }
    final resolvedPhoto =
        (photo != null && photo.isNotEmpty) ? ApiService.resolveUrl(photo) : null;

    if (video != null && video.isNotEmpty) {
      _initVideo(video);
    }

    final rawBids = a['bids'] as List<dynamic>? ?? [];
    final loadedBids = <MapEntry<String, int>>[];
    for (final b in rawBids) {
      final bidderId = (b['bidder']?['id'] as num?)?.toInt();
      final name = b['bidder']?['name']?.toString() ?? 'Pembeli';
      final displayName = _isCurrentUser(userId: bidderId, name: name) ? 'Anda' : name;
      final amt = (b['amount'] as num?)?.toInt() ?? cur;
      loadedBids.add(MapEntry(displayName, amt));
    }
    if (loadedBids.isEmpty && a['winner'] != null) {
      final wId = (a['winner']?['id'] as num?)?.toInt();
      final wName = a['winner']?['name']?.toString() ?? 'Pemenang';
      loadedBids.add(MapEntry(_isCurrentUser(userId: wId, name: wName) ? 'Anda' : wName, cur));
    }

    final statusStr = a['status']?.toString() ?? 'LIVE';
    final alreadyEnded = statusStr == 'ENDED' || statusStr == 'CANCELLED';
    if (alreadyEnded) {
      s = 0;
    }

    setState(() {
      auctionId = a['id'];
      auctionOrderId = a['orderId'] as int?;
      auctionProductId = (prod?['id'] as num?)?.toInt();
      auctionGrade = grade;
      auctionCategory = prod?['category']?['name']?.toString() ?? 'Cupang';
      lotTitle = 'Lelang ${prod?['name'] ?? 'Cupang'} · Grade $grade';
      lotSeller =
          '${a['seller']?['sellerProfile']?['businessName'] ?? a['seller']?['name'] ?? ApiService.storeName} · Lot #${a['auctionCode'] ?? a['id']}';
      current = cur;
      minStep = stp;
      selectedStep = stp;
      secs = s;
      isEndedStatus = alreadyEnded;
      if (alreadyEnded) resultShown = true;
      productPhoto = resolvedPhoto;
      productVideo = video;
      bids
        ..clear()
        ..addAll(loadedBids);
    });

    if (a['id'] != null) {
      _initPusher(a['id']);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    _pollTimer?.cancel();
    _videoController?.dispose();
    if (_subscribedChannel != null) {
      try {
        _pusher?.unsubscribe(channelName: _subscribedChannel!);
      } catch (_) {}
    }
    super.dispose();
  }

  String get clock {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(secs ~/ 3600)}:${two(secs % 3600 ~/ 60)}:${two(secs % 60)}';
  }

  void _bid([int? customAmount]) async {
    if (ended) return;
    final nextAmount = customAmount ?? (current + selectedStep);
    final previousCurrent = current;
    setState(() {
      current = nextAmount;
      bids.insert(0, MapEntry('Anda', nextAmount));
    });

    if (auctionId != null) {
      final res = await ApiService.placeBid(auctionId!, nextAmount);
      if (res != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Tawaran berhasil dipasang: ${rp(nextAmount)}!'),
              backgroundColor: const Color(0xFF1B5E96),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        if (mounted) {
          setState(() {
            current = previousCurrent;
            bids.removeWhere((b) => b.key == 'Anda' && b.value == nextAmount);
          });
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ApiService.lastError ?? 'Gagal menempatkan tawaran.'),
              backgroundColor: Colors.red.shade700,
            ),
          );
          _loadAuctionFromBackend();
        }
      }
    }
  }

  Widget _pill(Widget child, {Color? bg, Color? border}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg ?? const Color(0x33000000),
          borderRadius: BorderRadius.circular(20),
          border: border == null ? null : Border.all(color: border),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final winner = bids.isNotEmpty ? bids.first : null;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0B2E50), Color(0xFF14497A), Color(0xFF1B5E96)])),
        child: Column(children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: RefreshIndicator(
                onRefresh: _loadAuctionFromBackend,
                color: C.amber,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  children: [
                    Row(children: [
                      if (!widget.tab) ...[const RoundBack(), const SizedBox(width: 12)],
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(lotTitle,
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
                          Text(lotSeller,
                              style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ]),
                      ),
                      GestureDetector(
                        // demo: ketuk pewaktu untuk melompat ke akhir lelang
                        onTap: () => setState(() => secs = secs > 3 ? 3 : secs),
                        child: ended
                            ? _pill(
                                const Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.hourglass_bottom, size: 14, color: Color(0xFFFFB4A8)),
                                  SizedBox(width: 4),
                                  Text('BERAKHIR',
                                      style: TextStyle(
                                          color: Color(0xFFFFB4A8),
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11)),
                                ]),
                                border: const Color(0xFFB5574A))
                            : _pill(
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  const Icon(Icons.hourglass_empty, size: 14, color: C.amber),
                                  const SizedBox(width: 4),
                                  Text(clock,
                                      style: const TextStyle(
                                          color: C.amber, fontWeight: FontWeight.w800, fontSize: 12)),
                                ]),
                                border: C.amber),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Container(
                      height: 220,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF2E7CC4), Color(0xFF1B5E96)]),
                        border: Border.all(color: C.sky, width: 1.5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(children: [
                        Positioned.fill(
                          child: (_isVideoInitialized &&
                                  _videoController != null &&
                                  _videoController!.value.isInitialized)
                              ? GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      if (_videoController!.value.isPlaying) {
                                        _videoController!.pause();
                                      } else {
                                        _videoController!.play();
                                      }
                                    });
                                  },
                                  child: FittedBox(
                                    fit: BoxFit.cover,
                                    clipBehavior: Clip.hardEdge,
                                    child: SizedBox(
                                      width: _videoController!.value.size.width > 0
                                          ? _videoController!.value.size.width
                                          : 16,
                                      height: _videoController!.value.size.height > 0
                                          ? _videoController!.value.size.height
                                          : 9,
                                      child: VideoPlayer(_videoController!),
                                    ),
                                  ),
                                )
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: (productPhoto != null && productPhoto!.isNotEmpty)
                                      ? Image.network(
                                          ApiService.resolveUrl(productPhoto!),
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Image.asset(
                                            'assets/images/banner_betta.png',
                                            fit: BoxFit.cover,
                                          ),
                                        )
                                      : Image.asset(
                                          'assets/images/banner_betta.png',
                                          fit: BoxFit.cover,
                                        ),
                                ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x66000000),
                                    Colors.transparent,
                                    Color(0x99000000),
                                  ],
                                  stops: const [0.0, 0.45, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          top: 10,
                          child: ended
                              ? _pill(const Text('● SELESAI',
                                  style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800)))
                              : _pill(
                                  const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.fiber_manual_record, color: Colors.white, size: 10),
                                      SizedBox(width: 4),
                                      Text('LIVE STREAM',
                                          style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                                    ],
                                  ),
                                  bg: Colors.red),
                        ),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (productVideo != null &&
                                  productVideo!.isNotEmpty &&
                                  !_isVideoInitialized)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                  margin: const EdgeInsets.only(right: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0x77000000),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'Memuat video...',
                                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              if (_isVideoInitialized && _videoController != null)
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _isVideoMuted = !_isVideoMuted;
                                      _videoController?.setVolume(_isVideoMuted ? 0 : 1.0);
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0x66000000),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Icon(
                                      _isVideoMuted ? Icons.volume_off : Icons.volume_up,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              _pill(const Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.visibility_outlined, size: 12, color: Colors.white),
                                SizedBox(width: 4),
                                Text('1,2K', style: TextStyle(color: Colors.white, fontSize: 10)),
                              ])),
                            ],
                          ),
                        ),
                        if (_isVideoInitialized &&
                            _videoController != null &&
                            !_videoController!.value.isPlaying)
                          Center(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _videoController!.play();
                                });
                              },
                              child: const CircleAvatar(
                                radius: 26,
                                backgroundColor: Color(0x77000000),
                                child: Icon(Icons.play_arrow, color: Colors.white, size: 34),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                                color: const Color(0x99062040),
                                borderRadius: BorderRadius.circular(12)),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(bids.isEmpty ? 'Harga Awal' : 'Penawaran Tertinggi',
                                      style: const TextStyle(color: Colors.white70, fontSize: 10)),
                                  Text(rp(current),
                                      style: const TextStyle(
                                          color: C.amber, fontWeight: FontWeight.w800, fontSize: 20)),
                                ]),
                              ),
                              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                const Text('Oleh', style: TextStyle(color: Colors.white70, fontSize: 10)),
                                Text(winner == null ? 'Belum ada penawar' : winner.key,
                                    style: TextStyle(
                                        color: winner == null ? Colors.white70 : Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: winner == null ? 11 : 13)),
                              ]),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    Row(children: [
                      const Text('Riwayat Penawaran',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                      const Spacer(),
                      Pill('${bids.length} bid'),
                    ]),
                    const SizedBox(height: 10),
                    if (bids.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                        decoration: BoxDecoration(
                          color: const Color(0x1AFFFFFF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.gavel_rounded, color: Colors.white54, size: 28),
                            SizedBox(height: 8),
                            Text(
                              'Belum ada penawar',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Jadilah penawar pertama untuk memenangkan lelang!',
                              style: TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                      )
                    else
                      for (var i = 0; i < bids.take(5).length; i++)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0x22FFFFFF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: i == 0 ? C.amber : Colors.white24),
                          ),
                          child: Row(children: [
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: i == 0 && ended ? C.amber : Colors.white,
                              child: Text(
                                  bids[i].key == 'Anda'
                                      ? 'A'
                                      : (bids[i].key.isNotEmpty ? bids[i].key[0].toUpperCase() : '?'),
                                  style: const TextStyle(
                                      color: C.navy, fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(
                                    i == 0 && ended ? '${bids[i].key} 🏆 Pemenang' : bids[i].key,
                                    style: const TextStyle(
                                        color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                                Text(
                                    i == 0 && ended
                                        ? 'Lelang berakhir'
                                        : (i == 0 ? 'Tawaran terbaru' : '${i * 2 + 1} mnt lalu'),
                                    style: const TextStyle(color: Colors.white54, fontSize: 10)),
                              ]),
                            ),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              if (i == 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: C.amber, borderRadius: BorderRadius.circular(6)),
                                  child: const Text('TERTINGGI',
                                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: C.ink)),
                                ),
                              Text(rp(bids[i].value),
                                  style: TextStyle(
                                      color: i == 0 ? C.amber : Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14)),
                            ]),
                          ]),
                        ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: ended
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: const Color(0xFFFDECEC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.shade100)),
                        child: Row(children: [
                          const Icon(Icons.info_outline, size: 18, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text.rich(TextSpan(children: [
                              const TextSpan(text: 'Lelang ini sudah berakhir. Pemenangnya adalah '),
                              TextSpan(
                                  text: winner == null ? 'Tidak ada penawar' : winner.key,
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                              if (winner != null) ...[
                                const TextSpan(text: ' dengan penawaran '),
                                TextSpan(
                                    text: rp(current),
                                    style: const TextStyle(fontWeight: FontWeight.w800)),
                              ],
                              const TextSpan(text: '.'),
                            ]), style: const TextStyle(fontSize: 11, color: Color(0xFF8A2A22))),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      Btn('Lihat lelang lainnya', onTap: () {
                        if (widget.tab) {
                          _loadAuctionFromBackend();
                        } else {
                          Navigator.popUntil(context, (r) => r.isFirst);
                        }
                      }),
                    ])
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        const Text('Tempatkan Penawaran',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        const Spacer(),
                        Text('Kenaikan minimum ${rp(minStep)}',
                            style: const TextStyle(fontSize: 10, color: C.mute)),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        for (final v in [minStep, minStep * 2, minStep * 5])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => selectedStep = v),
                              child: Container(
                                height: 40,
                                margin: EdgeInsets.only(right: v == minStep * 5 ? 0 : 8),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  gradient: selectedStep == v ? headerGradient : null,
                                  color: selectedStep == v ? null : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: selectedStep == v ? C.navy : C.line),
                                ),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Text('+${rp(v).replaceFirst('Rp ', '')}',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: selectedStep == v ? Colors.white : C.navy)),
                                  if (selectedStep == v) ...[
                                    const SizedBox(width: 4),
                                    const Icon(Icons.star, size: 11, color: C.amber),
                                  ],
                                ]),
                              ),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        const Text('Bid Anda', style: TextStyle(fontSize: 12, color: C.mute)),
                        const Spacer(),
                        Text(rp(current + selectedStep),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 20, color: C.navy)),
                      ]),
                      const SizedBox(height: 10),
                      Btn('Tempatkan Bid', onTap: _bid),
                    ]),
            ),
          ),
        ]),
      ),
    );
  }
}
