import 'package:material_ui/material_ui.dart';
import 'friend_api.dart';

const Color _roomBlue = Color(0xFF075B9F);
const Color _roomNavy = Color(0xFF064A96);
const Color _roomInk = Color(0xFF173653);
const Color _roomAqua = Color(0xFF20B9D2);

class RoomPage extends StatefulWidget {
  const RoomPage({super.key});

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  final _roomSearchController = TextEditingController();
  final _publicIdController = TextEditingController();
  int _selectedTab = 0;
  bool _showSearch = false;
  int _searchMode = 0;
  bool _isLoading = false;
  bool _isChecking = false;
  bool _isSendingRequest = false;
  String? _friendStatus;
  String? _errorMessage;
  String? _searchedPublicId;
  Map<String, dynamic>? _searchedProfile;
  List<Map<String, dynamic>> _rooms = [];

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  @override
  void dispose() {
    _roomSearchController.dispose();
    _publicIdController.dispose();
    super.dispose();
  }

  String get _tabName => const ['all', 'popular', 'new', 'my'][_selectedTab];

  Future<void> _loadRooms() async {
    setState(() => _isLoading = true);
    try {
      final result = await FriendApi.getRooms(
        tab: _tabName,
        search: _searchMode == 0 && _showSearch ? _roomSearchController.text : '',
      );
      final raw = result['rooms'];
      if (!mounted) return;
      setState(() {
        _rooms = raw is List
            ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : <Map<String, dynamic>>[];
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Rooms load nahi ho sake: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _checkFriendStatus() async {
    final publicId = _publicIdController.text.trim();
    if (!RegExp(r'^(\d{6}|\d{10})$').hasMatch(publicId)) {
      setState(() {
        _friendStatus = null;
        _errorMessage = '6 ya 10 digit Public ID enter karein.';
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
      if (result['profile'] is Map) {
        profile = Map<String, dynamic>.from(result['profile'] as Map);
      }
      try {
        final profileResult = await FriendApi.getUserProfile(publicId);
        if (profileResult['profile'] is Map) {
          profile = Map<String, dynamic>.from(profileResult['profile'] as Map);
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
      setState(() => _errorMessage = 'Public ID check nahi hui: $error');
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Future<void> _sendFriendRequest() async {
    final id = _searchedPublicId;
    if (id == null || _friendStatus != 'not_added') return;
    setState(() {
      _isSendingRequest = true;
      _errorMessage = null;
    });
    try {
      await FriendApi.sendFriendRequest(id);
      if (!mounted) return;
      setState(() => _friendStatus = 'request_sent');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Friend request sent')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Request send nahi hui: $error');
    } finally {
      if (mounted) setState(() => _isSendingRequest = false);
    }
  }

  Widget _friendStatusWidget() {
    switch (_friendStatus) {
      case 'friend':
        return const _StatusLine(icon: Icons.check_circle, color: Colors.green, text: 'Already Added');
      case 'request_sent':
        return const _StatusLine(icon: Icons.check_circle, color: Colors.green, text: 'Request Sent');
      case 'request_received':
        return const _StatusLine(icon: Icons.mail, color: Colors.orange, text: 'Is user ne aapko request bheji hai.');
      case 'self':
        return const _StatusLine(icon: Icons.person, color: Colors.orange, text: 'Ye aapki apni Public ID hai.');
      case 'not_added':
        return SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _isSendingRequest ? null : _sendFriendRequest,
            icon: _isSendingRequest
                ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.person_add_alt_1),
            label: Text(_isSendingRequest ? 'Sending...' : 'Send Friend Request'),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _openCreateRoom() async {
    final createdRoom = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const CreateRoomPage()),
    );
    if (!mounted || createdRoom == null) return;
    await _loadRooms();
    final roomId = createdRoom['room_id']?.toString();
    if (roomId != null && mounted) _openRoom(roomId);
  }

  Future<void> _openRoom(String roomId) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => RoomInsidePage(roomId: roomId)),
    );
    if (mounted) _loadRooms();
  }

  Future<void> _followRoom(Map<String, dynamic> room) async {
    final roomId = room['room_id']?.toString() ?? '';
    if (roomId.isEmpty) return;
    final following = room['is_following'] == true || room['is_following'] == 1;
    try {
      await FriendApi.followRoom(roomId: roomId, follow: !following);
      await _loadRooms();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _joinRoom(Map<String, dynamic> room) async {
    final roomId = room['room_id']?.toString() ?? '';
    if (roomId.isEmpty) return;
    try {
      await FriendApi.joinRoom(roomId);
      if (mounted) _openRoom(roomId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = ['All Room', 'Popular Room', 'New Room', 'My Room'];
    return Container(
      color: _roomBlue,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 8),
              child: Row(children: [
                const Expanded(child: Text('Rooms', style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900))),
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
                  icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded, color: Colors.white, size: 29),
                ),
              ]),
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
                    onSelected: (_) { setState(() => _selectedTab = index); _loadRooms(); },
                    showCheckmark: false,
                    backgroundColor: Colors.white,
                    selectedColor: _roomNavy,
                    labelStyle: TextStyle(color: selected ? Colors.white : _roomNavy, fontWeight: FontWeight.w900, fontSize: 12),
                    side: BorderSide(color: selected ? Colors.white : const Color(0xFFD8EAF8)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _selectedTab == 3
                  ? _buildMyRooms()
                  : _buildRoomResults(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyRooms() {
    return Column(children: [
      _CreateRoomBox(onTap: _openCreateRoom),
      Expanded(child: _buildRoomResults()),
    ]);
  }

  Widget _buildRoomResults() {
    if (_isLoading) return const Center(child: CircularProgressIndicator(color: Colors.white));
    if (_errorMessage != null && _rooms.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))));
    }
    if (_rooms.isEmpty) {
      return Center(
        child: Text(_selectedTab == 3 ? 'Aapke banaye hue rooms yahan nazar aayenge' : 'Abhi koi room available nahi hai',
          style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 14)),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadRooms,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 18),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 11, mainAxisSpacing: 12, childAspectRatio: .79),
        itemCount: _rooms.length,
        itemBuilder: (context, index) => _RoomCard(
          room: _rooms[index],
          onTap: () => _openRoom(_rooms[index]['room_id'].toString()),
          onFollow: () => _followRoom(_rooms[index]),
          onJoin: () => _joinRoom(_rooms[index]),
        ),
      ),
    );
  }

  Widget _buildSearchPanel() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
      child: Column(children: [
        Row(children: [
          Expanded(child: _SearchModeButton(label: 'Search Rooms', selected: _searchMode == 0, onTap: () => setState(() => _searchMode = 0))),
          const SizedBox(width: 8),
          Expanded(child: _SearchModeButton(label: 'Search Players', selected: _searchMode == 1, onTap: () => setState(() => _searchMode = 1))),
        ]),
        const SizedBox(height: 10),
        if (_searchMode == 0)
          TextField(
            controller: _roomSearchController,
            onChanged: (_) => _loadRooms(),
            decoration: InputDecoration(
              hintText: 'Search by room name or room ID',
              prefixIcon: const Icon(Icons.search, color: _roomNavy),
              suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () { _roomSearchController.clear(); _loadRooms(); }),
              filled: true, fillColor: const Color(0xFFF1F7FC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          )
        else ...[
          TextField(
            controller: _publicIdController, keyboardType: TextInputType.number, maxLength: 10,
            onChanged: (_) => setState(() { _friendStatus = null; _errorMessage = null; _searchedPublicId = null; }),
            decoration: InputDecoration(counterText: '', hintText: 'Enter Player Public ID', prefixIcon: const Icon(Icons.person_search_rounded, color: _roomNavy), filled: true, fillColor: const Color(0xFFF1F7FC), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
          ),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _isChecking ? null : _checkFriendStatus, icon: _isChecking ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.search), label: Text(_isChecking ? 'Checking...' : 'Search Public ID'))),
          if (_searchedProfile != null) ...[
            const Divider(height: 18),
            Row(children: [
              CircleAvatar(radius: 25, backgroundColor: const Color(0xFFE8F3FF), backgroundImage: (_searchedProfile!['photo_url'] ?? '').toString().isNotEmpty ? NetworkImage(_searchedProfile!['photo_url'].toString()) : null, child: (_searchedProfile!['photo_url'] ?? '').toString().isEmpty ? const Icon(Icons.person, color: _roomNavy) : null),
              const SizedBox(width: 10),
              Expanded(child: Text((_searchedProfile!['name'] ?? 'Player').toString(), style: const TextStyle(color: _roomInk, fontWeight: FontWeight.w900, fontSize: 16))),
            ]),
            const SizedBox(height: 10),
            _friendStatusWidget(),
          ],
          if (_errorMessage != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 12))),
        ],
      ]),
    );
  }
}

