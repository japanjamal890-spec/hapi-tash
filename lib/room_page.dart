import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'friend_api.dart';

const Color _roomBlue = Color(0xFF075B9F);
const Color _roomNavy = Color(0xFF064A96);
const Color _roomInk = Color(0xFF173653);
const Color _roomAqua = Color(0xFF20B9D2);

bool _isGoldenRoomId(String id) => id == '111123' || id == '111124';

Widget _roomPublicIdLabel(String id, {String prefix = 'ID: ', double fontSize = 12, Color normalColor = Colors.white}) {
  final golden = _isGoldenRoomId(id);
  return Container(
    padding: EdgeInsets.symmetric(horizontal: golden ? 7 : 0, vertical: golden ? 3 : 0),
    decoration: golden
        ? BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFE7A3), Color(0xFFFFD166), Color(0xFFB7791F)]),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: const Color(0xFFFFF1C2)),
            boxShadow: const [BoxShadow(color: Color(0x55FFD166), blurRadius: 6)],
          )
        : null,
    child: Text('$prefix$id', maxLines: 1, overflow: TextOverflow.ellipsis,
      style: TextStyle(color: golden ? const Color(0xFF573500) : normalColor, fontSize: fontSize, fontWeight: FontWeight.w900)),
  );
}

class RoomPage extends StatefulWidget {
  const RoomPage({super.key, this.onMemberTap});

  final ValueChanged<Map<String, dynamic>>? onMemberTap;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  final _roomSearchController = TextEditingController();
  final _publicIdController = TextEditingController();
  int _selectedTab = 0;
  int _myRoomSubTab = 0;
  bool _showSearch = false;
  bool _searchSubmitted = false;
  int _searchMode = 0;
  bool _isChecking = false;
  bool _isSendingRequest = false;
  String? _friendStatus;
  String? _errorMessage;
  String? _searchedPublicId;
  Map<String, dynamic>? _searchedProfile;
  List<Map<String, dynamic>> _rooms = [];
  int _roomsLoadVersion = 0;
  Map<String, dynamic>? _myCreatedRoom;
  Map<String, dynamic>? _myProfile;

  @override
  void initState() {
    super.initState();
    _loadRooms();
    _loadMyRoomCard();
  }

  @override
  void dispose() {
    _roomSearchController.dispose();
    _publicIdController.dispose();
    super.dispose();
  }

  String get _tabName {
    if (_selectedTab != 3) return const ['all', 'popular', 'new'][_selectedTab];
    return const ['recently_joined', 'join', 'follow', 'friend'][_myRoomSubTab];
  }

  Future<void> _loadRooms() async {
    final requestVersion = ++_roomsLoadVersion;
    final requestedTab = _tabName;
    final requestedSearch =
        _searchMode == 0 && _showSearch ? _roomSearchController.text : '';

    try {
      final result = await FriendApi.getRooms(
        tab: requestedTab,
        search: requestedSearch,
      );
      if (!mounted || requestVersion != _roomsLoadVersion) return;

      final raw = result['rooms'];
      setState(() {
        _errorMessage = null;
        _rooms = raw is List
            ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : <Map<String, dynamic>>[];
      });
    } catch (error) {
      if (!mounted || requestVersion != _roomsLoadVersion) return;
      setState(() => _errorMessage = 'Could not load rooms: $error');
    }
  }

