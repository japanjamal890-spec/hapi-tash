import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';

const _chatBlue = Color(0xFF064A96);
const _chatAqua = Color(0xFF35C9E8);
const _chatText = Color(0xFF173653);
const _chatBackground = Color(0xFFF4F8FC);

String _photoUrl(Map<String, dynamic> data) {
  return (data['sender_photo_url'] ?? data['photo_url'] ?? data['photoUrl'] ?? '').toString().trim();
}

String _displayName(Map<String, dynamic> data, {String fallback = 'Friend'}) {
  final value = (data['sender_name'] ?? data['name'] ?? '').toString().trim();
  return value.isEmpty ? fallback : value;
}

bool _isMine(Map<String, dynamic> message) {
  final value = message['is_mine'];
  return value == true || value == 1 || value == '1';
}

String _messageText(Map<String, dynamic> message) {
  return (message['message'] ?? message['body'] ?? message['text'] ?? '').toString();
}

String _formatMessageTime(Map<String, dynamic> message) {
  final raw = message['created_at'] ?? message['timestamp'];
  if (raw == null) return '';

  DateTime? date;
  if (raw is int) {
    date = DateTime.fromMillisecondsSinceEpoch(
      raw > 9999999999 ? raw : raw * 1000,
    ).toLocal();
  } else if (raw is num) {
    final value = raw.toInt();
    date = DateTime.fromMillisecondsSinceEpoch(
      value > 9999999999 ? value : value * 1000,
    ).toLocal();
  } else {
    date = DateTime.tryParse(raw.toString())?.toLocal();
  }

  if (date == null) return raw.toString();
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $period';
}

Widget _chatAvatar(String photo, {double radius = 20}) {
  final url = photo.trim();
  return CircleAvatar(
    radius: radius,
    backgroundColor: const Color(0xFFE8F3FF),
    backgroundImage: url.isNotEmpty ? NetworkImage(url) : null,
    child: url.isEmpty
        ? Icon(Icons.person_rounded, color: _chatBlue, size: radius * 1.15)
        : null,
  );
}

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
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(
      const Duration(seconds: 12),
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
      final response = await FriendApi.getConversations();
      final list = (response['conversations'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() => conversations = list);
      final unread = list.fold<int>(
        0,
        (total, item) =>
            total + (int.tryParse('${item['unread_count'] ?? 0}') ?? 0),
      );
      widget.onUnreadChanged?.call(unread);
    } catch (_) {
      // Keep the current inbox visible if a background refresh fails.
    } finally {
      refreshing = false;
    }
  }

  Future<void> _openChat(Map<String, dynamic> conversation) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatPage(friend: conversation)),
    );
    if (mounted) await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _load(),
      child: conversations.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 180),
                Center(
                  child: Text(
                    'Your conversations will appear here.',
                    style: TextStyle(color: _chatText, fontSize: 14),
                  ),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: conversations.length,
              separatorBuilder: (_, __) => const Divider(
                height: 1,
                indent: 78,
                color: Color(0xFFE8EEF5),
              ),
              itemBuilder: (context, index) {
                final conversation = conversations[index];
                final unread =
                    int.tryParse('${conversation['unread_count'] ?? 0}') ?? 0;
                final photo = _photoUrl(conversation);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  leading: _chatAvatar(photo, radius: 27),
                  title: Text(
                    _displayName(conversation),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _chatText,
                    ),
                  ),
                  subtitle: Text(
                    '${conversation['last_message'] ?? 'Start a conversation'}',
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
                  onTap: () => _openChat(conversation),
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
  final TextEditingController controller = TextEditingController();
  final ScrollController scroll = ScrollController();
  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  bool refreshing = false;
  bool sending = false;

  String get publicId =>
      '${widget.friend['public_id'] ?? widget.friend['publicId'] ?? ''}';

  @override
  void initState() {
    super.initState();
    _refresh();
    timer = Timer.periodic(
      const Duration(seconds: 5),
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

  Future<void> _refresh({bool silent = false}) async {
    if (publicId.isEmpty || refreshing) return;
    refreshing = true;
    try {
      final response = await FriendApi.getChat(publicId);
      final list = (response['messages'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() => messages = list);
      await FriendApi.markChatRead(publicId);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.jumpTo(scroll.position.maxScrollExtent);
        }
      });
    } catch (_) {
      // Keep already loaded messages visible during network interruptions.
    } finally {
      refreshing = false;
    }
  }

  Future<void> _send() async {
    final value = controller.text.trim();
    if (value.isEmpty || sending || publicId.isEmpty) return;

    setState(() => sending = true);
    try {
      await FriendApi.sendMessage(
        receiverPublicId: publicId,
        message: value,
      );
      controller.clear();
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Message not sent: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Widget _buildMessage(Map<String, dynamic> message) {
    final mine = _isMine(message);
    final senderName = _displayName(
      message,
      fallback: mine ? 'You' : _displayName(widget.friend),
    );
    final senderPhoto = _photoUrl(message).isNotEmpty
        ? _photoUrl(message)
        : (mine ? '' : _photoUrl(widget.friend));
    final time = _formatMessageTime(message);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 310),
          child: Column(
            crossAxisAlignment:
                mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!mine) ...[
                    _chatAvatar(senderPhoto, radius: 13),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      senderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _chatText,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (mine) ...[
                    const SizedBox(width: 7),
                    _chatAvatar(senderPhoto, radius: 13),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: mine ? _chatBlue : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(mine ? 16 : 4),
                    bottomRight: Radius.circular(mine ? 4 : 16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 7,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  _messageText(message),
                  style: TextStyle(
                    color: mine ? Colors.white : _chatText,
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
              ),
              if (time.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
                  child: Text(
                    time,
                    style: TextStyle(
                      color: _chatText.withValues(alpha: 0.60),
                      fontSize: 10,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final friendName = _displayName(widget.friend);
    final friendPhoto = _photoUrl(widget.friend);

    return Scaffold(
      backgroundColor: _chatBackground,
      appBar: AppBar(
        backgroundColor: _chatBlue,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            _chatAvatar(friendPhoto, radius: 18),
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
            child: messages.isEmpty
                ? ListView(
                    controller: scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: const [
                      SizedBox(height: 130),
                      Center(
                        child: Text(
                          'No messages yet. Say hello!',
                          style: TextStyle(color: _chatText),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                    itemCount: messages.length,
                    itemBuilder: (context, index) =>
                        _buildMessage(messages[index]),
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
                      onPressed: sending ? null : _send,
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
