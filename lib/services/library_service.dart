import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/song.dart';
import '../util.dart';

enum LibState { idle, scanning, ready, denied, error }

/// Lit les fichiers audio du telephone (les memes que ceux de Samsung Music).
class LibraryService extends ChangeNotifier {
  static const _ch = MethodChannel('sonoria/media');

  List<Song> songs = [];
  Map<String, Song> byKey = {};
  LibState state = LibState.idle;
  String? error;

  final Map<int, Future<Uint8List?>> _art = {};

  Future<bool> hasPermission() async {
    final sdk = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
    return sdk >= 33 ? await Permission.audio.isGranted : await Permission.storage.isGranted;
  }

  Future<bool> requestPermission() async {
    final sdk = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
    final PermissionStatus s = sdk >= 33 ? await Permission.audio.request() : await Permission.storage.request();
    if (sdk >= 33) await Permission.notification.request();
    if (!s.isGranted) {
      state = LibState.denied;
      notifyListeners();
    }
    return s.isGranted;
  }

  /// Analyse le telephone et recharge la bibliotheque.
  Future<void> scan() async {
    state = LibState.scanning;
    error = null;
    notifyListeners();
    try {
      final raw = await _ch.invokeMethod<List<dynamic>>('querySongs') ?? [];
      songs = raw.map((e) => Song.fromMap(Map<String, dynamic>.from(e as Map))).toList();
      byKey = {for (final s in songs) s.key: s};
      state = LibState.ready;
    } catch (e) {
      error = e.toString();
      state = LibState.error;
    }
    notifyListeners();
  }

  Future<Uint8List?> artwork(Song s) => _art.putIfAbsent(s.id, () async {
        try {
          return await _ch.invokeMethod<Uint8List>('getArtwork', {'id': s.id});
        } catch (_) {
          return null;
        }
      });

  /// Supprime des fichiers du telephone (Android demande la confirmation).
  Future<bool> deleteSongs(List<Song> list) async {
    final ok = await _ch.invokeMethod<bool>('deleteSongs', {'uris': list.map((s) => s.uri).toList()}) ?? false;
    if (ok) await scan();
    return ok;
  }

  /// Range un MP3 converti dans Musique/Sonoria (visible aussi dans Samsung Music).
  Future<String?> saveToMusic(String path, String name) =>
      _ch.invokeMethod<String>('saveToMusic', {'path': path, 'name': name});

  List<ArtistGroup> get artists {
    final m = <String, List<Song>>{};
    for (final s in songs) {
      m.putIfAbsent(s.artist, () => []).add(s);
    }
    final list = m.entries.map((e) => ArtistGroup(e.key, e.value)).toList()
      ..sort((a, b) => fold(a.name).compareTo(fold(b.name)));
    return list;
  }

  List<Song> search(String q) {
    final f = fold(q.trim());
    if (f.isEmpty) return songs;
    return songs.where((s) => fold(s.title).contains(f) || fold(s.artist).contains(f) || fold(s.album).contains(f)).toList();
  }
}