  Future<void> _loadMyRoomCard() async {
    try {
      final results = await Future.wait([
        FriendApi.getRooms(tab: 'my'),
        FriendApi.getMyProfile(),
      ]);
      final roomsData = results[0];
      final profileData = results[1];
      final rawRooms = roomsData['rooms'];
      final ownRooms = rawRooms is List
          ? rawRooms.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      final profile = profileData['profile'] is Map
          ? Map<String, dynamic>.from(profileData['profile'] as Map)
          : Map<String, dynamic>.from(profileData);
      if (!mounted) return;
      setState(() {
        _myCreatedRoom = ownRooms.isEmpty ? null : ownRooms.first;
        _myProfile = profile;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not load your room: $error');
    }
  }

  Future<void> _checkFriendStatus() async {
    final publicId = _publicIdController.text.trim();
    if (!RegExp(r'^(\d{6}|\d{10})$').hasMatch(publicId)) {
      setState(() {
        _friendStatus = null;
        _errorMessage = 'Enter a 6- or 10-digit Public ID.';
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
      setState(() => _errorMessage = 'Could not check the Public ID: $error');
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
      setState(() => _errorMessage = 'Could not send the request: $error');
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
        return const _StatusLine(icon: Icons.mail, color: Colors.orange, text: 'This user has sent you a friend request.');
      case 'self':
        return const _StatusLine(icon: Icons.person, color: Colors.orange, text: 'This is your own Public ID.');
      case 'not_added':
        return SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _isSendingRequest ? null : _sendFriendRequest,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Send Friend Request'),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _openCreateRoom() async {
    if (_myCreatedRoom != null) {
      final existingId = _myCreatedRoom!['room_id']?.toString();
      if (existingId != null && existingId.isNotEmpty) _openRoom(existingId, initialRoom: _myCreatedRoom);
      return;
    }
    final createdRoom = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const CreateRoomPage()),
    );
    if (!mounted || createdRoom == null) return;
    final roomId = createdRoom['room_id']?.toString() ?? createdRoom['id']?.toString();
    if (roomId != null && roomId.isNotEmpty && mounted) {
      _openRoom(roomId, initialRoom: createdRoom);
    }
    _loadMyRoomCard();
    _loadRooms();
  }

  Future<void> _openRoom(String roomId, {Map<String, dynamic>? initialRoom}) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => RoomInsidePage(
        roomId: roomId,
        initialRoom: initialRoom,
        onMemberTap: widget.onMemberTap,
      )),
    );
    if (mounted) {
      _loadRooms();
      _loadMyRoomCard();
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
                if (!_showSearch)
                  const Expanded(
                    child: Text(
                      'Rooms',
                      style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900),
                    ),
                  )
                else
                  const Spacer(),
                IconButton(
                  tooltip: _showSearch ? 'Close search' : 'Search rooms or players',
                  onPressed: () => setState(() {
                    _showSearch = !_showSearch;
                    _searchSubmitted = false;
                    _friendStatus = null;
                    _errorMessage = null;
                    _searchedPublicId = null;
                    _searchedProfile = null;
                    _publicIdController.clear();
                    _roomSearchController.clear();
                  }),
                  icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded, color: Colors.white, size: 29),
                ),
              ]),
            ),
            if (_showSearch) ...[
              _buildSearchPanel(),
              if (_searchMode == 0 && _searchSubmitted)
                Expanded(child: _buildRoomResults())
              else
                const Expanded(child: SizedBox.shrink()),
            ] else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF03477D),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(tabs.length, (index) {
                      final selected = index == _selectedTab;
                      return Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          transform: Matrix4.translationValues(0, selected ? -3 : 0, 0),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: selected ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: selected
                                ? const [BoxShadow(color: Color(0x44000000), blurRadius: 5, offset: Offset(0, 2))]
                                : const [],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                if (_selectedTab == index) return;
                                setState(() => _selectedTab = index);
                                _loadRooms();
                                if (index == 3) _loadMyRoomCard();
                              },
                              child: SizedBox(
                                height: 40,
                                child: Center(
                                  child: Text(
                                    tabs[index],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: selected ? _roomNavy : Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _selectedTab == 3 ? _buildMyRooms() : _buildRoomResults(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMyRooms() {
    const subTabs = ['Recently Joined', 'Join', 'Follow', 'Friend'];
    return Column(
      children: [
        _buildMyRoomOwnerBox(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF03477D),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: List.generate(subTabs.length, (index) {
                final selected = index == _myRoomSubTab;
                return Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    transform: Matrix4.translationValues(0, selected ? -3 : 0, 0),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: selected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: selected
                          ? const [BoxShadow(color: Color(0x44000000), blurRadius: 5, offset: Offset(0, 2))]
                          : const [],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          if (_myRoomSubTab == index) return;
                          setState(() => _myRoomSubTab = index);
                          _loadRooms();
                        },
                        child: SizedBox(
                          height: 40,
                          child: Center(
                            child: Text(
                              subTabs[index],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: selected ? _roomNavy : Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Expanded(child: _buildRoomResults()),
      ],
    );
  }

  Widget _buildMyRoomOwnerBox() {
    final room = _myCreatedRoom;
    final hasRoom = room != null;
    final photoUrl = hasRoom ? (room['room_photo_url'] ?? room['owner_photo_url'] ?? '').toString() : '';
    final roomName = (room?['room_name'] ?? '').toString();
    final publicId = (room?['owner_public_id'] ?? _myProfile?['public_id'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 31, 16, 12),
      child: SizedBox(
        height: 154,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned.fill(
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _openCreateRoom,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 49, 14, 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF35C9E8), width: 2),
                      boxShadow: const [BoxShadow(color: Color(0x22001845), blurRadius: 12, offset: Offset(0, 5))],
                    ),
                    child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                hasRoom ? roomName : 'Create Room',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: _roomNavy, fontSize: 20, fontWeight: FontWeight.w900),
                              ),
                              if (hasRoom) ...[
                                const SizedBox(height: 5),
                                publicId.isEmpty
                                    ? const Text('Public ID unavailable', style: TextStyle(color: _roomBlue, fontSize: 12, fontWeight: FontWeight.w800))
                                    : _roomPublicIdLabel(publicId, prefix: '', fontSize: 12, normalColor: _roomBlue),
                                const SizedBox(height: 4),
                                const Text('My Created Room', style: TextStyle(color: _roomInk, fontSize: 11, fontWeight: FontWeight.w700)),
                              ] else ...[
                                const SizedBox(height: 5),
                                const Text('Tap to create your room', style: TextStyle(color: _roomInk, fontSize: 12, fontWeight: FontWeight.w600)),
                              ],
                            ],
                          ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: -31,
              child: Container(
                width: 76,
                height: 76,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFFFFD166), width: 2.5),
                  boxShadow: const [BoxShadow(color: Color(0x44001845), blurRadius: 9, offset: Offset(0, 3))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: photoUrl.isNotEmpty
                      ? Image.network(photoUrl, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Color(0xFFEAF4FF),
                            child: Icon(Icons.person_rounded, color: _roomNavy, size: 40),
                          ),
                        )
                      : const ColoredBox(
                          color: Color(0xFFEAF4FF),
                          child: Icon(Icons.add_rounded, color: _roomNavy, size: 42),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomResults() {
    if (_errorMessage != null && _rooms.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: 180,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (_rooms.isEmpty) {
      final emptyMessage = _showSearch
          ? 'No matching rooms found.'
          : _selectedTab == 3
          ? const [
              'You have not recently visited any rooms.',
              'There are no rooms available to join.',
              'You are not following any rooms yet.',
              'Your friends’ rooms will appear here.',
            ][_myRoomSubTab]
          : 'No rooms are available yet.';

      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: 180,
            child: Center(
              child: Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 18),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 11,
        mainAxisSpacing: 12,
        childAspectRatio: .82,
      ),
      itemCount: _rooms.length,
      itemBuilder: (context, index) => _RoomCard(
        room: _rooms[index],
        onTap: () => _openRoom(
          _rooms[index]['room_id'].toString(),
          initialRoom: _rooms[index],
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
          Expanded(
            child: _SearchModeButton(
              label: 'Search Room',
              selected: _searchMode == 0,
              onTap: () => setState(() {
                _searchMode = 0;
                _searchSubmitted = false;
                _errorMessage = null;
              }),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SearchModeButton(
              label: 'Search ID',
              selected: _searchMode == 1,
              onTap: () => setState(() {
                _searchMode = 1;
                _searchSubmitted = false;
                _errorMessage = null;
                _friendStatus = null;
                _searchedProfile = null;
                _searchedPublicId = null;
              }),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (_searchMode == 0) ...[
          TextField(
            controller: _roomSearchController,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {
              _searchSubmitted = false;
            }),
            onSubmitted: (_) => _submitRoomSearch(),
            decoration: InputDecoration(
              hintText: 'Enter Room Name or Room ID',
              prefixIcon: const Icon(Icons.search, color: _roomNavy),
              suffixIcon: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  _roomSearchController.clear();
                  _searchSubmitted = false;
                  _rooms = [];
                }),
              ),
              filled: true,
              fillColor: const Color(0xFFF1F7FC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _roomSearchController.text.trim().isEmpty ? null : _submitRoomSearch,
              icon: const Icon(Icons.search_rounded),
              label: const Text('Search Room'),
            ),
          ),
        ] else ...[
          TextField(
            controller: _publicIdController,
            keyboardType: TextInputType.number,
            maxLength: 10,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _checkFriendStatus(),
            onChanged: (_) => setState(() {
              _friendStatus = null;
              _errorMessage = null;
              _searchedPublicId = null;
              _searchedProfile = null;
            }),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Enter Player Public ID',
              prefixIcon: const Icon(Icons.person_search_rounded, color: _roomNavy),
              filled: true,
              fillColor: const Color(0xFFF1F7FC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isChecking ? null : _checkFriendStatus,
              icon: const Icon(Icons.search_rounded),
              label: const Text('Search ID'),
            ),
          ),
          if (_searchedProfile != null) ...[
            const Divider(height: 18),
            Row(children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: const Color(0xFFE8F3FF),
                backgroundImage: (_searchedProfile!['photo_url'] ?? '').toString().isNotEmpty
                    ? NetworkImage(_searchedProfile!['photo_url'].toString())
                    : null,
                child: (_searchedProfile!['photo_url'] ?? '').toString().isEmpty
                    ? const Icon(Icons.person, color: _roomNavy)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text((_searchedProfile!['name'] ?? 'Player').toString(), style: const TextStyle(color: _roomInk, fontWeight: FontWeight.w900, fontSize: 16))),
            ]),
            const SizedBox(height: 10),
            _friendStatusWidget(),
          ],
          if (_errorMessage != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 12))),
        ],
      ]),
    );
  }

  void _submitRoomSearch() {
    if (_roomSearchController.text.trim().isEmpty) return;
    setState(() {
      _searchSubmitted = true;
      _errorMessage = null;
    });
    _loadRooms();
  }

}

class CreateRoomPage extends StatefulWidget {
  const CreateRoomPage({super.key});
  @override
  State<CreateRoomPage> createState() => _CreateRoomPageState();
}

class _CreateRoomPageState extends State<CreateRoomPage> {
  final _nameController = TextEditingController();
  final _countryController = TextEditingController();
  final _descriptionController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _nameController.dispose(); _countryController.dispose(); _descriptionController.dispose(); super.dispose(); }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    if (name.isEmpty) { setState(() => _error = 'Please enter a room name.'); return; }
    if (name.length > 60 || description.length > 300) { setState(() => _error = 'Room names can be up to 60 characters and descriptions up to 300 characters.'); return; }
    setState(() { _saving = true; _error = null; });
    try {
      final result = await FriendApi.createRoom(roomName: name, country: _countryController.text.trim(), description: description);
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
        TextField(controller: _nameController, maxLength: 60, style: const TextStyle(color: Color(0xFF173653), fontSize: 16, fontWeight: FontWeight.w700), cursorColor: _roomBlue, decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: 'Enter your room name', hintStyle: TextStyle(color: Color(0xFF71869A)), counterText: 'Maximum 60 characters', counterStyle: TextStyle(color: Color(0xFF526A80)), border: OutlineInputBorder(), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFB7C9D8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: _roomBlue, width: 2)))),
        const SizedBox(height: 18),
        const Text('Country', style: TextStyle(color: _roomInk, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 9),
        TextField(controller: _countryController, maxLength: 60, style: const TextStyle(color: Color(0xFF173653), fontSize: 16, fontWeight: FontWeight.w700), cursorColor: _roomBlue, decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: 'Enter country', hintStyle: TextStyle(color: Color(0xFF71869A)), counterText: 'Country', counterStyle: TextStyle(color: Color(0xFF526A80)), border: OutlineInputBorder(), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFB7C9D8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: _roomBlue, width: 2)))),
        const SizedBox(height: 18),
        const Text('Description', style: TextStyle(color: _roomInk, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 9),
        TextField(controller: _descriptionController, maxLength: 300, maxLines: 5, minLines: 3, style: const TextStyle(color: Color(0xFF173653), fontSize: 15, fontWeight: FontWeight.w600), cursorColor: _roomBlue, decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: 'Write something about your room...', hintStyle: TextStyle(color: Color(0xFF71869A)), counterText: 'Maximum 300 characters', counterStyle: TextStyle(color: Color(0xFF526A80)), alignLabelWithHint: true, border: OutlineInputBorder(), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFB7C9D8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: _roomBlue, width: 2)))),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600))),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _saving ? null : _create, style: FilledButton.styleFrom(backgroundColor: _roomAqua, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16)), child: const Text('Create Room', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)))),
      ])),
    ])),
  );
}

