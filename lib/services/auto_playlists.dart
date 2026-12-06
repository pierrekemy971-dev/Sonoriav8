import 'package:flutter/material.dart';

import '../models/song.dart';
import '../util.dart';
import 'store.dart';

class AutoPlaylist {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Song> songs;
  const AutoPlaylist(this.id, this.title, this.subtitle, this.icon, this.songs);
}

const _moods = <(String, String, IconData, List<String>)>[
  ('energie', 'Énergie / Sport', Icons.fitness_center_rounded,
      ['rap', 'hip', 'rock', 'metal', 'dance', 'electro', 'edm', 'house', 'techno', 'punk', 'trap', 'drill']),
  ('detente', 'Détente', Icons.spa_rounded,
      ['acoustic', 'jazz', 'classical', 'ambient', 'lofi', 'lo-fi', 'chill', 'soul', 'folk', 'blues', 'instrumental', 'piano', 'new age']),
  ('soiree', 'Soirée', Icons.celebration_rounded,
      ['pop', 'reggaeton', 'latin', 'afro', 'dancehall', 'funk', 'disco', 'k-pop', 'kpop', 'r&b', 'rnb']),
  ('focus', 'Concentration', Icons.psychology_rounded,
      ['instrumental', 'classical', 'ambient', 'lofi', 'lo-fi', 'piano', 'soundtrack', 'score']),
];

bool _hasHangul(String s) => s.runes.any((r) => (r >= 0xAC00 && r <= 0xD7A3) || (r >= 0x1100 && r <= 0x11FF) || (r >= 0x3130 && r <= 0x318F));
bool _hasKana(String s) => s.runes.any((r) => (r >= 0x3040 && r <= 0x30FF));

/// Genere des playlists a partir de ta bibliotheque et de tes ecoutes.
/// Humeur / activite / genre : d'apres le genre inscrit dans tes fichiers MP3 (Android 11 ou plus).
List<AutoPlaylist> buildAutoPlaylists(List<Song> songs, LocalStore store) {
  final out = <AutoPlaylist>[];
  void add(String id, String title, String sub, IconData icon, List<Song> list, {int min = 3}) {
    if (list.length >= min) out.add(AutoPlaylist(id, title, sub, icon, list));
  }

  // --- selon tes habitudes ---
  add('favs', 'Mes favoris', 'Les sons que tu aimes', Icons.favorite_rounded, songs.where((s) => store.isFav(s.key)).toList(), min: 1);

  final played = songs.where((s) => (store.plays[s.key] ?? 0) > 0).toList()
    ..sort((a, b) => (store.plays[b.key] ?? 0).compareTo(store.plays[a.key] ?? 0));
  add('top', 'Mes plus écoutés', 'Ton top, du plus au moins écouté', Icons.trending_up_rounded, played.take(25).toList());

  final monthAgo = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 30 * 86400;
  final fresh = songs.where((s) => s.dateAdded >= monthAgo).toList()..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
  add('new', 'Ajoutés récemment', 'Les 30 derniers jours', Icons.new_releases_rounded, fresh);

  final never = songs.where((s) => (store.plays[s.key] ?? 0) == 0).toList()..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
  add('never', 'À redécouvrir', 'Des sons que tu n\'as pas encore écoutés', Icons.explore_rounded, never.take(50).toList(), min: 5);

  // --- humeur / activite (d'apres le genre) ---
  for (final m in _moods) {
    final list = songs.where((s) {
      final g = s.genre.toLowerCase();
      return g.isNotEmpty && m.$4.any(g.contains);
    }).toList();
    add('mood_${m.$1}', m.$2, 'D\'après le genre de tes fichiers', m.$3, list);
  }

  // --- langue ---
  add('lang_ko', 'Sons coréens', 'Titres ou chanteurs en hangeul', Icons.translate_rounded, songs.where((s) => _hasHangul(s.title) || _hasHangul(s.artist)).toList());
  add('lang_ja', 'Sons japonais', 'Titres ou chanteurs en kana', Icons.translate_rounded, songs.where((s) => _hasKana(s.title) || _hasKana(s.artist)).toList());

  // --- genres ---
  final byGenre = <String, List<Song>>{};
  for (final s in songs) {
    for (final g in s.genre.split(RegExp(r'[;,/]'))) {
      final name = g.trim();
      if (name.isEmpty || name == '<unknown>') continue;
      byGenre.putIfAbsent(name, () => []).add(s);
    }
  }
  final genres = byGenre.entries.where((e) => e.value.length >= 3).toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
  for (final e in genres.take(6)) {
    add('genre_${e.key}', e.key, 'Genre', Icons.graphic_eq_rounded, e.value);
  }

  // --- chanteurs ---
  final byArtist = <String, List<Song>>{};
  for (final s in songs) {
    if (!s.unknownArtist) byArtist.putIfAbsent(s.artist, () => []).add(s);
  }
  final artists = byArtist.entries.where((e) => e.value.length >= 4).toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
  for (final e in artists.take(6)) {
    final list = [...e.value]..sort((a, b) => fold(a.title).compareTo(fold(b.title)));
    add('artist_${e.key}', 'Mix ${e.key}', plural(list.length, 'son', 'sons'), Icons.mic_rounded, list, min: 4);
  }

  return out;
}
