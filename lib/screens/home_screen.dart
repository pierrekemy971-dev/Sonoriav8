import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/cover.dart';
import '../widgets/song_tile.dart';
import 'now_playing_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryService>();
    final store = context.watch<LocalStore>();
    final player = context.watch<PlayerService>();

    List<Song> fromKeys(Iterable<String> keys) => [for (final k in keys) if (lib.byKey[k] != null) lib.byKey[k]!];

    final recentKeys = store.last.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final recents = fromKeys(recentKeys.map((e) => e.key)).take(10).toList();

    final topKeys = store.plays.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = fromKeys(topKeys.map((e) => e.key)).take(5).toList();

    final favs = lib.songs.where((s) => store.isFav(s.key)).toList();
    final hero = player.current ?? (recents.isNotEmpty ? recents.first : null);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        children: [
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/logo.png', width: 40, height: 40)),
            const SizedBox(width: 12),
            const Text('Sonoria', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 20),
          if (lib.songs.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
              child: const Text('Aucun son trouvé pour l\'instant. Va dans Profil > Import Samsung Music pour récupérer tes sons.', style: mutedStyle),
            ),
          if (hero != null) ...[
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                if (player.current == null) {
                  player.playQueue(recents, 0);
                }
                openNowPlaying(context);
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  Cover(song: hero, size: 104, radius: 14),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('REPRENDRE', style: TextStyle(color: C.accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
                      const SizedBox(height: 2),
                      Text(hero.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      Text(hero.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 14)),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 24),
          ],
          if (recents.isNotEmpty) ...[
            const Text('Écoutés récemment', style: sectionStyle),
            const SizedBox(height: 12),
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recents.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (c, i) {
                  final s = recents[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => player.playQueue(recents, i),
                    child: SizedBox(
                      width: 132,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Cover(song: s, size: 132, radius: 14),
                        const SizedBox(height: 8),
                        Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                        Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
                      ]),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
          ],
          const Text('Mes sons les plus écoutés', style: sectionStyle),
          const SizedBox(height: 8),
          if (top.isEmpty)
            const Text('Écoute quelques sons : tes plus écoutés apparaîtront ici.', style: mutedStyle)
          else
            for (var i = 0; i < top.length; i++)
              SongTile(song: top[i], queue: top, index: i, trailingText: '${store.plays[top[i].key]} écoutes'),
          const SizedBox(height: 24),
          const Text('Mes favoris', style: sectionStyle),
          const SizedBox(height: 8),
          if (favs.isEmpty)
            const Text('Touche le cœur d\'un son pour l\'ajouter ici.', style: mutedStyle)
          else
            for (var i = 0; i < favs.length; i++) SongTile(song: favs[i], queue: favs, index: i),
        ],
      ),
    );
  }
}
