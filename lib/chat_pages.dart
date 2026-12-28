import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'friend_api.dart';
import 'profile_api.dart';
import 'room_page.dart';

const _chatBlue = Color(0xFF064A96);
const _chatAqua = Color(0xFF35C9E8);
const _invitePrefix = 'HAPI_ROOM_INVITE_V1:';

Map<String, dynamic>? _invite(String text) {
  if (!text.startsWith(_invitePrefix)) return null;
  try {
    final value = jsonDecode(text.substring(_invitePrefix.length));
    if (value is Map && (value['id'] ?? '').toString().isNotEmpty) {
      return Map<String, dynamic>.from(value);
    }
  } catch (_) {}
  return null;
}
String _preview(dynamic value) {
  final text = (value ?? '').toString();
  final invite = _invite(text);
  return invite == null ? text : 'Room invitation: ${invite['name'] ?? 'Room'}';
}
String _photo(Map<String, dynamic> data) {
  for (final key in ['photo_url','sender_photo_url','avatar_url','dp','profile_photo_url','profile_picture','photo','image_url']) {
    final v = (data[key] ?? '').toString().trim();
    if (v.isNotEmpty) return v;
  }
  return '';
}
Widget _avatar(String photo, double radius) => CircleAvatar(
  radius: radius, backgroundColor: const Color(0xFFE8F3FF),
  child: photo.isEmpty ? Icon(Icons.person, color: _chatBlue, size: radius * 1.2) : ClipOval(
    child: Image.network(photo, width: radius * 2, height: radius * 2, fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Icon(Icons.person, color: _chatBlue, size: radius * 1.2))),
);

