
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';

const _chatBlue = Color(0xFF064A96);
const _chatAqua = Color(0xFF35C9E8);

String _photoUrl(Map<String, dynamic> data) {
  return '${data['photo_url'] ?? data['photoUrl'] ?? ''}'.trim();
}

String _messageText(Map<String, dynamic> message) {
  return '${message['body'] ?? message['message'] ?? message['text'] ?? ''}';
}

bool _isMine(Map<String, dynamic> message) {
  final value = message['is_mine'];
  return value == true || value == 1 || value == '1';
}

String _formatMessageTime(dynamic value) {
  if (value == null) return '';

  DateTime? date;

  if (value is int || value is double) {
    final number = (value as num).toInt();
    date = DateTime.fromMillisecondsSinceEpoch(
      number < 100000000000 ? number * 1000 : number,
    ).toLocal();
  } else {
    date = DateTime.tryParse(value.toString())?.toLocal();
  }

  if (date == null) return '';

  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';

  return '$hour:$minute $period';
}

Widget _friendAvatar(String photo, {double radius = 27}) {
  return CircleAvatar(
    radius: radius,
    backgroundColor: const Color(0xFFE8F3FF),
    child: ClipOval(
      child: SizedBox(
        width: radius * 2,
        height: radius * 2,
        child: photo.isEmpty
            ? Icon(Icons.person, color: _chatBlue, size: radius)
            : Image.network(
                photo,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.person,
                  color: _chatBlue,
                  size: radius,
                ),
              ),
      ),
    ),
  );
}

class MessageInboxPage extends StatefulWidget {
  const MessageInboxPage({super.key, this.onUnreadChanged});

  final ValueChanged<int>? onUnreadChanged;

  @override
  State<MessageInboxPage> createState() => _MessageInboxPageState();
}

class _MessageInboxPageState extends State<MessageInboxPage> {
  bool loading = true;
  bool refreshing = false;
  String? errorMessage;

  List<Map<String, dynamic>> conversations = [];
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();

    // Background refresh without showing the full-screen loader.
    timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (refreshing) return;
    refreshing = true;

