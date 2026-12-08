import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ProfileApi {
  static const String baseUrl =
      'https://hapi-tash-api.hamzajarar67.workers.dev';

  static String _cacheKey(String uid) => 'hapi_tash_profile_cache_$uid';

  static Map<String, dynamic> _decodeProfileResponse(http.Response response,
      {required String fallbackMessage}) {
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException('Invalid response');
      data = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw Exception('Server returned an invalid profile response.');
    }

    if (response.statusCode != 200 || data['ok'] != true) {
      throw Exception(data['error']?.toString() ?? fallbackMessage);
    }

    final rawProfile = data['profile'];
    if (rawProfile is! Map) {
      throw Exception('Server did not return your updated profile.');
    }
    return Map<String, dynamic>.from(rawProfile);
  }

  static Future<void> cacheMyProfile(Map<String, dynamic> profile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(user.uid), jsonEncode(profile));
  }

  static Future<Map<String, dynamic>?> getCachedMyProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_cacheKey(user.uid));
    if (cached == null || cached.isEmpty) return null;
    try {
      final decoded = jsonDecode(cached);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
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
    if (user == null) throw Exception('User is not logged in.');
    final token = await user.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw Exception('Firebase token not available.');
    }

    final response = await http
        .post(
          Uri.parse('$baseUrl/profile'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'name': user.displayName ?? ''}),
        )
        .timeout(const Duration(seconds: 25));

    final profile = _decodeProfileResponse(response,
        fallbackMessage: 'Unable to create or load profile.');
    await cacheMyProfile(profile);
    return profile;
  }

  static Future<Map<String, dynamic>> updateMyProfile({
    required Map<String, dynamic> fields,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User is not logged in.');
    if (fields.isEmpty) throw Exception('No profile changes were provided.');

    final token = await user.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw Exception('Firebase token not available.');
    }

    final response = await http
        .patch(
          Uri.parse('$baseUrl/profile'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(fields),
        )
        .timeout(const Duration(seconds: 30));

    final profile = _decodeProfileResponse(response,
        fallbackMessage: 'Unable to update profile.');

    // Do not report a photo save as successful unless the server confirms
    // that the same Cloudinary URL is now stored in the profile.
    if (fields.containsKey('photoUrl')) {
      final requestedUrl = fields['photoUrl']?.toString() ?? '';
      final savedUrl = (profile['photo_url'] ?? profile['photoUrl'] ?? '')
          .toString();
      if (requestedUrl.isNotEmpty && savedUrl != requestedUrl) {
        throw Exception(
            'Photo uploaded, but the server did not confirm the new profile photo.');
      }
    }

    await cacheMyProfile(profile);
    return profile;
  }
}
