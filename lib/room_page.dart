import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'room_music_service.dart';
import 'room_local_music_page.dart';
import 'package:video_player/video_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:http/http.dart' as http;
import 'package:zego_express_engine/zego_express_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'friend_api.dart';
import 'room_notifications.dart';


const Color _roomBlue = Color(0xFF075B9F);
const Color _roomNavy = Color(0xFF064A96);
const Color _roomInk = Color(0xFF173653);
const Color _roomAqua = Color(0xFF20B9D2);

bool _isGoldenRoomId(String id) => id == '111123' || id == '111124';

// Preserve the last successful All Room response across temporary empty refreshes.
List<Map<String, dynamic>> _cachedAllRooms = <Map<String, dynamic>>[];
OverlayEntry? _activeKeptRoomOverlay;

void _removeKeptRoomOverlay() {
  final entry = _activeKeptRoomOverlay;
  _activeKeptRoomOverlay = null;
  if (entry != null && entry.mounted) entry.remove();
}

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
  Timer? _roomsRefreshTimer;
  Map<String, dynamic>? _myCreatedRoom;
  Map<String, dynamic>? _myProfile;

  @override
  void initState() {
    super.initState();
    _loadRooms();
    _loadMyRoomCard();
    _roomsRefreshTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && _selectedTab == 0 && !_showSearch) unawaited(_loadRooms());
    });
  }

  @override
  void dispose() {
    _roomsRefreshTimer?.cancel();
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
      final fetched = raw is List
          ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      // A transient empty response must not blank a previously populated All Room tab.
      if (requestedTab == 'all' && fetched.isEmpty && _cachedAllRooms.isNotEmpty) {
        setState(() { _errorMessage = null; _rooms = List<Map<String, dynamic>>.from(_cachedAllRooms); });
        return;
      }
      if (requestedTab == 'all' && fetched.isNotEmpty) {
        _cachedAllRooms = List<Map<String, dynamic>>.from(fetched);
      }
      setState(() {
        _errorMessage = null;
        _rooms = fetched;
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
    _removeKeptRoomOverlay();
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

const bool _zegoAudioEnabled = true; // Temporary crash isolation
bool _zegoEngineReady = false;
String _zegoSessionRoomId = '';
String _zegoSessionUserId = '';
String _zegoSessionStreamId = '';
bool _zegoSessionLoggedIn = false;
bool _zegoSessionPublishing = false;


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
  bool _keepPresenceOnDispose = false;
  Timer? _presenceTimer;
  Timer? _chatTimer;
  Timer? _joinBannerTimer;
  final List<Map<String, dynamic>> _joinBannerQueue = <Map<String, dynamic>>[];
  Map<String, dynamic>? _activeJoinedVisitor;
  bool _refreshingPresence = false;
  final Set<String> _knownVisitorUids = <String>{};
  final _descriptionController = TextEditingController();
  final _chatController = TextEditingController();
  final _chatFocus = FocusNode();
  final List<Map<String, dynamic>> _chatMessages = [];
  final ScrollController _roomContentScroll = ScrollController();

  void _scrollRoomToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_roomContentScroll.hasClients) return;
      _roomContentScroll.animateTo(_roomContentScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }
  Map<String, dynamic>? _replyTo;
  bool _loadingChat = false;
  WebSocket? _liveSocket;
  StreamSubscription<dynamic>? _liveSubscription;
  Timer? _liveReconnectTimer;
  bool _liveConnecting = false;
  int _micActionVersion = 0;
  // Prevent overlapping Take/Leave/Mute requests from rapid repeated taps.
  bool _micActionInProgress = false;
  // ZEGO live audio
bool _zegoConnecting = false;
bool _zegoSyncing = false;
bool _zegoLoggedIn = false;
bool _zegoPublishing = false;
String _zegoUserId = '';
String _zegoStreamId = '';
String _zegoToken = '';
bool _zegoMuted = false;
bool _localSpeaking = false;
final Set<String> _speakingUids = <String>{};

bool _seatIsMuted(Map<String, dynamic> seat) {
  final value = seat['is_muted'];
  return value == true || value == 1 || value.toString() == '1';
}

bool _isSpeakingSeat(String uid) =>
    uid.isNotEmpty && (_localSpeaking && uid == (FirebaseAuth.instance.currentUser?.uid ?? '') || _speakingUids.contains(uid));

void _bindZegoSoundCallbacks() {
  ZegoExpressEngine.onCapturedSoundLevelUpdate = (level) {
    if (!mounted || _roomClosing) return;
    final shouldSpeak = !_zegoMuted && _zegoPublishing && level >= 12;
    final shouldStop = _zegoMuted || !_zegoPublishing || level <= 7;
    if ((shouldSpeak && !_localSpeaking) || (shouldStop && _localSpeaking)) {
      setState(() => _localSpeaking = shouldSpeak && !shouldStop);
    }
  };

  ZegoExpressEngine.onRemoteSoundLevelUpdate = (levels) {
    if (!mounted || _roomClosing) return;
    final next = Set<String>.from(_speakingUids);
    final seats = _micSeats;
    for (final entry in levels.entries) {
      for (final seat in seats) {
        final uid = (seat['user_uid'] ?? '').toString();
        final publicId = (seat['public_id'] ?? '').toString();
        final streamId = entry.key;
        final belongsToSeat = uid.isNotEmpty && publicId.isNotEmpty &&
            (streamId.contains('_${publicId}_') || streamId.endsWith('_$publicId'));
        if (!belongsToSeat) continue;
        if (_seatIsMuted(seat) || entry.value <= 7) {
          next.remove(uid);
        } else if (entry.value >= 12) {
          next.add(uid);
        }
      }
    }
    if (next.length != _speakingUids.length || !next.containsAll(_speakingUids)) {
      setState(() {
        _speakingUids
          ..clear()
          ..addAll(next);
      });
    }
  };
}

Future<Map<String, dynamic>> _fetchZegoRoomToken() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) {
    throw Exception('Please sign in again.');
  }

  final firebaseToken = await user.getIdToken();
  if (firebaseToken == null || firebaseToken.isEmpty) {
    throw Exception('Authentication token unavailable.');
  }

  final response = await http.post(
    Uri.https(
      'hapi-tash-api.hamzajarar67.workers.dev',
      '/zego/room-token',
    ),
    headers: {
      'Authorization': 'Bearer $firebaseToken',
      'Content-Type': 'application/json',
    },
    body: jsonEncode({'roomId': widget.roomId}),
  ).timeout(const Duration(seconds: 15));

  final decoded = jsonDecode(response.body);

  if (response.statusCode < 200 ||
      response.statusCode >= 300 ||
      decoded is! Map) {
    final message =
        decoded is Map ? decoded['error']?.toString() : null;
    throw Exception(message ?? 'ZEGO token request failed.');
  }

  return Map<String, dynamic>.from(decoded);
}

Future<void> _connectZegoAudio() async {
  // Temporary diagnostic: keep ZEGO completely disabled.
  if (!_zegoAudioEnabled) return;


  if (_zegoConnecting || _roomClosing || !mounted) return;
  _zegoConnecting = true;

  try {
    final data = await _fetchZegoRoomToken();
    if (_roomClosing || !mounted) return;
    final appId = (data['appId'] as num).toInt();
    _zegoUserId = (data['userId'] ?? '').toString();
    _zegoToken = (data['token'] ?? '').toString();
    _zegoMuted = data['isMuted'] == true || data['isMuted'] == 1;

    if (_zegoUserId.isEmpty || _zegoToken.isEmpty) {
      throw Exception('Invalid ZEGO token response.');
    }

    if (!_zegoEngineReady) {
      await ZegoExpressEngine.createEngineWithProfile(
        ZegoEngineProfile(appId, ZegoScenario.StandardChatroom),
      );
      _zegoEngineReady = true;
    }

    // TEMP diagnostic: test engine creation only; skip room login/audio.
    if (_zegoEngineReady) return;

    if (_roomClosing || !mounted) return;
    final engine = ZegoExpressEngine.instance;

    // Use the public ID in the stream name so remote sound levels can be
    // matched to the correct mic seat without exposing Firebase UIDs.
    var publicId = (_myProfile?['public_id'] ?? _myProfile?['publicId'] ?? '').toString();
    if (publicId.isEmpty) {
      try {
        final profileResult = await FriendApi.getMyProfile();
        if (profileResult['profile'] is Map) {
          _myProfile = Map<String, dynamic>.from(profileResult['profile'] as Map);
          publicId = (_myProfile?['public_id'] ?? _myProfile?['publicId'] ?? '').toString();
        }
      } catch (_) {}
    }
    if (_roomClosing || !mounted) return;
    final safePublicId = publicId.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
    final shortUserId = _zegoUserId.length > 12
        ? _zegoUserId.substring(0, 12)
        : _zegoUserId;
    _zegoStreamId = 'ht_${widget.roomId.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_')}_${safePublicId.isNotEmpty ? safePublicId : shortUserId}';

    ZegoExpressEngine.onRoomStreamUpdate =
        (roomID, updateType, streamList, extendedData) {
      if (roomID != widget.roomId || !mounted || _roomClosing) return;
      for (final stream in streamList) {
        if (updateType == ZegoUpdateType.Add) {
          unawaited(engine.startPlayingStream(stream.streamID));
        } else if (updateType == ZegoUpdateType.Delete) {
          unawaited(engine.stopPlayingStream(stream.streamID));
        }
      }
    };

    if (_zegoSessionLoggedIn && _zegoSessionRoomId == widget.roomId &&
        _zegoSessionUserId == _zegoUserId) {
      _zegoLoggedIn = true;
      _zegoPublishing = _zegoSessionPublishing;
      _zegoStreamId = _zegoSessionStreamId;
      _bindZegoSoundCallbacks();
      await engine.renewToken(widget.roomId, _zegoToken);
      await engine.startSoundLevelMonitor(config: ZegoSoundLevelConfig(100, false));
      await _applyZegoPublishState(data);
      return;
    }

    // A different room cannot reuse the previous room login.
    if (_zegoSessionLoggedIn && _zegoSessionRoomId.isNotEmpty) {
      try { await engine.stopSoundLevelMonitor(); } catch (_) {}
      try { if (_zegoSessionPublishing) await engine.stopPublishingStream(); } catch (_) {}
      try { await engine.logoutRoom(_zegoSessionRoomId); } catch (_) {}
      _zegoSessionLoggedIn = false;
      _zegoSessionPublishing = false;
    }

    _bindZegoSoundCallbacks();
    final loginResult = await engine.loginRoom(
      widget.roomId,
      ZegoUser.id(_zegoUserId),
      config: ZegoRoomConfig(0, true, _zegoToken),
    );
    if (loginResult.errorCode != 0) {
      throw Exception('ZEGO room login failed: ${loginResult.errorCode}');
    }

    _zegoLoggedIn = true;
    _zegoSessionRoomId = widget.roomId;
    _zegoSessionUserId = _zegoUserId;
    _zegoSessionStreamId = _zegoStreamId;
    _zegoSessionLoggedIn = true;
    if (_roomClosing || !mounted) return;

    await engine.startSoundLevelMonitor(config: ZegoSoundLevelConfig(100, false));
    await _applyZegoPublishState(data);
  } catch (error) {
    if (mounted && !_roomClosing) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Voice connection failed: ${error.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  } finally {
    _zegoConnecting = false;
  }
}

Future<void> _applyZegoPublishState(Map<String, dynamic> data) async {
  if (_roomClosing || !mounted) return;

  final engine = ZegoExpressEngine.instance;
  final canPublish =
      data['canPublish'] == true || data['canPublish'] == 1;
  final newMuted =
      data['isMuted'] == true || data['isMuted'] == 1;

  _zegoMuted = newMuted;

  if (_roomClosing || !mounted) return;

  if (canPublish && !_zegoPublishing) {
    final permission = await Permission.microphone.request();
    if (_roomClosing || !mounted) return;
    if (!permission.isGranted) {
      throw Exception('Microphone permission is required to take the mic.');
    }
    await engine.startPublishingStream(_zegoStreamId);
    _zegoPublishing = true;
    _zegoSessionPublishing = true;

    if (_roomClosing || !mounted) return;
  } else if (!canPublish && _zegoPublishing) {
    await engine.stopPublishingStream();

    if (_roomClosing || !mounted) return;

    _zegoPublishing = false;
  }

  if (_roomClosing || !mounted) return;

  if (_zegoPublishing) {
    await engine.mutePublishStreamAudio(_zegoMuted);
  }

  if (_roomClosing || !mounted) return;

  _zegoSessionPublishing = _zegoPublishing;
  _localSpeaking = false;

  setState(() {});
}

