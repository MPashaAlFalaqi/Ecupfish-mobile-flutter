import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';
import 'api_service.dart';
import 'auth.dart';
import 'core.dart';
import 'forgot.dart';
import 'order.dart';

// ───────────── Daftar Pesan ─────────────
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});
  @override
  State<MessagesScreen> createState() => _MessagesState();
}

class _MessagesState extends State<MessagesScreen> {
  String q = '';
  String _storeName = ApiService.storeName;
  String _lastMsg = 'Silakan hubungi penjual untuk info stok atau konsultasi cupang.';
  String _lastTime = 'Baru';

  @override
  void initState() {
    super.initState();
    _loadLatestChat();
  }

  Future<void> _loadLatestChat() async {
    try {
      final fetchedStore = await ApiService.fetchStoreName();
      if (mounted && fetchedStore.isNotEmpty) {
        setState(() => _storeName = fetchedStore);
      }
    } catch (_) {}

    try {
      final res = await http.get(Uri.parse('${ApiService.baseUrl}/api/chat/messages'));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final storeBn = json['store']?['businessName']?.toString().trim();
        final list = json['data'] as List<dynamic>?;
        if (mounted) {
          setState(() {
            if (storeBn != null && storeBn.isNotEmpty) {
              ApiService.storeName = storeBn;
              _storeName = storeBn;
            }
            if (list != null && list.isNotEmpty) {
              final last = list.last;
              final body = last['body']?.toString() ?? '';
              String timeStr = 'Hari ini';
              if (last['createdAt'] != null) {
                try {
                  final dt = DateTime.parse(last['createdAt'].toString()).toLocal();
                  timeStr = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                } catch (_) {}
              }
              if (body.isNotEmpty) _lastMsg = body;
              _lastTime = timeStr;
            }
          });
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final chats = [
      (ApiService.storeInitials, _storeName, _lastMsg, _lastTime, 0, true),
      ('CS', 'eCupFish Care', 'Layanan bantuan resmi & klaim garansi ikan cupang', 'Aktif', 0, true),
    ];
    final list = chats.where((c) => c.$2.toLowerCase().contains(q.toLowerCase())).toList();
    return Scaffold(
      body: Column(children: [
        AppHeader('Pesan',
            bottom: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: fieldDec('Cari percakapan atau toko...',
                  prefix: const Icon(Icons.search, size: 18, color: C.mute)),
            )),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
            for (final c in list)
              InkWell(
                onTap: () {
                  if (c.$2 == 'eCupFish Care') {
                    push(context, const ClaimScreen());
                  } else {
                    push(context, ChatScreen(seller: c.$2, initials: c.$1));
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Stack(children: [
                      CircleAvatar(
                          radius: 22,
                          backgroundColor: C.blue,
                          child: Text(c.$1,
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
                      if (c.$6)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                                color: Colors.green,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2)),
                          ),
                        ),
                    ]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(c.$3,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: C.mute)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Column(children: [
                      Text(c.$4, style: const TextStyle(fontSize: 10, color: C.mute)),
                      const SizedBox(height: 4),
                      if (c.$5 > 0)
                        CircleAvatar(
                            radius: 9,
                            backgroundColor: C.amber,
                            child: Text('${c.$5}',
                                style: const TextStyle(fontSize: 10, color: C.ink, fontWeight: FontWeight.w700))),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ───────────── Chat penjual ─────────────
class _ChatMsg {
  final String? id;
  final bool isSeller;
  final String body;
  final String time;
  final bool isProduct;
  const _ChatMsg({
    this.id,
    required this.isSeller,
    required this.body,
    required this.time,
    this.isProduct = false,
  });

  _ChatMsg copyWith({String? id}) => _ChatMsg(
        id: id ?? this.id,
        isSeller: isSeller,
        body: body,
        time: time,
        isProduct: isProduct,
      );
}

class ChatScreen extends StatefulWidget {
  final String? seller;
  final String? initials;
  final String? initialMessage;
  const ChatScreen({
    super.key,
    this.seller,
    this.initials,
    this.initialMessage,
  });
  @override
  State<ChatScreen> createState() => _ChatState();
}

class _ChatState extends State<ChatScreen> {
  static const String pusherApiKey = '806a72be37ea010e55cd';
  static const String pusherCluster = 'ap1';
  static const String channelName = 'private-chat-1';

  final ctrl = TextEditingController();
  final scroll = ScrollController();
  final Set<String> _seenIds = {};
  PusherChannelsFlutter? _pusher;

  late String _sellerName =
      (widget.seller != null && widget.seller != 'eCupFish Care')
          ? widget.seller!
          : (widget.seller ?? ApiService.storeName);
  late String _sellerInitials =
      widget.initials ??
      (_sellerName == 'eCupFish Care' ? 'CS' : ApiService.storeInitials);

  // Daftar pesan chat
  late final msgs = <_ChatMsg>[
    _ChatMsg(
      isSeller: true,
      body:
          'Halo kak! Selamat datang di $_sellerName. Ada yang bisa kami bantu seputar ikan cupang kami? 😊',
      time: 'Sekarang',
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialMessage != null && widget.initialMessage!.isNotEmpty) {
      ctrl.text = widget.initialMessage!;
    }
    _fetchHistory();
    _initPusher();
  }

  Future<void> _initPusher() async {
    try {
      _pusher = PusherChannelsFlutter.getInstance();
      await _pusher!.init(
        apiKey: pusherApiKey,
        cluster: pusherCluster,
        useTLS: true,
        onAuthorizer: (channel, socketId, options) async {
          final token = await ApiService.ensureBuyerToken();
          final res = await http.post(
            Uri.parse('${ApiService.baseUrl}/api/pusher/auth'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'socket_id': socketId,
              'channel_name': channel,
            }),
          );
          if (res.statusCode == 200) {
            return jsonDecode(res.body);
          }
          return {'auth': ''};
        },
        onEvent: (event) {
          if (event.channelName == channelName) {
            if (event.eventName == 'new-message') {
              _handleIncomingPusherMessage(event.data);
            } else if (event.eventName == 'message-deleted') {
              _handleDeletedPusherMessage(event.data);
            }
          }
        },
        onError: (message, code, error) {
          debugPrint('Pusher error: $message code: $code');
        },
        onSubscriptionSucceeded: (channel, data) {
          debugPrint('Pusher subscribed to $channel');
        },
      );
      await _pusher!.subscribe(channelName: channelName);
      await _pusher!.connect();
    } catch (e) {
      debugPrint('Error init pusher: $e');
    }
  }

  void _handleIncomingPusherMessage(dynamic rawData) {
    try {
      Map<String, dynamic> data;
      if (rawData is String) {
        data = jsonDecode(rawData);
      } else if (rawData is Map) {
        data = Map<String, dynamic>.from(rawData);
      } else {
        return;
      }

      final id = data['id']?.toString() ?? '';
      if (id.isNotEmpty && _seenIds.contains(id)) return;
      if (id.isNotEmpty) _seenIds.add(id);

      final sender = data['sender']?.toString().toUpperCase();
      final senderId = data['senderId'];
      final senderName = data['senderName']?.toString() ?? '';
      final bool isSeller = sender == 'BUYER'
          ? false
          : (sender == 'SELLER' ||
              senderId == 1 ||
              (ApiService.storeSellerId != null && senderId == ApiService.storeSellerId) ||
              senderName.toLowerCase().contains('(penjual)'));
      final body = data['body']?.toString() ?? '';
      if (body.isEmpty) return;

      // Cegah duplikasi dengan pesan terakhir jika pengirim & isi teks identik
      if (msgs.isNotEmpty && msgs.last.isSeller == isSeller && msgs.last.body == body) {
        if (id.isNotEmpty && msgs.last.id == null && mounted) {
          setState(() {
            msgs[msgs.length - 1] = msgs.last.copyWith(id: id);
          });
        }
        return;
      }

      // Cegah duplikasi dengan pesan lokal pembeli yang baru dikirim
      if (!isSeller && msgs.isNotEmpty && msgs.last.body == body && !msgs.last.isSeller) {
        return;
      }

      String timeStr = '';
      if (data['createdAt'] != null) {
        try {
          final dt = DateTime.parse(data['createdAt'].toString()).toLocal();
          final hh = dt.hour.toString().padLeft(2, '0');
          final mm = dt.minute.toString().padLeft(2, '0');
          timeStr = '$hh:$mm';
        } catch (_) {}
      }
      if (timeStr.isEmpty) {
        final now = TimeOfDay.now();
        timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      }

      if (mounted) {
        setState(() {
          msgs.add(_ChatMsg(
            id: id.isNotEmpty ? id : null,
            isSeller: isSeller,
            body: body,
            time: timeStr,
          ));
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint('Error handling pusher message: $e');
    }
  }

  void _handleDeletedPusherMessage(dynamic rawData) {
    try {
      Map<String, dynamic> data;
      if (rawData is String) {
        data = jsonDecode(rawData);
      } else if (rawData is Map) {
        data = Map<String, dynamic>.from(rawData);
      } else {
        return;
      }
      final deletedId = data['messageId']?.toString() ?? '';
      if (deletedId.isEmpty) return;
      _seenIds.remove(deletedId);
      if (mounted) {
        setState(() {
          msgs.removeWhere((m) => m.id == deletedId);
        });
      }
    } catch (e) {
      debugPrint('Error handling pusher message-deleted: $e');
    }
  }

  Future<void> _fetchHistory() async {
    try {
      final token = await ApiService.ensureBuyerToken();
      final emailParam = ApiService.currentBuyerEmail.isNotEmpty
          ? '?buyerEmail=${Uri.encodeQueryComponent(ApiService.currentBuyerEmail)}'
          : '';
      final res = await http.get(
        Uri.parse('${ApiService.baseUrl}/api/chat/messages$emailParam'),
        headers: {
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final storeBn = json['store']?['businessName']?.toString().trim();
        if (mounted &&
            widget.seller == null &&
            storeBn != null &&
            storeBn.isNotEmpty) {
          ApiService.storeName = storeBn;
          setState(() {
            _sellerName = storeBn;
            _sellerInitials = ApiService.storeInitials;
            if (msgs.isNotEmpty &&
                !msgs.first.isProduct &&
                msgs.first.time == 'Sekarang') {
              msgs[0] = _ChatMsg(
                isSeller: true,
                body:
                    'Halo kak! Selamat datang di $_sellerName. Ada yang bisa kami bantu seputar ikan cupang kami? 😊',
                time: 'Sekarang',
              );
            }
          });
        }
        final list = json['data'] as List<dynamic>?;
        if (list != null && list.isNotEmpty) {
          final List<_ChatMsg> loaded = [];
          for (final item in list) {
            final id = item['id']?.toString() ?? '';
            if (id.isNotEmpty) _seenIds.add(id);

            final senderStr = item['sender']?.toString().toUpperCase();
            final senderId = item['senderId'];
            final senderName = item['senderName']?.toString() ?? '';
            final isSeller = senderStr == 'BUYER'
                ? false
                : (senderStr == 'SELLER' ||
                    senderId == 1 ||
                    (ApiService.storeSellerId != null && senderId == ApiService.storeSellerId) ||
                    senderName.toLowerCase().contains('(penjual)'));
            final body = item['body']?.toString() ?? '';
            if (body.isEmpty) continue;

            // Hindari duplikasi berturut-turut pada riwayat tersimpan
            if (loaded.isNotEmpty && loaded.last.isSeller == isSeller && loaded.last.body == body) {
              continue;
            }

            final now = TimeOfDay.now();
            final fallbackHh = now.hour.toString().padLeft(2, '0');
            final fallbackMm = now.minute.toString().padLeft(2, '0');
            String timeStr = '$fallbackHh:$fallbackMm';
            if (item['createdAt'] != null) {
              try {
                final dt = DateTime.parse(item['createdAt'].toString()).toLocal();
                final hh = dt.hour.toString().padLeft(2, '0');
                final mm = dt.minute.toString().padLeft(2, '0');
                timeStr = '$hh:$mm';
              } catch (_) {}
            }
            loaded.add(_ChatMsg(
              id: id.isNotEmpty ? id : null,
              isSeller: isSeller,
              body: body,
              time: timeStr,
            ));
          }
          if (mounted && loaded.isNotEmpty) {
            setState(() {
              msgs
                ..clear()
                ..addAll(loaded);
            });
            _scrollToBottom();
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching chat history: $e');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(
          scroll.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();

    final now = TimeOfDay.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final timeStr = '$hh:$mm';

    final localMsg = _ChatMsg(isSeller: false, body: t, time: timeStr);
    setState(() => msgs.add(localMsg));
    _scrollToBottom();

    try {
      final token = await ApiService.ensureBuyerToken();
      final res = await http.post(
        Uri.parse('${ApiService.baseUrl}/api/chat/messages'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'sender': 'BUYER',
          'senderName': ApiService.currentBuyerName,
          if (ApiService.currentBuyerEmail.isNotEmpty)
            'buyerEmail': ApiService.currentBuyerEmail,
          'body': t,
        }),
      );
      if (res.statusCode == 201 || res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final id = json['data']?['id']?.toString();
        if (id != null && id.isNotEmpty) {
          _seenIds.add(id);
          if (mounted) {
            final idx = msgs.indexOf(localMsg);
            if (idx != -1) {
              setState(() {
                msgs[idx] = localMsg.copyWith(id: id);
              });
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error sending chat message: $e');
    }
  }

  Future<void> _confirmDeleteMessage(_ChatMsg m) async {
    final msgId = m.id;
    if (msgId == null || msgId.isEmpty) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus pesan?'),
        content: Text('Pesan "${m.body}" akan dihapus secara permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      final token = await ApiService.ensureBuyerToken();
      final emailParam = ApiService.currentBuyerEmail.isNotEmpty
          ? '?buyerEmail=${Uri.encodeQueryComponent(ApiService.currentBuyerEmail)}'
          : '';
      final res = await http.delete(
        Uri.parse('${ApiService.baseUrl}/api/chat/messages/$msgId$emailParam'),
        headers: {
          if (token != null) 'Authorization': 'Bearer $token',
        },
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        _seenIds.remove(msgId);
        setState(() {
          msgs.removeWhere((x) => x.id == msgId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pesan berhasil dihapus')),
        );
      } else {
        String errMsg = 'Gagal menghapus pesan';
        try {
          errMsg = jsonDecode(res.body)['message']?.toString() ?? errMsg;
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errMsg), backgroundColor: Colors.redAccent),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus pesan: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    scroll.dispose();
    try {
      _pusher?.unsubscribe(channelName: channelName);
      _pusher?.disconnect();
    } catch (_) {}
    super.dispose();
  }

  Widget _bubble(_ChatMsg m) {
    final seller = m.isSeller;
    final canDelete = !seller && m.id != null && m.id!.isNotEmpty;
    final bubbleCard = Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
      decoration: BoxDecoration(
        color: seller ? Colors.white : null,
        gradient: seller ? null : const LinearGradient(colors: [C.navy, C.blue]),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(14),
          topRight: const Radius.circular(14),
          bottomLeft: Radius.circular(seller ? 2 : 14),
          bottomRight: Radius.circular(seller ? 14 : 2),
        ),
        boxShadow: const [BoxShadow(color: C.shadow, blurRadius: 6)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (m.isProduct)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: C.field, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                      gradient: darkCard, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.set_meal, size: 18, color: C.orange)),
              const SizedBox(width: 8),
              Text(m.body,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12, color: C.ink)),
            ]),
          )
        else
          Align(
              alignment: Alignment.centerLeft,
              child: Text(m.body,
                  style: TextStyle(color: seller ? C.ink : Colors.white, fontSize: 13))),
        const SizedBox(height: 2),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(m.time,
              style: TextStyle(fontSize: 9, color: seller ? C.mute : Colors.white70)),
          if (!seller) ...[
            const SizedBox(width: 3),
            const Icon(Icons.done_all, size: 12, color: Colors.white70),
          ],
          if (canDelete) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => _confirmDeleteMessage(m),
              child: const Tooltip(
                message: 'Hapus pesan',
                child: Icon(Icons.delete_outline, size: 14, color: Colors.white70),
              ),
            ),
          ],
        ]),
      ]),
    );

    return Align(
      alignment: seller ? Alignment.centerLeft : Alignment.centerRight,
      child: canDelete
          ? GestureDetector(
              onLongPress: () => _confirmDeleteMessage(m),
              child: bubbleCard,
            )
          : bubbleCard,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          WaveHeader(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(children: [
                  const RoundBack(),
                  const SizedBox(width: 12),
                  CircleAvatar(
                      radius: 18,
                      backgroundColor: C.amber,
                      child: Text(_sellerInitials,
                          style: const TextStyle(
                              color: C.ink, fontWeight: FontWeight.w800, fontSize: 12))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_sellerName,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w700)),
                      const Row(children: [
                        CircleAvatar(radius: 3, backgroundColor: Colors.greenAccent),
                        SizedBox(width: 4),
                        Text('Online', style: TextStyle(color: Colors.white70, fontSize: 11)),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          Expanded(
            child: ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
              Builder(
                builder: (context) {
                  final now = TimeOfDay.now();
                  final hh = now.hour.toString().padLeft(2, '0');
                  final mm = now.minute.toString().padLeft(2, '0');
                  final headerTime = msgs.isNotEmpty ? msgs.first.time : '$hh:$mm';
                  final displayTime = (headerTime.isNotEmpty && headerTime != 'Sekarang') ? headerTime : '$hh:$mm';
                  return Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                          color: C.field, borderRadius: BorderRadius.circular(20)),
                      child: Text('Hari Ini, $displayTime',
                          style: const TextStyle(fontSize: 10, color: C.mute)),
                    ),
                  );
                },
              ),
              for (final m in msgs) _bubble(m),
            ]),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: Row(children: [
                const Icon(Icons.attach_file, color: C.mute),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: ctrl,
                    onSubmitted: (_) => _send(),
                    decoration: fieldDec('Tulis pesan...', fill: C.field)
                        .copyWith(border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none)),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _send,
                  child: const CircleAvatar(
                      radius: 20,
                      backgroundColor: C.blue,
                      child: Icon(Icons.send, size: 18, color: Colors.white)),
                ),
              ]),
            ),
          ),
        ]),
      );
}

// ───────────── Form klaim garansi (dipakai di Profil & layar klaim) ─────────────
class ClaimForm extends StatefulWidget {
  const ClaimForm({super.key});
  @override
  State<ClaimForm> createState() => _ClaimFormState();
}

class _ClaimFormState extends State<ClaimForm> {
  String? orderId;
  bool hasVideo = false;
  bool sent = false;
  bool _loading = false;
  bool _submitting = false;
  bool _sendingRefundInfo = false;
  bool _refundSent = false;
  List<Order> _orders = [];
  String? _existingClaimStatus;
  Map<String, dynamic>? _latestClaim;
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _accountNumCtrl = TextEditingController();
  final TextEditingController _accountNameCtrl =
      TextEditingController(text: ApiService.currentBuyerName);
  String _bankMethod = 'BCA';
  Uint8List? _pickedVideoBytes;
  String? _pickedVideoName;
  int? _pickedVideoSize;

  Future<void> _pickVideo() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? video = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );
      if (video != null) {
        final bytes = await video.readAsBytes();
        setState(() {
          _pickedVideoBytes = bytes;
          _pickedVideoName = video.name;
          _pickedVideoSize = bytes.length;
          hasVideo = true;
        });
        if (mounted) {
          final sizeMb = (bytes.length / (1024 * 1024)).toStringAsFixed(1);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Video berhasil dipilih: ${video.name} ($sizeMb MB)'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error picking video: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal membaca file video. Silakan pilih video MP4/MOV.'),
            backgroundColor: Colors.redAccent,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _orders = List.from(cart.orders);
    _loadData();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _accountNumCtrl.dispose();
    _accountNameCtrl.dispose();
    super.dispose();
  }

  String _resolutionLabel(String? type) {
    if (type == 'REFUND_PARTIAL') return 'Refund Sebagian';
    if (type == 'REPLACE_FISH') return 'Ganti Ikan Baru';
    return 'Refund Penuh';
  }

  String _defaultCoordinationMsg() {
    final code = _latestClaim?['claimCode']?.toString() ?? '';
    final orderCode = _latestClaim?['order']?['orderCode']?.toString() ?? orderId ?? '';
    final amount = (_latestClaim?['approvedAmount'] as num?)?.toInt() ??
        (_latestClaim?['claimValue'] as num?)?.toInt() ??
        0;
    final resType = _latestClaim?['resolutionType']?.toString() ?? 'REFUND_FULL';
    final prefix = code.isNotEmpty ? '[Klaim #$code · $orderCode] ' : '';
    if (resType == 'REPLACE_FISH') {
      return '${prefix}Halo kak, klaim ganti ikan saya sudah disetujui. Mohon info jadwal dan resi pengiriman ikan penggantinya ya.';
    }
    return '${prefix}Halo kak, klaim ${_resolutionLabel(resType)} (${rp(amount)}) sudah disetujui. Bagaimana proses pengembalian dananya ya?';
  }

  Future<void> _sendRefundToSeller() async {
    final accNum = _accountNumCtrl.text.trim();
    if (accNum.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Isi nomor rekening atau nomor e-wallet tujuan terlebih dahulu.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final accName = _accountNameCtrl.text.trim().isNotEmpty
        ? _accountNameCtrl.text.trim()
        : ApiService.currentBuyerName;
    final code = _latestClaim?['claimCode']?.toString() ?? '';
    final orderCode = _latestClaim?['order']?['orderCode']?.toString() ?? orderId ?? '';
    final amount = (_latestClaim?['approvedAmount'] as num?)?.toInt() ??
        (_latestClaim?['claimValue'] as num?)?.toInt() ??
        0;
    final resType = _latestClaim?['resolutionType']?.toString() ?? 'REFUND_FULL';
    final prefix = code.isNotEmpty ? '[Klaim #$code · $orderCode] ' : '';

    final body =
        '${prefix}Halo kak, klaim ${_resolutionLabel(resType)} (${rp(amount)}) sudah disetujui. '
        'Mohon transfer dana refund ke $_bankMethod: $accNum (a.n. $accName). Terima kasih!';

    setState(() => _sendingRefundInfo = true);
    try {
      final res = await http.post(
        Uri.parse('${ApiService.baseUrl}/api/chat/messages'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'sender': 'BUYER',
          'senderName': ApiService.currentBuyerName,
          'body': body,
        }),
      );
      if (!mounted) return;
      setState(() {
        _sendingRefundInfo = false;
        if (res.statusCode == 200 || res.statusCode == 201) {
          _refundSent = true;
        }
      });
      if (res.statusCode == 200 || res.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Info rekening refund terkirim ke chat penjual!'),
            backgroundColor: Color(0xFF2EAD5B),
          ),
        );
        push(context, const ChatScreen());
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal mengirim pesan ke penjual. Coba buka menu Chat.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _sendingRefundInfo = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Koneksi bermasalah saat mengirim info rekening.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final remoteOrders = await ApiService.getBuyerOrders();
    final activeOrders =
        remoteOrders.where((o) => o.statusPayment != 'CANCELLED').toList();
    if (mounted && ApiService.lastOrdersFetchOk) {
      setState(() {
        _orders = activeOrders;
        if (_orders.isEmpty) {
          orderId = null;
        } else if (orderId == null || !_orders.any((o) => o.id == orderId)) {
          orderId = _orders.first.id;
        }
      });
    } else if (mounted && _orders.isNotEmpty && orderId == null) {
      orderId = _orders.first.id;
    }

    final claims = await ApiService.getBuyerClaims();
    if (mounted && claims.isNotEmpty) {
      final latest = claims.first as Map<String, dynamic>;
      final st = latest['status']?.toString();
      setState(() {
        _latestClaim = latest;
        _existingClaimStatus = st;
        sent = st == 'PENDING';
      });
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _handleAjukan() async {
    if (orderId == null || !hasVideo || _pickedVideoBytes == null || _pickedVideoName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih file video unboxing dari perangkat Anda terlebih dahulu.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() => _submitting = true);

    final selected = _orders.firstWhere(
      (o) => o.id == orderId,
      orElse: () => _orders.first,
    );

    final res = await ApiService.submitClaim(
      orderId: selected.backendOrderId,
      orderCode: selected.id,
      reason: _reasonController.text.trim().isNotEmpty
          ? _reasonController.text.trim()
          : 'Ikan mati saat unboxing paket diterima.',
      videoBytes: _pickedVideoBytes,
      videoFilename: _pickedVideoName,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res != null) {
      setState(() {
        _latestClaim = res;
        sent = true;
        _existingClaimStatus = 'PENDING';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Klaim garansi & video unboxing berhasil diunggah! Penjual akan meninjau dalam 24 jam.'),
          backgroundColor: Color(0xFF2EAD5B),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiService.lastError ??
                'Gagal mengajukan klaim. Pastikan pesanan sudah dikirim atau selesai.',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Widget _buildApprovedCard() {
    final resType = _latestClaim?['resolutionType']?.toString() ?? 'REFUND_FULL';
    final amount = (_latestClaim?['approvedAmount'] as num?)?.toInt() ??
        (_latestClaim?['claimValue'] as num?)?.toInt() ??
        0;
    final note = _latestClaim?['sellerNote']?.toString() ?? '';
    final code = _latestClaim?['claimCode']?.toString() ?? '';
    final orderCode = _latestClaim?['order']?['orderCode']?.toString() ?? '';
    final isReplace = resType == 'REPLACE_FISH';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F8EE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2EAD5B)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check_circle, color: Color(0xFF2EAD5B), size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                isReplace
                    ? 'Klaim Garansi Disetujui (Ganti Ikan)'
                    : 'Klaim Disetujui · ${_resolutionLabel(resType)} ${rp(amount)}',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1B6334)),
              ),
              if (code.isNotEmpty || orderCode.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Kode: #$code${orderCode.isNotEmpty ? ' · Pesanan $orderCode' : ''}',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF2B6E44)),
                  ),
                ),
            ]),
          ),
        ]),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Catatan penjual: "$note"',
              style: const TextStyle(fontSize: 11, color: Color(0xFF1B6334)),
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (!isReplace) ...[
          const Text(
            'Tujuan Pengembalian Dana (Rekening / E-Wallet)',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1B6334)),
          ),
          const SizedBox(height: 6),
          Row(children: [
            SizedBox(
              width: 112,
              child: DropdownButtonFormField<String>(
                initialValue: _bankMethod,
                isExpanded: true,
                decoration: fieldDec('').copyWith(
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                items: const ['BCA', 'BRI', 'BNI', 'Mandiri', 'DANA', 'OVO', 'GoPay', 'ShopeePay']
                    .map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 12))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _bankMethod = v);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _accountNumCtrl,
                keyboardType: TextInputType.number,
                decoration: fieldDec('No. Rekening / No. HP').copyWith(
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _accountNameCtrl,
            decoration: fieldDec('Atas nama pemilik rekening').copyWith(
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _sendingRefundInfo ? null : _sendRefundToSeller,
              icon: Icon(_refundSent ? Icons.mark_chat_read : Icons.send, size: 16),
              label: Text(
                _sendingRefundInfo
                    ? 'Mengirim ke Chat...'
                    : (_refundSent ? 'Kirim Ulang Rekening via Chat' : 'Kirim Data Rekening & Chat Penjual'),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B6334),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ] else
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Penjual menyetujui penggantian ikan baru. Silakan koordinasikan jadwal kirim & resi lewat Chat.',
              style: TextStyle(fontSize: 11, color: Color(0xFF1B6334)),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => push(
              context,
              ChatScreen(
                initialMessage: _defaultCoordinationMsg(),
              ),
            ),
            icon: const Icon(Icons.chat_bubble_outline, size: 16),
            label: Text(
              isReplace ? 'Koordinasi Pengiriman via Chat' : 'Tanya / Chat Penjual Langsung',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1B6334),
              side: const BorderSide(color: Color(0xFF2EAD5B)),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _buildRejectedCard() {
    final note = _latestClaim?['sellerNote']?.toString() ?? '';
    final code = _latestClaim?['claimCode']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.cancel_outlined, color: Colors.red.shade700, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Klaim Garansi${code.isNotEmpty ? ' #$code' : ''} Ditolak Penjual',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: Colors.red.shade800),
            ),
          ),
        ]),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Alasan penjual: "$note"',
              style: TextStyle(fontSize: 11, color: Colors.red.shade900)),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => push(
            context,
            ChatScreen(
              initialMessage: code.isNotEmpty
                  ? '[Klaim #$code] Halo kak, mohon penjelasan terkait keputusan klaim garansi pesanan saya.'
                  : null,
            ),
          ),
          icon: const Icon(Icons.chat_bubble_outline, size: 15),
          label: const Text('Hubungi Penjual via Chat', style: TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red.shade700,
            side: BorderSide(color: Colors.red.shade300),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_existingClaimStatus == 'APPROVED')
        _buildApprovedCard()
      else if (_existingClaimStatus == 'REJECTED')
        _buildRejectedCard()
      else if (sent || _existingClaimStatus == 'PENDING')
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: const Color(0xFFFFF6DD),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.amberDark.withValues(alpha: 0.5))),
          child: const Row(children: [
            Icon(Icons.hourglass_top, color: C.amberDark, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Klaim garansi Anda sedang kami tinjau bersama penjual.',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: C.amberDark),
              ),
            ),
          ]),
        ),
      const Text('Form Klaim Garansi Ikan Mati',
          style: TextStyle(fontWeight: FontWeight.w800, color: C.navy)),
      const SizedBox(height: 4),
      const Text(
          'Silakan unggah video unboxing tanpa terputus sebagai syarat utama pengajuan klaim garansi kematian ikan.',
          style: TextStyle(fontSize: 11, color: C.mute)),
      const SizedBox(height: 10),
      GestureDetector(
        onTap: _pickVideo,
        child: Container(
          height: 110,
          width: double.infinity,
          decoration: BoxDecoration(
            color: hasVideo ? const Color(0xFFF0FDF4) : C.field,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: hasVideo ? Colors.green : C.sky, width: 1.5),
          ),
          child: Center(
            child: hasVideo
                ? Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.check_circle, color: Colors.green, size: 30),
                    const SizedBox(height: 6),
                    Text(
                      '${_pickedVideoName ?? 'unboxing_ikan.mp4'} siap diunggah',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.green),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _pickedVideoSize != null
                          ? 'Ukuran: ${(_pickedVideoSize! / (1024 * 1024)).toStringAsFixed(1)} MB · Format Video'
                          : 'Ukuran: 4.2 MB · Format: MP4 (Tanpa Terputus)',
                      style: const TextStyle(fontSize: 10, color: C.mute),
                    ),
                  ])
                : const Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.upload_outlined, size: 28, color: C.blue),
                    SizedBox(height: 4),
                    Text('Upload Video Unboxing', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    Text('Format MP4, MOV (Maks. 50MB)', style: TextStyle(fontSize: 10, color: C.mute)),
                  ]),
          ),
        ),
      ),
      fieldLabel('ID Pesanan'),
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('Memuat daftar pesanan...', style: TextStyle(fontSize: 12, color: C.mute)),
        )
      else
        DropdownButtonFormField<String>(
          initialValue: _orders.any((o) => o.id == orderId) ? orderId : (_orders.isNotEmpty ? _orders.first.id : null),
          isExpanded: true,
          hint: const Text('Pilih pesanan yang bermasalah...', style: TextStyle(fontSize: 13)),
          decoration: fieldDec(''),
          items: [
            for (final o in _orders)
              DropdownMenuItem(
                value: o.id,
                child: Text(
                  '${o.id} · ${o.names.isNotEmpty ? o.names.first : 'Pesanan'} (Rp ${o.total})',
                  style: const TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              )
          ],
          onChanged: (v) => setState(() => orderId = v),
        ),
      if (!_loading && _orders.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Belum ada pesanan untuk diklaim.',
              style: TextStyle(fontSize: 11, color: C.mute)),
        ),
      fieldLabel('Catatan Tambahan (opsional)'),
      TextField(
        controller: _reasonController,
        maxLines: 3,
        decoration: fieldDec('Jelaskan kondisi ikan saat diterima...'),
      ),
      const SizedBox(height: 14),
      Btn(
        _submitting ? 'Mengirim Klaim...' : 'Ajukan Klaim',
        gold: true,
        onTap: (orderId == null || !hasVideo || _submitting) ? null : _handleAjukan,
      ),
    ]);
  }
}

