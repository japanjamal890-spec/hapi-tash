import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';

const _chatBlue = Color(0xFF064A96);
const _chatAqua = Color(0xFF35C9E8);

class MessageInboxPage extends StatefulWidget {
  const MessageInboxPage({
    super.key,
    this.onUnreadChanged,
  });

  final ValueChanged<int>? onUnreadChanged;

  @override
  State<MessageInboxPage> createState() => _MessageInboxPageState();
}

class _MessageInboxPageState extends State<MessageInboxPage> {
  List<Map<String, dynamic>> conversations = [];
  Timer? timer;
  bool refreshing = false;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  String _photoFrom(Map<String, dynamic> data) {
    for (final key in const [
      'photo_url',
      'avatar_url',
      'dp',
      'profile_photo_url',
      'profile_picture',
      'photo',
      'image_url',
    ]) {
      final value = data[key];
      if (value != null && '$value'.trim().isNotEmpty) {
        return '$value'.trim();
      }
    }
    return '';
  }

  Widget _avatar(String photo, {double radius = 27}) {
    final diameter = radius * 2;
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFE8F3FF),
      child: photo.isEmpty
          ? Icon(Icons.person_rounded, color: _chatBlue, size: radius * 1.1)
          : ClipOval(
              child: Image.network(
                photo,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.person_rounded,
                  color: _chatBlue,
                  size: radius * 1.1,
                ),
              ),
            ),
    );
  }

  Future<void> _load() async {
    if (refreshing) return;
    refreshing = true;

    try {
      final r = await FriendApi.getConversations();
      final list = (r['conversations'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (!mounted) return;

      setState(() => conversations = list);
      widget.onUnreadChanged?.call(
        list.fold<int>(
          0,
          (n, e) => n + (int.tryParse('${e['unread_count'] ?? 0}') ?? 0),
        ),
      );
    } catch (_) {
      // Keep existing conversations visible during a temporary network issue.
    } finally {
      refreshing = false;
    }
  }

  Future<void> _openChat(Map<String, dynamic> conversation) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatPage(friend: conversation)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (conversations.isEmpty) {
      return const Center(child: Text('Your conversations will appear here.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      itemCount: conversations.length,
      itemBuilder: (context, i) {
        final c = conversations[i];
        final unread = int.tryParse('${c['unread_count'] ?? 0}') ?? 0;
        final photo = _photoFrom(c);

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFDCE8F4)),
            boxShadow: [
              BoxShadow(
                color: _chatBlue.withValues(alpha: .07),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: () => _openChat(c),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              child: Row(
                children: [
                  _avatar(photo),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c['name'] ?? 'Friend'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF173653),
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${c['last_message'] ?? 'Start a conversation'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF647B90)),
                        ),
                      ],
                    ),
                  ),
                  if (unread > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(minWidth: 23, minHeight: 23),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        unread > 99 ? '99+' : '$unread',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 3),
                  const Icon(Icons.chevron_right_rounded, color: _chatBlue),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.friend,
  });

  final Map<String, dynamic> friend;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final controller = TextEditingController();
  final scroll = ScrollController();

  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  bool refreshing = false;
  bool hasLoadedMessages = false;

  String get publicId =>
      '${widget.friend['public_id'] ?? widget.friend['publicId'] ?? ''}';

  String get friendName => '${widget.friend['name'] ?? 'Friend'}';

  String _photoFrom(Map<String, dynamic> data) {
    for (final key in const [
      'photo_url',
      'sender_photo_url',
      'avatar_url',
      'dp',
      'profile_photo_url',
      'profile_picture',
      'photo',
      'image_url',
    ]) {
      final value = data[key];
      if (value != null && '$value'.trim().isNotEmpty) {
        return '$value'.trim();
      }
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    _refresh();
    timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  bool get _isNearBottom {
    if (!scroll.hasClients) return true;
    return scroll.position.extentAfter < 120;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      scroll.animateTo(
        scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  String _formatMessageTime(Map<String, dynamic> message) {
    final rawTime = message['created_at'] ??
        message['timestamp'] ??
        message['sent_at'];
    if (rawTime == null) return '';

    try {
      DateTime time;
      if (rawTime is int || rawTime is double) {
        final value = rawTime is int ? rawTime : (rawTime as double).toInt();
        time = DateTime.fromMillisecondsSinceEpoch(
          value < 1000000000000 ? value * 1000 : value,
        ).toLocal();
      } else {
        time = DateTime.parse('$rawTime').toLocal();
      }

      final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
      final minute = time.minute.toString().padLeft(2, '0');
      final period = time.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minute $period';
    } catch (_) {
      return '';
    }
  }

  Future<void> _markReadInBackground() async {
    try {
      await FriendApi.markChatRead(publicId);
    } catch (_) {
      // Ignore background read-status errors.
    }
  }

  Future<void> _refresh() async {
    if (publicId.isEmpty || refreshing) return;
    refreshing = true;

    try {
      final r = await FriendApi.getChat(publicId);
      final serverList = (r['messages'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;

      // Preserve the user's current reading position. Auto-follow only when
      // already near the newest message (or on the first load).
      final shouldStickToBottom = !hasLoadedMessages || _isNearBottom;
      final localMessages = messages
          .where((m) => m['_local_id'] != null)
          .toList();
      final merged = [...serverList];

      for (final local in localMessages) {
        final localId = '${local['_local_id']}';
        final exists = serverList.any((server) {
          return '${server['client_message_id'] ?? ''}' == localId ||
              (local['_server_id'] != null &&
                  '${server['id'] ?? ''}' == '${local['_server_id']}');
        });
        if (!exists) merged.add(local);
      }

      setState(() {
        messages = merged;
        hasLoadedMessages = true;
      });

      if (shouldStickToBottom) _scrollToBottom();
      unawaited(_markReadInBackground());
    } catch (error) {
      // If the other user removed this friendship, the Worker rejects chat
      // access. Close the stale conversation instead of showing deleted chat.
      if (mounted && error.toString().contains('Friend not found')) {
        setState(() => messages.clear());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This friend and chat were removed.')),
        );
        Navigator.of(context).maybePop();
      }
      // Other temporary network errors keep existing messages visible.
    } finally {
      refreshing = false;
    }
  }

  Future<void> _send() async {
    final value = controller.text.trim();
    if (value.isEmpty || publicId.isEmpty) return;

    final localId = DateTime.now().microsecondsSinceEpoch.toString();
    final optimistic = <String, dynamic>{
      'is_mine': 1,
      'sender_name': 'You',
      'message': value,
      'created_at': DateTime.now().toIso8601String(),
      '_local_id': localId,
      '_pending': true,
      '_failed': false,
    };

    setState(() {
      messages.add(optimistic);
      controller.clear();
    });
    _scrollToBottom();
    unawaited(_sendInBackground(value, localId));
  }

  Future<void> _sendInBackground(String value, String localId) async {
    try {
      final result = await FriendApi.sendMessage(
        receiverPublicId: publicId,
        message: value,
        clientMessageId: localId,
      );

      if (!mounted) return;
      setState(() {
        final index = messages.indexWhere((m) => m['_local_id'] == localId);
        if (index != -1) {
          messages[index]['_pending'] = false;
          messages[index]['_failed'] = false;
          messages[index]['_server_id'] = result['messageId'];
        }
      });

      // Do not remove the local bubble until the next server fetch confirms it.
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        final index = messages.indexWhere((m) => m['_local_id'] == localId);
        if (index != -1) {
          messages[index]['_pending'] = false;
          messages[index]['_failed'] = true;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message not sent. Tap the message to retry: $error')),
      );
    }
  }

  Future<void> _retryMessage(Map<String, dynamic> message) async {
    final localId = '${message['_local_id'] ?? ''}';
    final value = '${message['message'] ?? ''}';
    if (localId.isEmpty || value.isEmpty || message['_pending'] == true) return;

    setState(() {
      message['_pending'] = true;
      message['_failed'] = false;
    });
    unawaited(_sendInBackground(value, localId));
  }

  Widget _avatar(String photo, {double radius = 16}) {
    final diameter = radius * 2;
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFE8F3FF),
      child: photo.isEmpty
          ? Icon(Icons.person_rounded, color: _chatBlue, size: radius * 1.1)
          : ClipOval(
              child: Image.network(
                photo,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.person_rounded,
                  color: _chatBlue,
                  size: radius * 1.1,
                ),
              ),
            ),
    );
  }

  Widget _buildMessage(Map<String, dynamic> message) {
    final mine = message['is_mine'] == 1 || message['is_mine'] == true;
    final pending = message['_pending'] == true;
    final failed = message['_failed'] == true;
    final senderName = mine
        ? 'You'
        : '${message['sender_name'] ?? friendName}';
    final time = _formatMessageTime(message);
    final photo = mine ? '' : _photoFrom(message).isNotEmpty
        ? _photoFrom(message)
        : _photoFrom(widget.friend);

    final bubble = GestureDetector(
      onTap: failed ? () => _retryMessage(message) : null,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        constraints: const BoxConstraints(maxWidth: 290),
        decoration: BoxDecoration(
          color: mine ? _chatBlue : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: failed ? Border.all(color: Colors.redAccent) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              senderName,
              style: TextStyle(
                color: mine ? _chatAqua : _chatBlue,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${message['message'] ?? ''}',
              style: TextStyle(
                color: mine ? Colors.white : const Color(0xFF173653),
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 5),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                pending
                    ? 'Sending...'
                    : failed
                        ? 'Failed • Tap to retry'
                        : time.isNotEmpty
                            ? time
                            : 'Sent',
                style: TextStyle(
                  color: failed
                      ? Colors.redAccent
                      : mine
                          ? Colors.white70
                          : Colors.black45,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (mine) {
      return Align(alignment: Alignment.centerRight, child: bubble);
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 5, right: 7),
            child: _avatar(photo),
          ),
          Flexible(child: bubble),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photoFrom(widget.friend);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(
        backgroundColor: _chatBlue,
        titleSpacing: 0,
        title: Row(
          children: [
            _avatar(photo, radius: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                friendName,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.all(14),
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final message = messages[i];
                final key = message['_local_id']?.toString() ??
                    message['id']?.toString() ?? 'message-$i';
                return KeyedSubtree(
                  key: ValueKey(key),
                  child: _buildMessage(message),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                        filled: true,
                        fillColor: const Color(0xFFF1F5FA),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: _chatAqua,
                    child: IconButton(
                      onPressed: _send,
                      icon: const Icon(Icons.send_rounded, color: _chatBlue),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