class _CreateRoomBox extends StatelessWidget {
  final VoidCallback onTap;
  const _CreateRoomBox({required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity, margin: const EdgeInsets.fromLTRB(14, 8, 14, 12), padding: const EdgeInsets.symmetric(vertical: 20),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(23), border: Border.all(color: const Color(0xFFD8EAF8)), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 5))]),
    child: Column(children: [
      InkWell(onTap: onTap, customBorder: const CircleBorder(), child: Container(width: 108, height: 108, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFF087ACB), _roomNavy]), border: Border.all(color: const Color(0xFFB8E8FF), width: 4), boxShadow: const [BoxShadow(color: Color(0x33064A96), blurRadius: 16, offset: Offset(0, 7))]), child: const Icon(Icons.add_rounded, color: Colors.white, size: 62))),
      const SizedBox(height: 13),
      const Text('Create Room', style: TextStyle(color: _roomNavy, fontSize: 19, fontWeight: FontWeight.w900)),
      const SizedBox(height: 4),
      const Text('Apna room banane ke liye circle tap karein', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
    ]),
  );
}

class CreateRoomPage extends StatefulWidget {
  const CreateRoomPage({super.key});
  @override
  State<CreateRoomPage> createState() => _CreateRoomPageState();
}

class _CreateRoomPageState extends State<CreateRoomPage> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _nameController.dispose(); _descriptionController.dispose(); super.dispose(); }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    if (name.isEmpty) { setState(() => _error = 'Room name enter karein.'); return; }
    if (name.length > 60 || description.length > 300) { setState(() => _error = 'Room name 60 aur description 300 characters tak ho sakta hai.'); return; }
    setState(() { _saving = true; _error = null; });
    try {
      final result = await FriendApi.createRoom(roomName: name, description: description);
      final room = result['room'];
      if (!mounted) return;
      if (room is Map) {
        Navigator.pop(context, Map<String, dynamic>.from(room));
      } else {
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF3F8FD),
    appBar: AppBar(backgroundColor: _roomBlue, foregroundColor: Colors.white, title: const Text('Create Room', style: TextStyle(fontWeight: FontWeight.w900))),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(18), children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Room Name', style: TextStyle(color: _roomInk, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 9),
        TextField(controller: _nameController, maxLength: 60, decoration: const InputDecoration(hintText: 'Enter your room name', counterText: 'Maximum 60 characters', border: OutlineInputBorder())),
        const SizedBox(height: 20),
        const Text('Description', style: TextStyle(color: _roomInk, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 9),
        TextField(controller: _descriptionController, maxLength: 300, maxLines: 5, minLines: 3, decoration: const InputDecoration(hintText: 'Write something about your room...', counterText: 'Maximum 300 characters', alignLabelWithHint: true, border: OutlineInputBorder())),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600))),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _saving ? null : _create, style: FilledButton.styleFrom(backgroundColor: _roomAqua, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16)), child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Create Room', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)))),
      ])),
    ])),
  );
}

