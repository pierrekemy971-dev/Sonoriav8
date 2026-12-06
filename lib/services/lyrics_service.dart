import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/song.dart';
import 'store.dart';

class LyricLine {
  final Duration time;
  final String text;
  const LyricLine(this.time, this.text);
}

class Lyrics {
  final List<LyricLine>? synced;
  final String? plain;
  const Lyrics({this.synced, this.plain});

  bool get isSynced => synced != null && synced!.isNotEmpty;
  bool get hasAny => isSynced || (plain != null && plain!.trim().isNotEmpty);
}

/// Cherche les paroles (francais, anglais, coreen...) sur LRCLIB, un service gratuit,
/// puis les garde sur le telephone pour les relire hors-ligne.
class LyricsService extends ChangeNotifier {
  LyricsService(this.store);
  final LocalStore store;

  int total = 0;
  int done = 0;
  bool running = false;
  bool _stop = false;

  static final _noise = RegExp(
    r'\s*[\(\[][^\)\]]*(official|lyrics?|audio|video|clip|mv|m/v|hd|4k|remaster)[^\)\]]*[\)\]]',
    caseSensitive: false,
  );

  String _clean(String t) => t.replaceAll(_noise, '').trim();

  Lyrics? _fromCache(Song s) {
    final c = store.lyricsCache[s.key];
    if (c == null) return null;
    if (c['none'] == true) return const Lyrics();
    final synced = c['synced'] as String?;
    final plain = c['plain'] as String?;
    return Lyrics(synced: synced == null ? null : parseLrc(synced), plain: plain);
  }

  bool hasCached(Song s) {
    final c = store.lyricsCache[s.key];
    if (c == null) return false;
    if (c['none'] == true) {
      final at = (c['at'] as num?)?.toInt() ?? 0;
      // on retente une fois par semaine
      return DateTime.now().millisecondsSinceEpoch - at < const Duration(days: 7).inMilliseconds;
    }
    return true;
  }

  /// Paroles d'un son : cache d'abord, sinon recherche en ligne.
  Future<Lyrics> get(Song s, {bool force = false}) async {
    if (!force && hasCached(s)) return _fromCache(s) ?? const Lyrics();
    Map<String, dynamic>? fetched;
    try {
      fetched = await _fetch(s);
    } catch (_) {
      return const Lyrics(); // pas de reseau : on ne memorise rien
    }
    if (fetched == null) {
      store.putLyrics(s.key, {'none': true, 'at': DateTime.now().millisecondsSinceEpoch});
      return const Lyrics();
    }
    store.putLyrics(s.key, fetched);
    return _fromCache(s) ?? const Lyrics();
  }

  Future<Map<String, dynamic>?> _fetch(Song s) async {
    final headers = {'User-Agent': 'Sonoria/1.0 (usage personnel)'};
    final title = _clean(s.title);
    {
      if (!s.unknownArtist) {
        final uri = Uri.https('lrclib.net', '/api/get', {
          'track_name': title,
          'artist_name': s.artist,
          if (s.album.isNotEmpty) 'album_name': s.album,
          if (s.durationMs > 0) 'duration': (s.durationMs / 1000).round().toString(),
        });
        final r = await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
        if (r.statusCode == 200) {
          final m = _pick(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
          if (m != null) return m;
        }
      }
      final q = s.unknownArtist ? title : '${s.artist} $title';
      final r = await http
          .get(Uri.https('lrclib.net', '/api/search', {'q': q}), headers: headers)
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final list = jsonDecode(utf8.decode(r.bodyBytes)) as List<dynamic>;
        for (final e in list) {
          final m = _pick(Map<String, dynamic>.from(e as Map));
          if (m != null) return m;
        }
      }
    }
    return null;
  }

  Map<String, dynamic>? _pick(Map<String, dynamic> m) {
    final synced = m['syncedLyrics'] as String?;
    final plain = m['plainLyrics'] as String?;
    if ((synced == null || synced.trim().isEmpty) && (plain == null || plain.trim().isEmpty)) return null;
    return {
      if (synced != null && synced.trim().isNotEmpty) 'synced': synced,
      if (plain != null && plain.trim().isNotEmpty) 'plain': plain,
    };
  }

  /// Cherche en arriere-plan les paroles de tous les sons qui n'en ont pas encore.
  Future<void> prefetch(List<Song> songs) async {
    if (running) return;
    final todo = songs.where((s) => !hasCached(s)).toList();
    if (todo.isEmpty) return;
    running = true;
    _stop = false;
    total = todo.length;
    done = 0;
    notifyListeners();
    var i = 0;
    Future<void> worker() async {
      while (!_stop) {
        if (i >= todo.length) return;
        final s = todo[i++];
        try {
          await get(s);
        } catch (_) {}
        done++;
        notifyListeners();
      }
    }

    await Future.wait([worker(), worker(), worker()]);
    running = false;
    notifyListeners();
  }

  void stop() => _stop = true;

  static List<LyricLine> parseLrc(String lrc) {
    final out = <LyricLine>[];
    final stamp = RegExp(r'\[(\d{1,3}):(\d{2}(?:[.:]\d{1,3})?)\]');
    for (final raw in lrc.split('\n')) {
      final matches = stamp.allMatches(raw).toList();
      if (matches.isEmpty) continue;
      final text = raw.substring(matches.last.end).trim();
      for (final m in matches) {
        final min = int.parse(m.group(1)!);
        final sec = double.parse(m.group(2)!.replaceAll(':', '.'));
        out.add(LyricLine(Duration(milliseconds: (min * 60000 + sec * 1000).round()), text));
      }
    }
    out.sort((a, b) => a.time.compareTo(b.time));
    return out;
  }
}
