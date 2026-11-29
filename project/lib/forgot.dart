import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api_service.dart';
import 'auth.dart';
import 'core.dart';

/// Lupa Kata Sandi Pembeli (BUYER) - 3 Langkah Terpisah:
/// Layar 1: Input email + tombol "Kirim Kode"
/// Layar 2: Input kode OTP 6 digit + hitung mundur 60 detik + tombol "Verifikasi Kode"
/// Layar 3: Input kata sandi baru & konfirmasi + tombol "Ubah Kata Sandi"
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotState();
}

class _ForgotState extends State<ForgotPasswordScreen> {
  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _codeRegex = RegExp(r'^\d{6}$');

  int step = 0; // 0 = email, 1 = verifikasi OTP, 2 = sandi baru
  final email = TextEditingController();
  final code = TextEditingController();
  final p1 = TextEditingController();
  final p2 = TextEditingController();

  String? err;
  String? infoBanner;
  bool loading = false;
  int cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    email.dispose();
    code.dispose();
    p1.dispose();
    p2.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (cooldown <= 1) {
        t.cancel();
        setState(() => cooldown = 0);
      } else {
        setState(() => cooldown--);
      }
    });
  }

  String get maskedEmail {
    final v = email.text.trim();
    final i = v.indexOf('@');
    if (i < 2) return v.isEmpty ? 'email Anda' : v;
    return '${v.substring(0, 2)}***${v.substring(i)}';
  }

  Future<void> _sendCode({bool isResend = false}) async {
    final addr = email.text.trim();
    if (!_emailRegex.hasMatch(addr)) {
      setState(() => err = 'Masukkan format email yang valid.');
      return;
    }

    setState(() {
      loading = true;
      err = null;
    });

    final (ok, message) = await ApiService.forgotPassword(addr);
    if (!mounted) return;

    setState(() => loading = false);
    if (ok) {
      _startCooldown();
      if (isResend) code.clear();
      setState(() {
        step = 1;
        infoBanner = isResend
            ? 'Kode verifikasi baru telah dikirim ke $maskedEmail.'
            : message;
      });
    } else {
      setState(() => err = message);
    }
  }

  Future<void> _verifyCode() async {
    final addr = email.text.trim();
    final kode = code.text.trim();

    if (!_codeRegex.hasMatch(kode)) {
      setState(() => err = 'Masukkan kode verifikasi 6 digit angka.');
      return;
    }

    setState(() {
      loading = true;
      err = null;
    });

    final (ok, message) = await ApiService.verifyResetCode(
      email: addr,
      code: kode,
    );
    if (!mounted) return;

    setState(() => loading = false);
    if (ok) {
      setState(() {
        step = 2;
        infoBanner = null;
        err = null;
      });
    } else {
      setState(() => err = message);
    }
  }

  Future<void> _resetPassword() async {
    final addr = email.text.trim();
    final kode = code.text.trim();
    final pass1 = p1.text;
    final pass2 = p2.text;

    String? e;
    if (pass1.length < 8) {
      e = 'Kata sandi baru minimal 8 karakter.';
    } else if (pass1 != pass2) {
      e = 'Konfirmasi kata sandi tidak sama.';
    }

    setState(() => err = e);
    if (e != null) return;

    setState(() {
      loading = true;
      err = null;
    });

    final (ok, message) = await ApiService.resetPassword(
      email: addr,
      code: kode,
      newPassword: pass1,
    );
    if (!mounted) return;

    setState(() => loading = false);
    if (ok) {
      ApiService.logout();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => route.isFirst,
      );
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF15803D),
          content: Text(message),
        ),
      );
    } else {
      setState(() => err = message);
    }
  }

  Widget _icon(IconData i) => Center(
        child: CircleAvatar(
            radius: 28, backgroundColor: C.field, child: Icon(i, color: C.blue)),
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Center(
            child: Text(t,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
      );

  Widget _hint(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: C.mute, fontSize: 12)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: Column(children: [
          const AppHeader('Lupa Kata Sandi'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Row(children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                    decoration: BoxDecoration(
                        color: i <= step ? C.blue : C.line,
                        borderRadius: BorderRadius.circular(4)),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(22), children: [
              if (err != null) errorBanner(err!),
              if (infoBanner != null && step == 1 && err == null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: C.field,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.sky),
                  ),
                  child: Row(children: [
                    const Icon(Icons.mark_email_read_outlined, color: C.blue, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        infoBanner!,
                        style: const TextStyle(
                            fontSize: 12, color: C.navy, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ]),
                ),
              // ── Langkah 1: Input Email ──
              if (step == 0) ...[
                _icon(Icons.mail_outline),
                _title('Lupa Kata Sandi?'),
                _hint('Masukkan email akun pembeli Anda. Kami akan mengirimkan kode verifikasi 6 digit ke email tersebut.'),
                LField('Email',
                    hint: 'Contoh: nama@email.com',
                    icon: Icons.mail_outline,
                    controller: email,
                    keyboard: TextInputType.emailAddress,
                    fill: C.field),
                const SizedBox(height: 18),
                Btn(
                  loading ? 'Mengirim...' : 'Kirim Kode',
                  onTap: loading ? null : () => _sendCode(),
                ),
                if (loading) ...[
                  const SizedBox(height: 14),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
              // ── Langkah 2: Verifikasi OTP 6 Digit ──
              if (step == 1) ...[
                _icon(Icons.verified_user_outlined),
                _title('Masukkan Kode OTP'),
                _hint('Masukkan kode verifikasi 6 digit yang telah dikirim ke $maskedEmail.'),
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text('Kode Verifikasi (6 Digit)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.ink)),
                ),
                TextField(
                  controller: code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 10),
                  decoration: fieldDec('••••••', fill: C.field).copyWith(counterText: ''),
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: (cooldown > 0 || loading)
                        ? null
                        : () => _sendCode(isResend: true),
                    child: Text(
                      cooldown > 0
                          ? 'Kirim ulang kode (${cooldown}s)'
                          : 'Kirim ulang kode',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: (cooldown > 0 || loading) ? C.mute : C.blue,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Btn(
                  loading ? 'Memverifikasi...' : 'Verifikasi Kode',
                  onTap: loading ? null : _verifyCode,
                ),
                if (loading) ...[
                  const SizedBox(height: 14),
                  const Center(child: CircularProgressIndicator()),
                ],
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: loading
                        ? null
                        : () => setState(() {
                              step = 0;
                              err = null;
                              infoBanner = null;
                            }),
                    child: const Text('Ganti alamat email',
                        style: TextStyle(fontSize: 12, color: C.mute)),
                  ),
                ),
              ],
              // ── Langkah 3: Buat Kata Sandi Baru ──
              if (step == 2) ...[
                _icon(Icons.lock_reset_outlined),
                _title('Buat Kata Sandi Baru'),
                _hint('Kode OTP terverifikasi. Silakan masukkan kata sandi baru untuk akun $maskedEmail.'),
                LField('Kata Sandi Baru',
                    hint: 'Minimal 8 karakter',
                    password: true,
                    controller: p1,
                    fill: C.field),
                LField('Konfirmasi Kata Sandi',
                    hint: 'Ulangi kata sandi baru',
                    password: true,
                    controller: p2,
                    fill: C.field),
                const SizedBox(height: 18),
                Btn(
                  loading ? 'Menyimpan...' : 'Ubah Kata Sandi',
                  onTap: loading ? null : _resetPassword,
                ),
                if (loading) ...[
                  const SizedBox(height: 14),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ]),
          ),
        ]),
      );
}