class _RoomCard extends StatelessWidget {
  final Map<String, dynamic> room;
  final VoidCallback onTap;
  final VoidCallback onFollow;
  final VoidCallback onJoin;
  const _RoomCard({required this.room, required this.onTap, required this.onFollow, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final name = (room['room_name'] ?? 'Room').toString();
    final ownerPhoto = (room['owner_photo_url'] ?? '').toString();
    final count = room['player_count'] ?? 0;
    final following = room['is_following'] == true || room['is_following'] == 1;
    return Material(color: Colors.white, elevation: 4, shadowColor: Colors.black26, borderRadius: BorderRadius.circular(19), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(19), child: Padding(padding: const EdgeInsets.all(7), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Stack(fit: StackFit.expand, children: [
        Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF164F91), Color(0xFF26A8D8)])), child: Stack(children: [Positioned(right: -20, top: -20, child: Icon(Icons.meeting_room_rounded, size: 130, color: Colors.white.withValues(alpha: .13))), Center(child: Container(width: 82, height: 82, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .18), border: Border.all(color: Colors.white70, width: 2)), child: const Icon(Icons.meeting_room_rounded, color: Colors.white, size: 45)))])),
        Positioned(left: 7, bottom: 7, child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: Colors.black.withValues(alpha: .3), borderRadius: BorderRadius.circular(9)), child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD166), size: 22))),
        Positioned(right: 7, bottom: 7, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: Colors.black.withValues(alpha: .52), borderRadius: BorderRadius.circular(20)), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.person, color: Color(0xFF58F29A), size: 16), const SizedBox(width: 3), Text('$count/5', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11))]))),
      ]))),
      const SizedBox(height: 7),
      Row(children: [
        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _roomInk, fontSize: 13, fontWeight: FontWeight.w900))),
        const SizedBox(width: 4),
        _RoundRoomAction(icon: following ? Icons.favorite : Icons.favorite_border, color: const Color(0xFFE84C62), onTap: onFollow, tooltip: following ? 'Unfollow' : 'Follow'),
        if (following) ...[const SizedBox(width: 4), _RoundRoomAction(icon: Icons.login_rounded, color: _roomAqua, onTap: onJoin, tooltip: 'Join')],
      ]),
      const SizedBox(height: 3),
      Row(children: [CircleAvatar(radius: 9, backgroundColor: const Color(0xFFE7F3FF), backgroundImage: ownerPhoto.isNotEmpty ? NetworkImage(ownerPhoto) : null, child: ownerPhoto.isEmpty ? const Icon(Icons.person, size: 12, color: _roomNavy) : null), const SizedBox(width: 5), Expanded(child: Text((room['owner_name'] ?? 'Room owner').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.blueGrey, fontSize: 10, fontWeight: FontWeight.w600)))]),
    ]))));
  }
}