class ClaimScreen extends StatelessWidget {
  const ClaimScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          const AppHeader('Pusat Klaim Garansi'),
          const Expanded(child: _ClaimBody()),
        ]),
      );
}

class _ClaimBody extends StatelessWidget {
  const _ClaimBody();
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Text('Ajukan & pantau klaim garansi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          SizedBox(height: 12),
          ClaimForm(),
        ],
      );
}

// ───────────── Profil (tab) ─────────────
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends State<ProfileScreen> {
  bool claimOpen = false;
  int _ordersCount = 0;
  int _activeClaimsCount = 0;
  bool _uploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _ordersCount = cart.orders.length;
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    final results = await Future.wait([
      ApiService.getMyProfile(),
      ApiService.getBuyerOrders(),
      ApiService.getBuyerClaims(),
    ]);
    if (!mounted) return;
    final remoteOrders = results[1] as List<Order>;
    final claims = results[2] as List<dynamic>;
    setState(() {
      _ordersCount = remoteOrders.length;
      _activeClaimsCount = claims.where((c) => c['status']?.toString() == 'PENDING').length;
    });
  }

  Future<void> _pickAndUploadPhoto() async {
    try {
      final picker = ImagePicker();
      final XFile? img = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        imageQuality: 85,
      );
      if (img == null) return;
      final bytes = await img.readAsBytes();
      if (!mounted) return;
      setState(() => _uploadingPhoto = true);
      final url = await ApiService.uploadProfilePhoto(bytes, img.name);
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            url != null
                ? 'Foto profil berhasil diperbarui!'
                : (ApiService.lastError ?? 'Gagal mengunggah foto profil.'),
          ),
          backgroundColor: url != null ? const Color(0xFF2EAD5B) : Colors.redAccent,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memilih foto profil.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Widget _stat(String v, String l) => Expanded(
        child: Column(children: [
          Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.navy)),
          Text(l, style: const TextStyle(fontSize: 11, color: C.mute)),
        ]),
      );

  Widget _row(IconData i, String t, String s, VoidCallback onTap,
          {Color color = C.blue, Widget? trailing}) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: color.withAlpha(30), borderRadius: BorderRadius.circular(10)),
              child: Icon(i, size: 18, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: color == Colors.red ? Colors.red : C.ink)),
                Text(s, style: const TextStyle(fontSize: 11, color: C.mute)),
              ]),
            ),
            trailing ?? const Icon(Icons.chevron_right, color: C.mute),
          ]),
        ),
      );

  Widget _buildAvatar() {
    final photo = ApiService.currentBuyerPhotoUrl;
    return GestureDetector(
      onTap: _uploadingPhoto ? null : _pickAndUploadPhoto,
      child: Stack(children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: C.skySoft,
          child: _uploadingPhoto
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                )
              : (photo != null && photo.isNotEmpty)
                  ? ClipOval(
                      child: Image.network(
                        ApiService.resolveUrl(photo),
                        width: 80,
                        height: 80,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.person, size: 44, color: Colors.white),
                      ),
                    )
                  : const Icon(Icons.person, size: 44, color: Colors.white),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: const BoxDecoration(color: C.amber, shape: BoxShape.circle),
            child: const Icon(Icons.photo_camera, size: 12, color: C.ink),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: RefreshIndicator(
          onRefresh: _loadProfileData,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              WaveHeader(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Column(children: [
                      _buildAvatar(),
                      const SizedBox(height: 8),
                      Text(ApiService.currentBuyerName,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                      const SizedBox(height: 2),
                      Text(ApiService.currentBuyerEmail,
                          style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(children: [
                  Box(
                    child: Row(children: [
                      _stat('$_ordersCount', 'Pesanan'),
                      _stat('$_activeClaimsCount', 'Klaim Aktif'),
                    ]),
                  ),
                  Box(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      _row(Icons.receipt_long, 'Riwayat Pesanan', '$_ordersCount pesanan',
                          () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const OrdersScreen(back: true)),
                        );
                        _loadProfileData();
                      }),
                      const Divider(height: 1, color: C.line),
                      _row(Icons.shield_outlined, 'Pusat Klaim Garansi Ikan Mati',
                          'Ajukan & pantau klaim garansi',
                          () => setState(() => claimOpen = !claimOpen),
                          color: C.amberDark,
                          trailing: Icon(claimOpen ? Icons.expand_less : Icons.expand_more, color: C.mute)),
                      if (claimOpen)
                        const Padding(
                            padding: EdgeInsets.fromLTRB(14, 0, 14, 14), child: ClaimForm()),
                      const Divider(height: 1, color: C.line),
                      _row(Icons.chat_bubble_outline, 'Pesan', 'Chat dengan penjual',
                          () => push(context, const MessagesScreen())),
                      const Divider(height: 1, color: C.line),
                      _row(Icons.notifications_none, 'Notifikasi', 'Lelang & pesanan',
                          () => push(context, const NotificationScreen())),
                      const Divider(height: 1, color: C.line),
                      _row(Icons.settings_outlined, 'Pengaturan Akun', 'Profil, foto, keamanan',
                          () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                        );
                        _loadProfileData();
                      }),
                    ]),
                  ),
                  Box(
                    padding: EdgeInsets.zero,
                    child: _row(Icons.logout, 'Keluar', 'Keluar dari akun ini', () {
                      ApiService.logout();
                      Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const SplashScreen()),
                          (r) => false);
                    }, color: Colors.red),
                  ),
                ]),
              ),
            ],
          ),
        ),
      );
}