class _RoomCard extends StatelessWidget {
  final Map<String, dynamic> room;
  final VoidCallback onTap;
  const _RoomCard({required this.room, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = (room['room_name'] ?? 'Room').toString();
    final description = (room['description'] ?? '').toString().trim();
    final count = room['player_count'] ?? 0;
    final roomPhotoUrl = (room['room_photo_url'] ?? '').toString().trim();
    final ownerPhotoUrl = (room['owner_photo_url'] ?? '').toString().trim();
    final imageUrl = roomPhotoUrl.isNotEmpty ? roomPhotoUrl : ownerPhotoUrl;
    return Material(
      color: const Color(0xFFEAF6FF),
      borderRadius: BorderRadius.circular(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xFFD5EEFF), width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x33001845), blurRadius: 9, offset: Offset(0, 3))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl.isNotEmpty)
                      Image.network(imageUrl, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const DecoratedBox(
                          decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF075B9F), Color(0xFF20B9D2)])),
                          child: Center(child: Icon(Icons.person_rounded, color: Colors.white70, size: 42)),
                        ),
                      )
                    else
                      const DecoratedBox(
                        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF075B9F), Color(0xFF087DBB), Color(0xFF20B9D2)])),
                        child: Center(child: Icon(Icons.person_rounded, color: Colors.white70, size: 42)),
                      ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(color: const Color(0xAA173653), borderRadius: BorderRadius.circular(18)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.person_rounded, color: Color(0xFF68F2C0), size: 16),
                          const SizedBox(width: 3),
                          Text('$count', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(10, 7, 10, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _roomInk, fontSize: 14, fontWeight: FontWeight.w900)),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(description, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFF547087), fontSize: 11, height: 1.2, fontWeight: FontWeight.w500)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoomInsidePage extends StatefulWidget {
  final String roomId;
  final Map<String, dynamic>? initialRoom;
  final ValueChanged<Map<String, dynamic>>? onMemberTap;
  const RoomInsidePage({
    super.key,
    required this.roomId,
    this.initialRoom,
    this.onMemberTap,
  });
  @override
  State<RoomInsidePage> createState() => _RoomInsidePageState();
}

