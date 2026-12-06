import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/song.dart';

class SharedPlaylist {
  final String id;
  final String name;
  final String ownerId;
  final String code;
  final Map<String, String> members;
  SharedPlaylist(this.id, this.name, this.ownerId, this.code, this.members);

  factory SharedPlaylist.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return SharedPlaylist(
      d.id,
      (m['name'] ?? 'Playlist') as String,
      (m['ownerId'] ?? '') as String,
      (m['code'] ?? '') as String,
      Map<String, String>.from((m['members'] ?? {}) as Map),
    );
  }
}

class SharedTrack {
  final String id;
  final String title;
  final String artist;
  final String addedBy;
  final String addedByName;
  final String? sourceUrl;
  SharedTrack(this.id, this.title, this.artist, this.addedBy, this.addedByName, this.sourceUrl);

  String get key => songKey(title, artist);

  factory SharedTrack.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    return SharedTrack(
      d.id,
      (m['title'] ?? '') as String,
      (m['artist'] ?? '') as String,
      (m['addedBy'] ?? '') as String,
      (m['addedByName'] ?? '') as String,
      m['sourceUrl'] as String?,
    );
  }
}

/// Playlists partagees (Cloud Firestore). Chaque membre ajoute ses sons, tout le monde voit la liste.
class PlaylistService {
  final _db = FirebaseFirestore.instance;

  Stream<List<SharedPlaylist>> mine(String uid) => _db
      .collection('playlists')
      .where('memberIds', arrayContains: uid)
      .snapshots()
      .map((s) => s.docs.map(SharedPlaylist.fromDoc).toList()..sort((a, b) => a.name.compareTo(b.name)));

  Stream<SharedPlaylist> one(String id) =>
      _db.collection('playlists').doc(id).snapshots().map((d) => SharedPlaylist.fromDoc(d));

  Stream<List<SharedTrack>> tracks(String id) => _db
      .collection('playlists')
      .doc(id)
      .collection('tracks')
      .orderBy('addedAt')
      .snapshots()
      .map((s) => s.docs.map(SharedTrack.fromDoc).toList());

  String _code() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> create(String uid, String userName, String name) async {
    final code = _code();
    final ref = _db.collection('playlists').doc();
    final batch = _db.batch();
    batch.set(ref, {
      'name': name.trim(),
      'ownerId': uid,
      'code': code,
      'memberIds': [uid],
      'members': {uid: userName},
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('codes').doc(code), {'playlistId': ref.id});
    await batch.commit();
  }

  /// Rejoint une playlist avec son code. Retourne le nom d'erreur ou null.
  Future<String?> join(String uid, String userName, String code) async {
    final c = code.trim().toUpperCase();
    final d = await _db.collection('codes').doc(c).get();
    if (!d.exists) return 'Code introuvable.';
    final pid = d.data()!['playlistId'] as String;
    await _db.collection('playlists').doc(pid).update({
      'memberIds': FieldValue.arrayUnion([uid]),
      'members.$uid': userName,
    });
    return null;
  }

  Future<void> addTrack(String pid, String uid, String userName, Song s, {String? sourceUrl}) =>
      _db.collection('playlists').doc(pid).collection('tracks').add({
        'title': s.title,
        'artist': s.artist,
        'album': s.album,
        'durationMs': s.durationMs,
        'addedBy': uid,
        'addedByName': userName,
        'addedAt': FieldValue.serverTimestamp(),
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
      });

  Future<void> removeTrack(String pid, String trackId) =>
      _db.collection('playlists').doc(pid).collection('tracks').doc(trackId).delete();
}