class RoomInsidePage extends StatefulWidget {
  final String roomId;
  const RoomInsidePage({super.key, required this.roomId});
  @override
  State<RoomInsidePage> createState() => _RoomInsidePageState();
}

class _RoomInsidePageState extends State<RoomInsidePage> {
  Map<String, dynamic>? _room;
  bool _loading = true;
  bool _editingDescription = false;
  bool _savingDescription = false;
  final _descriptionController = TextEditingController();

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _descriptionController.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final result = await FriendApi.getRoomDetails(widget.roomId);
      final data = result['room'];
      if (!mounted) return;
      if (data is Map) {
        _room = Map<String, dynamic>.from(data);
        _descriptionController.text = (_room?['description'] ?? '').toString();
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _saveDescription() async {
    setState(() => _savingDescription = true);
    try {
      await FriendApi.updateRoomDescription(roomId: widget.roomId, description: _descriptionController.text.trim());
      if (!mounted) return;
      setState(() { _editingDescription = false; if (_room != null) _room!['description'] = _descriptionController.text.trim(); });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally { if (mounted) setState(() => _savingDescription = false); }
  }

  void _showMembers() {
    final members = (_room?['members'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    Navigator.push(context, MaterialPageRoute(builder: (_) => _RoomMembersPage(members: members)));
  }

  void _showSettings() {
    showModalBottomSheet<void>(context: context, backgroundColor: Colors.transparent, builder: (context) => Container(padding: const EdgeInsets.all(20), decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))), child: const Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Room Settings', style: TextStyle(color: _roomInk, fontSize: 20, fontWeight: FontWeight.w900)), SizedBox(height: 8), Text('Microphone aur mazeed room controls yahan future updates mein add honge.', style: TextStyle(color: Colors.blueGrey)), SizedBox(height: 20)])));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: _roomBlue, body: Center(child: CircularProgressIndicator(color: Colors.white)));
    if (_room == null) return Scaffold(appBar: AppBar(backgroundColor: _roomBlue, foregroundColor: Colors.white), body: const Center(child: Text('Room nahi mila.')));
    final members = (_room!['members'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final count = _room!['player_count'] ?? 0;
    final ownerId = (_room!['owner_public_id'] ?? '').toString();
    return Scaffold(
      backgroundColor: const Color(0xFF075B9F),
      appBar: AppBar(backgroundColor: _roomBlue, foregroundColor: Colors.white, elevation: 0, title: const Text('Room', style: TextStyle(fontWeight: FontWeight.w900)), actions: [IconButton(onPressed: _showSettings, icon: const Icon(Icons.settings_rounded), tooltip: 'Settings'), IconButton(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room sharing link feature baad mein connect hoga.'))), icon: const Icon(Icons.share_rounded), tooltip: 'Share'), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.power_settings_new_rounded), tooltip: 'Exit room')]),
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 10), children: [
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: Row(children: [
            Container(width: 66, height: 66, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFF168BCB), _roomNavy]), border: Border.all(color: const Color(0xFFFFD166), width: 2)), child: const Icon(Icons.meeting_room_rounded, color: Colors.white, size: 34)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((_room!['room_name'] ?? 'Room').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _roomInk, fontSize: 18, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text('Room ID: ${widget.roomId}', style: const TextStyle(color: Colors.blueGrey, fontSize: 11)), Text('Owner ID: $ownerId', style: const TextStyle(color: Colors.blueGrey, fontSize: 11))])),
          ])),
          const SizedBox(height: 12),
          InkWell(onTap: _showMembers, borderRadius: BorderRadius.circular(18), child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: Row(children: [
            ...members.take(5).map((member) => Padding(padding: const EdgeInsets.only(right: 5), child: _MemberAvatar(member: member, radius: 19))),
            const SizedBox(width: 5),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Room Members', style: TextStyle(color: _roomInk, fontWeight: FontWeight.w900)), Text('$count / 5 members  •  Tap to view all', style: const TextStyle(color: Colors.blueGrey, fontSize: 11))])),
            Container(width: 38, height: 38, decoration: const BoxDecoration(color: Color(0xFFEAF6FF), shape: BoxShape.circle), child: Center(child: Text('$count', style: const TextStyle(color: _roomNavy, fontWeight: FontWeight.w900, fontSize: 17)))),
          ]))),
          const SizedBox(height: 14),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white24)), child: Column(children: [
            const Text('VOICE SEATS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1)),
            const SizedBox(height: 12),
            GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: 5, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, crossAxisSpacing: 6, childAspectRatio: .68), itemBuilder: (context, index) {
              final member = members.firstWhere((m) => m['seat_no'] == index + 1, orElse: () => {'seat_no': index + 1, 'empty': true});
              return Column(children: [
                Container(width: 54, height: 54, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), shape: BoxShape.circle, border: Border.all(color: Colors.white70)), child: member['empty'] == true ? const Icon(Icons.person_add_alt_1, color: Colors.white70) : _MemberAvatar(member: member, radius: 26)),
                const SizedBox(height: 5),
                Text(member['empty'] == true ? 'Seat ${index + 1}' : (member['name'] ?? 'Player').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Icon(member['empty'] == true ? Icons.mic_off_rounded : Icons.mic_none_rounded, color: Colors.white, size: 20),
              ]);
            }),
          ])),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: Column(children: [
            const Text('WELCOME TO HAPI TASH', textAlign: TextAlign.center, style: TextStyle(color: _roomNavy, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: .7)),
            const SizedBox(height: 7),
            const Text('A place where good company, friendly voices and memorable moments come together. Take your seat, meet the members and enjoy the spirit of the game.', textAlign: TextAlign.center, style: TextStyle(color: Colors.blueGrey, fontSize: 12, height: 1.5)),
          ])),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Expanded(child: Text('Room Description', style: TextStyle(color: _roomInk, fontWeight: FontWeight.w900, fontSize: 16))), IconButton(onPressed: () => setState(() => _editingDescription = !_editingDescription), icon: const Icon(Icons.edit_rounded, color: _roomNavy), tooltip: 'Edit description')]),
            if (_editingDescription) ...[
              TextField(controller: _descriptionController, maxLength: 300, maxLines: 4, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Write room description')),
              Align(alignment: Alignment.centerRight, child: FilledButton(onPressed: _savingDescription ? null : _saveDescription, child: Text(_savingDescription ? 'Saving...' : 'Save'))),
            ] else Text((_room!['description'] ?? '').toString().isEmpty ? 'No description added yet.' : (_room!['description'] ?? '').toString(), style: const TextStyle(color: _roomInk, height: 1.45)),
          ])),
        ])),
        _RoomComposer(onAction: (label) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label feature next step mein connect hoga.')))),
      ])),
    );
  }
}

