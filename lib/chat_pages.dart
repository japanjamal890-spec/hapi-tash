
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

    timer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _load(),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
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

      setState(() {
        conversations = list;
      });

      widget.onUnreadChanged?.call(
        list.fold<int>(
          0,
          (n, e) =>
              n +
              (int.tryParse('${e['unread_count'] ?? 0}') ?? 0),
        ),
      );
    } catch (_) {
      // Existing conversations remain visible.
    } finally {
      refreshing = false;
    }
  }

  Future<void> _openChat(
    Map<String, dynamic> conversation,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPage(friend: conversation),
      ),
    );

    if (mounted) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (conversations.isEmpty) {
      return const Center(
        child: Text('Your conversations will appear here.'),
      );
    }

    return ListView.builder(
      itemCount: conversations.length,
      itemBuilder: (context, i) {
        final c = conversations[i];

        final unread =
            int.tryParse('${c['unread_count'] ?? 0}') ?? 0;

        final photo = (c['photo_url'] ?? '').toString();

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 7,
          ),
          leading: CircleAvatar(
            radius: 27,
            backgroundColor: const Color(0xFFE8F3FF),
            backgroundImage:
                photo.isNotEmpty ? NetworkImage(photo) : null,
            child: photo.isEmpty
                ? const Icon(
                    Icons.person,
                    color: _chatBlue,
                  )
                : null,
          ),
          title: Text(
            '${c['name'] ?? 'Friend'}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF173653),
            ),
          ),
          subtitle: Text(
            '${c['last_message'] ?? 'Start a conversation'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: unread > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$unread',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              : null,
          onTap: () => _openChat(c),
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

  String get publicId =>
      '${widget.friend['public_id'] ?? widget.friend['publicId'] ?? ''}';

  @override
  void initState() {
    super.initState();

    _refresh();

    timer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refresh(),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.jumpTo(
          scroll.position.maxScrollExtent,
        );
      }
    });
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

      final list = (r['messages'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (!mounted) return;

      final pendingMessages = messages
          .where((m) => m['_pending'] == true)
          .toList();

      final mergedMessages = [...list];

      for (final pending in pendingMessages) {
        final exists = list.any(
          (serverMessage) =>
              '${serverMessage['message'] ?? ''}' ==
                  '${pending['message'] ?? ''}' &&
              (serverMessage['is_mine'] == 1 ||
                  serverMessage['is_mine'] == true),
        );

        if (!exists) {
          mergedMessages.add(pending);
        }
      }

      setState(() {
        messages = mergedMessages;
      });

      _scrollToBottom();

      // Read status does not delay displaying messages.
      unawaited(_markReadInBackground());
    } catch (_) {
      // Keep existing messages visible.
    } finally {
      refreshing = false;
    }
  }

  Future<void> _send() async {
    final value = controller.text.trim();

    if (value.isEmpty || publicId.isEmpty) return;

    final localId =
        DateTime.now().microsecondsSinceEpoch.toString();

    final optimisticMessage = <String, dynamic>{
      'is_mine': 1,
      'message': value,
      'created_at': DateTime.now().toIso8601String(),
      '_local_id': localId,
      '_pending': true,
    };

    setState(() {
      messages.add(optimisticMessage);
      controller.clear();
    });

    _scrollToBottom();

    unawaited(_sendInBackground(value, localId));
  }

  Future<void> _sendInBackground(
    String value,
    String localId,
  ) async {
    try {
      await FriendApi.sendMessage(
        receiverPublicId: publicId,
        message: value,
      );

      if (!mounted) return;

      // Remove local pending copy after successful server response.
      setState(() {
        messages.removeWhere(
          (m) => m['_local_id'] == localId,
        );
      });

      await _refresh();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        messages.removeWhere(
          (m) => m['_local_id'] == localId,
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Message not sent: $error'),
        ),
      );
    }
  }

  Widget _buildMessage(Map<String, dynamic> message) {
    final mine =
        message['is_mine'] == 1 ||
        message['is_mine'] == true;

    final pending = message['_pending'] == true;

    return Align(
      alignment:
          mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        constraints: const BoxConstraints(maxWidth: 290),
        decoration: BoxDecoration(
          color: mine ? _chatBlue : Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${message['message'] ?? ''}',
              style: TextStyle(
                color: mine
                    ? Colors.white
                    : const Color(0xFF173653),
                fontSize: 15,
              ),
            ),
            if (pending)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Sending...',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = '${widget.friend['name'] ?? 'Friend'}';
    final photo = '${widget.friend['photo_url'] ?? ''}';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(
        backgroundColor: _chatBlue,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundImage:
                  photo.isNotEmpty ? NetworkImage(photo) : null,
              child: photo.isEmpty
                  ? const Icon(Icons.person)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                ),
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
                return _buildMessage(messages[i]);
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(
                10,
                8,
                10,
                8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization:
                          TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                        filled: true,
                        fillColor: const Color(0xFFF1F5FA),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(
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
                      icon: const Icon(
                        Icons.send_rounded,
                        color: _chatBlue,
                      ),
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