class _RoomInsidePageState extends State<RoomInsidePage> with WidgetsBindingObserver {
  Map<String, dynamic>? _room;
  Map<String, dynamic>? _myProfile;
  bool _joining = false;
  bool _roomClosing = false;
  Timer? _presenceTimer;
  final _descriptionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialRoom != null) {
      _room = Map<String, dynamic>.from(widget.initialRoom!);
      _room!['members'] ??= <Map<String, dynamic>>[];
      _descriptionController.text = (_room?['description'] ?? '').toString();
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(_enterRoom());
    _presenceTimer = Timer.periodic(const Duration(seconds: 25), (_) => _heartbeatAndRefresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_heartbeatAndRefresh());
    }
  }

  @override
  void dispose() {
    _roomClosing = true;
    WidgetsBinding.instance.removeObserver(this);
    _presenceTimer?.cancel();
    unawaited(_exitRoomQuietly());
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _enterRoom() async {
    try {
      await FriendApi.enterRoom(widget.roomId);
    } catch (_) {
      // Continue loading room details; a later heartbeat can retry presence.
    }
    if (_roomClosing) {
      await _exitRoomQuietly();
      return;
    }
    if (mounted) await _load();
  }

  Future<void> _exitRoomQuietly() async {
    try {
      await FriendApi.exitRoom(widget.roomId);
    } catch (_) {}
  }

  Future<void> _load() async {
    try {
      // Load the room first so its seats and both player cards appear without
      // waiting for the separate current-profile request.
      final result = await FriendApi.getRoomDetails(widget.roomId);
      final data = result['room'];
      if (!mounted) return;
      if (data is Map) {
        setState(() {
          _room = Map<String, dynamic>.from(data);
          _descriptionController.text = (_room?['description'] ?? '').toString();
        });
      }

      // The room remains visible while the signed-in user's profile loads.
      try {
        final profileResult = await FriendApi.getMyProfile();
        if (!mounted) return;
        if (profileResult['profile'] is Map) {
          setState(() {
            _myProfile = Map<String, dynamic>.from(profileResult['profile'] as Map);
          });
        }
      } catch (_) {
        // Room details and member cards remain usable if profile refresh fails.
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error')),
        );
      }
    }
  }

  Future<void> _refreshRoomPresence() async {
    try {
      final result = await FriendApi.getRoomDetails(widget.roomId);
      final data = result['room'];
      if (!mounted || data is! Map) return;
      setState(() => _room = Map<String, dynamic>.from(data));
    } catch (_) {}
  }

  Future<void> _heartbeatAndRefresh() async {
    if (_roomClosing || !mounted) return;
    try {
      await FriendApi.heartbeatRoom(widget.roomId);
    } catch (_) {}
    if (mounted && !_roomClosing) await _refreshRoomPresence();
  }

  Future<void> _joinRoom() async {
    if (_joining) return;
    setState(() => _joining = true);
    try {
      final result = await FriendApi.joinRoom(widget.roomId);
      final data = result['room'];
      if (!mounted) return;
      if (data is Map) {
        setState(() => _room = Map<String, dynamic>.from(data));
      } else {
        await _refreshRoomPresence();
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally { if (mounted) setState(() => _joining = false); }
  }

  Future<void> _editDescriptionDialog() async {
    _descriptionController.text = (_room?['description'] ?? '').toString();
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF18236F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Edit Description', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        content: TextField(
          controller: _descriptionController,
          autofocus: true,
          maxLength: 300,
          maxLines: 5,
          minLines: 3,
          style: const TextStyle(color: Colors.black87, fontSize: 15),
          cursorColor: const Color(0xFF0878F9),
          decoration: InputDecoration(
            hintText: 'Write your room description...',
            hintStyle: const TextStyle(color: Colors.black54),
            filled: true,
            fillColor: const Color(0xFFEAF2FF),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFF22D9FF), width: 2)),
            counterStyle: const TextStyle(color: Colors.white70),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16BFE0), foregroundColor: Colors.white),
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w900))),
        ],
      ),
    );
    if (save == true && mounted) await _saveDescription();
  }

  Future<void> _saveDescription() async {
    try {
      await FriendApi.updateRoomDescription(roomId: widget.roomId, description: _descriptionController.text.trim());
      if (!mounted) return;
      setState(() { if (_room != null) _room!['description'] = _descriptionController.text.trim(); });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  List<Map<String, dynamic>> get _crewMembers {
    return (_room?['crew'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  List<Map<String, dynamic>> get _visitors {
    return (_room?['visitors'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  void _showMembers() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _RoomMembersPage(
          members: _visitors,
          onMemberTap: widget.onMemberTap,
        ),
      ),
    );
  }

  Future<void> _openRoomProfile() async {
    final room = _room ?? <String, dynamic>{};
    final roomPhoto = (room['room_photo_url'] ?? room['owner_photo_url'] ?? '').toString();
    final roomName = (room['room_name'] ?? 'Room').toString();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => _RoomProfilePage(
      room: Map<String, dynamic>.from(room),
      roomId: widget.roomId,
      roomPhoto: roomPhoto,
      roomName: roomName,
      members: _crewMembers,
      onMemberTap: widget.onMemberTap,
      isOwner: _crewMembers.any((member) =>
          (member['is_me'] == true || member['is_me'] == 1) &&
          (member['is_owner'] == true || member['is_owner'] == 1)) ||
          ((_myProfile?['public_id'] ?? '').toString().isNotEmpty &&
          (_myProfile?['public_id'] ?? '').toString() ==
              (room['owner_public_id'] ?? '').toString()),
    )));
    if (mounted) await _load();
  }

  Widget _roomDpGrid(String photoUrl) {
    return InkWell(
      onTap: _openRoomProfile,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 58,
        height: 58,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xFFFFD166),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: const Color(0xFF35C9E8), width: 1.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: photoUrl.isNotEmpty
              ? Image.network(photoUrl, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const ColoredBox(
                    color: Color(0xFF283C91),
                    child: Icon(Icons.home_rounded, color: Colors.white, size: 27),
                  ))
              : const ColoredBox(
                  color: Color(0xFF283C91),
                  child: Icon(Icons.home_rounded, color: Colors.white, size: 27),
                ),
        ),
      ),
    );
  }

  void _showSettings() {
    showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF10134D), builder: (context) => SafeArea(child: Padding(padding: const EdgeInsets.all(22), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: const [
      Text('Room Settings', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
      SizedBox(height: 10),
      Text('Microphone controls and additional room settings will be added in a future update.', style: TextStyle(color: Colors.white70, height: 1.5)),
      SizedBox(height: 18),
    ]))));
  }

  void _placeholder(String label) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('The $label feature will be available in a future update.')));
  }

  @override
  Widget build(BuildContext context) {
    if (_room == null) return Scaffold(backgroundColor: const Color(0xFF050A45), appBar: AppBar(backgroundColor: Colors.transparent, foregroundColor: Colors.white, actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))]), body: const Center(child: Text('Could not load the room. Check your connection and refresh.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white))));

    final crewMembers = _crewMembers;
    final visitors = _visitors;
    Map<String, dynamic>? me;
    for (final member in crewMembers) {
      if (member['is_me'] == true || member['is_me'] == 1) { me = member; break; }
    }
    final roomName = (_room!['room_name'] ?? 'Room').toString();
    final roomPhoto = (_room!['room_photo_url'] ?? _room!['owner_photo_url'] ?? '').toString();
    final roomPublicId = (_room!['owner_public_id'] ?? '').toString();
    final myId = (_myProfile?['public_id'] ?? _myProfile?['publicId'] ?? me?['public_id'] ?? '').toString();
    final ownerId = (_room!['owner_public_id'] ?? '').toString();
    final isMember = _room!['is_member'] == true || _room!['is_member'] == 1 || me != null;
    final isOwner = me?['is_owner'] == true ||
        me?['is_owner'] == 1 ||
        (myId.isNotEmpty && ownerId.isNotEmpty && ownerId == myId);

    return Scaffold(
      backgroundColor: const Color(0xFF050A45),
      body: Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: _RoomStarPainter())),
        SafeArea(child: Column(children: [
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(0, 8, 0, 12), children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(child: Container(
                margin: const EdgeInsets.only(left: 0, right: 12), padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
                decoration: BoxDecoration(color: const Color(0xB5090D3D), border: Border.all(color: const Color(0xFF12BFFF), width: 3), borderRadius: const BorderRadius.only(topRight: Radius.circular(48), bottomRight: Radius.circular(48)), boxShadow: const [BoxShadow(color: Color(0x8820BFFF), blurRadius: 13)]),
                child: Row(children: [
                  _roomDpGrid(roomPhoto),
                  const SizedBox(width: 10),
                  Expanded(child: InkWell(
                    onTap: _openRoomProfile,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(roomName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      _roomPublicIdLabel(roomPublicId, fontSize: 12),
                    ]),
                  )),
                  const SizedBox(width: 8),
                  if (isOwner)
                    Container(
                      width: 43, height: 43,
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFF21D9FF), Color(0xFF0878F9)]), border: Border.all(color: Colors.white70, width: 1.2), boxShadow: const [BoxShadow(color: Color(0x8835C9E8), blurRadius: 9)]),
                      child: const Icon(Icons.person_rounded, color: Colors.white, size: 23),
                    )
                  else if (isMember)
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF39E6A3), size: 29),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFF0878F9), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFF8DEBFF), width: 1), boxShadow: const [BoxShadow(color: Color(0xAA020A48), blurRadius: 3, offset: Offset(2, 2)), BoxShadow(color: Color(0x6635C9E8), blurRadius: 4, offset: Offset(-1, -1))]),
                        child: Text('1', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                      ),
                    ])
                  else
                    InkWell(
                      onTap: _joining ? null : _joinRoom,
                      borderRadius: BorderRadius.circular(28),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF21D9FF), Color(0xFF0878F9)]), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white70)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.person_add_alt_1, color: Colors.white, size: 18), const SizedBox(width: 5), Text(_joining ? '...' : 'Join', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12))]),
                      ),
                    ),
                ]),
              )),
              _HeaderAction(icon: Icons.reply_rounded, flipHorizontal: true, onTap: () => _placeholder('Share')),
              _HeaderAction(icon: Icons.settings, onTap: _showSettings),
              _HeaderAction(icon: Icons.power_settings_new_rounded, onTap: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ...visitors.take(5).map((member) => Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: GestureDetector(
                      onTap: widget.onMemberTap == null ? null : () => widget.onMemberTap!(member),
                      child: _MemberAvatar(member: member, radius: 21),
                    ),
                  )),
                  InkWell(
                    onTap: _showMembers,
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(color: const Color(0xCC10134F), border: Border.all(color: const Color(0xFF647BFF)), borderRadius: BorderRadius.circular(28)),
                      child: Row(children: [
                        const Icon(Icons.people_alt_rounded, color: Colors.white, size: 22),
                        const SizedBox(width: 5),
                        Text('$count', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: 15,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, crossAxisSpacing: 5, mainAxisSpacing: 14, childAspectRatio: .76),
              itemBuilder: (context, index) => Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 70, height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(colors: [Color(0xFF8B8BFF), Color(0xFF252A9A), Color(0xFF10164E)]),
                    border: Border.all(color: const Color(0xFF9AAEFF), width: 1.4),
                    boxShadow: const [BoxShadow(color: Color(0x883A6CFF), blurRadius: 12)],
                  ),
                  child: const Icon(Icons.mic_rounded, color: Colors.white, size: 35),
                ),
                const SizedBox(height: 4),
                Text('${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
              ]),
            )),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(left: 14, right: 54),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0x99101655),
                  border: Border.all(color: const Color(0xFF283CFF), width: 1.1),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [BoxShadow(color: Color(0x443A3CFF), blurRadius: 10)],
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.campaign_rounded, color: Color(0xFFFFD34F), size: 24),
                  SizedBox(width: 9),
                  Flexible(child: Text(
                    'Welcome to Hapi Tash! Be respectful, enjoy the game and make every room friendly for everyone.',
                    style: TextStyle(color: Color(0xFF20E6F2), fontWeight: FontWeight.w800, fontSize: 13),
                  )),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.description_rounded, color: Colors.white, size: 23),
              const SizedBox(width: 8),
              const Text('Description', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
              if (isOwner) IconButton(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.only(left: 5),
                constraints: const BoxConstraints(),
                onPressed: _editDescriptionDialog,
                icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 19),
              ),
            ])),
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text((_room!['description'] ?? '').toString(),
                style: const TextStyle(color: Colors.white70, height: 1.5, fontSize: 13))),
          ])),
          _RoomComposer(onAction: _placeholder),
        ])),
      ]),
    );
  }
}

class _RoomProfilePage extends StatefulWidget {
  final Map<String, dynamic> room;
  final String roomId;
  final String roomPhoto;
  final String roomName;
  final List<Map<String, dynamic>> members;
  final ValueChanged<Map<String, dynamic>>? onMemberTap;
  final bool isOwner;

  const _RoomProfilePage({
    required this.room,
    required this.roomId,
    required this.roomPhoto,
    required this.roomName,
    required this.members,
    this.onMemberTap,
    required this.isOwner,
  });

  @override
  State<_RoomProfilePage> createState() => _RoomProfilePageState();
}

