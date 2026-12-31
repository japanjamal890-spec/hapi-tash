import 'dart:io';

import 'package:flutter/material.dart';
import 'room_music_service.dart';

class RoomLocalMusicPage extends StatefulWidget {
  const RoomLocalMusicPage({super.key});

  @override
  State<RoomLocalMusicPage> createState() =>
      _RoomLocalMusicPageState();
}

class _RoomLocalMusicPageState
    extends State<RoomLocalMusicPage> {
  final music = RoomMusicService.instance;

  Map<String, List<RoomMusicSong>> folders = {};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadFolders();
  }

  Future<void> loadFolders() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final songs = await music.scanPhoneSongs();
      final Map<String, List<RoomMusicSong>> result = {};

      for (final song in songs) {
        final directory = File(song.path).parent.path;
        final parts = directory.split('/');
        final name = parts.last.isEmpty
            ? 'Other'
            : parts.last;

        result.putIfAbsent(name, () => []);
        result[name]!.add(song);
      }

      if (!mounted) return;

      setState(() {
        folders = result;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  Future<void> openFolder(String name) async {
    final songs = folders[name] ?? [];

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LocalFolderSongsPage(
          name: name,
          songs: songs,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = folders.keys.toList()..sort();

    return Scaffold(
      backgroundColor: const Color(0xFF061747),
      appBar: AppBar(
        backgroundColor: const Color(0xFF075B9F),
        foregroundColor: Colors.white,
        title: const Text('Local Upload'),
        actions: [
          IconButton(
            onPressed: loadFolders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : error != null
              ? Center(
                  child: Text(
                    error!,
                    style: const TextStyle(
                      color: Colors.white,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    ...names.map((name) {
                      return Card(
                        color: const Color(0xFF173F86),
                        child: ListTile(
                          leading: const Icon(
                            Icons.folder,
                            color: Colors.amber,
                            size: 36,
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${folders[name]!.length} songs',
                            style: const TextStyle(
                              color: Colors.white70,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            color: Colors.white,
                          ),
                          onTap: () => openFolder(name),
                        ),
                      );
                    }),
                    if (names.isEmpty)
                      const Center(
                        child: Text(
                          'No local songs found',
                          style: TextStyle(
                            color: Colors.white70,
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}

class LocalFolderSongsPage extends StatelessWidget {
  final String name;
  final List<RoomMusicSong> songs;

  const LocalFolderSongsPage({
    super.key,
    required this.name,
    required this.songs,
  });

  @override
  Widget build(BuildContext context) {
    final music = RoomMusicService.instance;

    return Scaffold(
      backgroundColor: const Color(0xFF061747),
      appBar: AppBar(
        backgroundColor: const Color(0xFF075B9F),
        foregroundColor: Colors.white,
        title: Text(name),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: songs.length,
        itemBuilder: (context, index) {
          final song = songs[index];

          return Card(
            color: const Color(0xFF173F86),
            child: ListTile(
              leading: const Icon(
                Icons.music_note,
                color: Colors.white,
              ),
              title: Text(
                song.title,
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
              trailing: IconButton(
                icon: const Icon(
                  Icons.add_circle,
                  color: Colors.white,
                ),
                onPressed: () async {
                  await music.addSong(song);

                  if (!context.mounted) return;

                  ScaffoldMessenger.of(context)
                      .showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Song added to My Music',
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