class _RoomMembersPage extends StatelessWidget {
  final List<Map<String, dynamic>> members;
  const _RoomMembersPage({required this.members});
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: const Color(0xFFF3F8FD), appBar: AppBar(backgroundColor: _roomBlue, foregroundColor: Colors.white, title: const Text('Room Members')), body: ListView.builder(itemCount: 5, padding: const EdgeInsets.all(12), itemBuilder: (context, index) {
    final member = members.firstWhere((m) => m['seat_no'] == index + 1, orElse: () => {'seat_no': index + 1, 'empty': true});
    return Card(color: Colors.white, margin: const EdgeInsets.only(bottom: 9), child: ListTile(leading: CircleAvatar(backgroundColor: const Color(0xFFEAF6FF), child: member['empty'] == true ? const Icon(Icons.person_outline, color: _roomNavy) : _MemberAvatar(member: member, radius: 21)), title: Text(member['empty'] == true ? 'Empty Seat' : (member['name'] ?? 'Player').toString(), style: const TextStyle(color: _roomInk, fontWeight: FontWeight.w800)), subtitle: Text(member['empty'] == true ? 'Seat ${index + 1} is available' : 'Seat ${index + 1}  •  ID ${member['public_id'] ?? ''}')));
  }));
}

class _MemberAvatar extends StatelessWidget {
  final Map<String, dynamic> member;
  final double radius;
  const _MemberAvatar({required this.member, required this.radius});
  @override
  Widget build(BuildContext context) {
    final photo = (member['photo_url'] ?? '').toString();
    return CircleAvatar(radius: radius, backgroundColor: const Color(0xFFEAF6FF), backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null, child: photo.isEmpty ? const Icon(Icons.person, color: _roomNavy, size: 20) : null);
  }
}

