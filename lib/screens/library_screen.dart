import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../services/duplicates.dart';
import '../services/library_service.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/cover.dart';
import '../widgets/song_actions.dart';
import '../widgets/song_tile.dart';
import 'duplicates_screen.dart';
import 'import_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _q = TextEditingController();
  bool az = true;
  bool artists = false;
  final Set<int> sel = {}; // sons coches (appui long sur un son)

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryService>();
    final q = _q.text;
    final dups = findDuplicates(lib.songs);
    var songs = lib.search(q);
    songs = [...songs]
      ..sort(az
          ? (a, b) => fold(a.title).compareTo(fold(b.title))
          : (a, b) => b.dateAdded.compareTo(a.dateAdded));

    final groups = lib.artists.where((g) => q.trim().isEmpty || fold(g.name).contains(fold(q.trim()))).toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (sel.isEmpty)
                const Text('Bibliothèque', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))
              else
                Row(children: [
                  IconButton(tooltip: 'Annuler la sélection', icon: const Icon(Icons.close_rounded), onPressed: () => setState(sel.clear)),
                  Expanded(child: Text(plural(sel.length, 'sélectionné', 'sélectionnés'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
                  IconButton(
                    tooltip: 'Ajouter à une playlist',
                    icon: const Icon(Icons.playlist_add_rounded),
                    onPressed: () async {
                      await addToLocalPlaylistFlow(context, lib.songs.where((s) => sel.contains(s.id)).toList());
                      if (mounted) setState(sel.clear);
                    },
                  ),
                  IconButton(
                    tooltip: 'Supprimer du téléphone',
                    icon: const Icon(Icons.delete_outline_rounded, color: C.error),
                    onPressed: () async {
                      await deleteSongsFlow(context, lib.songs.where((s) => sel.contains(s.id)).toList());
                      if (mounted) setState(sel.clear);
                    },
                  ),
                ]),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImportScreen())),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.check_circle_rounded, color: C.ok, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Importée de Samsung Music · ${plural(lib.songs.length, 'son', 'sons')}', style: mutedStyle)),
                    const Icon(Icons.chevron_right_rounded, color: C.muted),
                  ]),
                ),
              ),
              if (dups.isNotEmpty) ...[
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DuplicatesScreen())),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.content_copy_rounded, color: C.accent, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${plural(dups.fold<int>(0, (n, g) => n + g.songs.length - 1), 'doublon détecté', 'doublons détectés')} · Nettoyer', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                      const Icon(Icons.chevron_right_rounded, color: C.muted),
                    ]),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _q,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Rechercher un son ou un chanteur',
                      prefixIcon: const Icon(Icons.search_rounded, color: C.muted),
                      suffixIcon: q.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Effacer',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(_q.clear),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: az ? 'Tri alphabétique actif' : 'Trier de A à Z',
                  child: FilterChip(
                    label: const Text('A–Z', style: TextStyle(fontWeight: FontWeight.w700)),
                    selected: az,
                    showCheckmark: false,
                    onSelected: (v) => setState(() => az = v),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Titres')),
                    ButtonSegment(value: true, label: Text('Chanteurs')),
                  ],
                  selected: {artists},
                  onSelectionChanged: (v) => setState(() => artists = v.first),
                ),
              ),
            ]),
          ),
          Expanded(child: artists ? _artistList(groups) : _songList(songs)),
        ],
      ),
    );
  }

  Widget _songList(List<Song> songs) {
    if (songs.isEmpty) {
      return const Padding(padding: EdgeInsets.all(20), child: Text('Aucun son trouvé.', style: mutedStyle));
    }
    // en-tetes de lettres quand le tri A-Z est actif
    final items = <Object>[];
    String prev = '';
    for (var i = 0; i < songs.length; i++) {
      if (az) {
        final l = letterOf(songs[i].title);
        if (l != prev) {
          items.add(l);
          prev = l;
        }
      }
      items.add(i);
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      itemCount: items.length,
      itemBuilder: (c, n) {
        final it = items[n];
        if (it is String) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 2),
            child: Text(it, style: const TextStyle(color: C.accent, fontWeight: FontWeight.w800, fontSize: 14)),
          );
        }
        final i = it as int;
        final s = songs[i];
        return SongTile(
          song: s,
          queue: songs,
          index: i,
          trailingText: fmt(s.duration),
          selectionMode: sel.isNotEmpty,
          selected: sel.contains(s.id),
          onSelect: () => setState(() => sel.contains(s.id) ? sel.remove(s.id) : sel.add(s.id)),
        );
      },
    );
  }

  Widget _artistList(List<ArtistGroup> groups) {
    if (groups.isEmpty) {
      return const Padding(padding: EdgeInsets.all(20), child: Text('Aucun chanteur trouvé.', style: mutedStyle));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      itemCount: groups.length,
      itemBuilder: (c, i) {
        final g = groups[i];
        return ListTile(
          leading: ClipOval(child: Cover(song: g.songs.first, size: 52, radius: 0)),
          title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(plural(g.songs.length, 'son', 'sons'), style: mutedStyle),
          trailing: const Icon(Icons.chevron_right_rounded, color: C.muted),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArtistScreen(group: g))),
        );
      },
    );
  }
}

class ArtistScreen extends StatelessWidget {
  const ArtistScreen({super.key, required this.group});
  final ArtistGroup group;

  @override
  Widget build(BuildContext context) {
    final songs = [...group.songs]..sort((a, b) => fold(a.title).compareTo(fold(b.title)));
    return Scaffold(
      appBar: AppBar(title: Text(group.name)),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        itemCount: songs.length,
        itemBuilder: (c, i) => SongTile(song: songs[i], queue: songs, index: i, trailingText: fmt(songs[i].duration)),
      ),
    );
  }
}