Future<void> _closeZegoAudio() async {
  // ZEGO is disabled for this diagnostic build.
  if (!_zegoAudioEnabled) return;

  if (_keepPresenceOnDispose) return;

  // Wait for both connection and microphone operations before cleanup.
  while (_zegoSyncing || _zegoConnecting) {
    await Future.delayed(const Duration(milliseconds: 50));
  }

  if (!_zegoSessionLoggedIn ||
      _zegoSessionRoomId != widget.roomId) {
    return;
  }

  final engine = ZegoExpressEngine.instance;

  try {
    await engine.stopSoundLevelMonitor();
  } catch (_) {}

  if (_zegoSessionPublishing) {
    try {
      await engine.stopPublishingStream();
    } catch (_) {}
  }

  try {
    await engine.logoutRoom(widget.roomId);
  } catch (_) {}

  ZegoExpressEngine.onCapturedSoundLevelUpdate = null;
  ZegoExpressEngine.onRemoteSoundLevelUpdate = null;
  ZegoExpressEngine.onRoomStreamUpdate = null;

  _zegoSessionRoomId = '';
  _zegoSessionUserId = '';
  _zegoSessionStreamId = '';
  _zegoSessionLoggedIn = false;
  _zegoSessionPublishing = false;

  _zegoLoggedIn = false;
  _zegoPublishing = false;
  _localSpeaking = false;
  _speakingUids.clear();
}

