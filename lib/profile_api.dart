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

  // Marks only the pending requests that exist when the requests screen opens.
  // New requests arriving afterwards remain unread.
  static Future<Map<String, dynamic>> markFriendRequestsRead() {
    return _request('POST', '/friends/requests/read', body: {});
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

  // Fetches the searched player's public profile (name and profile photo).
  static Future<Map<String, dynamic>> getUserProfile(String publicId) {
    final encodedId = Uri.encodeQueryComponent(publicId);

    return _request(
      'GET',
      '/profile?publicId=$encodedId',
    );
  }
}
