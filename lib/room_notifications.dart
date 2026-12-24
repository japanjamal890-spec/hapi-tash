import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';
import 'chat_pages.dart';

const _blue = Color(0xFF064A96);

class RoomNotificationsButton extends StatefulWidget {
  const RoomNotificationsButton({super.key});
  @override
  State<RoomNotificationsButton> createState() => _RoomNotificationsButtonState();
}

class _RoomNotificationsButtonState extends State<RoomNotificationsButton> {
  Timer? _timer;
  int _messages = 0, _requests = 0;
  bool _busy = false, _open = false;
  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _refresh());
  }
  Future<void> _refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      final results = await Future.wait([FriendApi.getMessageCount(), FriendApi.getFriendRequestCount()]);
      if (!mounted) return;
      final m = int.tryParse('${results[0]['count'] ?? 0}') ?? 0;
      final r = int.tryParse('${results[1]['count'] ?? 0}') ?? 0;
      if (m != _messages || r != _requests) setState(() { _messages = m; _requests = r; });
    } catch (_) { /* Preserve last known unread counts on network failure. */ }
    finally { _busy = false; }
  }
  Future<void> _show() async {
    if (_open) return;
    _open = true;
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const _RoomSocialPage()));
    } finally {
      _open = false;
      if (mounted) _refresh();
    }
  }
  @override
  void dispose() { _timer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (_messages + _requests <= 0) return const SizedBox.shrink();
    return Semantics(label: 'Social notifications', button: true, child: InkWell(
      onTap: _show, child: SizedBox(width: 44, height: 44, child: Stack(alignment: Alignment.center, children: [
        const Icon(Icons.message_rounded, color: Colors.white, size: 26),
        Positioned(top: 5, right: 5, child: Container(width: 11, height: 11,
          decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)))),
      ])),
    ));
  }
}

class _RoomSocialPage extends StatefulWidget {
  const _RoomSocialPage();
  @override
  State<_RoomSocialPage> createState() => _RoomSocialPageState();
}
class _RoomSocialPageState extends State<_RoomSocialPage> {
  int tab = 0, messages = 0, requests = 0;
  List<Map<String, dynamic>> friends = [], pending = [];
  Timer? timer;
  bool busy = false, acting = false;
  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }
  Future<void> _load() async {
    if (busy) return;
    busy = true;
    try {
      final r = await Future.wait([FriendApi.getFriends(), FriendApi.getFriendRequests(), FriendApi.getMessageCount(), FriendApi.getFriendRequestCount()]);
      if (!mounted) return;
      setState(() {
        friends = (r[0]['friends'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
        pending = (r[1]['requests'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
        messages = int.tryParse('${r[2]['count'] ?? 0}') ?? 0;
        requests = int.tryParse('${r[3]['count'] ?? 0}') ?? 0;
      });
    } catch (_) {} finally { busy = false; }
  }
  Future<void> _select(int index) async {
    if (index == tab) return;
    setState(() => tab = index);
    if (index == 3) {
      try { await FriendApi.markFriendRequestsRead(); } catch (_) {}
    }
    await _load();
  }
  Future<void> _respond(Map<String, dynamic> item, String action) async {
    final id = int.tryParse('${item['id'] ?? item['request_id'] ?? item['requestId']}');
    if (id == null || acting) return;
    setState(() => acting = true);
    try { await FriendApi.respondToFriendRequest(requestId: id, action: action); await _load(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Request failed: $e'))); }
    finally { if (mounted) setState(() => acting = false); }
  }
  Widget _dot(String label, bool show) => Row(mainAxisSize: MainAxisSize.min, children: [Text(label),
    if (show) ...[const SizedBox(width: 5), Container(width: 9, height: 9, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle))]]);
  Widget _person(Map<String, dynamic> p, {bool request = false}) {
    final photo = '${p['photo_url'] ?? ''}';
    final name = '${p['nickname'] ?? p['name'] ?? 'Friend'}';
    return Card(child: Column(children: [ListTile(
      leading: CircleAvatar(backgroundImage: photo.isEmpty ? null : NetworkImage(photo), child: photo.isEmpty ? const Icon(Icons.person) : null),
      title: Text(name),
      onTap: request ? null : () async {
        await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ChatPage(friend: p)));
        if (mounted) _load();
      },
    ), if (request) Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      TextButton(onPressed: acting ? null : () => _respond(p, 'reject'), child: const Text('Reject')),
      TextButton(onPressed: acting ? null : () => _respond(p, 'accept'), child: const Text('Accept')),
    ])]));
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Social'), backgroundColor: _blue),
    body: Column(children: [
      Row(children: [
        Expanded(child: TextButton(onPressed: () => _select(0), child: const Text('Friends'))),
        Expanded(child: TextButton(onPressed: () => _select(1), child: _dot('Messages', messages > 0))),
        Expanded(child: TextButton(onPressed: () => _select(3), child: _dot('Requests', requests > 0))),
      ]),
      Expanded(child: tab == 1 ? MessageInboxPage(onUnreadChanged: (_) => _load()) :
        ListView(padding: const EdgeInsets.all(12), children: [
          if (tab == 0) ...friends.map((p) => _person(p)),
          if (tab == 3) ...pending.map((p) => _person(p, request: true)),
          if ((tab == 0 && friends.isEmpty) || (tab == 3 && pending.isEmpty))
            const Center(child: Text('Nothing here yet.')),
        ])),
    ]),
  );
}