Future<void> _syncZegoMic() async {
  // Temporary diagnostic: no ZEGO connection or microphone operations.
  if (!_zegoAudioEnabled) return;

  if (_roomClosing || !mounted || _zegoSyncing) return;

  _zegoSyncing = true;

  try {
    if (_roomClosing || !mounted) return;

    if (!_zegoLoggedIn ||
        !_zegoSessionLoggedIn ||
        _zegoSessionRoomId != widget.roomId) {
      await _connectZegoAudio();
      return;
    }

    final data = await _fetchZegoRoomToken();

    if (_roomClosing || !mounted) return;

    final newToken = (data['token'] ?? '').toString();

    if (newToken.isEmpty) {
      throw Exception('New ZEGO token is missing.');
    }

    await ZegoExpressEngine.instance.renewToken(
      widget.roomId,
      newToken,
    );

    if (_roomClosing || !mounted) return;

    _zegoToken = newToken;

    await _applyZegoPublishState(data);
  } catch (error) {
    if (mounted && !_roomClosing) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Microphone audio error: $error')),
      );
    }
  } finally {
    _zegoSyncing = false;
  }
}


  

  @override
  void initState() {
    super.initState();
    if (widget.initialRoom != null) {
      _room = Map<String, dynamic>.from(widget.initialRoom!);
      _room!['members'] ??= <Map<String, dynamic>>[];
      final initialVisitors = (_room!['visitors'] as List? ?? const [])
          .whereType<Map>()
          .map((visitor) => _normalizeVisitor(Map<String, dynamic>.from(visitor)))
          .toList();
      _room!['visitors'] = initialVisitors;
      for (final visitor in initialVisitors) {
        final identity = _visitorIdentity(visitor);
        if (identity.isNotEmpty) _knownVisitorUids.add(identity);
      }
      _descriptionController.text = (_room?['description'] ?? '').toString();
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(_enterRoom());
    // Refresh active occupants frequently so new arrivals appear almost immediately.
    _presenceTimer = Timer.periodic(const Duration(seconds: 25), (_) => _heartbeatAndRefresh());
    _chatTimer = Timer.periodic(const Duration(seconds: 2), (_) => _loadRoomChat());
    _micInviteTimer = Timer.periodic(const Duration(seconds: 1), (_) => _pollMicInvites());
    unawaited(_loadRoomChat());
  }

@override
void didChangeAppLifecycleState(AppLifecycleState state) {
  if (state == AppLifecycleState.resumed) {
    unawaited(_heartbeatAndRefresh());
    unawaited(_connectRoomLive());
    // Do not initialize ZEGO on app resume without a mic action.
  }
}

  @override
  void dispose() {
    _roomClosing = true;
    WidgetsBinding.instance.removeObserver(this);
    _presenceTimer?.cancel();
    _chatTimer?.cancel();
    _micInviteTimer?.cancel();
    _joinBannerTimer?.cancel();
    unawaited(_closeRoomLive());
    _liveReconnectTimer?.cancel();
    if (!_keepPresenceOnDispose) {
      unawaited(_closeZegoAudio());
      unawaited(_exitRoomQuietly());
    }
    _descriptionController.dispose();
    _chatController.dispose();
    _chatFocus.dispose();
    _roomContentScroll.dispose();
    super.dispose();
  }

  Future<void> _enterRoom() async {
    try {
      // The enter endpoint already returns full room details. Use that response
      // directly instead of making a second serial details request.
      Map<String, dynamic> result;
      try {
        result = await _roomControlHttp(widget.roomId, 'enter', {}, path: '/rooms/enter');
      } on _RoomCodeRequired {
        if (!mounted || _roomClosing) return;
        final code = await _askRoomCode(context);
        if (code == null) {
          if (mounted) Navigator.of(context).pop();
          return;
        }
        result = await _roomControlHttp(widget.roomId, 'enter', {'code': code}, path: '/rooms/enter');
      }
      if (_roomClosing) {
        await _exitRoomQuietly();
        return;
      }
      final data = result['room'];
      if (mounted && data is Map) {
        _applyRoomSnapshot(Map<String, dynamic>.from(data), notifyNewVisitors: true);
        // A returning user must explicitly take a mic again in this room.
        // Clear any stale seat left by an earlier session before enabling controls.
        final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
        final hasExistingMicSeat = _micSeats.any((seat) =>
            (seat['user_uid'] ?? '').toString() == currentUid && seat['empty'] != true);
        if (hasExistingMicSeat) unawaited(_sendMicAction('leave'));
        unawaited(_connectRoomLive());
        unawaited(_loadRoomChat());
      }
    } on _RoomKicked {
      if (!_roomClosing && mounted) {
        await showDialog<void>(context: context, barrierDismissible: false, builder: (ctx) => AlertDialog(
          title: const Text('Room access'),
          content: const Text('You have been kicked from this room.\\nYou cannot enter until you are unblocked by an authorized moderator.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ));
        if (mounted && !_roomClosing) Navigator.of(context).pop();
      }
    } catch (_) {
      if (!_roomClosing && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room entry denied or unavailable.')));
        Navigator.of(context).pop();
      }
    }
    if (mounted && !_roomClosing) unawaited(_loadMyProfile());
  }

Future<void> _connectRoomLive() async {
  if (_roomClosing ||
      !mounted ||
      _liveConnecting ||
      _liveSocket?.readyState == WebSocket.open) {
    return;
  }

  _liveConnecting = true;
  _liveReconnectTimer?.cancel();

  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not signed in');

    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Authentication token unavailable');
    }

    final uri = Uri.https(
      'hapi-tash-api.hamzajarar67.workers.dev',
      '/rooms/live',
      {'roomId': widget.roomId},
    );

    final socket = await WebSocket.connect(
      uri.toString(),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 12));

    if (_roomClosing || !mounted) {
      await socket.close();
      return;
    }

    _liveSocket = socket;

    _liveSubscription = socket.listen(
      (dynamic raw) {
        try {
          final decoded = jsonDecode(raw.toString());
          if (decoded is! Map) return;

          final snapshot = decoded['snapshot'];
          if (snapshot is! Map) return;

          final currentRoom =
              Map<String, dynamic>.from(_room ?? {});

          final roomData = snapshot['room'];
          if (roomData is Map) {
            currentRoom.addAll(
              Map<String, dynamic>.from(roomData),
            );
          }

          final usersData = snapshot['users'];
          final visitors = usersData is List
              ? usersData
                  .whereType<Map>()
                  .map((user) => Map<String, dynamic>.from(user))
                  .toList()
              : <Map<String, dynamic>>[];

          currentRoom['visitors'] = visitors;
          currentRoom['online_count'] = snapshot['count'] is num
              ? (snapshot['count'] as num).toInt()
              : visitors.length;
          final micSeatsData = snapshot['mic_seats'];
          if (micSeatsData is List) {
            currentRoom['mic_seats'] = micSeatsData
                .whereType<Map>()
                .map((seat) => Map<String, dynamic>.from(seat))
                .toList();
          }

          if (mounted && !_roomClosing) {
            _applyRoomSnapshot(
              currentRoom,
              notifyNewVisitors: true,
            );
          }
        } catch (_) {}
      },
      onDone: _scheduleLiveReconnect,
      onError: (_) => _scheduleLiveReconnect(),
      cancelOnError: true,
    );
  } catch (_) {
    _scheduleLiveReconnect();
  } finally {
    _liveConnecting = false;
  }
}

void _scheduleLiveReconnect() {
  if (_roomClosing || !mounted) return;

  _liveSocket = null;
  _liveSubscription = null;
  _liveReconnectTimer?.cancel();

  _liveReconnectTimer = Timer(
    const Duration(seconds: 4),
    () {
      if (!_roomClosing && mounted) {
        unawaited(_connectRoomLive());
      }
    },
  );
}

Future<void> _closeRoomLive() async {
  _liveReconnectTimer?.cancel();

  await _liveSubscription?.cancel();
  _liveSubscription = null;

  final socket = _liveSocket;
  _liveSocket = null;

  try {
    await socket?.close();
  } catch (_) {}
}
  
  String _visitorIdentity(Map<String, dynamic> visitor) =>
      (visitor['user_uid'] ?? visitor['uid'] ?? visitor['firebase_uid'] ??
              visitor['public_id'] ?? visitor['publicId'] ?? visitor['name'] ?? '')
          .toString()
          .trim();

  Map<String, dynamic> _normalizeVisitor(Map<String, dynamic> visitor) {
    final normalized = Map<String, dynamic>.from(visitor);
    normalized['user_uid'] ??= normalized['uid'] ?? normalized['firebase_uid'] ?? '';
    normalized['name'] ??= normalized['display_name'] ?? normalized['user_name'] ?? normalized['username'] ?? 'A user';
    normalized['public_id'] ??= normalized['publicId'] ?? normalized['user_id'] ?? '';
    normalized['photo_url'] ??= normalized['photoUrl'] ?? normalized['avatar_url'] ?? normalized['sender_photo_url'] ?? '';
    return normalized;
  }

  void _applyRoomSnapshot(Map<String, dynamic> snapshot, {bool notifyNewVisitors = false}) {
    final visitors = (snapshot['visitors'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => _normalizeVisitor(Map<String, dynamic>.from(item)))
        .toList();
    snapshot['visitors'] = visitors;
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    bool hasMySeat(dynamic seats) => seats is List && seats.whereType<Map>().any(
        (s) => s['user_uid'] == myUid && s['empty'] != true && !_seatIsMuted(Map<String, dynamic>.from(s)));
    final micChanged = hasMySeat(_room?['mic_seats']) != hasMySeat(snapshot['mic_seats']);
    final currentVisitorIds = visitors
        .map(_visitorIdentity)
        .where((uid) => uid.isNotEmpty)
        .toSet();
    // If someone leaves and later returns, treat that as a fresh arrival.
    _knownVisitorUids.removeWhere((uid) => !currentVisitorIds.contains(uid));
    final newlyJoined = <Map<String, dynamic>>[];
    for (final visitor in visitors) {
      final visitorId = _visitorIdentity(visitor);
      if (visitorId.isEmpty) continue;
      if (notifyNewVisitors && _knownVisitorUids.add(visitorId)) {
        newlyJoined.add(visitor);
      } else {
        _knownVisitorUids.add(visitorId);
      }
    }
    if (!mounted || _roomClosing) return;
    setState(() {
      _room = snapshot;
      _descriptionController.text = (_room?['description'] ?? '').toString();
      final activeSeatUids = _micSeats
          .where((seat) => seat['empty'] != true && !_seatIsMuted(seat))
          .map((seat) => (seat['user_uid'] ?? '').toString())
          .where((uid) => uid.isNotEmpty)
          .toSet();
      _speakingUids.removeWhere((uid) => !activeSeatUids.contains(uid));
      if (!activeSeatUids.contains(FirebaseAuth.instance.currentUser?.uid ?? '')) {
        _localSpeaking = false;
      }
    });
    if (micChanged && _zegoAudioEnabled) unawaited(_syncZegoMic());
    // Warm every online avatar immediately so the DP row beside the count
    // does not wait for a later rebuild or a second refresh.
    for (final visitor in visitors) {
      final photo = (visitor['photo_url'] ?? '').toString();
      if (photo.isNotEmpty) {
        unawaited(precacheImage(NetworkImage(photo), context).catchError((_) {}));
      }
    }
    for (final visitor in newlyJoined) {
      _showMemberJoinedToast(visitor);
    }
  }

  void _showMemberJoinedToast(Map<String, dynamic> visitor) {
    if (!mounted) return;
    _joinBannerQueue.add(Map<String, dynamic>.from(visitor));
    if (_activeJoinedVisitor == null) _showNextJoinBanner();
  }

  Future<void> _showNextJoinBanner() async {
    if (!mounted) return;
    _joinBannerTimer?.cancel();
    if (_joinBannerQueue.isEmpty) {
      setState(() => _activeJoinedVisitor = null);
      return;
    }
    final next = _normalizeVisitor(_joinBannerQueue.removeAt(0));
    if (!mounted || _roomClosing) return;
    // Never wait for a remote DP request: the name and announcement must
    // appear immediately even on a slow or unavailable image connection.
    setState(() => _activeJoinedVisitor = next);
    // Keep the arrival visible long enough to read before moving to the next.
    _joinBannerTimer = Timer(
  Duration(
    milliseconds: next['entry'] == 'Royal Stallion'
        ? 12000
        : 4600,
  ),
  _showNextJoinBanner,
);
  }
  
  Future<void> _loadMyProfile() async {
    try {
      final profileResult = await FriendApi.getMyProfile();
      if (!mounted || profileResult['profile'] is! Map) return;
      setState(() => _myProfile = Map<String, dynamic>.from(profileResult['profile'] as Map));
    } catch (_) {}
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
      _applyRoomSnapshot(Map<String, dynamic>.from(data), notifyNewVisitors: true);
    } catch (_) {}
  }

  Future<void> _heartbeatAndRefresh() async {
  if (_roomClosing || !mounted || _refreshingPresence) return;

  _refreshingPresence = true;

  try {
    await _roomControlHttp(widget.roomId, 'heartbeat', {}, path: '/rooms/heartbeat');

    if (_liveSocket?.readyState != WebSocket.open) {
      await _refreshRoomPresence();
      unawaited(_connectRoomLive());
    }
  } on _RoomKicked {
    if (mounted && !_roomClosing) {
      await showDialog<void>(context: context, barrierDismissible: false, builder: (ctx) => AlertDialog(
        title: const Text('Room access'),
        content: const Text('You have been kicked from this room.\nYou cannot enter until the room leader or an authorized moderator un kicks you.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ));
      if (mounted && !_roomClosing) Navigator.of(context).pop();
    }
  } catch (_) {
    if (_liveSocket?.readyState != WebSocket.open) {
      await _refreshRoomPresence();
    }
  } finally {
    _refreshingPresence = false;
  }
}


  List<Map<String, dynamic>> get _micSeats {
    final raw = _room?['mic_seats'];
    final existing = raw is List
        ? raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
        : <Map<String, dynamic>>[];
    return List<Map<String, dynamic>>.generate(15, (index) {
      for (final seat in existing) {
        if (seat['seat_no'] == index + 1) return seat;
      }
      return <String, dynamic>{'seat_no': index + 1, 'empty': true};
    });
  }




  Timer? _micInviteTimer;
  bool _micInvitePolling = false;
  bool _micInviteDialogOpen = false;

  bool get _canInviteMic {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return false;
    final crew = _room?['crew'];
    if (crew is! List) return false;
    for (final item in crew.whereType<Map>()) {
      if (item['user_uid']?.toString() == uid) {
        final owner = item['is_owner'];
        return owner == true || owner == 1 ||
            ((_room?['my_permissions'] as List?) ?? const []).contains('invite_mic');
      }
    }
    return false;
  }

  Future<Map<String, dynamic>> _micInviteRequest(String operation,
      [Map<String, dynamic> extra = const {}]) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Please sign in again.');
    final token = await user.getIdToken();
    final response = await http.post(
      Uri.https('hapi-tash-api.hamzajarar67.workers.dev', '/rooms/mic/invites'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'roomId': widget.roomId, 'operation': operation, ...extra}),
    ).timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body);
    if (data is! Map) throw Exception('Invalid server response.');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data['error']?.toString() ?? 'Microphone invitation failed.');
    }
    return Map<String, dynamic>.from(data);
  }

  void _inviteNotice(String message) {
    if (!mounted || _roomClosing) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _chooseMicInvite(int seatNo) async {
    if (!_canInviteMic || !mounted || _roomClosing) return;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final visitors = _room?['visitors'];
    final users = <Map<String, dynamic>>[];
    if (visitors is List) {
      for (final item in visitors.whereType<Map>()) {
        final user = _normalizeVisitor(Map<String, dynamic>.from(item));
        final id = (user['user_uid'] ?? '').toString();
        if (id.isNotEmpty && id != uid &&
            !_micSeats.any((s) => s['user_uid']?.toString() == id)) {
          users.add(user);
        }
      }
    }
    if (users.isEmpty) {
      _inviteNotice('No available users in this room.');
      return;
    }
    final selected = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF10183B),
        title: const Text('Invite Mic', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: users.length,
            itemBuilder: (_, i) => ListTile(
              leading: _MemberAvatar(member: users[i], radius: 22),
              title: Text((users[i]['name'] ?? 'User').toString(),
                  style: const TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(dialogContext, users[i]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70))),
        ],
      ),
    );
        if (selected == null || !mounted || _roomClosing) {
      return;
    }

    try {
      await _micInviteRequest('send', {
        'userUid': selected['user_uid'],
        'seatNo': seatNo,
      });
      _inviteNotice('Mic invitation sent.');
    } catch (e) {
      _inviteNotice(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _pollMicInvites() async {
    if (!mounted ||
        _roomClosing ||
        _micInvitePolling ||
        _micInviteDialogOpen ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    _micInvitePolling = true;

    try {
      final data = await _micInviteRequest('poll');

      if (!mounted ||
          _roomClosing ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      final results = data['results'];

      if (results is List) {
        for (final item in results.whereType<Map>()) {
          final status = item['status']?.toString();
          final name = (item['receiver_name'] ?? 'User').toString();

          if (status == 'ignored') {
            _inviteNotice('$name ignored your mic invitation.');
          }

          if (status == 'accepted') {
            _inviteNotice('$name accepted your mic invitation.');
          }

          if (status == 'expired') {
            _inviteNotice('Mic invitation for $name expired.');
          }

          await _micInviteRequest('ack', {
            'inviteId': item['id'],
          });
        }
      }

      final incoming = data['incoming'];

      if (incoming is! List ||
          incoming.isEmpty ||
          !mounted ||
          _roomClosing ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      final invite = Map<String, dynamic>.from(incoming.first as Map);
      final role = (invite['sender_role'] ?? 'Leader').toString();
      final name = (invite['sender_name'] ?? 'User').toString();

      _micInviteDialogOpen = true;

      final action = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF10183B),
          title: const Text(
            'Mic Invitation',
            style: TextStyle(color: Colors.white),
          ),
          content: Text(
            '$role $name invited you to take the mic.',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            for (final choice in ['Ignore', 'Invite'])
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0878F9),
                  foregroundColor: Colors.white,
                ),
                onPressed: () =>
                    Navigator.pop(dialogContext, choice.toLowerCase()),
                child: Text(choice),
              ),
          ],
        ),
      );

      if (action == null || !mounted || _roomClosing) {
        return;
      }

      await _micInviteRequest('respond', {
        'inviteId': invite['id'],
        'action': action,
      });

      if (action == 'invite' && mounted && !_roomClosing) {
        await _refreshRoomPresence();
        unawaited(_syncZegoMic());
      }
    } catch (e) {
      // Polling may start before room presence is established.
      if (_micInviteDialogOpen) _inviteNotice(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      _micInviteDialogOpen = false;
      _micInvitePolling = false;
    }
  }

  Future<int> _confirmMicAction({required bool leave}) async {
    final result = await showDialog<int>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF10183B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0x886FE8FF)),
        ),
        title: Text(
          leave ? 'Leave the Mic?' : 'Take the Mic?',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
        ),
        content: Text(
          leave ? 'Do you want to leave your microphone?' : 'Do you want to sit on this microphone?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 0),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          if (!leave && _canInviteMic)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0878F9),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, 2),
              child: const Text('Invite Mic'),
            ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0878F9),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(dialogContext, 1),
            child: Text(leave ? 'Leave Mic' : 'Take Mic'),
          ),
        ],
      ),
    );
    return result ?? 0;
  }

  void _onMicSeatTap(int index) {
    if (_roomClosing || !mounted || index < 0 || index >= 15) return;
    final seat = _micSeats[index];
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final occupantUid = (seat['user_uid'] ?? '').toString();
    final occupied = occupantUid.isNotEmpty && seat['empty'] != true;

    // Never allow taking another user's occupied microphone.
    if (occupied && occupantUid != currentUid) return;

    if (occupied && occupantUid == currentUid) {
      unawaited(() async {
        if (await _confirmMicAction(leave: true) == 1 && mounted && !_roomClosing) {
          await _sendMicAction('leave');
        }
      }());
      return;
    }

    // Moving from an occupied mic to another empty mic is a direct transfer.
    final alreadyOnMic = _micSeats.any((item) =>
        (item['user_uid'] ?? '').toString() == currentUid && item['empty'] != true);
    if (alreadyOnMic) {
      unawaited(_sendMicAction('take', seatNo: index + 1));
      return;
    }

    // First-time take requires an explicit Take Mic / Cancel popup.
    unawaited(() async {
      final choice = await _confirmMicAction(leave: false);
      if (!mounted || _roomClosing) return;
      if (choice == 1) {
        await _sendMicAction('take', seatNo: index + 1);
      } else if (choice == 2) {
        await _chooseMicInvite(index + 1);
      }
    }());
  }

  Future<void> _toggleMyMic() async {
    if (_roomClosing || !mounted) return;
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    Map<String, dynamic>? mySeat;
    for (final seat in _micSeats) {
      if ((seat['user_uid'] ?? '').toString() == currentUid && seat['empty'] != true) {
        mySeat = seat;
        break;
      }
    }

    // The bottom mic button only mutes/unmutes an existing seat.
    // Taking or leaving a seat is handled by tapping the seat itself.
    if (mySeat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tap an empty mic seat to take the mic.')),
      );
      return;
    }

    final muted = _seatIsMuted(mySeat);
    await _sendMicAction(muted ? 'unmute' : 'mute');
  }


  Future<void> _sendMicAction(String action, {int? seatNo}) async {
    if (!mounted || _roomClosing) return;
    if (action == 'take' && (seatNo == null || seatNo < 1 || seatNo > 15)) return;
    // Ignore rapid duplicate taps until the current server action finishes.
    if (_micActionInProgress) return;
    _micActionInProgress = true;
    try {
      final requestVersion = ++_micActionVersion;
      final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final me = _myProfile ?? <String, dynamic>{};
      final optimisticSeats = _micSeats.map((seat) => Map<String, dynamic>.from(seat)).toList();

      if (action == 'mute' || action == 'unmute') {
        final myIndex = optimisticSeats.indexWhere((seat) =>
          (seat['user_uid'] ?? '').toString() == currentUid && seat['empty'] != true);
        if (myIndex < 0) return;
        optimisticSeats[myIndex]['is_muted'] = action == 'mute' ? 1 : 0;
        _zegoMuted = action == 'mute';
        _localSpeaking = false;
      } else {
        for (var i = 0; i < optimisticSeats.length; i++) {
          if ((optimisticSeats[i]['user_uid'] ?? '').toString() == currentUid) {
            optimisticSeats[i] = <String, dynamic>{'seat_no': i + 1, 'empty': true};
          }
        }
        if (action == 'take' && seatNo != null) {
          optimisticSeats[seatNo - 1] = <String, dynamic>{
            'seat_no': seatNo,
            'user_uid': currentUid,
            'public_id': me['public_id'] ?? me['publicId'] ?? '',
            'name': me['name'] ?? 'You',
            'photo_url': me['photo_url'] ?? me['photoUrl'] ?? '',
            'is_me': 1,
            'is_muted': 0,
          };
        }
      }

      if (mounted && !_roomClosing && _room != null) {
        setState(() => _room!['mic_seats'] = optimisticSeats);
      }

      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) throw Exception('Please sign in again.');
        final token = await user.getIdToken();
        if (token == null || token.isEmpty) throw Exception('Authentication token unavailable.');
        final response = await http.post(
          Uri.https('hapi-tash-api.hamzajarar67.workers.dev', '/rooms/mic'),
          headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
          body: jsonEncode({'roomId': widget.roomId, 'action': action, if (seatNo != null) 'seatNo': seatNo}),
        ).timeout(const Duration(seconds: 8));
        final decoded = jsonDecode(response.body);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          final message = decoded is Map ? decoded['error']?.toString() : null;
          throw Exception(message?.isNotEmpty == true ? message : 'Could not update microphone.');
        }
        if (requestVersion == _micActionVersion && mounted && !_roomClosing) {
          unawaited(_syncZegoMic());
          // Worker broadcasts the authoritative mic seat state to everyone.
          if (decoded is Map && decoded['room'] is Map) {
            _applyRoomSnapshot(Map<String, dynamic>.from(decoded['room']));
          } else {
            unawaited(_refreshRoomPresence());
          }
        }
      } catch (error) {
        if (requestVersion == _micActionVersion && mounted && !_roomClosing) {
          await _refreshRoomPresence();
          unawaited(_syncZegoMic());
          if (mounted && !_roomClosing) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
            );
          }
        }
      }    } finally {
      _micActionInProgress = false;
    }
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

  Future<void> _loadRoomChat() async {
    if (_roomClosing || !mounted || _loadingChat) return;
    _loadingChat = true;
    try {
      final result = await FriendApi.getRoomChat(widget.roomId).timeout(const Duration(seconds: 8));
      final raw = result['messages'];
      if (!mounted || raw is! List) return;
      final messages = raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      // Keep local pending bubbles until their send request is reconciled.
      final pending = _chatMessages.where((item) => item['_pending'] == true).toList();
      final merged = <Map<String, dynamic>>[...messages];
      for (final item in pending) {
        if (!merged.any((serverItem) => serverItem['message'] == item['message'] && serverItem['sender_uid'] == item['sender_uid'])) {
          merged.add(item);
        }
      }
      if (!mounted) return;
      final hasNewMessages = merged.isNotEmpty && (
        _chatMessages.isEmpty || merged.last['id'].toString() != _chatMessages.last['id'].toString());
      setState(() {
        _chatMessages
          ..clear()
          ..addAll(merged);
      });
      if (hasNewMessages) _scrollRoomToLatest();
    } catch (_) {
      // Keep the messages already on screen if a refresh fails.
    } finally {
      _loadingChat = false;
    }
  }

  Future<void> _sendRoomMessage() async {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    if (text.length > 500) return;
    final reply = _replyTo == null ? null : Map<String, dynamic>.from(_replyTo!);
    final replyId = int.tryParse((reply?['id'] ?? '').toString());
    final pendingId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    final me = _myProfile ?? <String, dynamic>{};
    final optimistic = <String, dynamic>{
      'id': pendingId,
      '_pending': true,
      'sender_uid': FirebaseAuth.instance.currentUser?.uid ?? '',
      'sender_name': me['name'] ?? 'You',
      'sender_photo_url': me['photo_url'] ?? '',
      'message': text,
      'reply_to_id': replyId,
      'reply_sender_name': reply?['sender_name'] ?? '',
      'reply_message': reply?['message'] ?? '',
      'created_at': DateTime.now().millisecondsSinceEpoch,
    };
    setState(() {
      _chatMessages.add(optimistic);
      _replyTo = null;
      _chatController.clear();
    });
    _scrollRoomToLatest();
    try {
      final result = await FriendApi.sendRoomChatMessage(
        roomId: widget.roomId,
        message: text,
        replyToId: replyId,
      ).timeout(const Duration(seconds: 12));
      final sent = result['message'];
      if (!mounted) return;
      setState(() {
        _chatMessages.removeWhere((item) => item['id'] == pendingId);
        if (sent is Map) {
          final sentMessage = Map<String, dynamic>.from(sent);
          if (!_chatMessages.any((item) => item['id'].toString() == sentMessage['id'].toString())) {
            _chatMessages.add(sentMessage);
          }
        }
      });
      unawaited(_loadRoomChat());
    } catch (error) {
      if (mounted) {
        setState(() => _chatMessages.removeWhere((item) => item['id'] == pendingId));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message could not be sent. Please try again.')));
      }
    } finally {
      // Each message request is independent; a slower request must not block
      // the next Send tap or change the permanent paper-plane icon.
    }
  }

  void _messageActions(Map<String, dynamic> message) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF10134D),
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.reply_rounded, color: Color(0xFF35C9E8)),
            title: const Text('Reply', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            onTap: () {
              Navigator.pop(sheetContext);
              setState(() => _replyTo = message);
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy_rounded, color: Color(0xFFFFD166)),
            title: const Text('Copy', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            onTap: () {
              Clipboard.setData(ClipboardData(text: (message['message'] ?? '').toString()));
              Navigator.pop(sheetContext);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _showPowerOptions() async {
    final action = await showDialog<String>(
      context: context,
      barrierColor: const Color(0xAA02072C),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _RoomPowerOption(
            icon: Icons.vertical_align_top_rounded,
            label: 'KEEP',
            onTap: () => Navigator.pop(dialogContext, 'keep'),
          ),
          const SizedBox(height: 28),
          _RoomPowerOption(
            icon: Icons.power_settings_new_rounded,
            label: 'EXIT',
            onTap: () => Navigator.pop(dialogContext, 'exit'),
          ),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'exit') {
      Navigator.of(context).pop();
    } else if (action == 'keep') {
      await _keepRoomAndBrowse();
    }
  }

  Future<void> _keepRoomAndBrowse() async {
    _removeKeptRoomOverlay();
    final navigator = Navigator.of(context);
    final overlay = Overlay.of(context);
    final roomName = (_room?['room_name'] ?? 'Room').toString();
    final roomPhoto = (_room?['room_photo_url'] ?? _room?['owner_photo_url'] ?? '').toString().trim();
    final topLimit = MediaQuery.of(context).padding.top + 12.0;
    double top = MediaQuery.of(context).padding.top + 105.0;
    late OverlayEntry miniRoomEntry;
    miniRoomEntry = OverlayEntry(builder: (overlayContext) => StatefulBuilder(
      builder: (context, updateOverlay) => Positioned(
        right: 10,
        top: top,
        child: GestureDetector(
          onVerticalDragUpdate: (details) {
            final maxTop = MediaQuery.of(overlayContext).size.height - 100;
            top = (top + details.delta.dy).clamp(topLimit, maxTop).toDouble();
            updateOverlay(() {});
          },
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                _removeKeptRoomOverlay();
                navigator.push<void>(MaterialPageRoute(
                  builder: (_) => RoomInsidePage(
                    roomId: widget.roomId,
                    initialRoom: _room == null ? null : Map<String, dynamic>.from(_room!),
                    onMemberTap: widget.onMemberTap,
                  ),
                ));
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 118,
                height: 76,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xEE07164B),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF35C9E8), width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0xAA20CFFF), blurRadius: 14)],
                ),
                child: Row(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: roomPhoto.isEmpty
                        ? const SizedBox(width: 48, height: 48, child: ColoredBox(color: Color(0xFF173B91), child: Icon(Icons.home_rounded, color: Colors.white)))
                        : Image.network(roomPhoto, width: 48, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 48, height: 48, child: Icon(Icons.home_rounded, color: Colors.white))),
                  ),
                  const SizedBox(width: 7),
                  Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(roomName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 7),
                    const _RoomSoundWave(),
                  ])),
                ]),
              ),
            ),
          ),
        ),
      ),
    ));
    _activeKeptRoomOverlay = miniRoomEntry;
    _keepPresenceOnDispose = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (overlay.mounted && !miniRoomEntry.mounted) overlay.insert(miniRoomEntry);
    });
    // Return to the existing main Room tab instead of opening a second RoomPage.
    // The root overlay remains visible while the user switches all six tabs.
    navigator.pop();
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
    final seatedUids = _micSeats
        .map((seat) => (seat['user_uid'] ?? '').toString())
        .where((uid) => uid.isNotEmpty)
        .toSet();
    return (_room?['visitors'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((visitor) => !seatedUids.contains((visitor['user_uid'] ?? '').toString()))
        .toList();
  }

  Future<void> _moderateMember(Map<String, dynamic> member) async {
    final uid = (member['user_uid'] ?? '').toString();
    if (uid.isEmpty || member['is_me'] == 1 || member['is_me'] == true ||
        member['is_owner'] == 1 || member['is_owner'] == true) {
      widget.onMemberTap?.call(member);
      return;
    }
    try {
      final access = await _roomControlHttp(widget.roomId, 'access', {});
      if (!mounted || _roomClosing) return;
      final perms = List<dynamic>.from(access['permissions'] as List? ?? const []);
      final action = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
        title: Text((member['name'] ?? 'Member').toString()),
        children: [
          if (perms.contains('remove_mic')) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'remove_mic'), child: const Text('Take Mic')),
          if (perms.contains('invite_mic')) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'invite'), child: const Text('Invite Mic')),
          if (perms.contains('kick')) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'kick'), child: const Text('Kick')),
          if (perms.contains('ban')) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'ban'), child: const Text('Band')),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ],
      ));
      if (action == null || !mounted || _roomClosing) return;
      if (action == 'invite') {
        final free = _micSeats.where((m) => m['empty'] == true).toList();
        if (free.isEmpty) throw Exception('No empty mic seat.');
        final seat = await showDialog<int>(context: context, builder: (ctx) => SimpleDialog(
          title: const Text('Choose mic seat'),
          children: [for (final m in free) SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, m['seat_no'] as int),
            child: Text("Mic ${m['seat_no']}"))],
        ));
        if (seat == null || !mounted) return;
        await _roomControlHttp(widget.roomId, 'send', {'userUid': uid, 'seatNo': seat}, path: '/rooms/mic/invites');
      } else {
        await _roomControlHttp(widget.roomId, 'action', {'action': action, 'userUid': uid});
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Action saved')));
        unawaited(_refreshRoomPresence());
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _showMembers() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _RoomMembersPage(
          members: _visitors,
          onModerate: _moderateMember,
          onMemberTap: widget.onMemberTap,
          onControls: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
            _RoomControlPage(roomId: widget.roomId, members: [..._crewMembers, ..._visitors.where((v) => !_crewMembers.any((c) => c['user_uid'] == v['user_uid']))], permissions: _room?['my_permissions'] as List? ?? const []))),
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
// ignore: unused_element
void _showSettings() {
  final permissions = _room?['my_permissions'] as List? ?? const [];

  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => _RoomControlPage(
        roomId: widget.roomId,
        members: [
          ..._crewMembers,
          ..._visitors.where(
            (v) => !_crewMembers.any(
              (c) => c['user_uid'] == v['user_uid'],
            ),
          ),
        ],
        permissions: permissions,
      ),
    ),
  );
}

  Future<void> _showRoomMore() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF301B12),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('More', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _roomMoreItem(Icons.settings_rounded, 'Settings', () => Navigator.pop(sheetContext, 'settings'))),
              if (_canChangeMicLayout)
                Expanded(child: _roomMoreItem(Icons.event_seat_rounded, 'Mic Mode', () => Navigator.pop(sheetContext, 'mic'))),
            ]),
          ]),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'settings') _showSettings();
    if (action == 'mic') await _showMicLayout();
  }

  Widget _roomMoreItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.all(6),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF49291A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE9B75D)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: const Color(0xFFFFD47C), size: 30),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }

  bool get _canChangeMicLayout {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty || _room == null) return false;
    if (_room!['owner_uid'] == uid) return true;
    final crew = _room!['crew'];
    return crew is List && crew.whereType<Map>().any((m) =>
      m['user_uid'] == uid && (m['is_deputy'] == 'deputy' || m['is_incharge'] == 'incharge'));
  }

  int get _layoutCount {
    final n = int.tryParse('${_room?['mic_layout']}') ?? 15;
    return [5, 10, 11, 12, 15].contains(n) ? n : 15;
  }

  Future<void> _showMicLayout() async {
    if (!_canChangeMicLayout) return;
    int selected = _layoutCount;
    final choice = await showDialog<int>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: const Text('Mic Mode'),
        content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            for (final n in [5, 10, 11, 12, 15])
              Padding(padding: const EdgeInsets.only(bottom: 8), child: InkWell(
                onTap: () => refresh(() => selected = n),
                child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12), border: Border.all(
                    color: selected == n ? Colors.blue : Colors.grey, width: selected == n ? 2 : 1)),
                  child: Column(children: [Text('$n Mic', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6), _layoutPreview(n)]),
                ),
              )),
          ],
        ))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Apply'))],
      ),
    ));
    if (choice == null || choice == _layoutCount || !mounted) return;
    if (_micSeats.any((s) => (s['seat_no'] as int? ?? 0) > choice && s['empty'] != true && (s['user_uid'] ?? '').toString().isNotEmpty)) {
      final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Change sitting?'), content: const Text('People on removed mic seats will leave the mic.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm'))]));
      if (ok != true || !mounted) return;
    }
    try {
      await _roomControlHttp(widget.roomId, 'layout', {'seats': choice}, path: '/rooms/mic-layout');
      if (mounted) setState(() => _room?['mic_layout'] = choice);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  List<List<int>> _layoutRows(int n) {
    if (n == 5) return [[1,2,3,4,5]];
    if (n == 10) return [[1,2],[3,4,0,5,6],[7,8,0,9,10]];
    if (n == 11) return [[1],[2,3,4,5,6],[7,8,9,10,11]];
    if (n == 12) return [[1,2,3,4],[5,6,7,8],[9,10,11,12]];
    return [[1,2,3,4,5],[6,7,8,9,10],[11,12,13,14,15]];
  }

  Widget _layoutPreview(int n) => Column(mainAxisSize: MainAxisSize.min, children: [
    for (final row in _layoutRows(n)) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (final seat in row) SizedBox(width: 32, height: 26, child: seat == 0 ? null : Center(
        child: CircleAvatar(radius: 10, child: Text('$seat', style: const TextStyle(fontSize: 10))))),
    ]),
  ]);

  Future<void> _shareRoom() async {
    List<Map<String, dynamic>> friends = [];
    try {
      final result = await FriendApi.getFriends();
      friends = (result['friends'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load friends. Try again.')));
      }
      return;
    }
    if (!mounted) return;
    final roomName = (_room?['room_name'] ?? 'Room').toString();
    final sent = <String>{};
    final sending = <String>{};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(builder: (context, update) {
        return SafeArea(child: SizedBox(height: MediaQuery.of(context).size.height * .65,
          child: Column(children: [
            const Padding(padding: EdgeInsets.all(16), child: Text('Share room with friends', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
            if (friends.isEmpty) const Expanded(child: Center(child: Text('No friends found.')))
            else Expanded(child: ListView.builder(itemCount: friends.length, itemBuilder: (context, index) {
              final friend = friends[index];
              final id = (friend['public_id'] ?? '').toString();
              final photo = (friend['photo_url'] ?? '').toString();
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                child: ListTile(
                  leading: CircleAvatar(backgroundImage: photo.isEmpty ? null : NetworkImage(photo), child: photo.isEmpty ? const Icon(Icons.person) : null),
                  title: Text((friend['nickname'] ?? friend['name'] ?? 'Friend').toString()),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF075B9F), foregroundColor: Colors.white),
                    onPressed: id.isEmpty || sent.contains(id) || sending.contains(id) ? null : () async {
                      update(() => sending.add(id));
                      try {
                        await FriendApi.sendMessage(receiverPublicId: id,
                          message: 'HAPI_ROOM_INVITE_V1:${jsonEncode({'id': widget.roomId, 'name': roomName, 'photo': (_room?['room_photo_url'] ?? _room?['owner_photo_url'] ?? '').toString()})}',
                          clientMessageId: DateTime.now().microsecondsSinceEpoch.toString());
                        if (context.mounted) update(() { sending.remove(id); sent.add(id); });
                      } catch (_) {
                        if (context.mounted) {
                          update(() => sending.remove(id));
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invitation not sent. Try again.')));
                        }
                      }
                    },
                    child: sent.contains(id) ? const Icon(Icons.check) : Text(sending.contains(id) ? 'Sending...' : 'Send'),
                  ),
                ),
              );
            })),
          ])));
      }),
    );
  }

  void _placeholder(String label) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('The $label feature will be available in a future update.')));
  }

  @override
  Widget build(BuildContext context) {
    if (_room == null) return Scaffold(backgroundColor: const Color(0xFF050A45), appBar: AppBar(backgroundColor: Colors.transparent, foregroundColor: Colors.white, actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))]), body: const Center(child: Text('Could not load the room. Check your connection and refresh.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white))));

    final crewMembers = _crewMembers;
    final visitors = _visitors;
    final onlineCount = _room!['online_count'] is num
        ? (_room!['online_count'] as num).toInt()
        : (_room!['visitors'] as List? ?? const []).length;
    Map<String, dynamic>? me;
    for (final member in crewMembers) {
      if (member['is_me'] == true || member['is_me'] == 1) { me = member; break; }
    }
    final roomName = (_room!['room_name'] ?? 'Room').toString();
    final roomPhoto = (_room!['room_photo_url'] ?? _room!['owner_photo_url'] ?? '').toString();
    final roomPublicId = (_room!['owner_public_id'] ?? '').toString();
    final myId = (_myProfile?['public_id'] ?? _myProfile?['publicId'] ?? me?['public_id'] ?? '').toString();
    final ownerId = (_room!['owner_public_id'] ?? '').toString();
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final myMicSeats = _micSeats.where((seat) =>
        (seat['user_uid'] ?? '').toString() == currentUid && seat['empty'] != true).toList();
    final myMicOn = myMicSeats.isNotEmpty && !_seatIsMuted(myMicSeats.first);
    final roomOwnerUid = (_room!['owner_uid'] ?? '').toString();
    final isMember = _room!['is_member'] == true || _room!['is_member'] == 1 || me != null;
    // Determine ownership from the authenticated UID immediately; profile loading
    // must never briefly show the ordinary Join/member badge to the room owner.
    final isOwner = (currentUid.isNotEmpty && roomOwnerUid.isNotEmpty && currentUid == roomOwnerUid) ||
        me?['is_owner'] == true ||
        me?['is_owner'] == 1 ||
        (myId.isNotEmpty && ownerId.isNotEmpty && ownerId == myId) ||
        _room!['is_owner'] == true || _room!['is_owner'] == 1;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xFF050A45),
      body: Stack(children: [
        Positioned.fill(
          child: Image.asset(
            'assets/room/royal_palace.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF301A10)),
          ),
        ),
        const Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Color(0x44000000)))),
        SafeArea(child: LayoutBuilder(builder: (context, constraints) {
        final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
        return Stack(children: [
          Column(children: [
            // Room identity, live users and microphone seats stay fixed.
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(child: Container(
                  margin: const EdgeInsets.only(left: 0, right: 12), padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
                  decoration: BoxDecoration(color: const Color(0xCC321C12), border: Border.all(color: const Color(0xFFE9B75D), width: 3), borderRadius: const BorderRadius.only(topRight: Radius.circular(48), bottomRight: Radius.circular(48)), boxShadow: const [BoxShadow(color: Color(0x8820BFFF), blurRadius: 13)]),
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
                      Container(width: 43, height: 43,
                        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFF21D9FF), Color(0xFF0878F9)]), border: Border.all(color: Colors.white70, width: 1.2), boxShadow: const [BoxShadow(color: Color(0x8835C9E8), blurRadius: 9)]),
                        child: const Icon(Icons.person_rounded, color: Colors.white, size: 23))
                    else if (isMember)
                      InkWell(
                        onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const _CrewClubImagePage())),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                        width: 48, height: 40, alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF1B0), Color(0xFFE5A928), Color(0xFF805015)]),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFFE6A0), width: 2),
                          boxShadow: const [BoxShadow(color: Color(0xAAE7A52D), blurRadius: 8), BoxShadow(color: Color(0x99000000), blurRadius: 4, offset: Offset(1, 3))],
                        ),
                        child: const Text('1', style: TextStyle(color: Color(0xFF4B2905), fontSize: 22, fontWeight: FontWeight.w900)),
                        ),
                      )
                    else
                      InkWell(onTap: _joining ? null : _joinRoom, borderRadius: BorderRadius.circular(28),
                        child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                          decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF21D9FF), Color(0xFF0878F9)]), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white70)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.person_add_alt_1, color: Colors.white, size: 18), const SizedBox(width: 5), Text(_joining ? '...' : 'Join', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12))]))),
                  ]),
                )),
                _HeaderAction(icon: Icons.reply_rounded, flipHorizontal: true, onTap: _shareRoom),
                _HeaderAction(icon: Icons.more_horiz_rounded, onTap: _showRoomMore),
                _HeaderAction(icon: Icons.power_settings_new_rounded, onTap: _showPowerOptions),
              ]),
            ),
            const SizedBox(height: 18),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              ...visitors.take(5).map((member) => Padding(padding: const EdgeInsets.only(right: 5), child: GestureDetector(
                onTap: widget.onMemberTap == null ? null : () => widget.onMemberTap!(member),
                child: _MemberAvatar(member: member, radius: 21),
              ))),
              InkWell(onTap: _showMembers, borderRadius: BorderRadius.circular(30),
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(color: const Color(0xCC10134F), border: Border.all(color: const Color(0xFF647BFF)), borderRadius: BorderRadius.circular(28)),
                  child: Row(children: [const Icon(Icons.people_alt_rounded, color: Colors.white, size: 22), const SizedBox(width: 5), Text('$onlineCount', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900))]))),
            ])),
            const SizedBox(height: 20),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Column(
              mainAxisSize: MainAxisSize.min, children: [
              for (final row in _layoutRows(_layoutCount)) Padding(
                padding: const EdgeInsets.only(bottom: 14), child: Row(
                  mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final number in row) Expanded(child: number == 0 ? const SizedBox.shrink() : Builder(builder: (context) {
                final index = number - 1;
                final seat = _micSeats[index];
                final occupantUid = (seat['user_uid'] ?? '').toString();
                final occupied = occupantUid.isNotEmpty && seat['empty'] != true;
                final photoUrl = (seat['photo_url'] ?? '').toString();
                final displayName = (seat['name'] ?? '').toString().trim();
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: 78,
                    height: 78,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        if (occupied && _isSpeakingSeat(occupantUid) && !_seatIsMuted(seat))
                          const Positioned.fill(child: _MicSpeakingGlow()),
                        GestureDetector(
                          onTap: () => _onMicSeatTap(index),
                          child: Container(
                            width: 70,
                            height: 70,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(colors: [Color(0xFF9D6931), Color(0xFF51301B), Color(0xFF21130E)]),
                              border: Border.all(color: const Color(0xFFFFC45B), width: 3),
                              boxShadow: const [BoxShadow(color: Color(0x88E9A83B), blurRadius: 12)],
                            ),
                            child: ClipOval(
                              child: occupied && photoUrl.isNotEmpty
                                  ? Image.network(photoUrl, width: 70, height: 70, fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(Icons.event_seat_rounded, color: Color(0xFFFFD47C), size: 35))
                                  : occupied
                                      ? const Icon(Icons.person_rounded, color: Colors.white, size: 35)
                                      : const Icon(Icons.event_seat_rounded, color: Color(0xFFFFD47C), size: 35),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    occupied && displayName.isNotEmpty ? displayName : '${index + 1}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 4)]),
                  ),
                ]);
              })),
                ])),
              ],
            )),
            Expanded(child: SingleChildScrollView(
              controller: _roomContentScroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
              padding: EdgeInsets.only(bottom: 190 + keyboardInset),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 20),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xED100D0B), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDAA64D), width: 1.5), boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 3))]),
              child: const Row(children: [Icon(Icons.campaign_rounded, color: Color(0xFFFFD479), size: 28), SizedBox(width: 10), Expanded(child: Text('Welcome to Hapi Tash! Be respectful, enjoy the game and make every room friendly for everyone.', style: TextStyle(color: Color(0xFFFFE7B6), fontWeight: FontWeight.w800, fontSize: 14)))]),
            ),
            const SizedBox(height: 12),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xED100D0B), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDAA64D), width: 1.5), boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 3))]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Icon(Icons.description_rounded, color: Color(0xFFFFD479), size: 25), const SizedBox(width: 9), const Expanded(child: Text('Description', style: TextStyle(color: Color(0xFFFFD479), fontSize: 19, fontWeight: FontWeight.w900))),
                  if (isOwner) IconButton(onPressed: _editDescriptionDialog, icon: const Icon(Icons.edit_rounded, color: Color(0xFFFFD479))),]),
                Text((_room!['description'] ?? '').toString(), style: const TextStyle(color: Colors.white, height: 1.5, fontSize: 15)),
              ]),
            ),
            // Room notice, description and messages scroll together.
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              itemCount: _chatMessages.length,
              itemBuilder: (context, index) {
                final message = _chatMessages[index];
                return _RoomChatMessage(message: message, onTap: () => _messageActions(message));
              },
            ),
              ]),
            )),
          ]),
          // A floating arrival announcement travels from one screen edge
          // to the other above the room notice and below the microphone seats.
          if (_activeJoinedVisitor != null &&
    _activeJoinedVisitor!['entry'] != 'Royal Stallion')
  Positioned(
    top: 150,
    left: 0,
    right: 0,
              child: IgnorePointer(
                child: ClipRect(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey<String>(
                      (_activeJoinedVisitor!['user_uid'] ??
                              _activeJoinedVisitor!['public_id'] ??
                              _activeJoinedVisitor!['name'] ??
                              '')
                          .toString(),
                    ),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
duration: const Duration(milliseconds: 4600),
curve: Curves.linear,
builder: (context, value, child) {
  final slide = value < 0.10
      ? -0.55 + (value / 0.10) * 0.55
      : value < 0.82
          ? 0.0
          : ((value - 0.82) / 0.18) * 1.25;
  final opacity = value < 0.10
      ? (value / 0.10).clamp(0.0, 1.0)
      : value < 0.82
          ? 1.0
          : (1.0 - ((value - 0.82) / 0.18)).clamp(0.0, 1.0);
  return Opacity(
    opacity: opacity,
    child: Transform.translate(
      offset: Offset(slide * MediaQuery.of(context).size.width * 0.72, 0),
      child: child,
    ),
  );
},
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 285),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE610183B),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0x886FE8FF),
                            width: 1,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x5524BFEA),
                              blurRadius: 12,
                              spreadRadius: 1,
                            ),
                            BoxShadow(
                              color: Color(0xAA02091F),
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _MemberAvatar(
                              member: _activeJoinedVisitor!,
                              radius: 16,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (_activeJoinedVisitor!['name'] ?? _activeJoinedVisitor!['display_name'] ?? _activeJoinedVisitor!['user_name'] ?? 'A user')
                                        .toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    ((_activeJoinedVisitor!['public_id'] ?? '').toString().trim().isEmpty
                                        ? 'is coming'
                                        : 'ID: ${(_activeJoinedVisitor!['public_id'] ?? '').toString()}  •  is coming'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF9BEAFF),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_activeJoinedVisitor != null &&
    _activeJoinedVisitor!['entry'] == 'Royal Stallion')
  Positioned.fill(
    child: IgnorePointer(
      child: _RoyalStallionRoomEntry(
        key: ValueKey(
          _activeJoinedVisitor!['user_uid'],
        ),
        member: _activeJoinedVisitor!,
      ),
    ),
  ),
          Positioned(left: 0, right: 0, bottom: keyboardInset, child: _RoomComposer(
            controller: _chatController, focusNode: _chatFocus, replyTo: _replyTo, onSend: _sendRoomMessage,
            onCancelReply: () => setState(() => _replyTo = null),
            micOn: myMicOn,
            onAction: (label) {
              if (label == 'Message') {
                _chatFocus.requestFocus();
              } else if (label == 'Music') {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute(builder: (_) => const _RoomMusicPage()),
                );
              } else if (label == 'Mic') {
                unawaited(_toggleMyMic());
              } else {
                _placeholder(label);
              }
            },
          )),
        ]);
      })),
      ]),
    );
  }
}

