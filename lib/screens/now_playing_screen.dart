import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../models/song.dart';
import '../services/lyrics_service.dart';
import '../services/player_service.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/cover.dart';

void openNowPlaying(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const NowPlayingScreen()));
}

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});
  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  bool showLyrics = false;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PlayerService>();
    final store = context.watch<LocalStore>();
    final s = p.current;
    if (s == null) return const Scaffold(body: Center(child: Text('Rien en cours de lecture')));
    final fav = store.isFav(s.key);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Fermer le lecteur',
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: const Text('Lecture en cours', style: TextStyle(fontSize: 14, color: C.muted, fontWeight: FontWeight.w600)),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Pochette')),
                ButtonSegment(value: true, label: Text('Paroles')),
              ],
              selected: {showLyrics},
              onSelectionChanged: (v) => setState(() => showLyrics = v.first),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: showLyrics
                  ? _LyricsPane(key: ValueKey(s.key), song: s)
                  : _CoverPane(song: s, onLyrics: () => setState(() => showLyrics = true)),
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<Duration>(
              valueListenable: p.position,
              builder: (c, pos, _) {
                final total = p.duration.inMilliseconds > 0 ? p.duration : s.duration;
                final double max = total.inMilliseconds.toDouble().clamp(1.0, double.infinity).toDouble();
                return Column(children: [
                  Slider(
                    value: pos.inMilliseconds.toDouble().clamp(0.0, max).toDouble(),
                    max: max,
                    onChanged: (v) => p.seek(Duration(milliseconds: v.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text(fmt(pos), style: mutedStyle),
                      Text(fmt(total), style: mutedStyle),
                    ]),
                  ),
                ]);
              },
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: fav ? 'Retirer des favoris' : 'Ajouter aux favoris',
                  iconSize: 28,
                  onPressed: () => store.toggleFav(s.key),
                  icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? C.accent : C.text),
                ),
                IconButton(tooltip: 'Son précédent', iconSize: 36, onPressed: p.previous, icon: const Icon(Icons.skip_previous_rounded)),
                Material(
                  color: C.accent,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: p.playing ? 'Pause' : 'Lecture',
                    iconSize: 38,
                    padding: const EdgeInsets.all(14),
                    color: C.onAccent,
                    onPressed: p.toggle,
                    icon: Icon(p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  ),
                ),
                IconButton(tooltip: 'Son suivant', iconSize: 36, onPressed: p.next, icon: const Icon(Icons.skip_next_rounded)),
                IconButton(
                  tooltip: p.loop == LoopMode.one ? 'Répéter ce son' : (p.loop == LoopMode.all ? 'Tout répéter' : 'Répétition désactivée'),
                  iconSize: 26,
                  onPressed: p.cycleLoop,
                  icon: Icon(p.loop == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                      color: p.loop == LoopMode.off ? C.muted : C.accent),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => p.setShuffle(!p.shuffle),
                icon: Icon(Icons.shuffle_rounded, color: p.shuffle ? C.accent : C.muted),
                label: Text(p.shuffle ? 'Lecture aléatoire activée' : 'Lecture aléatoire', style: TextStyle(color: p.shuffle ? C.accent : C.muted)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverPane extends StatelessWidget {
  const _CoverPane({required this.song, required this.onLyrics});
  final Song song;
  final VoidCallback onLyrics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final double size = (c.maxHeight - 130).clamp(120.0, 320.0).toDouble();
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30, offset: Offset(0, 14))],
            ),
            child: Cover(song: song, size: size, radius: 20),
          ),
          const SizedBox(height: 20),
          Text(song.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(song.artist, style: const TextStyle(color: C.muted, fontSize: 15)),
          const SizedBox(height: 10),
          TextButton(onPressed: onLyrics, child: const Text('Voir les paroles')),
        ],
      );
    });
  }
}

class _LyricsPane extends StatefulWidget {
  const _LyricsPane({super.key, required this.song});
  final Song song;
  @override
  State<_LyricsPane> createState() => _LyricsPaneState();
}

class _LyricsPaneState extends State<_LyricsPane> {
  late Future<Lyrics> _future;
  final _scroll = ItemScrollController();
  int _active = -1;

  @override
  void initState() {
    super.initState();
    _future = context.read<LyricsService>().get(widget.song);
  }

  void _retry() {
    setState(() => _future = context.read<LyricsService>().get(widget.song, force: true));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Lyrics>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 12), Text('Recherche des paroles…', style: mutedStyle)]));
        }
        final l = snap.data;
        if (l == null || !l.hasAny) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Aucune parole trouvée pour ce son.', style: mutedStyle),
              const SizedBox(height: 8),
              TextButton(onPressed: _retry, child: const Text('Chercher à nouveau')),
            ]),
          );
        }
        final box = Container(
          decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(18)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        );
        if (!l.isSynced) {
          return Container(
            decoration: box.decoration,
            padding: box.padding,
            child: SingleChildScrollView(child: SelectableText(l.plain!, style: const TextStyle(fontSize: 19, height: 1.5, fontWeight: FontWeight.w600))),
          );
        }
        final lines = l.synced!;
        final player = context.read<PlayerService>();
        return Container(
          decoration: box.decoration,
          padding: box.padding,
          child: ValueListenableBuilder<Duration>(
            valueListenable: player.position,
            builder: (c, pos, _) {
              var idx = -1;
              for (var i = 0; i < lines.length; i++) {
                if (lines[i].time <= pos) {
                  idx = i;
                } else {
                  break;
                }
              }
              if (idx != _active) {
                _active = idx;
                if (idx >= 0) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_scroll.isAttached) {
                      _scroll.scrollTo(index: idx, alignment: 0.35, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                    }
                  });
                }
              }
              return ScrollablePositionedList.builder(
                itemScrollController: _scroll,
                itemCount: lines.length,
                itemBuilder: (c, i) {
                  final on = i == idx;
                  return InkWell(
                    onTap: () => player.seek(lines[i].time),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        lines[i].text.isEmpty ? '♪' : lines[i].text,
                        style: TextStyle(
                          fontSize: on ? 24 : 20,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: on ? C.text : const Color(0xFF7D86B5),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}
