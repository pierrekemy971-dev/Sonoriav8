import '../models/song.dart';
import '../util.dart';

class DupGroup {
  final List<Song> songs;
  final Song keep; // l'exemplaire conseille (le plus gros fichier, puis le plus ancien)
  DupGroup(this.songs, this.keep);
  List<Song> get extras => songs.where((s) => s.id != keep.id).toList();
}

String _k(String s) => fold(s).replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

/// Cherche les sons presents plusieurs fois : meme titre, meme chanteur et durees
/// quasi identiques (3 s d'ecart maximum, pour ne pas confondre un "Live" ou un remix).
List<DupGroup> findDuplicates(List<Song> songs) {
  final byName = <String, List<Song>>{};
  for (final s in songs) {
    byName.putIfAbsent('${_k(s.title)}|${_k(s.artist)}', () => []).add(s);
  }
  final groups = <DupGroup>[];
  for (final list in byName.values) {
    if (list.length < 2) continue;
    final sorted = [...list]..sort((a, b) => a.durationMs.compareTo(b.durationMs));
    var cluster = <Song>[];
    void flush() {
      if (cluster.length >= 2) {
        final keep = ([...cluster]..sort((a, b) {
              final bySize = b.size.compareTo(a.size);
              return bySize != 0 ? bySize : a.dateAdded.compareTo(b.dateAdded);
            }))
            .first;
        groups.add(DupGroup(cluster, keep));
      }
      cluster = <Song>[];
    }

    for (final s in sorted) {
      if (cluster.isNotEmpty && s.durationMs - cluster.first.durationMs > 3000) flush();
      cluster.add(s);
    }
    flush();
  }
  groups.sort((a, b) => fold(a.keep.title).compareTo(fold(b.keep.title)));
  return groups;
}
