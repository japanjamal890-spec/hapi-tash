
import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';

const Color _roomNavy = Color(0xFF064A96);
const Color _roomInk = Color(0xFF173653);

class RoomPage extends StatefulWidget {
  const RoomPage({super.key});

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  final TextEditingController _roomSearchController = TextEditingController();
  final TextEditingController _publicIdController = TextEditingController();

  int _selectedTab = 0;
  bool _showSearch = false;
  int _searchMode = 0;
  bool _isChecking = false;
  bool _isSendingRequest = false;

  String? _friendStatus;
  String? _errorMessage;
  String? _searchedPublicId;
  Map<String, dynamic>? _searchedProfile;

  final List<_RoomDemo> _rooms = const [
    _RoomDemo('Meena 🌹', '🇵🇰', 6, 'VIP',
        [Color(0xFF164F91), Color(0xFF26A8D8)], Icons.diamond_rounded),
    _RoomDemo('Waziristan Club', '🇵🇰', 12, 'HOT',
        [Color(0xFF6B3C8F), Color(0xFFDA83A9)], Icons.local_fire_department_rounded),
    _RoomDemo('Dost Yaar', '🇵🇰', 25, 'POPULAR',
        [Color(0xFF9B4B36), Color(0xFFE0A15C)], Icons.workspace_premium_rounded),
    _RoomDemo('Broken Heart♡', '🇵🇰', 11, 'VIP',
        [Color(0xFF263D75), Color(0xFF6B91D4)], Icons.favorite_rounded),
    _RoomDemo('CUPUL GAM', '🇦🇪', 2, 'NEW',
        [Color(0xFF166A64), Color(0xFF63BFA2)], Icons.bolt_rounded),
    _RoomDemo('Sukoon Adda', '🇸🇦', 10, 'NEW',
        [Color(0xFF805B32), Color(0xFFD5AD72)], Icons.star_rounded),
  ];

  @override
  void dispose() {
    _roomSearchController.dispose();
    _publicIdController.dispose();
    super.dispose();
  }

  List<_RoomDemo> get _visibleRooms {
    final query = _roomSearchController.text.trim().toLowerCase();
    var items = List<_RoomDemo>.from(_rooms);

    if (_selectedTab == 1) {
      items.sort((a, b) => b.players.compareTo(a.players));
      items = items.where((room) => room.players >= 10).toList();
    } else if (_selectedTab == 2) {
      items = items.where((room) => room.badge == 'NEW').toList();
    }

    if (query.isNotEmpty) {
      items = items.where(
        (room) => room.name.toLowerCase().contains(query),
      ).toList();
    }

    return items;
  }

  Future<void> _checkFriendStatus() async {
    final publicId = _publicIdController.text.trim();

    if (!RegExp(r'^(\d{6}|\d{10})$').hasMatch(publicId)) {
      setState(() {
        _friendStatus = null;
        _errorMessage = 'Enter a valid 6 or 10 digit Public ID.';
      });
      return;
    }

    setState(() {
      _isChecking = true;
      _friendStatus = null;
      _errorMessage = null;
      _searchedPublicId = null;
      _searchedProfile = null;
    });

    try {
      final result = await FriendApi.getFriendStatus(publicId);
      Map<String, dynamic>? profile;

      final statusProfile = result['profile'];
      if (statusProfile is Map) {
        profile = Map<String, dynamic>.from(statusProfile);
      }

      try {
        final profileResult = await FriendApi.getUserProfile(publicId);
        final fetchedProfile = profileResult['profile'];

        if (fetchedProfile is Map) {
          profile = Map<String, dynamic>.from(fetchedProfile);
        }
      } catch (_) {}

      if (!mounted) return;

      setState(() {
        _friendStatus = result['status']?.toString();
        _searchedPublicId = publicId;
        _searchedProfile = profile;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not check Public ID: $error');
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Future<void> _sendFriendRequest() async {
    final publicId = _searchedPublicId;

    if (publicId == null || _friendStatus != 'not_added') return;

    setState(() {
      _isSendingRequest = true;
      _errorMessage = null;
    });

    try {
      final result = await FriendApi.sendFriendRequest(publicId);

      if (!mounted) return;

      setState(() => _friendStatus = 'request_sent');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] ?? 'Friend request sent successfully!',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      try {
        final result = await FriendApi.getFriendStatus(publicId);

        if (!mounted) return;

        setState(() => _friendStatus = result['status']?.toString());
      } catch (_) {
        if (!mounted) return;
        setState(() => _errorMessage = 'Could not send request: $error');
      }
    } finally {
      if (mounted) setState(() => _isSendingRequest = false);
    }
  }

  Widget _friendStatusWidget() {
    switch (_friendStatus) {
      case 'friend':
        return const _StatusLine(
          icon: Icons.check_circle,
          color: Colors.green,
          text: 'Already Added',
        );

      case 'request_sent':
        return const _StatusLine(
          icon: Icons.check_circle,
          color: Colors.green,
          text: 'Request Sent',
        );

      case 'request_received':
        return const _StatusLine(
          icon: Icons.mail,
          color: Colors.orange,
          text: 'This user sent you a request. Check Friend Requests.',
        );

      case 'self':
        return const _StatusLine(
          icon: Icons.person,
          color: Colors.orange,
          text: 'This is your own Public ID',
        );

      case 'not_added':
        return SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _isSendingRequest ? null : _sendFriendRequest,
            icon: _isSendingRequest
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.person_add_alt_1),
            label: Text(
              _isSendingRequest ? 'Sending...' : 'Send Friend Request',
            ),
          ),
        );

      default:
        return const SizedBox.shrink();
    }
  }

