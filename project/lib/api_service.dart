import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'core.dart';

class ApiService {
  static const String _envApiUrl =
      String.fromEnvironment('API_URL', defaultValue: '');
  static const String _envDashboardUrl =
      String.fromEnvironment('DASHBOARD_URL', defaultValue: '');
  static const String _envGoogleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID', defaultValue: '');
  static bool _googleInitialized = false;
  static String? _detectedAndroidBaseUrl;

  /// Base URL cerdas:
  /// - Bisa di-override via `--dart-define=API_URL=http://<IP>:3000`
  /// - Web / Windows / iOS: http://localhost:3000
  /// - Android HP Fisik (via kabel USB `adb reverse tcp:3000 tcp:3000`): http://localhost:3000
  /// - Android Emulator (otomatis terdeteksi jika localhost gagal): http://10.0.2.2:3000
  static String get baseUrl {
    if (_envApiUrl.isNotEmpty) return _envApiUrl;
    if (kIsWeb) return 'http://localhost:3000';
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return _detectedAndroidBaseUrl ?? 'http://localhost:3000';
    }
    return 'http://localhost:3000';
  }

  /// URL Dashboard Web untuk Invoice:
  /// - Saat hosting/production gunakan `--dart-define=DASHBOARD_URL=https://admin.domainanda.com`
  /// - Jika tidak disetel (mode lokal), fallback ke port :3001 dari [baseUrl]
  static String get dashboardUrl {
    if (_envDashboardUrl.isNotEmpty) {
      return _envDashboardUrl.endsWith('/')
          ? _envDashboardUrl.substring(0, _envDashboardUrl.length - 1)
          : _envDashboardUrl;
    }
    return baseUrl.replaceFirst(':3000', ':3001');
  }

  /// Deteksi otomatis backend terbaik untuk Android (HP fisik USB vs Emulator)
  static Future<void> detectBestBaseUrl() async {
    if (_envApiUrl.isNotEmpty || kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;

    for (final candidate in const ['http://localhost:3000', 'http://10.0.2.2:3000']) {
      try {
        final res = await http
            .get(Uri.parse('$candidate/'))
            .timeout(const Duration(milliseconds: 900));
        if (res.statusCode == 200) {
          _detectedAndroidBaseUrl = candidate;
          debugPrint('ApiService detected backend at $candidate');
          return;
        }
      } catch (_) {}
    }
  }

  /// Konversi URL media menjadi URL penuh
  static String resolveUrl(String? pathOrUrl) {
    if (pathOrUrl == null || pathOrUrl.isEmpty) return '';
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return pathOrUrl;
    }
    final clean = pathOrUrl.startsWith('/') ? pathOrUrl : '/$pathOrUrl';
    return '$baseUrl$clean';
  }

  /// Alias agar kompatibel dengan pemanggilan resolveMediaUrl
  static String resolveMediaUrl(String? pathOrUrl) => resolveUrl(pathOrUrl);

  /// Konversi Grade backend (CONTEST / PLAYER / PET atau tier) menjadi Grade A, B, C
  static String resolveGrade(dynamic tier, dynamic grade) {
    final t = tier?.toString().toUpperCase().trim();
    if (t == 'A' || t == 'B' || t == 'C') return t!;
    final g = grade?.toString().toUpperCase().trim();
    if (g == 'CONTEST') return 'A';
    if (g == 'PLAYER') return 'B';
    if (g == 'PET') return 'C';
    return 'A'; // default Grade A
  }

  static String _pickPhotoUrl(List<dynamic> mediaList) {
    if (mediaList.isEmpty) return '';
    final coverPhoto = mediaList.cast<dynamic>().firstWhere(
          (m) => m['type'] == 'PHOTO' && m['isCover'] == true,
          orElse: () => null,
        );
    if (coverPhoto != null && coverPhoto['url'] != null) {
      return resolveUrl(coverPhoto['url'].toString());
    }
    final anyPhoto = mediaList.cast<dynamic>().firstWhere(
          (m) => m['type'] == 'PHOTO',
          orElse: () => null,
        );
    if (anyPhoto != null && anyPhoto['url'] != null) {
      return resolveUrl(anyPhoto['url'].toString());
    }
    final fallback = mediaList.firstWhere(
      (m) => m['isCover'] == true && m['type'] != 'VIDEO',
      orElse: () => mediaList.first,
    );
    if (fallback != null && fallback['type'] != 'VIDEO' && fallback['url'] != null) {
      return resolveUrl(fallback['url'].toString());
    }
    return '';
  }

  /// Ambil daftar produk riil dari backend Express
  static Future<List<Fish>> getProducts() async {
    try {
      final uri = Uri.parse('$baseUrl/api/products?limit=50');
      final res = await http.get(uri).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final list = json['data'] as List<dynamic>?;
        if (list != null && list.isNotEmpty) {
          return list.map((item) {
            final mediaList = item['media'] as List<dynamic>? ?? [];
            final photo = _pickPhotoUrl(mediaList);

            final g = resolveGrade(item['tier'], item['grade']);
            final type = item['category']?.toString() ??
                item['categorySlug']?.toString() ??
                'Plakat';

            final ratingRaw = (item['ratingAvg'] as num?)?.toDouble() ?? 0.0;
            final rating = ratingRaw > 0 ? ratingRaw : 5.0;

            final desc = item['healthDescription']?.toString() ??
                item['notes']?.toString() ??
                'Ikan Cupang kualitas Grade $g. Form proporsional dan warna cerah terawat.';

            final ageMonths = (item['ageMonths'] as num?)?.toInt();

            return Fish(
              item['id'].toString(),
              item['name']?.toString() ?? 'Cupang Hias',
              item['seller']?['name']?.toString() ?? storeName,
              type,
              g, // Grade: 'A', 'B', atau 'C'
              'Grade $g', // Cat
              (item['price'] as num?)?.toInt() ?? 50000,
              rating,
              (item['reviewCount'] as num?)?.toInt() ?? 0,
              desc,
              stock: (item['stock'] as num?)?.toInt() ?? 5,
              photoUrl: photo.isNotEmpty ? photo : null,
              ageMonths: ageMonths,
            );
          }).toList();
        }
      }
    } catch (e) {
      debugPrint('ApiService.getProducts error: $e');
    }
    return [];
  }

  /// Ambil daftar lelang aktif dari backend
  static Future<List<dynamic>> getAuctions() async {
    try {
      final uri = Uri.parse('$baseUrl/api/auctions');
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        return json['data'] as List<dynamic>? ?? [];
      }
    } catch (e) {
      debugPrint('ApiService.getAuctions error: $e');
    }
    return [];
  }

  /// Ambil detail satu sesi lelang terbaru (GET /api/auctions/:id)
  static Future<Map<String, dynamic>?> getAuctionById(int id) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auctions/$id');
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['data'] is Map) {
          return Map<String, dynamic>.from(json['data']);
        }
      }
    } catch (e) {
      debugPrint('ApiService.getAuctionById error: $e');
    }
    return null;
  }

  /// Tempatkan tawaran lelang (POST /api/auctions/:id/bids)
  static Future<Map<String, dynamic>?> placeBid(int auctionId, int amount) async {
    try {
      final token = await ensureBuyerToken();
      final uri = Uri.parse('$baseUrl/api/auctions/$auctionId/bids');
      final res = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'amount': amount,
          'bidderName': currentBuyerName,
        }),
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200 || res.statusCode == 201) {
        final json = jsonDecode(res.body);
        return json['data'] as Map<String, dynamic>?;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Tawaran belum memenuhi syarat (${res.statusCode})';
        } catch (_) {
          lastError = 'Tawaran belum memenuhi syarat';
        }
      }
    } catch (e) {
      lastError = 'Koneksi lelang error: $e';
      debugPrint('ApiService.placeBid error: $e');
    }
    return null;
  }

  static String? _buyerToken;
  static String? _refreshToken;
  static String? lastError;

  /// Nama toko resmi dari Dashboard Admin (Pengaturan Toko)
  static String storeName = 'eCupFish Betta Farm';
  static int? storeSellerId;

  static String get storeInitials {
    final parts = storeName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'EC';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Ambil nama toko terbaru dari backend (GET /api/store)
  static Future<String> fetchStoreName() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/store'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final data = json['data'];
        if (data is Map) {
          final bn = data['businessName']?.toString().trim();
          if (bn != null && bn.isNotEmpty) {
            storeName = bn;
          }
          final sid = data['sellerId'];
          if (sid is int) storeSellerId = sid;
        }
      }
    } catch (e) {
      debugPrint('ApiService.fetchStoreName error: $e');
    }
    return storeName;
  }

  /// Profil pembeli aktif dari mobile (dinamis sesuai akun/checkout)
  static int? currentBuyerId;
  static String currentBuyerName = 'OKTA';
  static String currentBuyerUsername = '';
  static String currentBuyerEmail = 'okta-0447@ecupfish.com';
  static String currentBuyerPhone = '0812-3456-7890';
  static String? currentBuyerPhotoUrl;
  static String currentBuyerAddress =
      'Jl. Merdeka No. 45, RT 03/RW 02, Sumber Rejeki, Malang, Jawa Timur 65162';

  static void _applyUser(dynamic u) {
    if (u is! Map) return;
    if (u['id'] is num) {
      currentBuyerId = (u['id'] as num).toInt();
    }
    if (u['name'] != null && u['name'].toString().isNotEmpty) {
      currentBuyerName = u['name'].toString();
    }
    currentBuyerUsername = u['username']?.toString() ?? '';
    if (u['email'] != null && u['email'].toString().isNotEmpty) {
      currentBuyerEmail = u['email'].toString();
    }
    if (u['phoneNumber'] != null && u['phoneNumber'].toString().isNotEmpty) {
      currentBuyerPhone = u['phoneNumber'].toString();
    }
    final photo = u['photoUrl']?.toString();
    currentBuyerPhotoUrl = (photo != null && photo.isNotEmpty) ? photo : null;
  }

  /// Reset sesi saat keluar akun
  static void logout() {
    final rt = _refreshToken;
    _buyerToken = null;
    _refreshToken = null;
    currentBuyerId = null;
    unreadNotifCount.value = 0;
    currentBuyerPhotoUrl = null;
    currentBuyerUsername = '';
    if (_googleInitialized) {
      GoogleSignIn.instance.signOut().catchError((_) {});
    }
    if (rt != null && rt.isNotEmpty) {
      http
          .post(
            Uri.parse('$baseUrl/api/auth/logout'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': rt}),
          )
          .catchError((_) => http.Response('', 200));
    }
  }

  static Future<String?> _resolveGoogleWebClientId() async {
    if (_envGoogleWebClientId.isNotEmpty) return _envGoogleWebClientId;
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/auth/google/config'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final cid = data['clientId']?.toString().trim();
        if (cid != null && cid.isNotEmpty) return cid;
      }
    } catch (e) {
      debugPrint('ApiService._resolveGoogleWebClientId error: $e');
    }
    return null;
  }

  /// Inisialisasi Google Sign-In sesuai platform (Web memakai clientId, Android memakai serverClientId).
  /// Mengembalikan null jika sukses, atau pesan error bila gagal.
  static Future<String?> ensureGoogleInitialized() async {
    if (_googleInitialized) return null;
    final webClientId = await _resolveGoogleWebClientId();
    if (webClientId == null || webClientId.isEmpty) {
      return 'Login Google belum dikonfigurasi di server (.env GOOGLE_CLIENT_ID masih kosong).';
    }
    try {
      await GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? webClientId : null,
        serverClientId: kIsWeb ? null : webClientId,
      );
    } catch (e) {
      if (!e.toString().contains('already been called')) {
        return 'Gagal inisialisasi Google Sign-In: $e';
      }
    }
    _googleInitialized = true;
    return null;
  }

  /// Tukar token akun Google yang sudah dipilih dengan JWT sesi backend eCupFish
  static Future<bool> loginWithGoogleAccount(GoogleSignInAccount account) async {
    lastError = null;
    try {
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        lastError =
            'Gagal memperoleh token Google. Pastikan Web Client ID & SHA-1 Android (atau Authorized JS Origins Web) sudah benar di Google Cloud.';
        return false;
      }

      final res = await http
          .post(
            Uri.parse('$baseUrl/api/auth/google'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'idToken': idToken}),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final user = json['user'];
        if (user is Map && user['role'] != null && user['role'] != 'BUYER') {
          lastError =
              'Akun ini terdaftar sebagai Admin. Gunakan dashboard web untuk masuk.';
          return false;
        }
        _buyerToken = json['token']?.toString();
        _refreshToken = json['refreshToken']?.toString();
        if (user != null) _applyUser(user);
        return true;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ??
              'Gagal masuk dengan Google (${res.statusCode}).';
        } catch (_) {
          lastError = 'Gagal masuk dengan Google (${res.statusCode}).';
        }
      }
    } catch (e) {
      lastError = 'Koneksi login Google error: $e';
      debugPrint('ApiService.loginWithGoogleAccount error: $e');
    }
    return false;
  }

  /// Masuk atau daftar otomatis pembeli menggunakan akun Google (Android/iOS)
  static Future<bool> loginWithGoogle() async {
    lastError = null;
    try {
      final initErr = await ensureGoogleInitialized();
      if (initErr != null) {
        lastError = initErr;
        return false;
      }

      if (kIsWeb || !GoogleSignIn.instance.supportsAuthenticate()) {
        lastError =
            'Gunakan tombol Google resmi di layar atau jalankan aplikasi di HP Android.';
        return false;
      }

      final account = await GoogleSignIn.instance.authenticate();
      return await loginWithGoogleAccount(account);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        lastError = null;
        return false;
      }
      lastError = 'Login Google gagal: ${e.description ?? e.code.name}';
      debugPrint('GoogleSignInException: ${e.code} ${e.description}');
    } catch (e) {
      lastError = 'Koneksi login Google error: $e';
      debugPrint('ApiService.loginWithGoogle error: $e');
    }
    return false;
  }

  /// Login pembeli ke backend
  static Future<bool> login(String email, String password) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/login');
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
          'portal': 'MOBILE',
        }),
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final user = json['user'];
        if (user is Map && user['role'] != null && user['role'] != 'BUYER') {
          lastError =
              'Akun ini tidak dapat masuk ke aplikasi pembeli. Gunakan dashboard web untuk akun admin.';
          return false;
        }
        _buyerToken = json['token']?.toString();
        _refreshToken = json['refreshToken']?.toString();
        currentBuyerEmail = email;
        if (user != null) _applyUser(user);
        return true;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Email atau password salah (${res.statusCode})';
        } catch (_) {
          lastError = 'Email atau password salah';
        }
      }
    } catch (e) {
      lastError = 'Koneksi login error: $e';
      debugPrint('ApiService.login error: $e');
    }
    currentBuyerEmail = email;
    return false;
  }

  /// Registrasi pembeli baru ke backend
  static Future<bool> register({
    required String name,
    required String email,
    required String phone,
    required String address,
    required String password,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/register');
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'email': email,
          'phoneNumber': phone,
          'password': password,
        }),
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200 || res.statusCode == 201) {
        final json = jsonDecode(res.body);
        _buyerToken = json['token']?.toString();
        _refreshToken = json['refreshToken']?.toString();
        currentBuyerName = name;
        currentBuyerEmail = email;
        currentBuyerPhone = phone;
        currentBuyerAddress = address;
        if (json['user'] != null) _applyUser(json['user']);
        return true;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Gagal daftar (${res.statusCode})';
        } catch (_) {
          lastError = 'Gagal daftar (HTTP ${res.statusCode})';
        }
      }
    } catch (e) {
      lastError = 'Koneksi daftar error: $e';
      debugPrint('ApiService.register error: $e');
    }
    currentBuyerName = name;
    currentBuyerEmail = email;
    currentBuyerPhone = phone;
    currentBuyerAddress = address;
    return false;
  }

  static bool _isJwtExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      final exp = (payload['exp'] as num?)?.toInt();
      if (exp == null) return false;
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return nowSec >= (exp - 30);
    } catch (_) {
      return true;
    }
  }

  /// Perbarui access token menggunakan refreshToken (POST /api/auth/refresh)
  static Future<bool> refreshSession() async {
    final rt = _refreshToken;
    if (rt == null || rt.isEmpty) return false;
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/auth/refresh'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': rt}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final tok = json['token']?.toString();
        if (tok != null && tok.isNotEmpty) {
          _buyerToken = tok;
          _refreshToken = json['refreshToken']?.toString() ?? rt;
          if (json['user'] != null) _applyUser(json['user']);
          return true;
        }
      }
      if (res.statusCode == 401) {
        _buyerToken = null;
        _refreshToken = null;
      }
    } catch (e) {
      debugPrint('ApiService.refreshSession error: $e');
    }
    return false;
  }

  /// Memastikan token BUYER tersedia & masih aktif (otomatis refresh bila kedaluwarsa)
  static Future<String?> ensureBuyerToken({
    String? email,
    String? password,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _buyerToken != null &&
        _buyerToken!.isNotEmpty &&
        !_isJwtExpired(_buyerToken!)) {
      return _buyerToken;
    }

    if (_refreshToken != null && _refreshToken!.isNotEmpty) {
      final refreshed = await refreshSession();
      if (refreshed && _buyerToken != null && _buyerToken!.isNotEmpty) {
        return _buyerToken;
      }
    }

    final useEmail = email ?? currentBuyerEmail;
    final usePass = password ?? 'Password123!';
    try {
      final uri = Uri.parse('$baseUrl/api/auth/login');
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': useEmail,
          'password': usePass,
          'portal': 'MOBILE',
        }),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['user']?['role'] == 'BUYER') {
          _buyerToken = json['token']?.toString();
          _refreshToken = json['refreshToken']?.toString();
          _applyUser(json['user']);
          return _buyerToken;
        }
      }
    } catch (e) {
      debugPrint('ApiService.ensureBuyerToken error for $useEmail: $e');
    }

    // Fallback akun buyer default yang terdaftar di database
    try {
      final uri = Uri.parse('$baseUrl/api/auth/login');
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': 'pembeli@ecupfish.id',
          'password': 'Password123!',
          'portal': 'MOBILE',
        }),
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['user']?['role'] == 'BUYER') {
          _buyerToken = json['token']?.toString();
          _refreshToken = json['refreshToken']?.toString();
          _applyUser(json['user']);
          return _buyerToken;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Kirim kode verifikasi reset kata sandi ke email pembeli (POST /api/auth/forgot-password)
  static Future<(bool, String)> forgotPassword(String email) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/forgot-password');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email.trim()}),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(res.body);
      final msg = data['message']?.toString() ??
          (res.statusCode == 200
              ? 'Jika email terdaftar, kode verifikasi telah dikirim'
              : 'Gagal mengirim kode verifikasi.');
      if (res.statusCode == 200) {
        return (true, msg);
      }
      lastError = msg;
      return (false, msg);
    } catch (e) {
      final msg = 'Koneksi gagal. Periksa sambungan ke server.';
      lastError = msg;
      debugPrint('ApiService.forgotPassword error: $e');
      return (false, msg);
    }
  }

  /// Verifikasi kode OTP 6 digit sebelum masuk ke layar buat sandi baru (POST /api/auth/verify-reset-code)
  static Future<(bool, String)> verifyResetCode({
    required String email,
    required String code,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/verify-reset-code');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'code': code.trim(),
            }),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(res.body);
      final msg = data['message']?.toString() ??
          (res.statusCode == 200
              ? 'Kode verifikasi benar.'
              : 'Kode tidak valid atau sudah kedaluwarsa');
      if (res.statusCode == 200) {
        return (true, msg);
      }
      lastError = msg;
      return (false, msg);
    } catch (e) {
      final msg = 'Koneksi gagal. Periksa sambungan ke server.';
      lastError = msg;
      debugPrint('ApiService.verifyResetCode error: $e');
      return (false, msg);
    }
  }

  /// Verifikasi kode 6 digit & simpan kata sandi baru pembeli (POST /api/auth/reset-password)
  static Future<(bool, String)> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/auth/reset-password');
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'code': code.trim(),
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(res.body);
      final msg = data['message']?.toString() ??
          (res.statusCode == 200
              ? 'Kata sandi berhasil diubah. Silakan masuk.'
              : 'Kode tidak valid atau sudah kedaluwarsa');
      if (res.statusCode == 200) {
        return (true, msg);
      }
      lastError = msg;
      return (false, msg);
    } catch (e) {
      final msg = 'Koneksi gagal. Periksa sambungan ke server.';
      lastError = msg;
      debugPrint('ApiService.resetPassword error: $e');
      return (false, msg);
    }
  }

  /// Ambil profil terbaru pengguna dari backend (GET /api/me)
  static Future<Map<String, dynamic>?> getMyProfile() async {
    final token = await ensureBuyerToken();
    if (token == null) return null;
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/me'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['user'] != null) {
          _applyUser(json['user']);
          return json['user'] as Map<String, dynamic>;
        }
      }
    } catch (e) {
      debugPrint('ApiService.getMyProfile error: $e');
    }
    return null;
  }

  /// Perbarui profil pengguna ke backend (PUT /api/me)
  static Future<bool> updateMyProfile({
    required String name,
    String? username,
    required String phone,
  }) async {
    lastError = null;
    final token = await ensureBuyerToken();
    if (token == null) {
      lastError = 'Sesi login tidak valid.';
      return false;
    }
    try {
      final res = await http.put(
        Uri.parse('$baseUrl/api/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'name': name.trim(),
          if (username != null) 'username': username.trim(),
          'phoneNumber': phone.trim(),
        }),
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['user'] != null) _applyUser(json['user']);
        return true;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Gagal menyimpan profil.';
        } catch (_) {
          lastError = 'Gagal menyimpan profil (${res.statusCode}).';
        }
      }
    } catch (e) {
      lastError = 'Koneksi simpan profil gagal: $e';
    }
    return false;
  }

  static MediaType _resolveImageMediaType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }

  /// Unggah foto profil ke backend (POST /api/me/photo)
  static Future<String?> uploadProfilePhoto(Uint8List bytes, String filename) async {
    lastError = null;
    final token = await ensureBuyerToken();
    if (token == null) {
      lastError = 'Sesi login tidak valid.';
      return null;
    }
    try {
      final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/me/photo'));
      req.headers['Authorization'] = 'Bearer $token';
      req.files.add(http.MultipartFile.fromBytes(
        'photo',
        bytes,
        filename: filename,
        contentType: _resolveImageMediaType(filename),
      ));
      final streamed = await req.send().timeout(const Duration(seconds: 30));
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        if (json['user'] != null) _applyUser(json['user']);
        return currentBuyerPhotoUrl;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Gagal mengunggah foto.';
        } catch (_) {
          lastError = 'Gagal mengunggah foto (${res.statusCode}).';
        }
      }
    } catch (e) {
      lastError = 'Koneksi unggah foto gagal: $e';
    }
    return null;
  }

  /// Ubah kata sandi akun (PUT /api/me/password)
  static Future<bool> changePassword(String currentPassword, String newPassword) async {
    lastError = null;
    final token = await ensureBuyerToken();
    if (token == null) {
      lastError = 'Sesi login tidak valid.';
      return false;
    }
    try {
      final res = await http.put(
        Uri.parse('$baseUrl/api/me/password'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        }),
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) return true;
      try {
        final err = jsonDecode(res.body);
        lastError = err['message']?.toString() ?? 'Gagal mengubah kata sandi.';
      } catch (_) {
        lastError = 'Gagal mengubah kata sandi (${res.statusCode}).';
      }
    } catch (e) {
      lastError = 'Koneksi ubah sandi gagal: $e';
    }
    return false;
  }

  /// Buat pesanan langsung ke database backend (POST /api/orders/checkout)
  static Future<Map<String, dynamic>?> checkoutDirect({
    required String recipientName,
    required String recipientPhone,
    required String shippingAddress,
    required String paymentMethod,
    required int shippingCost,
    required int guaranteeFee,
    required List<Map<String, dynamic>> items,
    String? buyerEmail,
  }) async {
    try {
      var token = await ensureBuyerToken();
      if (token == null) return null;

      final uri = Uri.parse('$baseUrl/api/orders/checkout');
      final payload = jsonEncode({
        'recipientName': recipientName,
        'recipientPhone': recipientPhone,
        'shippingAddress': shippingAddress,
        'paymentMethod': paymentMethod,
        'shippingCost': shippingCost,
        'guaranteeFee': guaranteeFee,
        'items': items,
        'buyerEmail': buyerEmail ?? currentBuyerEmail,
      });
      var res = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: payload,
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 401) {
        token = await ensureBuyerToken(forceRefresh: true);
        if (token != null) {
          res = await http.post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: payload,
          ).timeout(const Duration(seconds: 10));
        }
      }

      if (res.statusCode == 200 || res.statusCode == 201) {
        final json = jsonDecode(res.body);
        return json['data'] as Map<String, dynamic>?;
      } else {
        debugPrint('ApiService.checkoutDirect HTTP ${res.statusCode}: ${res.body}');
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Gagal membuat pesanan (${res.statusCode})';
        } catch (_) {
          lastError = 'Gagal membuat pesanan (HTTP ${res.statusCode})';
        }
      }
    } catch (e) {
      lastError = 'Koneksi checkout error: $e';
      debugPrint('ApiService.checkoutDirect error: $e');
    }
    return null;
  }

  /// Perbarui detail alamat/ongkir/metode pada order PENDING_PAYMENT milik buyer (PATCH /api/orders/:id)
  static Future<Map<String, dynamic>?> updateBuyerPendingOrder({
    required int orderId,
    required String recipientName,
    required String recipientPhone,
    required String shippingAddress,
    required String paymentMethod,
    required int shippingCost,
    required int guaranteeFee,
  }) async {
    lastError = null;
    final token = await ensureBuyerToken();
    if (token == null) {
      lastError = 'Sesi login pembeli tidak valid.';
      return null;
    }
    try {
      final res = await http
          .patch(
            Uri.parse('$baseUrl/api/orders/$orderId'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'recipientName': recipientName,
              'recipientPhone': recipientPhone,
              'shippingAddress': shippingAddress,
              'paymentMethod': paymentMethod,
              'shippingCost': shippingCost,
              'guaranteeFee': guaranteeFee,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        return json['data'] as Map<String, dynamic>?;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Gagal memperbarui detail pesanan.';
        } catch (_) {
          lastError = 'Gagal memperbarui detail pesanan (${res.statusCode}).';
        }
      }
    } catch (e) {
      lastError = 'Koneksi gagal: $e';
      debugPrint('ApiService.updateBuyerPendingOrder error: $e');
    }
    return null;
  }

  /// Bayar pesanan di database backend (POST /api/orders/:id/pay)
  static Future<bool> payOrder(int orderId) async {
    try {
      final token = await ensureBuyerToken();
      if (token == null) return false;

      final uri = Uri.parse('$baseUrl/api/orders/$orderId/pay');
      final res = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('ApiService.payOrder error: $e');
      return false;
    }
  }

  /// Buat transaksi Midtrans Snap token (POST /api/payments/create)
  static Future<Map<String, dynamic>?> createMidtransPayment(int orderId) async {
    try {
      var token = await ensureBuyerToken();
      if (token == null) return null;

      final uri = Uri.parse('$baseUrl/api/payments/create');
      var res = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'orderId': orderId}),
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode == 401) {
        token = await ensureBuyerToken(forceRefresh: true);
        if (token != null) {
          res = await http.post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'orderId': orderId}),
          ).timeout(const Duration(seconds: 12));
        }
      }

      if (res.statusCode == 200 || res.statusCode == 201) {
        return jsonDecode(res.body) as Map<String, dynamic>?;
      } else {
        debugPrint('ApiService.createMidtransPayment HTTP ${res.statusCode}: ${res.body}');
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Gagal membuat pembayaran Midtrans (${res.statusCode})';
        } catch (_) {
          lastError = 'Gagal membuat pembayaran Midtrans (HTTP ${res.statusCode})';
        }
      }
    } catch (e) {
      lastError = 'Koneksi Midtrans error: $e';
      debugPrint('ApiService.createMidtransPayment error: $e');
    }
    return null;
  }

  /// Cek status transaksi pembayaran Midtrans terkini (GET /api/payments/:id/status)
  static Future<Map<String, dynamic>?> getPaymentStatus(int paymentId) async {
    try {
      final token = await ensureBuyerToken();
      if (token == null) return null;

      final uri = Uri.parse('$baseUrl/api/payments/$paymentId/status');
      final res = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        return json['data'] as Map<String, dynamic>?;
      }
    } catch (e) {
      debugPrint('ApiService.getPaymentStatus error: $e');
    }
    return null;
  }

  static bool lastOrdersFetchOk = false;

  /// Ambil daftar pesanan riil pembeli dari backend Express (GET /api/orders)
  static Future<List<Order>> getBuyerOrders() async {
    lastOrdersFetchOk = false;
    try {
      final token = await ensureBuyerToken();
      if (token == null) return [];

      final uri = Uri.parse('$baseUrl/api/orders');
      final res = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        lastOrdersFetchOk = true;
        final json = jsonDecode(res.body);
        final list = json['data'] as List<dynamic>?;
        if (list != null && list.isNotEmpty) {
          final List<Order> loaded = [];
          for (final o in list) {
            final orderCode = o['orderCode']?.toString() ?? 'PS-${o['id']}';
            final backendStatus = o['status']?.toString() ?? 'PENDING_PAYMENT';
            final payments = o['payments'] as List<dynamic>? ?? [];
            final latestPayment = payments.isNotEmpty ? payments[0] : null;

            int step = 0;
            if (backendStatus == 'PAID') {
              step = 0;
            } else if (backendStatus == 'PACKING') {
              step = 1;
            } else if (backendStatus == 'SHIPPED') {
              step = 2;
            } else if (backendStatus == 'COMPLETED') {
              step = 3;
            }

            String statusPayment = 'PENDING';
            if (backendStatus == 'PAID' ||
                backendStatus == 'PACKING' ||
                backendStatus == 'SHIPPED' ||
                backendStatus == 'COMPLETED') {
              statusPayment = 'PAID';
            } else if (backendStatus == 'CANCELLED') {
              statusPayment = 'CANCELLED';
            }

            final items = o['items'] as List<dynamic>? ?? [];
            final List<String> names = [];
            final List<(Fish, int)> lines = [];

            for (final it in items) {
              final pName = it['productName']?.toString() ?? 'Ikan Cupang';
              final qty = (it['quantity'] as num?)?.toInt() ?? 1;
              final unitPrice = (it['unitPrice'] as num?)?.toInt() ?? 0;
              final gradeStr = it['gradeLabel']?.toString() ?? 'Grade A';
              names.add('$pName ($qty ekor)');

              String photoUrl = 'assets/images/banner_betta.png';
              if (it['product'] != null && it['product']['media'] != null) {
                final mediaList = it['product']['media'] as List<dynamic>?;
                if (mediaList != null && mediaList.isNotEmpty) {
                  final picked = _pickPhotoUrl(mediaList);
                  if (picked.isNotEmpty) {
                    photoUrl = picked;
                  }
                }
              }

              final dummyFish = Fish(
                it['productId']?.toString() ?? '1',
                pName,
                'Mitra Budidaya',
                'Cupang',
                gradeStr.replaceAll('Grade ', '').trim(),
                gradeStr,
                unitPrice,
                5.0,
                10,
                'Ikan Cupang kualitas $gradeStr.',
                stock: 10,
                photoUrl: photoUrl,
              );
              lines.add((dummyFish, qty));
            }

            final subtotal = (o['subtotal'] as num?)?.toInt() ?? 0;
            final shippingCost = (o['shippingCost'] as num?)?.toInt() ?? 0;
            final guaranteeFee = (o['guaranteeFee'] as num?)?.toInt() ?? 0;
            final discount = (o['discount'] as num?)?.toInt() ?? 0;
            final grandTotal = (o['grandTotal'] as num?)?.toInt() ??
                (subtotal + shippingCost + guaranteeFee - discount);
            final createdAt = o['createdAt'] != null
                ? DateTime.tryParse(o['createdAt'].toString()) ?? DateTime.now()
                : DateTime.now();

            final shipment = o['shipment'] as Map<String, dynamic>?;
            final courier = shipment?['courierName']?.toString() ??
                shipment?['courier']?.toString() ??
                'JNE YES';
            final trackingNumber = shipment?['trackingNumber']?.toString();
            final recipientName = o['recipientName']?.toString();
            final recipientPhone = o['recipientPhone']?.toString();
            final shippingAddress = o['shippingAddress']?.toString();

            final orderObj = Order(
              orderCode,
              o['paymentMethod']?.toString() ?? 'Midtrans Snap',
              names.isNotEmpty ? names : ['Ikan Cupang'],
              lines,
              subtotal,
              shippingCost,
              guaranteeFee,
              discount,
              grandTotal,
              createdAt,
              step: step,
              backendOrderId: (o['id'] as num?)?.toInt(),
              paymentId: latestPayment != null ? (latestPayment['id'] as num?)?.toInt() : null,
              snapRedirectUrl:
                  latestPayment != null ? latestPayment['redirectUrl']?.toString() : null,
              snapToken: latestPayment != null ? latestPayment['snapToken']?.toString() : null,
              statusPayment: statusPayment,
              recipientName: recipientName,
              recipientPhone: recipientPhone,
              shippingAddress: shippingAddress,
              courier: courier,
              trackingNumber: trackingNumber,
              cancelledReason: o['cancelledReason']?.toString(),
            );
            loaded.add(orderObj);
          }
          return loaded;
        }
      }
    } catch (e) {
      debugPrint('ApiService.getBuyerOrders error: $e');
    }
    return [];
  }

  static Future<bool> confirmDelivery(int orderId) async {
    final token = await ensureBuyerToken();
    if (token == null) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/orders/$orderId/confirm-delivery'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('ApiService.confirmDelivery error: $e');
      return false;
    }
  }

  static Future<bool> cancelOrder(int orderId, {String reason = 'Dibatalkan oleh pembeli'}) async {
    lastError = null;
    final token = await ensureBuyerToken();
    if (token == null) {
      lastError = 'Sesi login pembeli tidak valid.';
      return false;
    }
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/orders/$orderId/cancel'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'reason': reason}),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return true;
      try {
        final err = jsonDecode(res.body);
        lastError = err['message']?.toString() ?? 'Gagal membatalkan pesanan (${res.statusCode}).';
      } catch (_) {
        lastError = 'Gagal membatalkan pesanan (${res.statusCode}).';
      }
    } catch (e) {
      lastError = 'Koneksi gagal: $e';
      debugPrint('ApiService.cancelOrder error: $e');
    }
    return false;
  }

  static MediaType _resolveVideoMediaType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.mov')) return MediaType('video', 'quicktime');
    if (lower.endsWith('.webm')) return MediaType('video', 'webm');
    if (lower.endsWith('.avi')) return MediaType('video', 'x-msvideo');
    if (lower.endsWith('.mkv')) return MediaType('video', 'x-matroska');
    if (lower.endsWith('.3gp')) return MediaType('video', '3gpp');
    return MediaType('video', 'mp4');
  }

  /// Ajukan klaim garansi ikan mati dengan video unboxing
  static Future<Map<String, dynamic>?> submitClaim({
    int? orderId,
    String? orderCode,
    required String reason,
    int affectedQty = 1,
    String? videoUrl,
    Uint8List? videoBytes,
    String? videoFilename,
  }) async {
    lastError = null;
    final token = await ensureBuyerToken();
    if (token == null) {
      lastError = 'Sesi login pembeli tidak valid.';
      return null;
    }

    try {
      final uri = Uri.parse('$baseUrl/api/claims');
      http.Response res;

      if (videoBytes != null && videoFilename != null) {
        String? cloudVideoUrl;
        try {
          final signRes = await http
              .post(
                Uri.parse('$baseUrl/api/claims/sign-upload'),
                headers: {'Authorization': 'Bearer $token'},
              )
              .timeout(const Duration(seconds: 10));
          if (signRes.statusCode == 200) {
            final signJson = jsonDecode(signRes.body);
            final sig = signJson['data'];
            if (sig is Map &&
                sig['cloudName'] != null &&
                sig['apiKey'] != null &&
                sig['signature'] != null) {
              final cloudReq = http.MultipartRequest(
                'POST',
                Uri.parse('https://api.cloudinary.com/v1_1/${sig['cloudName']}/auto/upload'),
              );
              cloudReq.fields['api_key'] = sig['apiKey'].toString();
              cloudReq.fields['timestamp'] = sig['timestamp'].toString();
              cloudReq.fields['signature'] = sig['signature'].toString();
              cloudReq.fields['folder'] = sig['folder'].toString();
              cloudReq.files.add(http.MultipartFile.fromBytes(
                'file',
                videoBytes,
                filename: videoFilename,
                contentType: _resolveVideoMediaType(videoFilename),
              ));
              final streamedCloud =
                  await cloudReq.send().timeout(const Duration(seconds: 180));
              final cloudRes = await http.Response.fromStream(streamedCloud);
              if (cloudRes.statusCode >= 200 && cloudRes.statusCode < 300) {
                final cloudData = jsonDecode(cloudRes.body);
                cloudVideoUrl = cloudData['secure_url']?.toString();
              } else {
                debugPrint('Cloudinary claim upload failed (${cloudRes.statusCode}): ${cloudRes.body}');
              }
            }
          }
        } catch (e) {
          debugPrint('Signed claim upload fallback to backend: $e');
        }

        if (cloudVideoUrl != null && cloudVideoUrl.isNotEmpty) {
          res = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $token',
                },
                body: jsonEncode({
                  if (orderId != null) 'orderId': orderId,
                  if (orderCode != null) 'orderCode': orderCode,
                  'reason': reason.isNotEmpty
                      ? reason
                      : 'Ikan mati saat unboxing paket diterima.',
                  'affectedQty': affectedQty,
                  'videoUrl': cloudVideoUrl,
                }),
              )
              .timeout(const Duration(seconds: 15));
        } else {
          final req = http.MultipartRequest('POST', uri);
          req.headers['Authorization'] = 'Bearer $token';
          if (orderId != null) req.fields['orderId'] = orderId.toString();
          if (orderCode != null) req.fields['orderCode'] = orderCode;
          req.fields['reason'] = reason.isNotEmpty
              ? reason
              : 'Ikan mati saat unboxing paket diterima.';
          req.fields['affectedQty'] = affectedQty.toString();
          req.files.add(http.MultipartFile.fromBytes(
            'video',
            videoBytes,
            filename: videoFilename,
            contentType: _resolveVideoMediaType(videoFilename),
          ));
          final streamed = await req.send().timeout(const Duration(seconds: 120));
          res = await http.Response.fromStream(streamed);
        }
      } else {
        res = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                if (orderId != null) 'orderId': orderId,
                if (orderCode != null) 'orderCode': orderCode,
                'reason': reason.isNotEmpty
                    ? reason
                    : 'Ikan mati saat unboxing paket diterima.',
                'affectedQty': affectedQty,
                if (videoUrl != null) 'videoUrl': videoUrl,
              }),
            )
            .timeout(const Duration(seconds: 15));
      }

      if (res.statusCode == 201 || res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return data['data'] as Map<String, dynamic>?;
      } else {
        try {
          final err = jsonDecode(res.body);
          lastError = err['message']?.toString() ?? 'Gagal mengunggah klaim (${res.statusCode}).';
        } catch (_) {
          lastError = 'Gagal mengunggah klaim (${res.statusCode}).';
        }
        debugPrint('submitClaim failed (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      lastError = 'Koneksi upload gagal: $e';
      debugPrint('ApiService.submitClaim error: $e');
    }
    return null;
  }

  /// Ambil daftar klaim garansi yang pernah diajukan pembeli
  static Future<List<dynamic>> getBuyerClaims() async {
    final token = await ensureBuyerToken();
    if (token == null) return [];

    try {
      final uri = Uri.parse('$baseUrl/api/claims');
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        return (json['data'] as List<dynamic>?) ?? [];
      }
    } catch (e) {
      debugPrint('ApiService.getBuyerClaims error: $e');
    }
    return [];
  }

  /// Ambil notifikasi pengguna dari backend
  static Future<List<dynamic>> getNotifications() async {
    final token = await ensureBuyerToken();
    if (token == null) return [];

    try {
      final uri = Uri.parse('$baseUrl/api/notifications');
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final list = (json['data'] as List<dynamic>?) ?? [];
        var unread = 0;
        for (final n in list) {
          final cat = n['category']?.toString().toUpperCase() ?? '';
          if (cat == 'PROMO') continue;
          if (n['isRead'] != true) unread++;
        }
        unreadNotifCount.value = unread;
        return list;
      }
    } catch (e) {
      debugPrint('ApiService.getNotifications error: $e');
    }
    return [];
  }

  /// Segarkan jumlah notifikasi belum dibaca dari backend
  static Future<void> refreshUnreadNotifications() async {
    await getNotifications();
  }

  /// Tandai satu notifikasi telah dibaca
  static Future<void> markNotificationRead(int id) async {
    final token = await ensureBuyerToken();
    if (token == null) return;
    try {
      await http.patch(
        Uri.parse('$baseUrl/api/notifications/$id/read'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  /// Tandai semua notifikasi telah dibaca
  static Future<void> markAllNotificationsRead() async {
    unreadNotifCount.value = 0;
    final token = await ensureBuyerToken();
    if (token == null) return;
    try {
      await http.patch(
        Uri.parse('$baseUrl/api/notifications/read-all'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  /// Ambil daftar alamat tersimpan pembeli
  static Future<List<Map<String, dynamic>>> getAddresses() async {
    final token = await ensureBuyerToken();
    if (token == null) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/me/addresses'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final raw = (json['data'] as List<dynamic>?) ?? [];
        return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (e) {
      debugPrint('ApiService.getAddresses error: $e');
    }
    return [];
  }

  /// Simpan alamat pengiriman baru ke backend
  static Future<Map<String, dynamic>?> addAddress({
    String label = 'Rumah',
    required String recipientName,
    required String phoneNumber,
    required String fullAddress,
    String city = '-',
    String province = '-',
    String postalCode = '-',
    bool isDefault = true,
  }) async {
    lastError = null;
    final token = await ensureBuyerToken();
    if (token == null) {
      lastError = 'Sesi login pembeli tidak valid.';
      return null;
    }
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/api/me/addresses'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'label': label,
              'recipientName': recipientName,
              'phoneNumber': phoneNumber,
              'fullAddress': fullAddress,
              'city': city,
              'province': province,
              'postalCode': postalCode,
              'isDefault': isDefault,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 201 || res.statusCode == 200) {
        final json = jsonDecode(res.body);
        return json['data'] != null
            ? Map<String, dynamic>.from(json['data'] as Map)
            : null;
      }
      try {
        final err = jsonDecode(res.body);
        lastError = err['message']?.toString() ?? 'Gagal menyimpan alamat.';
      } catch (_) {
        lastError = 'Gagal menyimpan alamat (${res.statusCode}).';
      }
    } catch (e) {
      lastError = 'Koneksi gagal: $e';
      debugPrint('ApiService.addAddress error: $e');
    }
    return null;
  }

  /// Hapus alamat pengiriman tersimpan
  static Future<bool> deleteAddress(int addressId) async {
    final token = await ensureBuyerToken();
    if (token == null) return false;
    try {
      final res = await http.delete(
        Uri.parse('$baseUrl/api/me/addresses/$addressId'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('ApiService.deleteAddress error: $e');
      return false;
    }
  }
}
