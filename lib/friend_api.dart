import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class FriendApi {
  static const String baseUrl =
      'https://hapi-tash-api.hamzajarar67.workers.dev';

  static Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    final token = await user.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Firebase token not available.');
    }

    final uri = Uri.parse('$baseUrl$path');

    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };

    late http.Response response;

    switch (method) {
      case 'GET':
        response = await http.get(uri, headers: headers);
        break;

      case 'POST':
        response = await http.post(
          uri,
          headers: headers,
          body: jsonEncode(body ?? {}),
        );
        break;

      case 'PATCH':
        response = await http.patch(
          uri,
          headers: headers,
          body: jsonEncode(body ?? {}),
        );
        break;

      default:
        throw Exception('Unsupported request method.');
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map) {
      throw Exception('Invalid server response.');
    }

    final data = Map<String, dynamic>.from(decoded);

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        data['ok'] == false) {
      throw Exception(
        data['error'] ?? 'Friend API request failed.',
      );
    }

    return data;
  }

  // =========================
  // FRIEND REQUEST SYSTEM
  // =========================

  static Future<Map<String, dynamic>> sendFriendRequest(
    String publicId,
  ) {
    return _request(
      'POST',
      '/friends/request',
      body: {'publicId': publicId},
    );
  }

  static Future<Map<String, dynamic>> getFriendRequests() {
    return _request('GET', '/friends/requests');
  }

  static Future<Map<String, dynamic>> getFriendRequestCount() {
    return _request('GET', '/friends/requests/count');
  }

  // Marks only the pending requests that exist when
  // the requests screen opens. New requests remain unread.
  static Future<Map<String, dynamic>> markFriendRequestsRead() {
    return _request(
      'POST',
      '/friends/requests/read',
      body: {},
    );
  }

  static Future<Map<String, dynamic>> respondToFriendRequest({
    required int requestId,
    required String action,
  }) {
    return _request(
      'POST',
      '/friends/respond',
      body: {
        'requestId': requestId,
        'action': action,
      },
    );
  }

  static Future<Map<String, dynamic>> getFriends() {
    return _request('GET', '/friends');
  }

  static Future<Map<String, dynamic>> getFriendStatus(
    String publicId,
  ) {
    final encodedId = Uri.encodeQueryComponent(publicId);

    return _request(
      'GET',
      '/friends/status?publicId=$encodedId',
    );
  }

  // Fetches the signed-in user's own profile.
  static Future<Map<String, dynamic>> getMyProfile() {
    return _request('GET', '/profile/me');
  }

  // Fetches the searched player's public profile.
  static Future<Map<String, dynamic>> getUserProfile(
    String publicId,
  ) {
    final encodedId = Uri.encodeQueryComponent(publicId);

    return _request(
      'GET',
      '/profile?publicId=$encodedId',
    );
  }

  // Save a nickname visible only to the signed-in user.
  // Pass an empty nickname to remove the private nickname.
  static Future<Map<String, dynamic>> saveFriendNickname({
    required String publicId,
    required String nickname,
  }) {
    return _request(
      'POST',
      '/friends/nickname',
      body: {
        'publicId': publicId,
        'nickname': nickname,
      },
    );
  }

  // Remove the friendship only. The Worker preserves chat history/accounts.
  static Future<Map<String, dynamic>> deleteFriend(String publicId) {
    return _request(
      'POST',
      '/friends/delete',
      body: {'publicId': publicId},
    );
  }


  // =========================
  // ROOM SYSTEM
  // =========================

  static Future<Map<String, dynamic>> getRooms({
    String tab = 'all',
    String search = '',
  }) {
    final query = <String, String>{'tab': tab};
    if (search.trim().isNotEmpty) query['search'] = search.trim();
    return _request('GET', '/rooms?${Uri(queryParameters: query).query}');
  }

  static Future<Map<String, dynamic>> createRoom({
    required String roomName,
    required String country,
    required String description,
  }) {
    return _request(
      'POST',
      '/rooms/create',
      body: {'roomName': roomName, 'country': country, 'description': description},
    );
  }

  static Future<Map<String, dynamic>> getRoomDetails(String roomId) {
    final encodedId = Uri.encodeQueryComponent(roomId);
    return _request('GET', '/rooms/detail?roomId=$encodedId');
  }

  static Future<Map<String, dynamic>> followRoom({
    required String roomId,
    bool follow = true,
  }) {
    return _request(
      'POST',
      '/rooms/follow',
      body: {'roomId': roomId, 'action': follow ? 'follow' : 'unfollow'},
    );
  }

  static Future<Map<String, dynamic>> joinRoom(String roomId) {
    return _request('POST', '/rooms/join', body: {'roomId': roomId});
  }

  // Entering and remaining in a room updates live presence only.
  static Future<Map<String, dynamic>> enterRoom(String roomId) {
    return _request('POST', '/rooms/enter', body: {'roomId': roomId});
  }

  static Future<Map<String, dynamic>> heartbeatRoom(String roomId) {
    return _request('POST', '/rooms/heartbeat', body: {'roomId': roomId});
  }

  // Exiting removes live presence but deliberately keeps Crew membership.
  static Future<Map<String, dynamic>> exitRoom(String roomId) {
    return _request('POST', '/rooms/exit', body: {'roomId': roomId});
  }

  static Future<Map<String, dynamic>> getRoomChat(String roomId) {
    final encodedId = Uri.encodeQueryComponent(roomId);
    return _request('GET', '/rooms/chat?roomId=$encodedId');
  }

  static Future<Map<String, dynamic>> sendRoomChatMessage({
    required String roomId,
    required String message,
    int? replyToId,
  }) {
    return _request('POST', '/rooms/chat/send', body: {
      'roomId': roomId,
      'message': message,
      if (replyToId != null) 'replyToId': replyToId,
    });
  }

  static Future<Map<String, dynamic>> updateRoomChatTyping({
    required String roomId,
    required bool isTyping,
  }) {
    return _request('POST', '/rooms/chat/typing', body: {
      'roomId': roomId,
      'isTyping': isTyping,
    });
  }

  static Future<Map<String, dynamic>> getRoomChatTyping(String roomId) {
    final encodedId = Uri.encodeQueryComponent(roomId);
    return _request('GET', '/rooms/chat/typing?roomId=$encodedId');
  }

  // Backwards-compatible alias for older call sites.
  static Future<Map<String, dynamic>> leaveRoom(String roomId) {
    return exitRoom(roomId);
  }

  static Future<Map<String, dynamic>> updateRoomDescription({
    required String roomId,
    required String description,
  }) {
    return _request(
      'PATCH',
      '/rooms/description',
      body: {'roomId': roomId, 'description': description},
    );
  }

  static Future<Map<String, dynamic>> setRoomCrewRole({
    required String roomId,
    required String userUid,
    required String role,
  }) {
    return _request('POST', '/rooms/crew/role', body: {
      'roomId': roomId, 'userUid': userUid, 'role': role,
    });
  }

  static Future<Map<String, dynamic>> removeRoomCrewRole({
    required String roomId,
    required String userUid,
    required String role,
  }) {
    return _request('POST', '/rooms/crew/role/remove', body: {
      'roomId': roomId, 'userUid': userUid, 'role': role,
    });
  }

  static Future<Map<String, dynamic>> removeRoomCrewMember({
    required String roomId,
    required String userUid,
  }) {
    return _request('POST', '/rooms/crew/remove', body: {
      'roomId': roomId, 'userUid': userUid,
    });
  }

  // Save owner-editable Room Profile fields permanently on the Worker.
  static Future<Map<String, dynamic>> updateRoomSettings({
    required String roomId,
    String? roomName,
    List<String>? languages,
    String? clubName,
    String? roomPhotoUrl,
  }) {
    return _request(
      'PATCH',
      '/rooms/settings',
      body: {
        'roomId': roomId,
        if (roomName != null) 'roomName': roomName,
        if (languages != null) 'languages': languages,
        if (clubName != null) 'clubName': clubName,
        if (roomPhotoUrl != null) 'roomPhotoUrl': roomPhotoUrl,
      },
    );
  }

  // =========================
  // PRIVATE MESSAGING SYSTEM
  // =========================

  // Send a text message to an accepted friend.
  static Future<Map<String, dynamic>> sendMessage({
    required String receiverPublicId,
    required String message,
    String? clientMessageId,
  }) {
    return _request(
      'POST',
      '/messages/send',
      body: {
        'receiverPublicId': receiverPublicId,
        'message': message,
        if (clientMessageId != null) 'clientMessageId': clientMessageId,
      },
    );
  }

  // Get all conversations and each friend's unread count.
  static Future<Map<String, dynamic>> getConversations() {
    return _request(
      'GET',
      '/messages/conversations',
    );
  }

  // Load chat history with one friend.
  static Future<Map<String, dynamic>> getChat(
    String otherPublicId,
  ) {
    final encodedId = Uri.encodeQueryComponent(otherPublicId);

    return _request(
      'GET',
      '/messages/chat?publicId=$encodedId',
    );
  }

  // Mark only this friend's incoming messages as read.
  static Future<Map<String, dynamic>> markChatRead(
    String otherPublicId,
  ) {
    return _request(
      'POST',
      '/messages/read',
      body: {
        'publicId': otherPublicId,
      },
    );
  }

  // Get total unread messages for the bottom Friend badge.
  static Future<Map<String, dynamic>> getMessageCount() {
    return _request(
      'GET',
      '/messages/count',
    );
  }

  // Get unread message counts separately for each friend.
  static Future<Map<String, dynamic>> getMessageUnread() {
    return _request(
      'GET',
      '/messages/unread',
    );
  }
}