class _RoomProfilePageState extends State<_RoomProfilePage> {
  int _selectedTab = 0;
  static const List<String> _languages = [
    'Urdu', 'Pashto', 'Hindi', 'Arabic', 'Bangali', 'English', 'Turkish', 'Irani',
  ];
  late String _roomName;
  late String _description;
  late String _roomPhoto;
  late List<String> _selectedLanguages;
  late String _clubName;
  String? _clubNameUpdatedAt;
  bool _saving = false;
  late List<Map<String, dynamic>> _crew;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _crew = widget.members.map((e) => Map<String, dynamic>.from(e)).toList();
    _roomName = widget.roomName;
    _description = (widget.room['description'] ?? '').toString();
    _roomPhoto = (widget.room['room_photo_url'] ?? widget.roomPhoto).toString();
    final raw = widget.room['languages'] ?? widget.room['room_languages'];
    if (raw is String) {
      try { _selectedLanguages = (jsonDecode(raw) as List).map((e) => e.toString()).where(_languages.contains).take(3).toList(); }
      catch (_) { _selectedLanguages = []; }
    } else {
      _selectedLanguages = raw is List ? raw.map((e) => e.toString()).where(_languages.contains).take(3).toList() : [];
    }
    final oneLanguage = (widget.room['language'] ?? widget.room['room_language'] ?? '').toString();
    if (_selectedLanguages.isEmpty && _languages.contains(oneLanguage)) _selectedLanguages = [oneLanguage];
    _clubName = (widget.room['club_name'] ?? '').toString();
    _clubNameUpdatedAt = widget.room['club_name_updated_at']?.toString();
  }

  Widget _panel({required Widget child}) => Container(
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: const Color(0xFF11283A), borderRadius: BorderRadius.circular(9), border: Border.all(color: const Color(0xFF183B51), width: 1)), child: child);

  void _notice(String message) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message))); }

  Future<void> _editText({required String title, required String initial, required int maxLength, required ValueChanged<String> onSave}) async {
    final controller = TextEditingController(text: initial);
    final value = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF11283A), title: Text(title, style: const TextStyle(color: Colors.white)),
      content: TextField(
        controller: controller, maxLength: maxLength, autofocus: true,
        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
        cursorColor: const Color(0xFF35C9E8),
        decoration: const InputDecoration(
          filled: true, fillColor: Color(0xFF183B51),
          hintStyle: TextStyle(color: Colors.white54),
          counterStyle: TextStyle(color: Colors.white70),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF35A9F5))),
          focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF35C9E8), width: 2)),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Save'))],
    ));
    controller.dispose();
    if (value != null && value.isNotEmpty && mounted) onSave(value);
  }

  Future<void> _saveRoomSettings({String? roomName, List<String>? languages, String? clubName, String? roomPhotoUrl}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final result = await FriendApi.updateRoomSettings(roomId: widget.roomId,
        roomName: roomName, languages: languages, clubName: clubName, roomPhotoUrl: roomPhotoUrl);
      final updated = result['room'];
      if (!mounted) return;
      setState(() {
        if (roomName != null) _roomName = roomName;
        if (languages != null) _selectedLanguages = List<String>.from(languages);
        if (clubName != null) _clubName = clubName;
        if (roomPhotoUrl != null) _roomPhoto = roomPhotoUrl;
        if (updated is Map) {
          _clubNameUpdatedAt = updated['club_name_updated_at']?.toString() ?? _clubNameUpdatedAt;
        }
      });
      _notice('Room settings saved');
    } catch (error) {
      if (mounted) _notice(error.toString().replaceFirst('Exception: ', ''));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _saveDescription(String value) async {
    try {
      await FriendApi.updateRoomDescription(roomId: widget.roomId, description: value);
      if (!mounted) return;
      setState(() => _description = value);
      _notice('Description updated');
    } catch (error) { if (mounted) _notice('Could not update description: $error'); }
  }

  Future<void> _chooseLanguages() async {
    final selected = List<String>.from(_selectedLanguages);
    final result = await showDialog<List<String>>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) => AlertDialog(
      backgroundColor: const Color(0xFF102638), title: const Text('Room Languages (Select up to 3)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      content: SizedBox(width: 360, child: GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 4, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.15,
        children: _languages.map((language) { final active = selected.contains(language); return InkWell(onTap: () => refresh(() { if (active) { selected.remove(language); } else if (selected.length < 3) { selected.add(language); } }),
          borderRadius: BorderRadius.circular(9), child: Container(alignment: Alignment.center, padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: active ? const Color(0xFF176B9C) : const Color(0xFF18384D), borderRadius: BorderRadius.circular(9), border: Border.all(color: active ? const Color(0xFFFFD166) : const Color(0xFF31566B))),
            child: Text(language, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)))); }).toList())),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(dialogContext, selected), child: const Text('Save'))],
    )));
    if (result != null && mounted) await _saveRoomSettings(languages: result);
  }

  Future<void> _pickRoomPhoto() async {
    try {
      final selected = await _imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 100);
      if (selected == null || !mounted) return;
      final cropped = await Navigator.of(context).push<File>(MaterialPageRoute(builder: (_) => RoomDpCropEditorPage(imageFile: File(selected.path))));
      if (cropped == null || !mounted) return;
      final request = http.MultipartRequest('POST', Uri.parse('https://api.cloudinary.com/v1_1/il3mz1rq/image/upload'))..fields['upload_preset'] = 'hapi_tash_dp';
      request.files.add(await http.MultipartFile.fromPath('file', cropped.path));
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300 || data['secure_url'] == null) {
        throw Exception(data['error'] is Map ? data['error']['message'] : 'Room DP upload failed');
      }
      await _saveRoomSettings(roomPhotoUrl: data['secure_url'].toString());
    } catch (error) { if (mounted) _notice('Could not update Room DP: $error'); }
  }

  Widget _roomPhotoGrid() => Container(width: 116, height: 116, padding: const EdgeInsets.all(4),
    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFD166), boxShadow: [BoxShadow(color: Color(0x5535C9E8), blurRadius: 12)]),
    child: ClipOval(child: _roomPhoto.isNotEmpty
      ? Image.network(_roomPhoto, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF24445B), child: Icon(Icons.home_rounded, color: Colors.white70, size: 42)))
      : const ColoredBox(color: Color(0xFF24445B), child: Icon(Icons.home_rounded, color: Colors.white70, size: 42))));

  Widget _summaryCell(String title, String value) => Expanded(child: Container(constraints: const BoxConstraints(minHeight: 76), padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
    decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF132E43), Color(0xFF174A70)]), borderRadius: BorderRadius.circular(5)),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF91B6CE), fontSize: 13, fontWeight: FontWeight.w900)), const SizedBox(height: 10), Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900))])));

  Future<void> _refreshCrew() async {
    try {
      final result = await FriendApi.getRoomDetails(widget.roomId);
      final room = result['room'];
      if (room is Map && room['crew'] is List && mounted) {
        setState(() => _crew = (room['crew'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList());
      }
    } catch (_) {}
  }

  Future<void> _handleCrewAction(Map<String, dynamic> member, String action) async {
    final uid = (member['user_uid'] ?? '').toString();
    if (uid.isEmpty) { _notice('Member information is unavailable.'); return; }
    if (action == 'set_deputy' || action == 'set_incharge') {
      final role = action == 'set_deputy' ? 'deputy' : 'incharge';
      final selected = await Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => _CrewRoleSelectionPage(members: _crew, role: role)));
      if (selected == null || !mounted) return;
      try {
        await FriendApi.setRoomCrewRole(roomId: widget.roomId, userUid: selected['user_uid'].toString(), role: role);
        await _refreshCrew();
        if (mounted) _notice(role == 'deputy' ? 'Deputy assigned.' : 'Incharge assigned.');
      } catch (error) { if (mounted) _notice(error.toString()); }
    } else if (action == 'remove_deputy' || action == 'remove_incharge') {
      final role = action == 'remove_deputy' ? 'deputy' : 'incharge';
      final confirm = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => _CrewRoleRemovalPage(member: member, role: role)));
      if (confirm != true || !mounted) return;
      try {
        await FriendApi.removeRoomCrewRole(roomId: widget.roomId, userUid: uid, role: role);
        await _refreshCrew();
        if (mounted) _notice(role == 'deputy' ? 'Deputy role removed.' : 'Incharge role removed.');
      } catch (error) { if (mounted) _notice(error.toString()); }
    } else if (action == 'remove_crew') {
      final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF101B50), title: const Text('Remove Crew', style: TextStyle(color: Colors.white)),
        content: Text('Remove ${(member['name'] ?? 'this member')} from Crew? They can join again later.', style: const TextStyle(color: Colors.white70)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove'))],
      ));
      if (confirm != true || !mounted) return;
      try {
        await FriendApi.removeRoomCrewMember(roomId: widget.roomId, userUid: uid);
        await _refreshCrew();
        if (mounted) _notice('Crew membership removed. This user can join again.');
      } catch (error) { if (mounted) _notice(error.toString()); }
    }
  }

  Widget _roleBadge(String role) {
    final deputy = role == 'deputy';
    final colors = deputy
      ? const [Color(0xFF390016), Color(0xFFB0003A), Color(0xFF4A001B)]
      : const [Color(0xFF06133D), Color(0xFF0756A8), Color(0xFF06133D)];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors), borderRadius: BorderRadius.circular(8), border: Border.all(color: deputy ? const Color(0xFFFF8AAE) : const Color(0xFF75D5FF), width: 1.2), boxShadow: [BoxShadow(color: deputy ? const Color(0xCCFF174F) : const Color(0xCC168CFF), blurRadius: 10, spreadRadius: 1), const BoxShadow(color: Color(0xAA000000), blurRadius: 3, offset: Offset(1, 2))]),
      child: Text(deputy ? 'DEPUTY' : 'INCHARGE', style: const TextStyle(color: Colors.white, fontSize: 10, letterSpacing: .8, fontWeight: FontWeight.w900)),
    );
  }

  Widget _crewContent() {
    if (_crew.isEmpty) return const Center(child: Text('No crew members yet.', style: TextStyle(color: Colors.white70)));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 18),
      itemCount: _crew.length,
      itemBuilder: (context, index) {
        final member = _crew[index];
        final isLeader = member['is_owner'] == true || member['is_owner'] == 1;
        final isDeputy = member['is_deputy'] == 'deputy';
        final isIncharge = member['is_incharge'] == 'incharge';
        final name = (member['name'] ?? 'Player').toString();
        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(color: const Color(0xCC111653), border: Border.all(color: isLeader ? const Color(0xFF8D63D8) : const Color(0xFF384DCC)), borderRadius: BorderRadius.circular(13), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 7, offset: Offset(0, 3))]),
          child: Row(children: [
            Expanded(child: InkWell(
              onTap: widget.onMemberTap == null ? null : () => widget.onMemberTap!(member),
              borderRadius: BorderRadius.circular(13),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10), child: Row(children: [
                _MemberAvatar(member: member, radius: 24), const SizedBox(width: 11),
                Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900))),
                if (isLeader) Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF090711), Color(0xFF3A155B), Color(0xFF160D25)]), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFB78AE8), width: 1), boxShadow: const [BoxShadow(color: Color(0x887D42B9), blurRadius: 8), BoxShadow(color: Color(0xAA000000), blurRadius: 3, offset: Offset(1, 2))]), child: const Text('LEADER', style: TextStyle(color: Colors.white, fontSize: 10, letterSpacing: .8, fontWeight: FontWeight.w900))),
                if (!isLeader && isDeputy) _roleBadge('deputy'),
                if (!isLeader && isIncharge) _roleBadge('incharge'),
              ])),
            )),
            if (widget.isOwner && !isLeader)
              PopupMenuButton<String>(
                tooltip: 'Crew options', icon: const Icon(Icons.more_horiz_rounded, color: Colors.white70, size: 25), color: const Color(0xFF17234F),
                onSelected: (value) => _handleCrewAction(member, value),
                itemBuilder: (_) => [
                  PopupMenuItem(value: isDeputy ? 'remove_deputy' : 'set_deputy', child: Text(isDeputy ? 'Remove dupty' : 'Set dupty', style: const TextStyle(color: Colors.white))),
                  PopupMenuItem(value: isIncharge ? 'remove_incharge' : 'set_incharge', child: Text(isIncharge ? 'Remove incharge' : 'Set incharge', style: const TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'remove_crew', child: Text('Remove crew', style: TextStyle(color: Colors.white))),
                ],
              ),
          ]),
        );
      },
    );
  }

  Widget _aboutContent() {
    final ownerPublicId = (widget.room['owner_public_id'] ?? '').toString();
    final crewCount = _crew.length;
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 18),
      children: [
      _panel(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ownerPublicId.isEmpty
                            ? const Text('Public ID unavailable', style: TextStyle(color: Color(0xFF91B6CE), fontSize: 14, fontWeight: FontWeight.w900))
                            : _roomPublicIdLabel(ownerPublicId, fontSize: 14, normalColor: const Color(0xFF91B6CE)),
                      ),
                      IconButton(
                        tooltip: 'Copy Public ID',
                        onPressed: ownerPublicId.isEmpty
                            ? null
                            : () {
                                Clipboard.setData(ClipboardData(text: ownerPublicId));
                                _notice('Public ID copied');
                              },
                        icon: const Icon(Icons.copy_rounded, color: Color(0xFF35A9F5), size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _roomPhotoGrid(),
                        if (widget.isOwner)
                          Positioned(
                            right: -7,
                            bottom: -7,
                            child: Material(
                              color: const Color(0xFF35A9F5),
                              shape: const CircleBorder(),
                              child: IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                                padding: EdgeInsets.zero,
                                onPressed: _saving ? null : _pickRoomPhoto,
                                icon: const Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(width: 1, height: 145, color: const Color(0xFF24485D)),
            const SizedBox(width: 12),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _roomName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (widget.isOwner)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                          onPressed: _saving
                              ? null
                              : () => _editText(
                                    title: 'Room Name',
                                    initial: _roomName,
                                    maxLength: 30,
                                    onSave: (value) => _saveRoomSettings(roomName: value),
                                  ),
                          icon: const Icon(Icons.edit_rounded, color: Color(0xFF35A9F5), size: 17),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: widget.isOwner && !_saving ? _chooseLanguages : null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF287EB9),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _selectedLanguages.isEmpty ? 'No language selected' : _selectedLanguages.join(' • '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12),
                            ),
                          ),
                          if (widget.isOwner)
                            const Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      _panel(child: Row(children: [const Expanded(child: Text('Room Level', style: TextStyle(color: Color(0xFF91B6CE), fontSize: 17, fontWeight: FontWeight.w900))), const SizedBox(width: 12), Expanded(flex: 2, child: Column(children: [const Text('Level —', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 12)), const SizedBox(height: 7), ClipRRect(borderRadius: BorderRadius.circular(10), child: const LinearProgressIndicator(value: 0, minHeight: 12, backgroundColor: Color(0xFF071A27), valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF45D64B))))]))])),
      _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [const Expanded(child: Text('Description', style: TextStyle(color: Color(0xFF91B6CE), fontSize: 17, fontWeight: FontWeight.w900))), if (widget.isOwner) IconButton(onPressed: () => _editText(title: 'Description', initial: _description, maxLength: 300, onSave: _saveDescription), icon: const Icon(Icons.edit_rounded, color: Color(0xFF35A9F5), size: 18))]), const SizedBox(height: 8), Text(_description.isEmpty ? 'No description yet.' : _description, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45, fontWeight: FontWeight.w600))])),
      _panel(child: Row(children: [
        Expanded(child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF132E43), Color(0xFF174A70)]), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFF2B739B))),
          child: Row(children: [
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('TOTAL', style: TextStyle(color: Color(0xFF91B6CE), fontSize: 11, fontWeight: FontWeight.w900)),
              Text('$crewCount', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              _MemberAvatar(member: _crew.firstWhere((m) => m['is_owner'] == true || m['is_owner'] == 1, orElse: () => <String, dynamic>{}), radius: 22),
              const SizedBox(height: 2),
              const Text('Crew', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
            ])),
            if (widget.isOwner) IconButton(tooltip: 'Crew settings', onPressed: () => setState(() => _selectedTab = 1), icon: const Icon(Icons.settings_rounded, color: Color(0xFFFFD166), size: 25)),
          ]),
        )),
        const SizedBox(width: 8),
        Expanded(child: Container(
          constraints: const BoxConstraints(minHeight: 82), alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF132E43), Color(0xFF174A70)]), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFF2B739B))),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('Club', style: TextStyle(color: Color(0xFF91B6CE), fontSize: 13, fontWeight: FontWeight.w900)),
            const SizedBox(height: 7),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFE6A3), Color(0xFFFFD166), Color(0xFFB8862B)]), borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFFFF1C2))), child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text(_clubName.isEmpty ? '—' : _clubName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 13, fontWeight: FontWeight.w900))), if (widget.isOwner) GestureDetector(onTap: _saving ? null : () => _editText(title: 'Club Name (30-day cooldown)', initial: _clubName, maxLength: 6, onSave: (value) => _saveRoomSettings(clubName: value)), child: const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.edit_rounded, color: Color(0xFF8A3B12), size: 15))) ])),
          ]),
        )),
      ])),
    ]);
  }

  Widget _emptyTab(String message) => Center(child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w700)));

  @override
  Widget build(BuildContext context) {
    const tabs = ['About', 'Crew', 'Moments'];
    return Scaffold(backgroundColor: const Color(0xFF0B1B22), body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(5, 5, 5, 7), child: Row(children: [IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF35A9F5), size: 25)), const Text('Room', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900))])),
      Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 10), child: Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(color: const Color(0xFF102638), border: Border.all(color: const Color(0xFF164D69)), borderRadius: BorderRadius.circular(8)), child: Row(children: List.generate(tabs.length, (index) { final selected = _selectedTab == index; return Expanded(child: InkWell(onTap: () => setState(() => _selectedTab = index), borderRadius: BorderRadius.circular(6), child: AnimatedContainer(duration: const Duration(milliseconds: 150), height: 43, alignment: Alignment.center, decoration: BoxDecoration(color: selected ? const Color(0xFF174E70) : Colors.transparent, borderRadius: BorderRadius.circular(6)), child: Text(tabs[index], style: TextStyle(color: selected ? Colors.white : const Color(0xFF398CC4), fontSize: 14, fontWeight: FontWeight.w900))))); })))),
      Expanded(child: IndexedStack(index: _selectedTab, children: [_aboutContent(), _crewContent(), _emptyTab('Room moments will appear here.')]))
    ])));
  }
}