class MessageInboxPage extends StatefulWidget {
  const MessageInboxPage({super.key, this.onUnreadChanged});
  final ValueChanged<int>? onUnreadChanged;
  @override
  State<MessageInboxPage> createState() => _MessageInboxPageState();
}
class _MessageInboxPageState extends State<MessageInboxPage> {
  List<Map<String, dynamic>> conversations = [];
  Timer? timer;
  bool refreshing = false;
  @override
  void initState() { super.initState(); _load(); timer = Timer.periodic(const Duration(seconds: 8), (_) => _load()); }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }
  Future<void> _load() async {
    if (refreshing) return;
    refreshing = true;
    try {
      final r = await FriendApi.getConversations();
      final list = (r['conversations'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() => conversations = list);
      widget.onUnreadChanged?.call(list.fold<int>(0, (n,e) => n + (int.tryParse('${e['unread_count'] ?? 0}') ?? 0)));
    } catch (_) {} finally { refreshing = false; }
  }
  @override
  Widget build(BuildContext context) {
    if (conversations.isEmpty) return const Center(child: Text('Your conversations will appear here.'));
    return ListView.builder(padding: const EdgeInsets.all(12), itemCount: conversations.length, itemBuilder: (context, i) {
      final c = conversations[i];
      final unread = int.tryParse('${c['unread_count'] ?? 0}') ?? 0;
      return Card(margin: const EdgeInsets.symmetric(vertical: 6), child: ListTile(
        leading: _avatar(_photo(c), 27), title: Text('${c['name'] ?? 'Friend'}', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(_preview(c['last_message'] ?? 'Start a conversation'), maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: unread > 0 ? CircleAvatar(radius: 13, backgroundColor: Colors.red, child: Text(unread > 99 ? '99+' : '$unread', style: const TextStyle(color: Colors.white, fontSize: 11))) : const Icon(Icons.chevron_right),
        onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(friend: c))); if (mounted) _load(); },
      ));
    });
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.friend});
  final Map<String, dynamic> friend;
  @override
  State<ChatPage> createState() => _ChatPageState();
}
class _ChatPageState extends State<ChatPage> {
  final controller = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>> messages = [];
  final Set<String> rejected = {};
  Timer? timer;
  bool refreshing = false, loaded = false;
  final Map<String, Map<String, dynamic>> _pending = {};
  Map<String, dynamic> _myProfile = {};
  bool get sending => false;
  Future<void> _loadMyProfile() async {
    final profile = await ProfileApi.getCachedMyProfile();
    if (mounted && profile != null) setState(() => _myProfile = profile);
  }
  String _time(dynamic raw) {
    if (raw == null) return '';
    final text = raw.toString().trim();
    if (text.isEmpty) return '';
    DateTime? date;
    final number = int.tryParse(text);
    if (number != null) {
      date = DateTime.fromMillisecondsSinceEpoch(number < 100000000000 ? number * 1000 : number);
    } else {
      final normalized = text.replaceFirst(' ', 'T');
      final hasZone = RegExp(r'(Z|[+-]\d\d:?\d\d)$', caseSensitive: false).hasMatch(normalized);
      date = DateTime.tryParse(hasZone ? normalized : '${normalized}Z');
    }
    if (date == null) return '';
    final local = date.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return '$hour:${local.minute.toString().padLeft(2, '0')} ${local.hour < 12 ? 'AM' : 'PM'}';
  }
  String get publicId => '${widget.friend['public_id'] ?? widget.friend['publicId'] ?? ''}';
  String get friendName => '${widget.friend['name'] ?? 'Friend'}';
  String _key(Map<String, dynamic> m) => '${m['id'] ?? m['client_message_id'] ?? ''}';
  @override
  void initState() { super.initState(); _loadMyProfile(); _refresh(); _loadRejected(); timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh()); }
  Future<void> _loadRejected() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => rejected.addAll(prefs.getStringList('room_invite_rejected_$publicId') ?? []));
  }
  Future<void> _reject(Map<String, dynamic> m) async {
    final key = _key(m);
    if (key.isEmpty) return;
    setState(() => rejected.add(key));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('room_invite_rejected_$publicId', rejected.toList());
  }
  @override
  void dispose() { timer?.cancel(); controller.dispose(); scroll.dispose(); super.dispose(); }
  void _bottom() { WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent); }); }
  Future<void> _refresh() async {
    if (refreshing || publicId.isEmpty) return;
    refreshing = true;
    try {
      final r = await FriendApi.getChat(publicId);
      final list = (r['messages'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      final stick = !loaded || !scroll.hasClients || scroll.position.extentAfter < 120;
      final oldLength = messages.length;
      setState(() {
        for (final m in list) {
          final clientId = (m['client_message_id'] ?? '').toString();
          if (clientId.isNotEmpty) _pending.remove(clientId);
        }
        messages = [...list, ..._pending.values];
        loaded = true;
      });
      if (stick && messages.length != oldLength) _bottom();
      // Read receipts must not block the next refresh or sending.
      if (list.any((m) => m['is_mine'] != 1 && m['is_mine'] != true)) {
        unawaited(FriendApi.markChatRead(publicId).then<void>((_) {}).catchError((Object _) {}));
      }
    } catch (_) {} finally { refreshing = false; }
  }
  Future<void> _send() async {
    final value = controller.text.trim();
    if (value.isEmpty || publicId.isEmpty) return;
    final clientId = DateTime.now().microsecondsSinceEpoch.toString();
    final local = <String, dynamic>{
      'client_message_id': clientId,
      'message': value,
      'is_mine': 1,
      'sender_name': _myProfile['name'] ?? 'You',
      'sender_photo_url': _myProfile['photo_url'] ?? '',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    };
    controller.clear();
    setState(() {
      _pending[clientId] = local;
      messages = [...messages, local];
    });
    _bottom();
    try {
      await FriendApi.sendMessage(receiverPublicId: publicId, message: value, clientMessageId: clientId);
      if (mounted) unawaited(_refresh());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pending.remove(clientId);
        messages.removeWhere((m) => m['client_message_id'] == clientId);
      });
      if (controller.text.isEmpty) controller.text = value;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message not sent: $e')));
    }
  }
  final Map<String, Future<String>> _roomPublicIds = {};
  Future<String> _roomPublicId(String id) => _roomPublicIds.putIfAbsent(id, () async {
    try {
      final result = await FriendApi.getRoomDetails(id);
      final room = result['room'];
      if (room is Map) return (room['owner_public_id'] ?? '').toString();
    } catch (_) {}
    return '';
  });
  Widget _roomIdLabel(Map<String, dynamic> invite, String id) {
    final publicId = (invite['public_id'] ?? '').toString().trim();
    const style = TextStyle(fontSize: 12, color: Colors.black54);
    if (publicId.isNotEmpty) return Text('Room ID: $publicId', style: style);
    return FutureBuilder<String>(
      future: _roomPublicId(id),
      builder: (_, snapshot) {
        final value = snapshot.data ?? '';
        return Text(value.isEmpty ? 'Room invitation' : 'Room ID: $value', style: style);
      },
    );
  }
  bool _openingInvite = false;
  Future<void> _openInvite(String id) async {
    if (_openingInvite || id.trim().isEmpty) return;
    setState(() => _openingInvite = true);
    try {
      final result = await FriendApi.getRoomDetails(id.trim());
      final room = result['room'];
      if (room is! Map) throw Exception('Room details unavailable');
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => RoomInsidePage(
          roomId: id.trim(),
          initialRoom: Map<String, dynamic>.from(room),
        ),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cannot enter room: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _openingInvite = false);
    }
  }
  Widget _inviteCard(Map<String, dynamic> m, Map<String, dynamic> invite, bool mine) {
    final id = '${invite['id']}';
    final photo = '${invite['photo'] ?? ''}';
    final hidden = rejected.contains(_key(m));
    return Container(width: 260, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFDCE8F4))), child: Column(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(borderRadius: BorderRadius.circular(10), child: photo.isEmpty ? const SizedBox(height: 150, width: double.infinity, child: Icon(Icons.home, size: 65, color: _chatBlue)) : Image.network(photo, height: 150, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(height: 150, child: Icon(Icons.home, size: 65)))),
      const SizedBox(height: 8), Text('${invite['name'] ?? 'Room'}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: _chatBlue)),
      if ('${invite['description'] ?? ''}'.trim().isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('${invite['description']}', textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Color(0xFF173653))),
      ],
      const SizedBox(height: 4),
      _roomIdLabel(invite, id),
      if (!mine && !hidden) ...[const SizedBox(height: 8), Row(children: [
        Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _chatBlue, foregroundColor: Colors.white), onPressed: _openingInvite ? null : () => _openInvite(id), child: const Text('Enter'))),
        const SizedBox(width: 6), Expanded(child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _chatBlue, foregroundColor: Colors.white), onPressed: () => _reject(m), child: const Text('Reject'))),
      ])],
    ]));
  }
  Widget _message(Map<String, dynamic> m) {
    final mine = m['is_mine'] == 1 || m['is_mine'] == true;
    final value = '${m['message'] ?? ''}';
    final invite = _invite(value);
    final sender = (m['sender_name'] ?? (mine ? _myProfile['name'] ?? 'You' : friendName)).toString();
    final photo = _photo(m);
    final time = _time(m['created_at']);
    final child = invite != null ? _inviteCard(m, invite, mine) : Container(
      constraints: const BoxConstraints(maxWidth: 260), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: mine ? _chatBlue : Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(sender, style: TextStyle(fontWeight: FontWeight.bold, color: mine ? _chatAqua : _chatBlue, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(color: mine ? Colors.white : const Color(0xFF173653), fontSize: 15)),
        if (time.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(time, style: TextStyle(fontSize: 10, color: mine ? Colors.white70 : Colors.black54)),
        ],
      ]));
    return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (!mine) ...[_avatar(photo.isEmpty ? _photo(widget.friend) : photo, 16), const SizedBox(width: 6)],
          Flexible(child: child),
          if (mine) ...[const SizedBox(width: 6), _avatar(photo.isEmpty ? _photo(_myProfile) : photo, 16)],
        ])));
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F8FC),
    appBar: AppBar(backgroundColor: _chatBlue, title: Row(children: [_avatar(_photo(widget.friend), 18), const SizedBox(width: 10), Expanded(child: Text(friendName))])),
    body: Column(children: [
      Expanded(child: ListView.builder(controller: scroll, padding: const EdgeInsets.all(14), itemCount: messages.length, itemBuilder: (_, i) => _message(messages[i]))),
      SafeArea(top: false, child: Container(color: Colors.white, padding: const EdgeInsets.all(10), child: Row(children: [
        Expanded(child: TextField(controller: controller, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Write a message...', border: OutlineInputBorder()), onSubmitted: (_) => _send())),
        IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded, color: _chatBlue)),
      ]))),
    ]));
}
