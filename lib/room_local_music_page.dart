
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
      await music.initialize();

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
            onPressed: loading ? null : loadFolders,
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

class LocalFolderSongsPage extends StatefulWidget {
  final String name;
  final List<RoomMusicSong> songs;

  const LocalFolderSongsPage({
    super.key,
    required this.name,
    required this.songs,
  });

  @override
  State<LocalFolderSongsPage> createState() =>
      _LocalFolderSongsPageState();
}

class _LocalFolderSongsPageState
    extends State<LocalFolderSongsPage> {
  final music = RoomMusicService.instance;
  bool adding = false;

  bool isAdded(RoomMusicSong song) {
    return music.songs.value.any(
      (item) => item.path == song.path,
    );
  }

  Future<void> addSingleSong(RoomMusicSong song) async {
    if (adding || isAdded(song)) return;

    setState(() => adding = true);

    try {
      await music.addSong(song);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Song added to My Music'),
          duration: Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Add failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => adding = false);
      }
    }
  }

  Future<void> addAllSongs() async {
    if (adding) return;

    setState(() => adding = true);

    int added = 0;

    try {
      for (final song in widget.songs) {
        if (!isAdded(song)) {
          await music.addSong(song);
          added++;
        }
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            added == 0
                ? 'All songs already added'
                : '$added songs added to My Music',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Add failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => adding = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF061747),
      appBar: AppBar(
        backgroundColor: const Color(0xFF075B9F),
        foregroundColor: Colors.white,
        title: Text(widget.name),
      ),
      body: ValueListenableBuilder<List<RoomMusicSong>>(
        valueListenable: music.songs,
        builder: (context, savedSongs, child) {
          final allAdded = widget.songs.isNotEmpty &&
              widget.songs.every(
                (song) => savedSongs.any(
                  (item) => item.path == song.path,
                ),
              );

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: allAdded
                          ? Colors.green
                          : const Color(0xFF075B9F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                      ),
                    ),
                    onPressed: adding ||
                            allAdded ||
                            widget.songs.isEmpty
                        ? null
                        : addAllSongs,
                    icon: Icon(
                      allAdded
                          ? Icons.check_circle
                          : Icons.library_add,
                    ),
                    label: Text(
                      adding
                          ? 'Adding...'
                          : allAdded
                              ? 'All Added'
                              : 'Add All Songs',
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: widget.songs.length,
                  itemBuilder: (context, index) {
                    final song = widget.songs[index];

                    final added = savedSongs.any(
                      (item) => item.path == song.path,
                    );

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
                          tooltip: added
                              ? 'Added'
                              : 'Add Song',
                          icon: Icon(
                            added
                                ? Icons.check_circle
                                : Icons.add_circle,
                            color: added
                                ? Colors.greenAccent
                                : Colors.white,
                            size: 30,
                          ),
                          onPressed: added || adding
                              ? null
                              : () => addSingleSong(song),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