class _CrewRoleSelectionPage extends StatefulWidget {
  final List<Map<String, dynamic>> members;
  final String role;
  const _CrewRoleSelectionPage({required this.members, required this.role});
  @override
  State<_CrewRoleSelectionPage> createState() => _CrewRoleSelectionPageState();
}

class _CrewRoleSelectionPageState extends State<_CrewRoleSelectionPage> {
  String? _selectedUid;
  @override
  Widget build(BuildContext context) {
    final deputy = widget.role == 'deputy';
    final candidates = widget.members.where((m) => m['is_owner'] != true && m['is_owner'] != 1).toList();
    final glow = deputy ? const Color(0xFFFF245F) : const Color(0xFF168CFF);
    return Scaffold(backgroundColor: const Color(0xFF050A35), appBar: AppBar(backgroundColor: const Color(0xFF080F42), foregroundColor: Colors.white, title: Text(deputy ? 'Set Dupty' : 'Set Incharge', style: const TextStyle(fontWeight: FontWeight.w900))),
      body: Column(children: [
        const SizedBox(height: 20),
        Container(width: 150, height: 120, decoration: BoxDecoration(gradient: LinearGradient(colors: deputy ? const [Color(0xFF3A0017), Color(0xFFB0003A), Color(0xFF4A001B)] : const [Color(0xFF06133D), Color(0xFF0756A8), Color(0xFF06133D)]), borderRadius: BorderRadius.circular(22), border: Border.all(color: glow, width: 2), boxShadow: [BoxShadow(color: glow.withOpacity(.65), blurRadius: 24, spreadRadius: 3)]), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.workspace_premium_rounded, color: Colors.amber.shade200, size: 54), Text(deputy ? 'DEPUTY' : 'INCHARGE', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.4))])),
        const SizedBox(height: 16), Text(deputy ? 'Select a Crew Member to make them Deputy' : 'Select a Crew Member to make them Incharge', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        Expanded(child: candidates.isEmpty ? const Center(child: Text('No Crew members available.', style: TextStyle(color: Colors.white70))) : ListView.builder(padding: const EdgeInsets.all(14), itemCount: candidates.length, itemBuilder: (_, i) { final m = candidates[i]; final uid = (m['user_uid'] ?? '').toString(); final selected = _selectedUid == uid; return Container(margin: const EdgeInsets.only(bottom: 9), decoration: BoxDecoration(color: const Color(0xCC10184D), borderRadius: BorderRadius.circular(13), border: Border.all(color: selected ? glow : const Color(0xFF5367B8), width: selected ? 2 : 1)), child: ListTile(onTap: () => setState(() => _selectedUid = uid), leading: _MemberAvatar(member: m, radius: 23), title: Text((m['name'] ?? 'Player').toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)), trailing: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? glow : Colors.white70))); })),
        Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 22), child: SizedBox(width: double.infinity, height: 52, child: ElevatedButton(onPressed: _selectedUid == null ? null : () { final chosen = candidates.firstWhere((m) => (m['user_uid'] ?? '').toString() == _selectedUid); Navigator.pop(context, chosen); }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD166), foregroundColor: const Color(0xFF291500), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))), child: Text(deputy ? 'Set Dupty' : 'Set Incharge', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))))),
      ]));
  }
}