  void _openCreateRoomPreview() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _CreateRoomPreviewSheet(),
    );
  }

  Widget _buildCreateRoomBox() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 25,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFD8EAF8),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: _openCreateRoomPreview,
            customBorder: const CircleBorder(),
            child: Container(
              width: 116,
              height: 116,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF087ACB),
                    Color(0xFF064A96),
                  ],
                ),
                border: Border.all(
                  color: const Color(0xFFB8E8FF),
                  width: 4,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33064A96),
                    blurRadius: 16,
                    offset: Offset(0, 7),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 65,
              ),
            ),
          ),

          const SizedBox(height: 16),

          const Text(
            'Create Room',
            style: TextStyle(
              color: _roomNavy,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Tap the circle to create your own room',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.blueGrey,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = ['All Room', 'Popular Room', 'New Room', 'My Room'];

    return Container(
      color: const Color(0xFF075B9F),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Rooms',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Search rooms or players',
                    onPressed: () => setState(() {
                      _showSearch = !_showSearch;
                      _friendStatus = null;
                      _errorMessage = null;
                      _searchedPublicId = null;
                      _publicIdController.clear();
                      _roomSearchController.clear();
                    }),
                    icon: Icon(
                      _showSearch
                          ? Icons.close_rounded
                          : Icons.search_rounded,
                      color: Colors.white,
                      size: 29,
                    ),
                  ),
                ],
              ),
            ),

            if (_showSearch) _buildSearchPanel(),

            SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                itemCount: tabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final selected = _selectedTab == index;

                  return ChoiceChip(
                    label: Text(tabs[index]),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedTab = index),
                    showCheckmark: false,
                    backgroundColor: Colors.white,
                    selectedColor: _roomNavy,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : _roomNavy,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                    side: BorderSide(
                      color: selected ? Colors.white : const Color(0xFFD8EAF8),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 10),

            Expanded(
              child: _selectedTab == 3
                  ? SingleChildScrollView(
                      child: _buildCreateRoomBox(),
                    )
                  : _visibleRooms.isEmpty
                      ? const Center(
                          child: Text(
                            'No rooms found',
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 2, 12, 18),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 11,
                            mainAxisSpacing: 12,
                            childAspectRatio: .82,
                          ),
                          itemCount: _visibleRooms.length,
                          itemBuilder: (context, index) =>
                              _RoomCard(room: _visibleRooms[index]),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchPanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _SearchModeButton(
                  label: 'Search Rooms',
                  selected: _searchMode == 0,
                  onTap: () => setState(() => _searchMode = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SearchModeButton(
                  label: 'Search Players',
                  selected: _searchMode == 1,
                  onTap: () => setState(() => _searchMode = 1),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          if (_searchMode == 0)
            TextField(
              controller: _roomSearchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by room name or room ID',
                prefixIcon: const Icon(Icons.search, color: _roomNavy),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _roomSearchController.clear();
                    setState(() {});
                  },
                ),
                filled: true,
                fillColor: const Color(0xFFF1F7FC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            )
          else ...[
            TextField(
              controller: _publicIdController,
              keyboardType: TextInputType.number,
              maxLength: 10,
              onChanged: (_) => setState(() {
                _friendStatus = null;
                _errorMessage = null;
                _searchedPublicId = null;
              }),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'Enter Friend Public ID',
                prefixIcon: const Icon(
                  Icons.person_search_rounded,
                  color: _roomNavy,
                ),
                filled: true,
                fillColor: const Color(0xFFF1F7FC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 8),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isChecking ? null : _checkFriendStatus,
                icon: _isChecking
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.search),
                label: Text(
                  _isChecking ? 'Checking...' : 'Search Public ID',
                ),
              ),
            ),

            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),

            if (_friendStatus != null) ...[
              const Divider(height: 18),

              if (_searchedProfile != null)
                Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: const Color(0xFFE8F3FF),
                      backgroundImage:
                          (_searchedProfile!['photo_url'] ?? '')
                                  .toString()
                                  .isNotEmpty
                              ? NetworkImage(
                                  _searchedProfile!['photo_url'].toString(),
                                )
                              : null,
                      child:
                          (_searchedProfile!['photo_url'] ?? '')
                                  .toString()
                                  .isEmpty
                              ? const Icon(
                                  Icons.person,
                                  color: _roomNavy,
                                )
                              : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        (_searchedProfile!['name'] ?? 'Player').toString(),
                        style: const TextStyle(
                          color: _roomInk,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 10),
              _friendStatusWidget(),
            ],
          ],
        ],
      ),
    );
  }
}