// ───────────── Edit Profil ─────────────
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileState();
}

class _EditProfileState extends State<EditProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  Uint8List? _pickedPhotoBytes;
  String? _pickedPhotoName;
  bool _saving = false;
  bool _loadingProfile = true;

  @override
  void initState() {
    super.initState();
    _syncControllersFromCache();
    _fetchFreshProfile();
  }

  void _syncControllersFromCache() {
    _nameCtrl.text = ApiService.currentBuyerName;
    _usernameCtrl.text = ApiService.currentBuyerUsername;
    _emailCtrl.text = ApiService.currentBuyerEmail;
    _phoneCtrl.text = ApiService.currentBuyerPhone;
  }

  Future<void> _fetchFreshProfile() async {
    await ApiService.getMyProfile();
    if (!mounted) return;
    setState(() {
      _syncControllersFromCache();
      _loadingProfile = false;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picker = ImagePicker();
      final XFile? img = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        imageQuality: 85,
      );
      if (img == null) return;
      final bytes = await img.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedPhotoBytes = bytes;
        _pickedPhotoName = img.name;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memilih foto dari galeri.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _saveProfile() async {
    if (_nameCtrl.text.trim().length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama lengkap minimal 2 karakter.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _saving = true);

    if (_pickedPhotoBytes != null && _pickedPhotoName != null) {
      final uploaded = await ApiService.uploadProfilePhoto(_pickedPhotoBytes!, _pickedPhotoName!);
      if (uploaded == null && mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ApiService.lastError ?? 'Gagal mengunggah foto profil.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    }

    final ok = await ApiService.updateMyProfile(
      name: _nameCtrl.text,
      username: _usernameCtrl.text,
      phone: _phoneCtrl.text,
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil diperbarui!'),
          backgroundColor: Color(0xFF2EAD5B),
        ),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ApiService.lastError ?? 'Gagal menyimpan perubahan profil.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _openChangePasswordDialog() {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confCtrl = TextEditingController();
    bool submitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Ubah Kata Sandi', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: curCtrl,
              obscureText: true,
              decoration: fieldDec('Kata sandi saat ini'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: fieldDec('Kata sandi baru (min. 6 karakter)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: confCtrl,
              obscureText: true,
              decoration: fieldDec('Ulangi kata sandi baru'),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (newCtrl.text.length < 6 || newCtrl.text != confCtrl.text) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Kata sandi baru minimal 6 karakter dan harus cocok.'),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                        return;
                      }
                      setDlgState(() => submitting = true);
                      final ok = await ApiService.changePassword(curCtrl.text, newCtrl.text);
                      if (!ctx.mounted) return;
                      setDlgState(() => submitting = false);
                      if (ok) {
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Kata sandi berhasil diubah!'),
                            backgroundColor: Color(0xFF2EAD5B),
                          ),
                        );
                      } else {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(ApiService.lastError ?? 'Kata sandi saat ini salah.'),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: C.navy, foregroundColor: Colors.white),
              child: Text(submitting ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    ).then((_) {
      curCtrl.dispose();
      newCtrl.dispose();
      confCtrl.dispose();
    });
  }

  Widget _buildPhotoPicker() {
    final photo = ApiService.currentBuyerPhotoUrl;
    return GestureDetector(
      onTap: _pickPhoto,
      child: Stack(children: [
        Container(
          width: 78,
          height: 78,
          decoration: const BoxDecoration(color: C.skySoft, shape: BoxShape.circle),
          clipBehavior: Clip.antiAlias,
          child: _pickedPhotoBytes != null
              ? Image.memory(_pickedPhotoBytes!, fit: BoxFit.cover)
              : (photo != null && photo.isNotEmpty)
                  ? Image.network(
                      ApiService.resolveUrl(photo),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.person, size: 44, color: Colors.white),
                    )
                  : const Icon(Icons.person, size: 44, color: Colors.white),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(color: C.amber, shape: BoxShape.circle),
            child: const Icon(Icons.photo_camera, size: 13, color: C.ink),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListView(padding: EdgeInsets.zero, children: [
          WaveHeader(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(children: [
                  const Row(children: [
                    RoundBack(),
                    SizedBox(width: 12),
                    Text('Edit Profil',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                  ]),
                  const SizedBox(height: 10),
                  _buildPhotoPicker(),
                ]),
              ),
            ),
          ),
          if (_loadingProfile)
            const LinearProgressIndicator(minHeight: 2, color: C.amber),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _F('Nama Lengkap', _nameCtrl, Icons.person_outline),
              _F('Username', _usernameCtrl, Icons.alternate_email, hint: 'Contoh: daffa_betta'),
              _F('Email', _emailCtrl, Icons.mail_outline, verified: true, readOnly: true),
              _F('Nomor Handphone', _phoneCtrl, Icons.phone_outlined, keyboard: TextInputType.phone),
              const SizedBox(height: 18),
              Btn(_saving ? 'Menyimpan...' : 'Simpan Profile', onTap: _saving ? null : _saveProfile),
              const SizedBox(height: 20),
              const Row(children: [
                Expanded(child: Divider(color: C.line)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text('KEAMANAN AKUN',
                      style: TextStyle(fontSize: 10, color: C.mute, letterSpacing: 1)),
                ),
                Expanded(child: Divider(color: C.line)),
              ]),
              const SizedBox(height: 12),
              Box(
                child: Row(children: [
                  const Icon(Icons.lock_outline, color: C.blue, size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Kata Sandi', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text('Ubah kata sandi akun Anda',
                          style: TextStyle(fontSize: 11, color: C.mute)),
                    ]),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(backgroundColor: C.field),
                    onPressed: _openChangePasswordDialog,
                    child: const Text('Ubah', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
              Center(
                child: TextButton(
                  onPressed: () => push(context, const ForgotPasswordScreen()),
                  child: const Text('Lupa kata sandi?', style: TextStyle(fontSize: 12, color: C.mute)),
                ),
              ),
            ]),
          ),
        ]),
      );
}

class _F extends StatelessWidget {
  final String label;
  final String? hint;
  final TextEditingController controller;
  final IconData icon;
  final bool verified;
  final bool readOnly;
  final TextInputType? keyboard;
  const _F(
    this.label,
    this.controller,
    this.icon, {
    this.hint,
    this.verified = false,
    this.readOnly = false,
    this.keyboard,
  });

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        fieldLabel(label),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboard,
          decoration: fieldDec(hint ?? label,
              fill: C.field,
              prefix: Icon(icon, size: 18, color: C.navy),
              suffix: verified
                  ? const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Center(
                          widthFactor: 1,
                          child: Text('✓ Terverifikasi',
                              style: TextStyle(color: Colors.green, fontSize: 10))))
                  : null),
        ),
      ]);
}
