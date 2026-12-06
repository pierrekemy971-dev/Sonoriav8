import '../util.dart';

class Song {
  final int id;
  final String uri;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final int dateAdded;
  final String genre;
  final int size; // octets
  final String folder;

  const Song({
    required this.id,
    required this.uri,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    required this.dateAdded,
    this.genre = '',
    this.size = 0,
    this.folder = '',
  });

  factory Song.fromMap(Map<String, dynamic> m) => Song(
        id: (m['id'] as num).toInt(),
        uri: m['uri'] as String,
        title: ((m['title'] as String?) ?? '').trim().isEmpty ? 'Sans titre' : (m['title'] as String).trim(),
        artist: ((m['artist'] as String?) ?? '').trim().isEmpty ? 'Artiste inconnu' : (m['artist'] as String).trim(),
        album: (m['album'] as String?) ?? '',
        durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
        dateAdded: (m['dateAdded'] as num?)?.toInt() ?? 0,
        genre: ((m['genre'] as String?) ?? '').trim(),
        size: (m['size'] as num?)?.toInt() ?? 0,
        folder: (m['folder'] as String?) ?? '',
      );

  Duration get duration => Duration(milliseconds: durationMs);

  /// Cle stable (ne change pas si le fichier est rescanne) : titre + chanteur.
  String get key => songKey(title, artist);

  bool get unknownArtist => artist == 'Artiste inconnu';
}

String songKey(String title, String artist) => '${_norm(title)}|${_norm(artist)}';

String _norm(String s) => fold(s)
    .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

class ArtistGroup {
  final String name;
  final List<Song> songs;
  ArtistGroup(this.name, this.songs);
}
