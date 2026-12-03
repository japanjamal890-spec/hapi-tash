
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ProfileApi {
  static const String baseUrl =
      'https://hapi-tash-api.hamzajarar67.workers.dev';

  static String _cacheKey(String uid) =>
      'hapi_tash_profile_cache_$uid';

  static Future<void> cacheMyProfile(
    Map<String, dynamic> profile,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _cacheKey(user.uid),
      jsonEncode(profile),
    );
  }

  static Future<Map<String, dynamic>?> getCachedMyProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_cacheKey(user.uid));

    if (cached == null || cached.isEmpty) return null;

    try {
      final decoded = jsonDecode(cached);

      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  static Future<String?> getCachedPublicId() async {
    final profile = await getCachedMyProfile();

    final id = profile?['public_id'] ?? profile?['publicId'];

    if (id == null || id.toString().isEmpty) return null;

    return id.toString();
  }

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

    final profile =
        Map<String, dynamic>.from(data['profile'] as Map);

    await cacheMyProfile(profile);

    return profile;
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

    final profile =
        Map<String, dynamic>.from(data['profile'] as Map);

    await cacheMyProfile(profile);

    return profile;
  }
}