class _RoomMusicPage extends StatefulWidget {
  const _RoomMusicPage();

  @override
  State<_RoomMusicPage> createState() =>
      _RoomMusicPageState();
}

class _RoomMusicPageState extends State<_RoomMusicPage> {
  final music = RoomMusicService.instance;
  final search = TextEditingController();

  String query = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    music.initialize();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> addMusic() async {
  if (busy) return;

  setState(() => busy = true);

  try {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const RoomLocalMusicPage(),
      ),
    );
  } finally {
    if (mounted) {
      setState(() => busy = false);
    }
  }
}

  Future<void> playSong(RoomMusicSong song) async {
    try {
      await music.playSong(song);
    } catch (e) {
      message('Song play nahi hua: $e');
    }
  }

  Future<void> removeSong(RoomMusicSong song) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove song?'),
        content: const Text(
          'Song sirf Hapi Tash ki list se remove hoga. '
          'Mobile ki original file delete nahi hogi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await music.removeSong(song.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF061747),
      appBar: AppBar(
        backgroundColor: const Color(0xFF075B9F),
        foregroundColor: Colors.white,
        title: const Text('My Music'),
        actions: [
          IconButton(
            onPressed: busy ? null : addMusic,
            icon: const Icon(Icons.library_add),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: search,
                style: const TextStyle(
                  color: Colors.white,
                ),
                onChanged: (v) {
                  setState(() => query = v.toLowerCase());
                },
                decoration: InputDecoration(
                  hintText: 'Search phone songs',
                  hintStyle: const TextStyle(
                    color: Colors.white54,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Colors.white,
                  ),
                  filled: true,
                  fillColor: const Color(0xFF173F86),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy ? null : addMusic,
                  icon: const Icon(Icons.library_music),
                  label: Text(
                    busy ? 'Loading...' : 'Add phone songs',
                  ),
                ),
              ),
            ),

            Expanded(
              child: ValueListenableBuilder<List<RoomMusicSong>>(
                valueListenable: music.songs,
                builder: (context, songs, _) {
                  final filtered = songs.where((song) {
                    return song.title.toLowerCase()
                            .contains(query) ||
                        song.artist.toLowerCase()
                            .contains(query);
                  }).toList();

                  if (filtered.isEmpty) {
                    return const Center(
                      child: Text(
                        'No songs found',
                        style: TextStyle(
                          color: Colors.white70,
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final song = filtered[index];

                      return ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF173F86),
                          child: Icon(
                            Icons.music_note,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                          ),
                        ),
                        subtitle: Text(
                          song.artist,
                          style: const TextStyle(
                            color: Colors.white70,
                          ),
                        ),
                        onTap: () => playSong(song),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.white70,
                          ),
                          onPressed: () => removeSong(song),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            ValueListenableBuilder<RoomMusicSong?>(
              valueListenable: music.currentSong,
              builder: (context, song, _) {
                if (song == null) {
                  return const SizedBox.shrink();
                }

                return Container(
                  padding: const EdgeInsets.all(12),
                  color: const Color(0xFF173F86),
                  child: Column(
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      ValueListenableBuilder<Duration>(
                        valueListenable: music.position,
                        builder: (context, pos, _) {
                          return ValueListenableBuilder<Duration>(
                            valueListenable: music.duration,
                            builder: (context, dur, _) {
                              final max =
                                  dur.inMilliseconds;

                              return Slider(
                                value: max <= 0
                                    ? 0
                                    : pos.inMilliseconds
                                        .clamp(0, max)
                                        .toDouble(),
                                max: max <= 0
                                    ? 1
                                    : max.toDouble(),
                                onChanged: max <= 0
                                    ? null
                                    : (v) {
                                        music.seek(
                                          Duration(
                                            milliseconds:
                                                v.round(),
                                          ),
                                        );
                                      },
                              );
                            },
                          );
                        },
                      ),

                      ValueListenableBuilder<bool>(
                        valueListenable: music.playing,
                        builder: (context, playing, _) {
                          return Row(
                            mainAxisAlignment:
                                MainAxisAlignment.center,
                            children: [
                              IconButton(
                                onPressed: music.previous,
                                icon: const Icon(
                                  Icons.skip_previous,
                                  color: Colors.white,
                                  size: 32,
                                ),
                              ),
                              IconButton(
                                onPressed:
                                    music.togglePlayPause,
                                icon: Icon(
                                  playing
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_fill,
                                  color: Colors.white,
                                  size: 48,
                                ),
                              ),
                              IconButton(
                                onPressed: music.next,
                                icon: const Icon(
                                  Icons.skip_next,
                                  color: Colors.white,
                                  size: 32,
                                ),
                              ),
                              IconButton(
                                onPressed: music.turnMusicOff,
                                icon: const Icon(
                                  Icons.stop_circle,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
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

  void _showSettings() {
    Navigator.push(context, MaterialPageRoute(builder: (_) =>
      _RoomControlPage(
        roomId: widget.roomId,
        members: _crew,
        permissions: widget.room['my_permissions'] as List? ?? const [],
      ),
    ));
  }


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

  void _applyCrewFromResponse(Map<String, dynamic> result) {
    final room = result['room'];
    if (room is Map && room['crew'] is List && mounted) {
      setState(() {
        _crew = (room['crew'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      });
    }
  }

  Future<void> _openCrewMemberActions(Map<String, dynamic> member, {String? currentRole}) async {
    if (!widget.isOwner || member['is_owner'] == true || member['is_owner'] == 1) {
      widget.onMemberTap?.call(member);
      return;
    }
    final isDeputy = member['is_deputy'] == 'deputy';
    final isIncharge = member['is_incharge'] == 'incharge';
    final role = currentRole ?? (isDeputy ? 'deputy' : isIncharge ? 'incharge' : null);
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF101B50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(children: [
          _MemberAvatar(member: member, radius: 21),
          const SizedBox(width: 10),
          Expanded(child: Text((member['name'] ?? 'Crew Member').toString(),
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (role == 'deputy') ...[
            _crewActionTile(dialogContext, 'Remove DUPTY', 'remove_deputy', Icons.workspace_premium_rounded),
            _crewActionTile(dialogContext, 'Set In Charge', 'set_incharge', Icons.shield_rounded),
          ] else if (role == 'incharge') ...[
            _crewActionTile(dialogContext, 'Set DUPTY', 'set_deputy', Icons.workspace_premium_rounded),
            _crewActionTile(dialogContext, 'Remove In Charge', 'remove_incharge', Icons.shield_rounded),
          ] else ...[
            _crewActionTile(dialogContext, 'Set DUPTY', 'set_deputy', Icons.workspace_premium_rounded),
            _crewActionTile(dialogContext, 'Set In Charge', 'set_incharge', Icons.shield_rounded),
          ],
          _crewActionTile(dialogContext, 'Remove Crew', 'remove_crew', Icons.person_remove_alt_1_rounded, danger: true),
        ]),
      ),
    );
    if (action != null && mounted) await _handleCrewAction(member, action);
  }

  Widget _crewActionTile(BuildContext dialogContext, String label, String value, IconData icon, {bool danger = false}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Icon(icon, color: danger ? const Color(0xFFFF7187) : const Color(0xFFFFD166)),
      title: Text(label, style: TextStyle(color: danger ? const Color(0xFFFF9AA9) : Colors.white, fontWeight: FontWeight.w800)),
      onTap: () => Navigator.pop(dialogContext, value),
    );
  }

  Future<void> _handleCrewAction(Map<String, dynamic> member, String action) async {
    final uid = (member['user_uid'] ?? '').toString();
    if (uid.isEmpty) { _notice('Member information is unavailable.'); return; }

    if (action == 'set_deputy' || action == 'set_incharge') {
      final role = action == 'set_deputy' ? 'deputy' : 'incharge';
      // Update the visible badge immediately; the Worker response reconciles it.
      setState(() {
        for (final item in _crew) {
          if ((item['user_uid'] ?? '').toString() == uid) {
            item['is_deputy'] = role == 'deputy' ? 'deputy' : null;
            item['is_incharge'] = role == 'incharge' ? 'incharge' : null;
          }
        }
      });
      try {
        final result = await FriendApi.setRoomCrewRole(roomId: widget.roomId, userUid: uid, role: role);
        _applyCrewFromResponse(result);
        if (mounted) _notice(role == 'deputy' ? 'Deputy assigned.' : 'Incharge assigned.');
      } catch (error) {
        if (mounted) {
          await _refreshCrewAfterFailure();
          _notice(error.toString());
        }
      }
    } else if (action == 'remove_deputy' || action == 'remove_incharge') {
      final role = action == 'remove_deputy' ? 'deputy' : 'incharge';
      setState(() {
        for (final item in _crew) {
          if ((item['user_uid'] ?? '').toString() == uid) {
            if (role == 'deputy') item['is_deputy'] = null;
            if (role == 'incharge') item['is_incharge'] = null;
          }
        }
      });
      try {
        final result = await FriendApi.removeRoomCrewRole(roomId: widget.roomId, userUid: uid, role: role);
        _applyCrewFromResponse(result);
        if (mounted) _notice(role == 'deputy' ? 'DUPTY removed.' : 'In Charge removed.');
      } catch (error) {
        if (mounted) {
          await _refreshCrewAfterFailure();
          _notice(error.toString());
        }
      }
    } else if (action == 'remove_crew') {
      final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF101B50),
        title: const Text('Remove Crew', style: TextStyle(color: Colors.white)),
        content: Text('Remove ${(member['name'] ?? 'this member')} from Crew? They can join again later.', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ));
      if (confirm != true || !mounted) return;
      setState(() => _crew.removeWhere((item) => (item['user_uid'] ?? '').toString() == uid));
      try {
        final result = await FriendApi.removeRoomCrewMember(roomId: widget.roomId, userUid: uid);
        _applyCrewFromResponse(result);
        if (mounted) _notice('Crew membership removed. This user can join again.');
      } catch (error) {
        if (mounted) {
          await _refreshCrewAfterFailure();
          _notice(error.toString());
        }
      }
    }
  }

  Future<void> _refreshCrewAfterFailure() async {
    try {
      final result = await FriendApi.getRoomDetails(widget.roomId);
      _applyCrewFromResponse(result);
    } catch (_) {}
  }

  Widget _roleBadge(String role, VoidCallback onTap) {
    final deputy = role == 'deputy';
    final colors = deputy
      ? const [Color(0xFF390016), Color(0xFFB0003A), Color(0xFF4A001B)]
      : const [Color(0xFF06133D), Color(0xFF0756A8), Color(0xFF06133D)];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors), borderRadius: BorderRadius.circular(8), border: Border.all(color: deputy ? const Color(0xFFFF8AAE) : const Color(0xFF75D5FF), width: 1.2), boxShadow: [BoxShadow(color: deputy ? const Color(0xCCFF174F) : const Color(0xCC168CFF), blurRadius: 10, spreadRadius: 1), const BoxShadow(color: Color(0xAA000000), blurRadius: 3, offset: Offset(1, 2))]),
        child: Text(deputy ? 'DUPTY' : 'IN CHARGE', style: const TextStyle(color: Colors.white, fontSize: 10, letterSpacing: .8, fontWeight: FontWeight.w900)),
      ),
    );
  }

  Widget _crewContent() {
    final crewCount = _crew.length;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF132E43), Color(0xFF174A70)]),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF2B739B)),
          ),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('TOTAL', style: TextStyle(color: Color(0xFF91B6CE), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1)),
              const SizedBox(height: 2),
              Text('$crewCount/1000', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
            ])),
            if (widget.isOwner || (widget.room['my_permissions'] as List? ?? const []).isNotEmpty)
              IconButton(
                tooltip: 'Crew settings',
                onPressed: _showSettings,
                icon: const Icon(Icons.settings_rounded, color: Color(0xFFFFD166), size: 26),
              ),
          ]),
        ),
      ),
      Expanded(
        child: _crew.isEmpty
            ? const Center(child: Text('No crew members yet.', style: TextStyle(color: Colors.white70)))
            : ListView.builder(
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
                    decoration: BoxDecoration(
                      color: const Color(0xCC111653),
                      border: Border.all(color: isLeader ? const Color(0xFF8D63D8) : const Color(0xFF384DCC)),
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 7, offset: Offset(0, 3))],
                    ),
                    child: InkWell(
                      onTap: () => widget.onMemberTap?.call(member),
                      borderRadius: BorderRadius.circular(13),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                        child: Row(children: [
                          _MemberAvatar(member: member, radius: 24),
                          const SizedBox(width: 11),
                          Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900))),
                          if (member['is_banned'] == 1 || member['is_banned'] == true) const Text('🚫'),
                  if (isLeader) Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF090711), Color(0xFF3A155B), Color(0xFF160D25)]),
                              borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFB78AE8), width: 1),
                              boxShadow: const [BoxShadow(color: Color(0x887D42B9), blurRadius: 8), BoxShadow(color: Color(0xAA000000), blurRadius: 3, offset: Offset(1, 2))],
                            ),
                            child: const Text('LEADER', style: TextStyle(color: Colors.white, fontSize: 10, letterSpacing: .8, fontWeight: FontWeight.w900)),
                          ),
                          if (!isLeader && isDeputy)
                            _roleBadge('deputy', () => _openCrewMemberActions(member, currentRole: 'deputy')),
                          if (!isLeader && isIncharge)
                            _roleBadge('incharge', () => _openCrewMemberActions(member, currentRole: 'incharge')),
                          if (widget.isOwner && !isLeader && !isDeputy && !isIncharge)
                            Padding(
                              padding: const EdgeInsets.only(left: 9),
                              child: InkWell(
                                onTap: () => _openCrewMemberActions(member),
                                borderRadius: BorderRadius.circular(30),
                                child: Container(
                                  width: 40, height: 40,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(colors: [Color(0xFFFFF1A8), Color(0xFFFFC32B), Color(0xFF9C5A00)]),
                                    border: Border.fromBorderSide(BorderSide(color: Color(0xFFFFE28A), width: 1.4)),
                                    boxShadow: [BoxShadow(color: Color(0x99FFC52E), blurRadius: 9, spreadRadius: 1)],
                                  ),
                                  child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFF704000), size: 23),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
      ),
    ]);
  }

  Widget _aboutContent() {
    final ownerPublicId = (widget.room['owner_public_id'] ?? '').toString();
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
      _panel(child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 82),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF132E43), Color(0xFF174A70)]), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFF2B739B))),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('Club', style: TextStyle(color: Color(0xFF91B6CE), fontSize: 13, fontWeight: FontWeight.w900)),
          const SizedBox(height: 7),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFE6A3), Color(0xFFFFD166), Color(0xFFB8862B)]), borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFFFF1C2))), child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text(_clubName.isEmpty ? '—' : _clubName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 13, fontWeight: FontWeight.w900))), if (widget.isOwner) GestureDetector(onTap: _saving ? null : () => _editText(title: 'Club Name (30-day cooldown)', initial: _clubName, maxLength: 6, onSave: (value) => _saveRoomSettings(clubName: value)), child: const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.edit_rounded, color: Color(0xFF8A3B12), size: 15))) ])),
        ]),
      )),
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

