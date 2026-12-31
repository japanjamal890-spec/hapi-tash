import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query_pluse/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RoomMusicSong {
  final String id;
  final String title;
  final String artist;
  final String path;

  const RoomMusicSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.path,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'path': path,
      };

  factory RoomMusicSong.fromJson(Map<String, dynamic> json) {
    return RoomMusicSong(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Unknown Song',
      artist: json['artist']?.toString() ?? 'Unknown Artist',
      path: json['path']?.toString() ?? '',
    );
  }
}

class RoomMusicService {
  RoomMusicService._();

  static final RoomMusicService instance = RoomMusicService._();

  static const String _storageKey = 'hapi_room_saved_music_v1';

  final AudioPlayer player = AudioPlayer();
  final OnAudioQuery _audioQuery = OnAudioQuery();

  final ValueNotifier<List<RoomMusicSong>> songs =
      ValueNotifier<List<RoomMusicSong>>([]);

  final ValueNotifier<RoomMusicSong?> currentSong =
      ValueNotifier<RoomMusicSong?>(null);

  final ValueNotifier<bool> loading = ValueNotifier<bool>(false);
  final ValueNotifier<bool> playing = ValueNotifier<bool>(false);

  final ValueNotifier<Duration> position =
      ValueNotifier<Duration>(Duration.zero);

  final ValueNotifier<Duration> duration =
      ValueNotifier<Duration>(Duration.zero);

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    player.playerStateStream.listen((state) {
      playing.value = state.playing;
    });

    player.positionStream.listen((value) {
      position.value = value;
    });

    player.durationStream.listen((value) {
      duration.value = value ?? Duration.zero;
    });

    player.currentIndexStream.listen((index) {
      if (index != null &&
          index >= 0 &&
          index < songs.value.length) {
        currentSong.value = songs.value[index];
      }
    });

    await _loadSavedSongs();
  }

  Future<void> _loadSavedSongs() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);

    if (saved == null || saved.isEmpty) return;

    try {
      final decoded = jsonDecode(saved) as List<dynamic>;

      songs.value = decoded
          .map(
            (item) => RoomMusicSong.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .where(
            (song) =>
                song.path.isNotEmpty &&
                File(song.path).existsSync(),
          )
          .toList();
    } catch (error) {
      debugPrint('Saved music loading error: $error');
      songs.value = [];
    }
  }

  Future<void> _saveSongs() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _storageKey,
      jsonEncode(
        songs.value.map((song) => song.toJson()).toList(),
      ),
    );
  }

  Future<bool> requestMusicPermission() async {
    try {
      if (!Platform.isAndroid) {
        return await _audioQuery.permissionsRequest();
      }

      final audioStatus = await Permission.audio.status;

      debugPrint('Audio permission status: $audioStatus');

      if (audioStatus.isGranted) {
        return true;
      }

      try {
        final queryPermission =
            await _audioQuery.permissionsStatus();

        if (queryPermission) {
          return true;
        }
      } catch (error) {
        debugPrint('Audio query permission check: $error');
      }

      final result = await Permission.audio.request();

      debugPrint('Audio permission request: $result');

      if (result.isGranted) {
        return true;
      }

      try {
        final queryResult =
            await _audioQuery.permissionsRequest();

        if (queryResult) {
          return true;
        }
      } catch (error) {
        debugPrint('Audio query permission request: $error');
      }

      final storageStatus = await Permission.storage.status;

      if (storageStatus.isGranted) {
        return true;
      }

      return false;
    } catch (error) {
      debugPrint('Music permission error: $error');
      return false;
    }
  }

  Future<List<RoomMusicSong>> scanPhoneSongs() async {
    loading.value = true;

    try {
      final permission = await requestMusicPermission();

      if (!permission) {
        throw Exception('Music library permission denied.');
      }

      final List<SongModel> result =
          await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      final List<RoomMusicSong> found = [];

      for (final item in result) {
        final String path = item.data;

        if (path.isEmpty || !File(path).existsSync()) {
          continue;
        }

        final String title = item.title.trim().isNotEmpty
            ? item.title
            : 'Unknown Song';

        final String artist =
            item.artist?.trim().isNotEmpty == true &&
                    item.artist != '<unknown>'
                ? item.artist!
                : 'Unknown Artist';

        found.add(
          RoomMusicSong(
            id: item.id.toString(),
            title: title,
            artist: artist,
            path: path,
          ),
        );
      }

      debugPrint('Phone songs found: ${found.length}');

      return found;
    } finally {
      loading.value = false;
    }
  }

  Future<int> addPhoneSongs() async {
    final found = await scanPhoneSongs();

    final existingPaths =
        songs.value.map((song) => song.path).toSet();

    final updated = [...songs.value];

    for (final song in found) {
      if (existingPaths.add(song.path)) {
        updated.add(song);
      }
    }

    songs.value = updated;
    await _saveSongs();

    return updated.length;
  }

  Future<void> addSong(RoomMusicSong song) async {
    if (songs.value.any((item) => item.path == song.path)) {
      return;
    }

    songs.value = [...songs.value, song];
    await _saveSongs();
  }

  Future<void> removeSong(String id) async {
    final updated =
        songs.value.where((song) => song.id != id).toList();

    if (currentSong.value?.id == id) {
      await stop();
      currentSong.value = null;
    }

    songs.value = updated;
    await _saveSongs();

    // Remove from the app list only.
    // Never delete the original phone audio file.
  }

  Future<void> playSong(RoomMusicSong song) async {
    try {
      if (!File(song.path).existsSync()) {
        throw Exception('Audio file not found.');
      }

      if (!songs.value.any((item) => item.path == song.path)) {
        await addSong(song);
      }

      final index = songs.value.indexWhere(
        (item) => item.path == song.path,
      );

      if (index < 0) {
        throw Exception('Song is not available in the music list.');
      }

      final playlist = ConcatenatingAudioSource(
        children: songs.value.map((item) {
          return AudioSource.uri(
            Uri.file(item.path),
            tag: MediaItem(
              id: item.id,
              title: item.title,
              artist: item.artist,
              album: 'Hapi Tash Music',
            ),
          );
        }).toList(),
      );

      await player.setAudioSource(
        playlist,
        initialIndex: index,
      );

      currentSong.value = song;
      position.value = Duration.zero;

      await player.play();
    } catch (error) {
      debugPrint('Music playback error: $error');
      rethrow;
    }
  }

  Future<void> togglePlayPause() async {
    if (player.playing) {
      await player.pause();
    } else if (player.audioSource != null) {
      await player.play();
    }
  }

  Future<void> next() async {
    if (player.hasNext) {
      await player.seekToNext();
    }
  }

  Future<void> previous() async {
    if (player.hasPrevious) {
      await player.seekToPrevious();
    } else {
      await player.seek(Duration.zero);
    }
  }

  Future<void> seek(Duration value) async {
    await player.seek(value);
  }

  Future<void> stop() async {
    await player.stop();
    position.value = Duration.zero;
    playing.value = false;
  }

  Future<void> turnMusicOff() async {
    await stop();
    currentSong.value = null;
  }
}
