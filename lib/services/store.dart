import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class LocalPlaylist {
  LocalPlaylist(this.id, this.name, this.keys);
  final String id;
  String name;
  final List<String> keys;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'keys': keys};

  factory LocalPlaylist.fromJson(Map<String, dynamic> m) => LocalPlaylist(
        m['id'] as String,
        m['name'] as String,
        ((m['keys'] ?? []) as List).cast<String>().toList(),
      );
}

/// Donnees locales : favoris, ecoutes, reglages, cache des paroles.
class LocalStore extends ChangeNotifier {
  late File _file;
  late File _lyricsFile;

  final Set<String> favs = {};
  final Map<String, int> plays = {};
  final Map<String, int> last = {};
  final Map<String, String> sources = {}; // cle du son -> lien d'origine (convertisseur)
  final Map<String, Map<String, dynamic>> lyricsCache = {};
  final List<LocalPlaylist> playlists = [];

  String serverUrl = '';
  String serverKey = '';
  bool onboarded = false;
  bool autoImport = true;

  Timer? _t;
  Timer? _lt;

  Future<void> load() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/sonoria.json');
    _lyricsFile = File('${dir.path}/sonoria_lyrics.json');
    try {
      if (await _file.exists()) {
        final m = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
        favs.addAll(((m['favs'] ?? []) as List).cast<String>());
        plays.addAll(((m['plays'] ?? {}) as Map).map((k, v) => MapEntry(k as String, (v as num).toInt())));
        last.addAll(((m['last'] ?? {}) as Map).map((k, v) => MapEntry(k as String, (v as num).toInt())));
        sources.addAll(((m['sources'] ?? {}) as Map).map((k, v) => MapEntry(k as String, v as String)));
        playlists.addAll(((m['playlists'] ?? []) as List).map((e) => LocalPlaylist.fromJson(Map<String, dynamic>.from(e as Map))));
        serverUrl = (m['serverUrl'] ?? '') as String;
        serverKey = (m['serverKey'] ?? '') as String;
        onboarded = (m['onboarded'] ?? false) as bool;
        autoImport = (m['autoImport'] ?? true) as bool;
      }
      if (await _lyricsFile.exists()) {
        final m = jsonDecode(await _lyricsFile.readAsString()) as Map<String, dynamic>;
        m.forEach((k, v) => lyricsCache[k] = Map<String, dynamic>.from(v as Map));
      }
    } catch (_) {
      // fichier abime : on repart de zero
    }
  }

  void _save() {
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 600), () async {
      final m = {
        'favs': favs.toList(),
        'plays': plays,
        'last': last,
        'sources': sources,
        'playlists': playlists.map((p) => p.toJson()).toList(),
        'serverUrl': serverUrl,
        'serverKey': serverKey,
        'onboarded': onboarded,
        'autoImport': autoImport,
      };
      try {
        await _file.writeAsString(jsonEncode(m));
      } catch (_) {}
    });
  }

  void _saveLyrics() {
    _lt?.cancel();
    _lt = Timer(const Duration(seconds: 3), () async {
      try {
        await _lyricsFile.writeAsString(jsonEncode(lyricsCache));
      } catch (_) {}
    });
  }

  bool isFav(String key) => favs.contains(key);

  void toggleFav(String key) {
    if (!favs.remove(key)) favs.add(key);
    _save();
    notifyListeners();
  }

  void markStarted(String key) {
    last[key] = DateTime.now().millisecondsSinceEpoch;
    _save();
    notifyListeners();
  }

  void recordPlay(String key) {
    plays[key] = (plays[key] ?? 0) + 1;
    _save();
    notifyListeners();
  }

  void setSource(String key, String url) {
    sources[key] = url;
    _save();
  }

  void setServer(String url, String key) {
    serverUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    serverKey = key.trim();
    _save();
    notifyListeners();
  }

  void setOnboarded() {
    onboarded = true;
    _save();
    notifyListeners();
  }

  void setAutoImport(bool v) {
    autoImport = v;
    _save();
    notifyListeners();
  }

  // ---------- playlists perso ----------
  LocalPlaylist? playlist(String id) {
    for (final p in playlists) {
      if (p.id == id) return p;
    }
    return null;
  }

  String createPlaylist(String name, {Iterable<String> keys = const []}) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    playlists.add(LocalPlaylist(id, name.trim(), [...keys]));
    _save();
    notifyListeners();
    return id;
  }

  void renamePlaylist(String id, String name) {
    playlist(id)?.name = name.trim();
    _save();
    notifyListeners();
  }

  void deletePlaylist(String id) {
    playlists.removeWhere((p) => p.id == id);
    _save();
    notifyListeners();
  }

  /// Retourne le nombre de sons vraiment ajoutes (pas de doublons).
  int addToPlaylist(String id, Iterable<String> keys) {
    final p = playlist(id);
    if (p == null) return 0;
    var n = 0;
    for (final k in keys) {
      if (!p.keys.contains(k)) {
        p.keys.add(k);
        n++;
      }
    }
    _save();
    notifyListeners();
    return n;
  }

  void removeFromPlaylist(String id, String key) {
    playlist(id)?.keys.remove(key);
    _save();
    notifyListeners();
  }

  void setPlaylistKeys(String id, List<String> keys) {
    final p = playlist(id);
    if (p == null) return;
    p.keys
      ..clear()
      ..addAll(keys);
    _save();
    notifyListeners();
  }

  /// Oublie des sons supprimes du telephone (favoris, stats, playlists...).
  void forget(Iterable<String> keys) {
    for (final k in keys) {
      favs.remove(k);
      plays.remove(k);
      last.remove(k);
      sources.remove(k);
      lyricsCache.remove(k);
      for (final p in playlists) {
        p.keys.remove(k);
      }
    }
    _save();
    _saveLyrics();
    notifyListeners();
  }

  void putLyrics(String key, Map<String, dynamic> data) {
    lyricsCache[key] = data;
    _saveLyrics();
  }
}
