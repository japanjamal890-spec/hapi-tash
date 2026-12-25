import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';
import 'main.dart' show FriendPage;

class RoomNotificationsButton extends StatefulWidget {
  const RoomNotificationsButton({super.key});
  @override
  State<RoomNotificationsButton> createState() => _RoomNotificationsButtonState();
}

class _RoomNotificationsButtonState extends State<RoomNotificationsButton> {
  Timer? _timer;
  int _count = 0;
  bool _busy = false;
  bool _open = false;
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
      final r = await Future.wait([FriendApi.getMessageCount(), FriendApi.getFriendRequestCount()]);
      final count = (int.tryParse('${r[0]['count'] ?? 0}') ?? 0) +
          (int.tryParse('${r[1]['count'] ?? 0}') ?? 0);
      if (mounted && count != _count) setState(() => _count = count);
    } catch (_) {
      // Keep the last known count on network failure.
    } finally { _busy = false; }
  }
  Future<void> _show() async {
    if (_open) return;
    _open = true;
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => const FriendPage(),
      ));
    } finally {
      _open = false;
      if (mounted) _refresh();
    }
  }
  @override
  void dispose() { _timer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (_count <= 0) return const SizedBox.shrink();
    return Semantics(label: 'Social notifications, $_count unread', button: true,
      child: InkWell(onTap: _show, child: SizedBox(width: 48, height: 44,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          const Icon(Icons.message_rounded, color: Colors.white, size: 26),
          Positioned(top: 1, right: 0, child: Container(
            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white, width: 1)),
            child: Text(_count > 99 ? '99+' : '$_count', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          )),
        ]))));
  }
}
