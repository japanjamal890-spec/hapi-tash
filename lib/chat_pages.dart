import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';

const _chatBlue = Color(0xFF064A96);
const _chatAqua = Color(0xFF35C9E8);

class MessageInboxPage extends StatefulWidget {
  const MessageInboxPage({super.key, this.onUnreadChanged});
  final ValueChanged<int>? onUnreadChanged;
  @override
  State<MessageInboxPage> createState() => _MessageInboxPageState();
}

class _MessageInboxPageState extends State<MessageInboxPage> {
  bool loading = true;
  List<Map<String, dynamic>> conversations = [];
  Timer? timer;
  @override
  void initState() { super.initState(); _load(); timer = Timer.periodic(const Duration(seconds: 12), (_) => _load(silent: true)); }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }
  Future<void> _load({bool silent = false}) async {
    try {
      final r = await FriendApi.getConversations();
      final list = (r['conversations'] as List? ?? []).map((e) => Map<String,dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() { conversations = list; loading = false; });
      widget.onUnreadChanged?.call(list.fold<int>(0, (n, e) => n + (int.tryParse('${e['unread_count'] ?? 0}') ?? 0)));
    } catch (_) { if (mounted && !silent) setState(() => loading = false); }
  }
  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (conversations.isEmpty) return const Center(child: Text('Your conversations will appear here.'));
    return RefreshIndicator(onRefresh: _load, child: ListView.builder(itemCount: conversations.length, itemBuilder: (context, i) {
      final c = conversations[i]; final unread = int.tryParse('${c['unread_count'] ?? 0}') ?? 0;
      final photo = (c['photo_url'] ?? '').toString();
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        leading: CircleAvatar(radius: 27, backgroundColor: const Color(0xFFE8F3FF), backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null, child: photo.isEmpty ? const Icon(Icons.person, color: _chatBlue) : null),
        title: Text('${c['name'] ?? 'Friend'}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF173653))),
        subtitle: Text('${c['last_message'] ?? 'Start a conversation'}', maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: unread > 0 ? Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), child: Text('$unread', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))) : null,
        onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(friend: c))); await _load(); },
      );
    }));
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.friend});
  final Map<String, dynamic> friend;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final controller = TextEditingController(); final scroll = ScrollController();
  List<Map<String,dynamic>> messages = []; bool loading = true; bool sending = false; Timer? timer;
  String get publicId => '${widget.friend['public_id'] ?? widget.friend['publicId'] ?? ''}';
  @override
  void initState() { super.initState(); _refresh(); timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh(silent: true)); }
  @override
  void dispose() { timer?.cancel(); controller.dispose(); scroll.dispose(); super.dispose(); }
  Future<void> _refresh({bool silent = false}) async {
    if (publicId.isEmpty) return;
    try {
      await FriendApi.markChatRead(publicId);
      final r = await FriendApi.getChat(publicId);
      final list = (r['messages'] as List? ?? []).map((e) => Map<String,dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() { messages = list; loading = false; });
      WidgetsBinding.instance.addPostFrameCallback((_) { if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent); });
    } catch (_) { if (mounted && !silent) setState(() => loading = false); }
  }
  Future<void> _send() async {
    final value = controller.text.trim(); if (value.isEmpty || sending) return;
    setState(() => sending = true);
    try { await FriendApi.sendMessage(receiverPublicId: publicId, message: value); controller.clear(); await _refresh(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message not sent: $e'))); }
    finally { if (mounted) setState(() => sending = false); }
  }
  @override
  Widget build(BuildContext context) {
    final name = '${widget.friend['name'] ?? 'Friend'}'; final photo = '${widget.friend['photo_url'] ?? ''}';
    return Scaffold(backgroundColor: const Color(0xFFF4F8FC), appBar: AppBar(backgroundColor: _chatBlue, titleSpacing: 0, title: Row(children: [CircleAvatar(radius: 18, backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null, child: photo.isEmpty ? const Icon(Icons.person) : null), const SizedBox(width: 10), Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)))])),
      body: Column(children: [Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : ListView.builder(controller: scroll, padding: const EdgeInsets.all(14), itemCount: messages.length, itemBuilder: (context, i) {
        final m = messages[i]; final mine = m['is_mine'] == 1 || m['is_mine'] == true;
        return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: Container(margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), constraints: const BoxConstraints(maxWidth: 290), decoration: BoxDecoration(color: mine ? _chatBlue : Colors.white, borderRadius: BorderRadius.circular(16)), child: Text('${m['message'] ?? ''}', style: TextStyle(color: mine ? Colors.white : const Color(0xFF173653), fontSize: 15))));
      })), SafeArea(top: false, child: Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(10, 8, 10, 8), child: Row(children: [Expanded(child: TextField(controller: controller, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: 'Write a message...', filled: true, fillColor: const Color(0xFFF1F5FA), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11)))), const SizedBox(width: 8), CircleAvatar(backgroundColor: _chatAqua, child: IconButton(onPressed: sending ? null : _send, icon: sending ? const SizedBox(width: 18,height:18,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.send_rounded,color:_chatBlue)))]))) ]));
  }
}
