
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class ProfileApi {
  static const String baseUrl =
      'https://hapi-tash-api.hamzajarar67.workers.dev';

  static Future<Map<String, dynamic>> createOrGetMyProfile() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    final token = await user.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Firebase token not available.');
    }

    final response = await http.post(
      Uri.parse('$baseUrl/profile'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'name': user.displayName ?? '',
        'photoUrl': user.photoURL,
      }),
    );

    final Map<String, dynamic> data =
        jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode != 200 || data['ok'] != true) {
      throw Exception(
        data['error'] ?? 'Unable to create or load profile.',
      );
    }

    return Map<String, dynamic>.from(data['profile'] as Map);
  }

  static Future<Map<String, dynamic>> updateMyProfile({
    required Map<String, dynamic> fields,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    final token = await user.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Firebase token not available.');
    }

    final response = await http.patch(
      Uri.parse('$baseUrl/profile'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(fields),
    );

    final Map<String, dynamic> data =
        jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode != 200 || data['ok'] != true) {
      throw Exception(
        data['error'] ?? 'Unable to update profile.',
      );
    }

    return Map<String, dynamic>.from(data['profile'] as Map);
  }
}