class _RoomDemo {
  final String name;
  final String flag;
  final int players;
  final String badge;
  final List<Color> colors;
  final IconData emblem;

  const _RoomDemo(
    this.name,
    this.flag,
    this.players,
    this.badge,
    this.colors,
    this.emblem,
  );
}

class _RoomCard extends StatelessWidget {
  final _RoomDemo room;

  const _RoomCard({required this.room});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFEAF6FF),
      elevation: 4,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () => ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Room details UI will be added in the next step.'),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: room.colors,
                          ),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              right: -24,
                              top: -25,
                              child: Icon(
                                room.emblem,
                                size: 145,
                                color: Colors.white.withValues(alpha: .12),
                              ),
                            ),
                            Center(
                              child: Container(
                                width: 94,
                                height: 94,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: .16),
                                  border: Border.all(
                                    color: Colors.white70,
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 14,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  room.emblem,
                                  size: 52,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .27),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white38),
                          ),
                          child: Icon(
                            room.emblem,
                            size: 24,
                            color: const Color(0xFFFFD166),
                          ),
                        ),
                      ),

                      Positioned(
                        right: 7,
                        bottom: 7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .48),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.person,
                                color: Color(0xFF58F29A),
                                size: 17,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${room.players}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      Positioned(
                        right: 7,
                        top: 7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: room.badge == 'HOT' ||
                                    room.badge == 'POPULAR'
                                ? const Color(0xFFE44B44)
                                : const Color(0xFF0A4D83),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            room.badge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: .4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 7),

              Row(
                children: [
                  Text(
                    room.flag,
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      room.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _roomInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 3),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchModeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SearchModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 10,
            horizontal: 6,
          ),
          decoration: BoxDecoration(
            color: selected ? _roomNavy : const Color(0xFFEAF3FA),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : _roomInk,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
}

class _StatusLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _StatusLine({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      );
}

class _CreateRoomPreviewSheet extends StatelessWidget {
  const _CreateRoomPreviewSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),

          const SizedBox(height: 18),

          const Text(
            'Create Your Room',
            style: TextStyle(
              color: _roomInk,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'UI preview only — room creation will be connected later.',
            style: TextStyle(
              color: Colors.blueGrey,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 18),

          const TextField(
            decoration: InputDecoration(
              labelText: 'Room Name',
              prefixIcon: Icon(Icons.meeting_room_outlined),
            ),
          ),

          const SizedBox(height: 12),

          const TextField(
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Room Description',
              prefixIcon: Icon(Icons.description_outlined),
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close Preview'),
            ),
          ),
        ],
      ),
    );
  }
}