class _RoomMembersPage extends StatelessWidget {
  final List<Map<String, dynamic>> members;
  final ValueChanged<Map<String, dynamic>>? onMemberTap;
  final VoidCallback? onControls;
  final ValueChanged<Map<String, dynamic>>? onModerate;
  const _RoomMembersPage({required this.members, this.onMemberTap, this.onControls, this.onModerate});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF080D48),
    appBar: AppBar(backgroundColor: const Color(0xFF080D48), foregroundColor: Colors.white, title: const Text('In Room Now'), actions: [if (onControls != null) IconButton(tooltip: 'Crew Sitting', icon: const Icon(Icons.groups_rounded), onPressed: onControls)]),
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
              onTap: onModerate != null ? () => onModerate!(member) : onMemberTap == null ? null : () => onMemberTap!(member),
              borderRadius: BorderRadius.circular(15),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Row(children: [
                  _MemberAvatar(member: member, radius: 23),
                  const SizedBox(width: 11),
                  Expanded(child: Text((member['name'] ?? 'Player').toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                  if (member['is_banned'] == 1 || member['is_banned'] == true) const Text('🚫'),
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

class _RoomStarPainter extends CustomPainter {
  const _RoomStarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x6689DFFF);
    const stars = <Offset>[
      Offset(.08, .10), Offset(.22, .18), Offset(.39, .07),
      Offset(.57, .15), Offset(.76, .08), Offset(.91, .21),
      Offset(.14, .42), Offset(.34, .34), Offset(.66, .39),
      Offset(.84, .48), Offset(.06, .72), Offset(.27, .83),
      Offset(.49, .69), Offset(.72, .82), Offset(.94, .72),
    ];
    for (var i = 0; i < stars.length; i++) {
      final point = Offset(stars[i].dx * size.width, stars[i].dy * size.height);
      canvas.drawCircle(point, i % 3 == 0 ? 1.6 : 1.0, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RoomStarPainter oldDelegate) => false;
}

class _HeaderAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool flipHorizontal;

  const _HeaderAction({
    required this.icon,
    required this.onTap,
    this.flipHorizontal = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 7),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        width: 43,
        height: 43,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF805221), Color(0xFF38200F), Color(0xFF1C1009)]),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFFFD479), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x77E9A83B), blurRadius: 8), BoxShadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(1, 3))],
        ),
        child: Center(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()..scaleByDouble(flipHorizontal ? -1.0 : 1.0, 1.0, 1.0, 1.0),
            child: Icon(icon, color: const Color(0xFFFFD479), size: 24),
          ),
        ),
      ),
    ),
  );
}

