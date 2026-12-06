import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';
import 'library_service.dart';
import 'store.dart';

class PlayerService extends ChangeNotifier {
  PlayerService(this.store, this.library) {
    _p.playerStateStream.listen((s) {
      playing = s.playing;
      notifyListeners();
    });
    _p.positionStream.listen((pos) {
      position.value = pos;
      _maybeCount(pos);
    });
    _p.durationStream.listen((d) {
      duration = d ?? Duration.zero;
      notifyListeners();
    });
    _p.currentIndexStream.listen((i) {
      if (i == null || i >= queue.length) return;
      index = i;
      _counted = false;
      notifyListeners();
      store.markStarted(queue[i].key);
      _prepareArtAhead(i);
    });
  }

  final LocalStore store;
  final LibraryService library;
  final Set<int> _artDone = {}; // sons dont la pochette de notification est deja geree
  final AudioPlayer _p = AudioPlayer();
  ConcatenatingAudioSource? _source;

  List<Song> queue = [];
  int index = 0;
  bool playing = false;
  Duration duration = Duration.zero;
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  bool shuffle = false;
  LoopMode loop = LoopMode.off;
  bool _counted = false;

  Song? get current => queue.isEmpty ? null : queue[math.min(index, queue.length - 1)];

  AudioSource _src(Song s, [Uri? art]) => AudioSource.uri(
        Uri.parse(s.uri),
        tag: MediaItem(
          id: s.id.toString(),
          title: s.title,
          artist: s.artist,
          album: s.album.isEmpty ? null : s.album,
          duration: s.duration, // sert a la barre d'avancement de la notification
          artUri: art,
        ),
      );

  /// Pochette du son sous forme de fichier (la notification Android a besoin d'une adresse).
  Future<Uri?> _artFor(Song s) async {
    try {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/art_${s.id}.jpg');
      if (await f.exists()) return Uri.file(f.path);
      final b = await library.artwork(s);
      if (b == null) return null;
      await f.writeAsBytes(b);
      return Uri.file(f.path);
    } catch (_) {
      return null;
    }
  }

  /// Prepare la pochette des prochains sons pour la notification (hors lecture aleatoire).
  Future<void> _prepareArtAhead(int from) async {
    final src = _source;
    if (src == null || shuffle) return;
    for (var i = from + 1; i <= from + 6 && i < queue.length; i++) {
      final s = queue[i];
      if (_artDone.contains(s.id)) continue;
      _artDone.add(s.id);
      final art = await _artFor(s);
      if (art == null || _source != src || i >= queue.length || queue[i].id != s.id) continue;
      try {
        await src.removeAt(i);
        await src.insert(i, _src(s, art));
      } catch (_) {}
    }
  }

  void _maybeCount(Duration pos) {
    final c = current;
    if (_counted || c == null) return;
    final d = duration.inMilliseconds;
    final threshold = d > 0 ? math.min(30000, d ~/ 2) : 30000;
    if (pos.inMilliseconds > threshold) {
      _counted = true;
      store.recordPlay(c.key);
    }
  }

  Future<void> playQueue(List<Song> list, int start) async {
    if (list.isEmpty) return;
    queue = List.of(list);
    index = start;
    _counted = false;
    _artDone.clear();
    // pochettes : le son choisi et les suivants tout de suite, les autres au fil de la lecture
    final arts = <int, Uri?>{};
    final upto = math.min(queue.length, start + 4);
    await Future.wait([
      for (var i = start; i < upto; i++) _artFor(queue[i]).then((u) => arts[queue[i].id] = u),
    ]);
    for (var i = start; i < upto; i++) {
      _artDone.add(queue[i].id);
    }
    _source = ConcatenatingAudioSource(children: queue.map((s) => _src(s, arts[s.id])).toList());
    notifyListeners();
    await _p.setAudioSource(_source!, initialIndex: start, initialPosition: Duration.zero);
    _p.play();
  }

  Future<void> playNext(Song s) async {
    if (_source == null || queue.isEmpty) {
      await playQueue([s], 0);
      return;
    }
    queue.insert(index + 1, s);
    await _source!.insert(index + 1, _src(s));
    notifyListeners();
  }

  /// Si un son supprime est dans la file, on arrete la lecture.
  Future<void> stopIfDeleted(Set<int> ids) async {
    if (queue.any((s) => ids.contains(s.id))) {
      await _p.stop();
      queue = [];
      _source = null;
      index = 0;
      playing = false;
      position.value = Duration.zero;
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    if (_p.playing) {
      await _p.pause();
    } else {
      _p.play();
    }
  }

  Future<void> next() => _p.seekToNext();

  Future<void> previous() async {
    if (position.value > const Duration(seconds: 3)) {
      await _p.seek(Duration.zero);
    } else {
      await _p.seekToPrevious();
    }
  }

  Future<void> seek(Duration d) => _p.seek(d);

  Future<void> setShuffle(bool v) async {
    shuffle = v;
    await _p.setShuffleModeEnabled(v);
    if (v) await _p.shuffle();
    notifyListeners();
  }

  Future<void> cycleLoop() async {
    loop = switch (loop) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await _p.setLoopMode(loop);
    notifyListeners();
  }

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }
}