    try {
      final result = await FriendApi.getConversations();

      final list = (result['conversations'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      final unread = list.fold<int>(
        0,
        (total, item) =>
            total +
            (int.tryParse('${item['unread_count'] ?? 0}') ?? 0),
      );

      setState(() {
        conversations = list;
        loading = false;
        errorMessage = null;
      });

      widget.onUnreadChanged?.call(unread);
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          if (!silent) errorMessage = 'Unable to load messages.';
        });
      }
    } finally {
      refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(color: _chatBlue),
      );
    }

    if (errorMessage != null && conversations.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 42, color: Colors.grey),
            const SizedBox(height: 10),
            Text(errorMessage!),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => _load(),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }

    if (conversations.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 150),
            Center(
              child: Text('Your conversations will appear here.'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: conversations.length,
        itemBuilder: (context, index) {
          final conversation = conversations[index];

          final unread = int.tryParse(
                '${conversation['unread_count'] ?? 0}',
              ) ??
              0;

          final photo = _photoUrl(conversation);
          final name = '${conversation['name'] ?? 'Friend'}';
          final lastMessage =
              '${conversation['last_message'] ?? 'Start a conversation'}';

          final time = _formatMessageTime(
            conversation['last_message_at'] ??
                conversation['created_at'],
          );

          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 7,
            ),
            leading: _friendAvatar(photo),
            title: Text(
              name,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF173653),
                fontSize: 16,
              ),
            ),
            subtitle: Text(
              lastMessage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (time.isNotEmpty)
                  Text(
                    time,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                if (unread > 0) ...[
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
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
                  ),
                ],
              ],
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatPage(friend: conversation),
                ),
              );

              if (mounted) await _load();
            },
          );
        },
      ),
    );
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

  bool loading = true;
  bool sending = false;
  bool refreshing = false;

  String? errorMessage;
  String? lastMarkedIncomingId;

  Timer? timer;

  String get publicId =>
      '${widget.friend['public_id'] ?? widget.friend['publicId'] ?? ''}';

  @override
  void initState() {
    super.initState();

    _refresh();

    // Refresh quietly; do not repeatedly show a loading spinner.
    timer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _refresh(silent: true),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  String? _latestIncomingId(
    List<Map<String, dynamic>> list,
  ) {
    for (final message in list.reversed) {
      if (!_isMine(message)) {
        final id = message['id'] ?? message['created_at'];
        if (id != null) return id.toString();
      }
    }
    return null;
  }

  Future<void> _refresh({bool silent = false}) async {
    if (publicId.isEmpty || refreshing) return;

    refreshing = true;

    try {
      final result = await FriendApi.getChat(publicId);

      final list = (result['messages'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      // Mark the conversation read only when a new incoming
      // message appears, instead of calling this on every poll.
      final incomingId = _latestIncomingId(list);

      if (incomingId != null &&
          incomingId != lastMarkedIncomingId) {
        await FriendApi.markChatRead(publicId);
        lastMarkedIncomingId = incomingId;
      }

      if (!mounted) return;

      final oldLatest = messages.isEmpty
          ? null
          : messages.last['id']?.toString();

      final newLatest = list.isEmpty
          ? null
          : list.last['id']?.toString();

      final changed = messages.length != list.length ||
          oldLatest != newLatest;

      setState(() {
        messages = list;
        loading = false;
        errorMessage = null;
      });

      if (changed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scroll.hasClients) {
            scroll.jumpTo(scroll.position.maxScrollExtent);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          if (!silent) errorMessage = 'Unable to load this conversation.';
        });
      }
    } finally {
      refreshing = false;
    }
  }

  Future<void> _send() async {
    final value = controller.text.trim();

    if (value.isEmpty || sending || publicId.isEmpty) return;

    setState(() {
      sending = true;
    });

    try {
      await FriendApi.sendMessage(
        receiverPublicId: publicId,
        message: value,
      );

      controller.clear();

      await _refresh();

      if (mounted && scroll.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scroll.hasClients) {
            scroll.jumpTo(scroll.position.maxScrollExtent);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Message not sent: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          sending = false;
        });
      }
    }
  }

  Widget _messageBubble(Map<String, dynamic> message) {
    final mine = _isMine(message);
    final text = _messageText(message);

    final time = _formatMessageTime(
      message['created_at'] ??
          message['timestamp'] ??
          message['sent_at'],
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 7),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: mine ? _chatBlue : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                style: TextStyle(
                  color: mine ? Colors.white : const Color(0xFF173653),
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
            ),
            if (time.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                time,
                style: TextStyle(
                  color: mine
                      ? Colors.white.withOpacity(0.75)
                      : Colors.grey.shade600,
                  fontSize: 10,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = '${widget.friend['name'] ?? 'Friend'}';
    final photo = _photoUrl(widget.friend);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(
        backgroundColor: _chatBlue,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            _friendAvatar(photo, radius: 21),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: _chatBlue,
                    ),
                  )
                : errorMessage != null && messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cloud_off,
                              size: 42,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 10),
                            Text(errorMessage!),
                            TextButton(
                              onPressed: () => _refresh(),
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      )
                    : messages.isEmpty
                        ? ListView(
                            controller: scroll,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(20),
                            children: const [
                              SizedBox(height: 120),
                              Center(
                                child: Text('Say hello to start chatting!'),
                              ),
                            ],
                          )
                        : ListView.builder(
                            controller: scroll,
                            padding: const EdgeInsets.all(14),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {
                              return _messageBubble(messages[index]);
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
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: _chatAqua,
                    child: IconButton(
                      onPressed: sending ? null : _send,
                      icon: sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _chatBlue,
                              ),
                            )
                          : const Icon(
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