class _MemberAvatar extends StatelessWidget {
  final Map<String, dynamic> member;
  final double radius;
  const _MemberAvatar({required this.member, required this.radius});
  @override
  Widget build(BuildContext context) {
    final photo = (member['photo_url'] ?? member['sender_photo_url'] ?? '').toString().trim();
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF293A92)),
      clipBehavior: Clip.antiAlias,
      child: photo.isEmpty
          ? const Icon(Icons.person, color: Colors.white, size: 20)
          : Image.network(
              photo,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const Icon(Icons.person, color: Colors.white, size: 20),
            ),
    );
  }
}


class _RoomComposer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final Map<String, dynamic>? replyTo;
  final VoidCallback onSend;
  final VoidCallback onCancelReply;
  final ValueChanged<String> onAction;
  final bool micOn;

  const _RoomComposer({
    required this.controller,
    required this.focusNode,
    required this.replyTo,
    required this.onSend,
    required this.onCancelReply,
    required this.onAction,
    required this.micOn,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),

      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (replyTo != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xF01A100A),
                  border: const Border(
                    left: BorderSide(
                      color: Color(0xFFE8B85E),
                      width: 3,
                    ),
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (replyTo!['sender_name'] ?? 'User').toString(),
                            style: const TextStyle(
                              color: Color(0xFF35C9E8),
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            (replyTo!['message'] ?? '').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onCancelReply,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),

            // MUSIC, MORE AND MESSAGE - VERTICAL CONTROLS
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ComposerIcon(
                      icon: Icons.music_note_rounded,
                      color: Colors.white,
                      label: 'Music',
                      onTap: onAction,
                    ),
                    _ComposerIcon(
                      icon: Icons.more_horiz_rounded,
                      color: Colors.white,
                      label: 'More',
                      onTap: onAction,
                    ),
                    const RoomNotificationsButton(),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 5),

            // MESSAGE BAR WITH MIC, SPEAKER, EMOJI, GIFT AND SEND
            Container(
              decoration: BoxDecoration(
                color: const Color(0xF01A100A),
                border: Border.all(color: const Color(0xFFE8B85E), width: 1.5),
                borderRadius: BorderRadius.circular(28),
              ),
              constraints: const BoxConstraints(
                minHeight: 48,
                maxHeight: 116,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 7,
                vertical: 4,
              ),

              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 500,
                      buildCounter: (
                        context, {
                        required currentLength,
                        required isFocused,
                                                  maxLength,
                      }) => null,
                      textInputAction: TextInputAction.send,
                      onEditingComplete: () {},
                      onSubmitted: (_) => onSend(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      cursorColor: const Color(0xFF35C9E8),
                      decoration: const InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Message...',
                        hintStyle: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),

                  _ComposerIcon(
                    icon: micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                    color: micOn ? const Color(0xFF35E8F0) : Colors.white,
                    label: 'Mic',
                    onTap: onAction,
                  ),
                  _ComposerIcon(
                    icon: Icons.volume_up_rounded,
                    color: Colors.white,
                    label: 'Speaker',
                    onTap: onAction,
                  ),
                  _ComposerIcon(
                    icon: Icons.emoji_emotions_rounded,
                    color: Colors.white,
                    label: 'Emoji',
                    onTap: onAction,
                  ),
                  _ComposerIcon(
                    icon: Icons.card_giftcard_rounded,
                    color: Colors.white,
                    label: 'Gift',
                    onTap: onAction,
                  ),
                  IconButton(
                    onPressed: onSend,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 38,
                    ),
                    icon: const Icon(
                      Icons.send_rounded,
                      color: Color(0xFF35C9E8),
                      size: 22,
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

class _RoomChatMessage extends StatelessWidget {
  final Map<String, dynamic> message;
  final VoidCallback onTap;
  const _RoomChatMessage({required this.message, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final photo = (message['sender_photo_url'] ?? '').toString();
    final name = (message['sender_name'] ?? 'User').toString();
    final replyName = (message['reply_sender_name'] ?? '').toString();
    final replyText = (message['reply_message'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(radius: 18, backgroundColor: const Color(0xFF243A88), backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null, child: photo.isEmpty ? const Icon(Icons.person_rounded, color: Colors.white, size: 18) : null),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(color: Color(0xFF35C9E8), fontSize: 12, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 310),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: const Color(0x88101755), border: Border.all(color: const Color(0x5535C9E8), width: 1), borderRadius: BorderRadius.circular(13)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (replyText.isNotEmpty) Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
                  decoration: BoxDecoration(color: const Color(0x661B2B79), border: const Border(left: BorderSide(color: Color(0xFF35C9E8), width: 3)), borderRadius: BorderRadius.circular(6)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(replyName, style: const TextStyle(color: Color(0xFF35C9E8), fontWeight: FontWeight.w900, fontSize: 10)),
                    Text(replyText, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  ]),
                ),
                Text((message['message'] ?? '').toString(), style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.3)),
              ]),
            ),
          ),
        ])),
      ]),
    );
  }
}

