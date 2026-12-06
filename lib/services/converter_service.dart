import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';
import 'library_service.dart';
import 'lyrics_service.dart';
import 'store.dart';

class ConvertResult {
  final String title;
  final String artist;
  final Song? song;
  final bool existed;
  const ConvertResult(this.title, this.artist, this.song, {this.existed = false});
}

/// Envoie un lien YouTube / Spotify a ton petit serveur (dossier /server),
/// recupere le MP3, le range dans Musique/Sonoria et met a jour la bibliotheque.
class ConverterService extends ChangeNotifier {
  ConverterService(this.store, this.library, this.lyrics);
  final LocalStore store;
  final LibraryService library;
  final LyricsService lyrics;

  String status = '';
  bool busy = false;
  final List<ConvertResult> history = [];

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (store.serverKey.isNotEmpty) 'X-API-Key': store.serverKey,
      };

  void _set(String s) {
    status = s;
    notifyListeners();
  }

  Future<ConvertResult> convert(String url) async {
    final base = store.serverUrl;
    if (base.isEmpty) {
      throw 'Ajoute d\'abord l\'adresse de ton serveur dans Profil > Serveur de conversion.';
    }
    busy = true;
    _set('Envoi du lien…');
    final client = http.Client();
    try {
      final r = await client
          .post(Uri.parse('$base/convert'), headers: _headers, body: jsonEncode({'url': url.trim()}))
          .timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw _err(r);
      final id = (jsonDecode(r.body) as Map<String, dynamic>)['id'] as String;

      Map<String, dynamic> job = {};
      final deadline = DateTime.now().add(const Duration(minutes: 10));
      while (DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 1500));
        final jr = await client.get(Uri.parse('$base/jobs/$id'), headers: _headers).timeout(const Duration(seconds: 30));
        if (jr.statusCode != 200) throw _err(jr);
        job = jsonDecode(utf8.decode(jr.bodyBytes)) as Map<String, dynamic>;
        final st = job['status'] as String;
        if (st == 'error') throw (job['error'] ?? 'La conversion a échoué.').toString();
        if (st == 'done') break;
        final p = ((job['progress'] ?? 0) as num).toDouble();
        _set(st == 'queued' ? 'En attente…' : 'Conversion en cours… ${p.round()} %');
      }
      if (job['status'] != 'done') throw 'La conversion prend trop de temps.';

      final title = (job['title'] ?? 'Sans titre').toString();
      final artist = (job['artist'] ?? '').toString();

      // deja dans la bibliotheque : on ne telecharge pas une 2e copie
      final already = library.byKey[songKey(title, artist)];
      if (already != null) {
        store.setSource(already.key, url.trim());
        final res = ConvertResult(title, artist, already, existed: true);
        history.insert(0, res);
        _set('');
        return res;
      }

      _set('Téléchargement du MP3…');
      final dir = await getTemporaryDirectory();
      final safe = '${artist.isEmpty ? '' : '$artist - '}$title'.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final tmp = File('${dir.path}/$id.mp3');
      final resp = await client.send(http.Request('GET', Uri.parse('$base/files/$id'))..headers.addAll(_headers));
      if (resp.statusCode != 200) throw 'Téléchargement impossible (${resp.statusCode}).';
      final sink = tmp.openWrite();
      await resp.stream.pipe(sink);

      _set('Ajout à ta bibliothèque…');
      await library.saveToMusic(tmp.path, '$safe.mp3');
      try {
        await tmp.delete();
      } catch (_) {}
      await library.scan();

      final key = songKey(title, artist);
      Song? song = library.byKey[key];
      song ??= library.songs.where((s) => s.title.toLowerCase() == title.toLowerCase()).firstOrNull;
      if (song != null) {
        store.setSource(song.key, url.trim());
        _set('Recherche des paroles…');
        try {
          await lyrics.get(song);
        } catch (_) {}
      }
      final res = ConvertResult(title, artist, song);
      history.insert(0, res);
      _set('');
      return res;
    } finally {
      client.close();
      busy = false;
      notifyListeners();
    }
  }

  String _err(http.Response r) {
    try {
      final m = jsonDecode(utf8.decode(r.bodyBytes));
      if (m is Map && m['detail'] != null) return m['detail'].toString();
    } catch (_) {}
    if (r.statusCode == 401) return 'Clé du serveur incorrecte.';
    return 'Erreur du serveur (${r.statusCode}).';
  }
}