class _RoomComposer extends StatelessWidget {
  final ValueChanged<String> onAction;
  const _RoomComposer({required this.onAction});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.fromLTRB(10, 9, 10, 10), decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFDCEAF5)))), child: Row(children: [
    Expanded(child: Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 13), decoration: BoxDecoration(color: const Color(0xFFF0F6FB), borderRadius: BorderRadius.circular(14)), alignment: Alignment.centerLeft, child: const Text('Message...', style: TextStyle(color: Colors.blueGrey, fontSize: 13)))),
    _ComposerIcon(icon: Icons.emoji_emotions_rounded, color: const Color(0xFFFFB547), label: 'Emoji', onTap: onAction),
    _ComposerIcon(icon: Icons.card_giftcard_rounded, color: const Color(0xFFE65B86), label: 'Gift', onTap: onAction),
    _ComposerIcon(icon: Icons.music_note_rounded, color: const Color(0xFF7B68C8), label: 'Music', onTap: onAction),
    _ComposerIcon(icon: Icons.more_horiz_rounded, color: _roomNavy, label: 'More', onTap: onAction),
  ]));
}

class _ComposerIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final ValueChanged<String> onTap;
  const _ComposerIcon({required this.icon, required this.color, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => IconButton(tooltip: label, onPressed: () => onTap(label), icon: Icon(icon, color: color, size: 27));
}

class _RoundRoomAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;
  const _RoundRoomAction({required this.icon, required this.color, required this.onTap, required this.tooltip});
  @override
  Widget build(BuildContext context) => Tooltip(message: tooltip, child: InkWell(onTap: onTap, customBorder: const CircleBorder(), child: Container(width: 31, height: 31, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .10), border: Border.all(color: color.withValues(alpha: .45))), child: Icon(icon, size: 18, color: color))));
}

class _SearchModeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SearchModeButton({required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(11), child: Container(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6), decoration: BoxDecoration(color: selected ? _roomNavy : const Color(0xFFEAF3FA), borderRadius: BorderRadius.circular(11)), child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: selected ? Colors.white : _roomInk, fontSize: 12, fontWeight: FontWeight.w900))));
}

class _StatusLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _StatusLine({required this.icon, required this.color, required this.text});
  @override
  Widget build(BuildContext context) => Row(children: [Icon(icon, color: color, size: 20), const SizedBox(width: 8), Expanded(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)))]);
}