class _RoomPowerOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _RoomPowerOption({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8FFFF8), Color(0xFF19D9D0), Color(0xFF008CBA)]), border: Border.all(color: const Color(0xFF8FFFF8), width: 2), boxShadow: const [BoxShadow(color: Color(0xCC20E6F2), blurRadius: 22), BoxShadow(color: Color(0xAA001A5A), blurRadius: 8, offset: Offset(0, 5))]),
        child: Icon(icon, color: Colors.white, size: 54),
      ),
      const SizedBox(height: 7),
      Text(label, style: const TextStyle(color: Color(0xFF35E8F0), fontSize: 23, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xFF00DFFF), blurRadius: 12)])),
    ]),
  );
}

class _MicSpeakingGlow extends StatefulWidget {
  const _MicSpeakingGlow();
  @override
  State<_MicSpeakingGlow> createState() => _MicSpeakingGlowState();
}

class _MicSpeakingGlowState extends State<_MicSpeakingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulse,
    builder: (context, child) {
      final scale = 0.96 + (_pulse.value * 0.09);
      final opacity = 0.55 + (_pulse.value * 0.40);
      return Transform.scale(
        scale: scale,
        child: Stack(
          alignment: Alignment.center,
          children: List.generate(3, (index) {
            final diameter = 70.0 + (index * 4.0);
            return Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: opacity - (index * 0.16)),
                  width: index == 0 ? 2.0 : 1.25,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.24 - (index * 0.045)),
                    blurRadius: 7 + (index * 3),
                    spreadRadius: 1,
                  ),
                ],
              ),
            );
          }),
        ),
      );
    },
  );
}

class _RoomSoundWave extends StatefulWidget {
  const _RoomSoundWave();
  @override
  State<_RoomSoundWave> createState() => _RoomSoundWaveState();
}

class _RoomSoundWaveState extends State<_RoomSoundWave> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..repeat();
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => SizedBox(height: 18, child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: List.generate(7, (index) {
      final phase = (_controller.value * math.pi * 2) + (index * .78);
      final barHeight = 4.0 + ((math.sin(phase) + 1) * 5.5);
      return Container(width: 2.5, height: barHeight, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(color: const Color(0xFF35E8F0), borderRadius: BorderRadius.circular(3), boxShadow: const [BoxShadow(color: Color(0xFF20DFFF), blurRadius: 4)]));
    }))),
  );
}