class _CrewRoleRemovalPage extends StatelessWidget {
  final Map<String, dynamic> member;
  final String role;
  const _CrewRoleRemovalPage({required this.member, required this.role});
  @override
  Widget build(BuildContext context) {
    final deputy = role == 'deputy';
    final glow = deputy ? const Color(0xFFFF245F) : const Color(0xFF168CFF);
    return Scaffold(backgroundColor: const Color(0xFF050A35), appBar: AppBar(backgroundColor: const Color(0xFF080F42), foregroundColor: Colors.white, title: Text(deputy ? 'Remove Deputy' : 'Remove Incharge')),
      body: Padding(padding: const EdgeInsets.all(22), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 160, height: 145, decoration: BoxDecoration(gradient: LinearGradient(colors: deputy ? const [Color(0xFF3A0017), Color(0xFFB0003A), Color(0xFF4A001B)] : const [Color(0xFF06133D), Color(0xFF0756A8), Color(0xFF06133D)]), borderRadius: BorderRadius.circular(24), border: Border.all(color: glow, width: 2), boxShadow: [BoxShadow(color: glow.withOpacity(.7), blurRadius: 26, spreadRadius: 3)]), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.workspace_premium_rounded, color: Colors.amber.shade200, size: 62), Text(deputy ? 'DEPUTY' : 'INCHARGE', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))])),
        const SizedBox(height: 22), Text('Remove this member from ${deputy ? 'Deputy' : 'Incharge'} role?', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20), Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xCC10184D), borderRadius: BorderRadius.circular(14), border: Border.all(color: glow)), child: Row(children: [_MemberAvatar(member: member, radius: 23), const SizedBox(width: 12), Expanded(child: Text((member['name'] ?? 'Player').toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)))])),
        const SizedBox(height: 24), Row(children: [Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel'))), const SizedBox(width: 12), Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFD166), foregroundColor: Colors.black), child: const Text('Remove', style: TextStyle(fontWeight: FontWeight.w900))))]),
      ])));
  }
}

class _HeaderAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool flipHorizontal;
  const _HeaderAction({required this.icon, required this.onTap, this.flipHorizontal = false});
  @override
  Widget build(BuildContext context) => IconButton(onPressed: onTap, padding: const EdgeInsets.symmetric(horizontal: 3), constraints: const BoxConstraints(minWidth: 38, minHeight: 44), icon: Transform.flip(flipX: flipHorizontal, child: Icon(icon, color: Colors.white, size: 25)));
}

class _RoomStarPainter extends CustomPainter {
  const _RoomStarPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF03072D), Color(0xFF10106A), Color(0xFF241A83)]).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);
    final star = Paint()..color = const Color(0xFFB8D7FF);
    for (int i = 0; i < 180; i++) {
      final x = ((i * 73) % 997) / 997 * size.width;
      final y = ((i * 137) % 991) / 991 * size.height;
      final radius = i % 13 == 0 ? 1.5 : (i % 4 == 0 ? 1.0 : .55);
      canvas.drawCircle(Offset(x, y), radius, star..color = Color.lerp(const Color(0xFF527DFF), Colors.white, (i % 9) / 9)!);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RoomMembersPage extends StatelessWidget {
  final List<Map<String, dynamic>> members;
  final ValueChanged<Map<String, dynamic>>? onMemberTap;
  const _RoomMembersPage({required this.members, this.onMemberTap});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF080D48),
    appBar: AppBar(backgroundColor: const Color(0xFF080D48), foregroundColor: Colors.white, title: const Text('In Room Now')),
    body: ListView.builder(
      itemCount: members.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final member = members[index];
        final isLeader = member['is_owner'] == true || member['is_owner'] == 1;
        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(color: const Color(0xCC111653), border: Border.all(color: const Color(0xFF384DCC)), borderRadius: BorderRadius.circular(15)),
          child: Row(children: [
            Expanded(child: InkWell(
              onTap: onMemberTap == null ? null : () => onMemberTap!(member),
              borderRadius: BorderRadius.circular(15),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Row(children: [
                  _MemberAvatar(member: member, radius: 23),
                  const SizedBox(width: 11),
                  Expanded(child: Text((member['name'] ?? 'Player').toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                  if (isLeader) Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF090711), Color(0xFF3A155B), Color(0xFF160D25)]),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFB78AE8)),
                    ),
                    child: const Text('LEADER', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                ]),
              ),
            )),

          ]),
        );
      },
    ),
  );
}

class _MemberAvatar extends StatelessWidget {
  final Map<String, dynamic> member;
  final double radius;
  const _MemberAvatar({required this.member, required this.radius});
  @override
  Widget build(BuildContext context) {
    final photo = (member['photo_url'] ?? '').toString();
    return CircleAvatar(radius: radius, backgroundColor: const Color(0xFF293A92), backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null, child: photo.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 20) : null);
  }
}

class _RoomComposer extends StatelessWidget {
  final ValueChanged<String> onAction;
  const _RoomComposer({required this.onAction});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    decoration: const BoxDecoration(color: Color(0xFF080B3E), border: Border(top: BorderSide(color: Color(0xFF2639B8)))),
    child: SafeArea(top: false, child: Row(children: [
      Expanded(child: Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 15), decoration: BoxDecoration(color: const Color(0xCC10165C), border: Border.all(color: const Color(0xFF168BFF), width: 1.2), borderRadius: BorderRadius.circular(28)), alignment: Alignment.centerLeft, child: const Text('Message...', style: TextStyle(color: Colors.white70, fontSize: 14)))),
      _ComposerIcon(icon: Icons.emoji_emotions_rounded, color: Colors.white, label: 'Emoji', onTap: onAction),
      _ComposerIcon(icon: Icons.card_giftcard_rounded, color: Colors.white, label: 'Gift', onTap: onAction),
      _ComposerIcon(icon: Icons.music_note_rounded, color: Colors.white, label: 'Music', onTap: onAction),
      _ComposerIcon(icon: Icons.more_horiz_rounded, color: Colors.white, label: 'More', onTap: onAction),
    ])),
  );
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


class RoomDpCropEditorPage extends StatefulWidget {
  const RoomDpCropEditorPage({super.key, required this.imageFile});

  final File imageFile;

  @override
  State<RoomDpCropEditorPage> createState() => _RoomDpCropEditorPageState();
}

class _RoomDpCropEditorPageState extends State<RoomDpCropEditorPage> {
  final TransformationController _transformController =
      TransformationController();

  late final Future<Size> _imageSizeFuture = _readImageSize();

  ui.Image? _decodedImage;

  Rect? _cropRect;
  Size _boxSize = Size.zero;
  bool _saving = false;

  Future<Size> _readImageSize() async {
    final bytes = await widget.imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);

    try {
      final frame = await codec.getNextFrame();

      // Keep the decoded image for both preview and final cropping.
      _decodedImage = frame.image;

      return Size(
        frame.image.width.toDouble(),
        frame.image.height.toDouble(),
      );
    } finally {
      codec.dispose();
    }
  }

  @override
  void dispose() {
    _transformController.dispose();
    _decodedImage?.dispose();
    super.dispose();
  }

  void _moveCrop(String edge, Offset delta) {
    if (_cropRect == null) return;

    const minSide = 48.0;

    final r = _cropRect!;
    var left = r.left;
    var top = r.top;
    var right = r.right;
    var bottom = r.bottom;

    if (edge == 'l') {
      left = (left + delta.dx).clamp(0.0, right - minSide);
    } else if (edge == 'r') {
      right = (right + delta.dx).clamp(left + minSide, _boxSize.width);
    } else if (edge == 't') {
      top = (top + delta.dy).clamp(0.0, bottom - minSide);
    } else if (edge == 'b') {
      bottom = (bottom + delta.dy).clamp(top + minSide, _boxSize.height);
    }

    setState(() {
      _cropRect = Rect.fromLTRB(left, top, right, bottom);
    });
  }

  Future<void> _saveCrop() async {
    if (_saving || _cropRect == null || _decodedImage == null) return;

    setState(() => _saving = true);

    ui.Image? croppedImage;

    try {
      final image = _decodedImage!;
      final rect = _cropRect!;

      // Convert the crop rectangle from screen coordinates
      // back into the original image coordinates.
      final sceneTopLeft = _transformController.toScene(
        Offset(rect.left, rect.top),
      );

      final sceneBottomRight = _transformController.toScene(
        Offset(rect.right, rect.bottom),
      );

      final scaleX = image.width / _boxSize.width;
      final scaleY = image.height / _boxSize.height;

      final imageBounds = Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      );

      final requestedSource = Rect.fromLTRB(
        sceneTopLeft.dx * scaleX,
        sceneTopLeft.dy * scaleY,
        sceneBottomRight.dx * scaleX,
        sceneBottomRight.dy * scaleY,
      );

      final source = requestedSource.intersect(imageBounds);

      if (source.width < 1 || source.height < 1) {
        throw Exception('Invalid crop area. Please adjust the photo again.');
      }

      final outputWidth = source.width.ceil();
      final outputHeight = source.height.ceil();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      canvas.drawImageRect(
        image,
        source,
        Rect.fromLTWH(
          0,
          0,
          outputWidth.toDouble(),
          outputHeight.toDouble(),
        ),
        Paint()..filterQuality = FilterQuality.high,
      );

      final picture = recorder.endRecording();

      try {
        croppedImage = await picture.toImage(
          outputWidth,
          outputHeight,
        );
      } finally {
        picture.dispose();
      }

      final data = await croppedImage.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (data == null) {
        throw Exception('Could not save Room DP.');
      }

      final output = File(
        '${Directory.systemTemp.path}/hapi_room_dp_${DateTime.now().microsecondsSinceEpoch}.png',
      );

      await output.writeAsBytes(
        data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        ),
        flush: true,
      );

      if (!mounted) return;

      Navigator.of(context).pop(output);
    } catch (error) {
      if (!mounted) return;

      setState(() => _saving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      croppedImage?.dispose();
    }
  }

  Widget _cropHandle(String edge, Rect rect) {
    final horizontal = edge == 't' || edge == 'b';
    final vertical = edge == 'l' || edge == 'r';

    final position = switch (edge) {
      't' => Offset(rect.center.dx, rect.top),
      'b' => Offset(rect.center.dx, rect.bottom),
      'l' => Offset(rect.left, rect.center.dy),
      _ => Offset(rect.right, rect.center.dy),
    };

    return Positioned(
      left: position.dx - (horizontal ? 26 : 12),
      top: position.dy - (vertical ? 26 : 12),
      width: horizontal ? 52 : 24,
      height: vertical ? 52 : 24,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) {
          _moveCrop(edge, details.delta);
        },
        child: Center(
          child: Container(
            width: horizontal ? 42 : 7,
            height: vertical ? 42 : 7,
            decoration: BoxDecoration(
              color: _roomAqua,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.white,
                width: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF05070D),
      appBar: AppBar(
        backgroundColor: _roomNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'Adjust Room Picture',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: FutureBuilder<Size>(
                future: _imageSizeFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(
                      child: Text(
                        'Could not load photo.',
                        style: TextStyle(color: Colors.white),
                      ),
                    );
                  }

                  if (!snapshot.hasData || _decodedImage == null) {
                    return const Center(
                      child: CircularProgressIndicator(color: _roomAqua),
                    );
                  }

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final source = snapshot.data!;
                      final aspect = source.width / source.height;

                      final maxWidth = constraints.maxWidth - 36;
                      final maxHeight = constraints.maxHeight - 36;

                      var width = maxWidth;
                      var height = width / aspect;

                      if (height > maxHeight) {
                        height = maxHeight;
                        width = height * aspect;
                      }

                      _boxSize = Size(width, height);

                      _cropRect ??= Rect.fromLTWH(
                        0,
                        0,
                        width,
                        height,
                      );

                      final crop = _cropRect!;

                      return Center(
                        child: SizedBox(
                          width: width,
                          height: height,
                          child: Stack(
                            children: [
                              ClipRect(
                                child: SizedBox.expand(
                                  child: ColoredBox(
                                    color: const Color(0xFF111827),
                                    child: InteractiveViewer(
                                      transformationController:
                                          _transformController,
                                      minScale: 1,
                                      maxScale: 2,
                                      panEnabled: true,
                                      scaleEnabled: true,
                                      boundaryMargin:
                                          const EdgeInsets.all(120),
                                      child: SizedBox.expand(
                                        child: RawImage(
                                          image: _decodedImage,
                                          fit: BoxFit.fill,
                                          filterQuality:
                                              FilterQuality.high,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              IgnorePointer(
                                child: CustomPaint(
                                  size: Size(width, height),
                                  painter: _RoomCropShadePainter(crop),
                                ),
                              ),

                              Positioned.fromRect(
                                rect: crop,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: _roomAqua,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              _cropHandle('t', crop),
                              _cropHandle('b', crop),
                              _cropHandle('l', crop),
                              _cropHandle('r', crop),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: _roomAqua),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _saveCrop,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _roomAqua,
                        foregroundColor: const Color(0xFF05070D),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                          : const Text(
                              'Save DP',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


                      

class _RoomCropShadePainter extends CustomPainter {
  const _RoomCropShadePainter(this.crop);

  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Paint()
      ..color = Colors.black.withValues(alpha: 0.58);

    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(crop);

    canvas.drawPath(path, shade);
  }

  @override
  bool shouldRepaint(covariant _RoomCropShadePainter oldDelegate) {
    return oldDelegate.crop != crop;
  }
}
   