class _ComposerIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final ValueChanged<String> onTap;
  const _ComposerIcon({required this.icon, required this.color, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 38, height: 40,
    child: Tooltip(message: label, child: InkWell(
      borderRadius: BorderRadius.circular(12), onTap: () => onTap(label),
      child: Container(margin: const EdgeInsets.all(2), decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF805221), Color(0xFF38200F), Color(0xFF1C1009)]),
        borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFFE8B85E), width: 1.2),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 3, offset: Offset(1, 2))]),
        child: Icon(icon, color: color == Colors.white ? const Color(0xFFFFD479) : color, size: 22),
      ),
    )),
  );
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
   


 


class _RoomCodeRequired implements Exception {}
class _RoomKicked implements Exception {}

Future<Map<String, dynamic>> _roomControlHttp(String roomId, String operation,
    Map<String, dynamic> extra, {String path = '/rooms/moderation'}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) throw Exception('Please sign in again.');
  final token = await user.getIdToken();
  final response = await http.post(
    Uri.https('hapi-tash-api.hamzajarar67.workers.dev', path),
    headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
    body: jsonEncode({'roomId': roomId, 'operation': operation, ...extra}),
  ).timeout(const Duration(seconds: 12));
  final data = jsonDecode(response.body);
  if (data is! Map) throw Exception('Invalid server response');
  if (data['kicked'] == true) throw _RoomKicked();
  if (data['codeRequired'] == true) throw _RoomCodeRequired();
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception(data['error'] ?? 'Request failed');
  }
  return Map<String, dynamic>.from(data);
}

Future<String?> _askRoomCode(BuildContext context) async {
  String code = '';
  return showDialog<String>(context: context, builder: (ctx) => StatefulBuilder(
    builder: (ctx, refresh) => AlertDialog(
      title: const Text('Room Lock'),
      content: TextField(
        keyboardType: TextInputType.number, maxLength: 8, autofocus: true,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (v) => refresh(() => code = v),
        decoration: const InputDecoration(labelText: 'Enter 8 digit room code'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(onPressed: code.length == 8 ? () => Navigator.pop(ctx, code) : null,
          child: const Text('Continue')),
      ],
    ),
  ));
}

class _RoomControlPage extends StatefulWidget {
  final String roomId;
  final List<Map<String, dynamic>> members;
  final List permissions;
  const _RoomControlPage({required this.roomId, required this.members, required this.permissions});
  @override
  State<_RoomControlPage> createState() => _RoomControlPageState();
}

class _RoomControlPageState extends State<_RoomControlPage> {
  static const labels = <String, String>{
    'give_mic': 'Give Mic', 'remove_mic': 'Remove Mic', 'mute_mic': 'Mute Mic',
    'invite_mic': 'Invite to Mic', 'kick': 'Kick from Room', 'ban': 'Band User',
    'unban': 'Unband User', 'room_lock': 'Room Lock', 'view_records': 'View Room Record',
    'invite_crew': 'Invite Crew',
  };
  bool busy = false;
  bool _leader = false;
  List<dynamic> _permissions = [];
  bool locked = false;
  String role = 'deputy';
  String recordFilter = 'ban';
  final Map<String, bool> values = {};
  List<Map<String, dynamic>> records = [];
  String? section;
  bool get leader => _leader;
  bool can(String p) => leader || _permissions.contains(p);
  Future<Map<String, dynamic>> call(String op, [Map<String, dynamic> extra = const {}]) =>
      _roomControlHttp(widget.roomId, op, extra);
  void notice(Object e) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }
  @override
  void initState() {
    super.initState();
    _permissions = List<dynamic>.from(widget.permissions);
    _leader = widget.members.any((m) => (m['is_me'] == 1 || m['is_me'] == true) && (m['is_owner'] == 1 || m['is_owner'] == true));
    _loadAccess();
  }
  Future<void> _loadAccess() async {
    setState(() => busy = true);
    try {
      final r = await call('access');
      if (mounted) {
  setState(() {
    _leader = r['role'] == 'leader';
    _permissions = List<dynamic>.from(r['permissions'] as List? ?? const []);
  });
}
    } catch (e) {
      if (mounted) setState(() { _leader = false; _permissions = []; });
      notice(e);
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> open(String name) async {
    if (busy) return;
    if (name == 'Room Lock') {
      try {
        final r = await call('lock_status');
        if (!mounted) return;
        final isLocked = r['locked'] == true;
        String? code;
        if (isLocked) {
          final choice = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
            title: const Text('Room Lock'),
            content: const Text('Unlock this room?'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Unlock'))],
          ));
          if (choice != true || !mounted) return;
        } else {
          code = await _askRoomCode(context);
          if (code == null || !mounted) return;
        }
        await call('lock', {'enabled': !isLocked, if (code != null) 'code': code});
        if (mounted) setState(() => locked = !isLocked);
        notice(isLocked ? 'Room unlocked' : 'Room locked');
      } catch (e) { notice(e); }
      return;
    }
    setState(() { busy = true; section = name; });
    try {
      if (name == 'Leader Permission') {
        final r = await call('permissions');
        values.clear();
        for (final item in (r['permissions'] as List? ?? []).whereType<Map>()) {
          values['${item['role']}:${item['permission']}'] = item['enabled'] == 1;
        }
      } else {
        final r = await call('records');
        records = (r['records'] as List? ?? []).whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (e) { notice(e); if (mounted) setState(() => section = null); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> toggle(String targetRole, String key, bool value) async {
    if (busy) return;
    final k = '$targetRole:$key';
    setState(() => busy = true);
    try {
      await call('set_permission', {'role': targetRole, 'permission': key, 'enabled': value});
      if (mounted) setState(() => values[k] = value);
    } catch (e) { notice(e); }
    finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> restore(Map<String, dynamic> r, String action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await call('action', {'action': action, 'userUid': r['target_uid']});
      final result = await call('records');
      if (mounted) {
        setState(() => records = (result['records'] as List? ?? []).whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e)).toList());
      }
    } catch (e) { notice(e); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) {
    final s = section;
    return PopScope(canPop: s == null, onPopInvokedWithResult: (didPop, result) {
      if (!didPop && s != null) { setState(() => section = null); }
    }, child: Scaffold(
      backgroundColor: const Color(0xFF080D48),
      appBar: AppBar(backgroundColor: const Color(0xFF080D48), foregroundColor: Colors.white,
        title: Text(s ?? 'Room Setting'),
        leading: BackButton(onPressed: () { if (s != null) { setState(() => section = null); } else { Navigator.pop(context); } })),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        if (s == null) ...[
          if (leader) _settingBox('Leader Permission', () => open('Leader Permission')),
          if (can('view_records')) _settingBox('Room Record', () => open('Room Record')),
          if (can('kick')) _settingBox('Kick from Room', () => open('Kick from Room Record')),
          if (can('ban') || can('unban')) _settingBox('Ban / Unban', () => open('Band / Unband')),
          if (can('room_lock')) _settingBox('Room Lock', () => open('Room Lock')),
        ] else if (s == 'Leader Permission') ...[
          for (final r in ['deputy', 'incharge']) ...[
            Padding(padding: const EdgeInsets.all(8), child: Text(
              r == 'deputy' ? 'Deputy' : 'Incharge',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
            for (final e in labels.entries)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(color: const Color(0xFF142B45), borderRadius: BorderRadius.circular(8)),
                child: SwitchListTile(
                  title: Text(e.value, style: const TextStyle(color: Colors.white)),
                  value: values['$r:${e.key}'] ?? false,
                  activeThumbColor: Colors.green, inactiveThumbColor: Colors.red,
                  onChanged: busy ? null : (v) => toggle(r, e.key, v)),
              ),
          ],
        ] else ...[
          if (s == 'Room Record') Row(children: [
            for (final f in ['ban','kick','remove_mic'])
              Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2),
                child: ChoiceChip(label: Text(f == 'remove_mic' ? 'Mic Remove' : f == 'ban' ? 'Ban' : 'Kick',
                  style: const TextStyle(fontSize: 11)), selected: recordFilter == f,
                  onSelected: (_) => setState(() => recordFilter = f)))),
          ]),
          if (s == 'Kick from Room Record' || s == 'Band / Unband')
            Padding(padding: const EdgeInsets.all(8), child: Text(s == 'Kick from Room Record' ? 'Kick Crew' : 'Banned Users',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
          for (final r in records)
            if ((s == 'Room Record' && r['action'] == recordFilter) ||
                (s == 'Kick from Room Record' && r['action'] == 'kick' && r['active'] == 1) ||
                (s == 'Band / Unband' && r['action'] == 'ban' && r['active'] == 1))
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: const Color(0xFF142B45), borderRadius: BorderRadius.circular(8)),
                child: ListTile(textColor: Colors.white,
                  leading: _MemberAvatar(member: r, radius: 22),
                  title: Text((r['name'] ?? 'User').toString()),
                  subtitle: Text('${r['actor_role']} • ${r['actor_name'] ?? 'Unknown'}\n${r['created_at'] ?? ''}'),
                  trailing: s == 'Kick from Room Record' && can('kick')
                    ? TextButton(style: TextButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                        onPressed: busy ? null : () => restore(r, 'unkick'), child: const Text('Unkick'))
                    : s == 'Band / Unband' && can('unban')
                      ? TextButton(style: TextButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                          onPressed: busy ? null : () => restore(r, 'unban'), child: const Text('Unban')) : null),
              ),
          if (!records.any((r) => (s == 'Room Record' && r['action'] == recordFilter) ||
                (s == 'Kick from Room Record' && r['action'] == 'kick' && r['active'] == 1) ||
                (s == 'Band / Unband' && r['action'] == 'ban' && r['active'] == 1)))
            const Padding(padding: EdgeInsets.all(12), child: Text('No records found.', style: TextStyle(color: Colors.white70))),
        ],
      ]),
    ));
  }
  Widget _settingBox(String title, VoidCallback onTap) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(color: const Color(0xFF142B45), borderRadius: BorderRadius.circular(8)),
    child: ListTile(title: Text(title, style: const TextStyle(color: Colors.white)), onTap: busy ? null : onTap),
  );

  Future<void> memberActions(Map<String, dynamic> m) async {
    final uid = (m['user_uid'] ?? '').toString();
    if (uid.isEmpty || m['is_me'] == 1 || m['is_me'] == true || m['is_owner'] == 1 || m['is_owner'] == true) return;
    final action = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
      title: Text((m['name'] ?? 'Member').toString()),
      children: [
        for (final e in {'kick':'Kick from Room','ban':'Band User','remove_mic':'Remove Mic','mute_mic':'Mute Mic','give_mic':'Give Mic'}.entries)
          if (can(e.key)) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, e.key), child: Text(e.value)),
      ],
    ));
    if (action == null || !mounted) return;
    int? seat;
    if (action == 'give_mic') {
      seat = await showDialog<int>(context: context, builder: (ctx) => SimpleDialog(
        title: const Text('Choose mic seat'),
        children: [for (var i = 1; i <= 15; i++)
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, i), child: Text('Mic $i'))],
      ));
      if (seat == null || !mounted) return;
    }
    try { await call('action', {'action': action, 'userUid': uid, if (seat != null) 'seatNo': seat}); notice('Action saved'); }
    catch (e) { notice(e); }
  }
}


class _CrewClubImagePage extends StatelessWidget {
  const _CrewClubImagePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF075B9F),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Image.asset(
                'assets/crew_club/crew_club.png',
                fit: BoxFit.contain,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => const Center(
                  child: Text('Crew Club image not found',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Material(
                color: const Color(0xAA064A96),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoyalStallionRoomEntry extends StatefulWidget {
  final Map<String, dynamic> member;

  const _RoyalStallionRoomEntry({
    super.key,
    required this.member,
  });

  @override
  State<_RoyalStallionRoomEntry> createState() =>
      _RoyalStallionRoomEntryState();
}

class _RoyalStallionRoomEntryState
    extends State<_RoyalStallionRoomEntry> {
  late final VideoPlayerController _video;
  bool _ready = false;

  @override
  void initState() {
    super.initState();

    _video = VideoPlayerController.asset(
      'assets/entries/royal_stallion.mp4',
    );

    _start();
  }

  Future<void> _start() async {
    try {
      await _video.initialize();
      if (!mounted) return;

      await _video.setLooping(false);
      await _video.setVolume(1.0);

      if (!mounted) return;
      setState(() => _ready = true);

      await _video.play();
    } catch (_) {}
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name =
        widget.member['name']?.toString() ?? 'User';

    final id =
        widget.member['public_id']?.toString() ?? '';

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_ready)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _video.value.size.width,
                height: _video.value.size.height,
                child: VideoPlayer(_video),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            top: 100,
            child: Row(
              children: [
                _MemberAvatar(
                  member: widget.member,
                  radius: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.amber,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          shadows: [
                            Shadow(
                              color: Colors.black,
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'ID: $id • is coming',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
