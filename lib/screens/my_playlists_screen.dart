import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../services/auto_playlists.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/cover.dart';
import '../widgets/song_actions.dart';
import '../widgets/song_tile.dart';

/// Onglet "Mes playlists" : celles que tu crees + celles generees automatiquement.
class MyPlaylistsView extends StatelessWidget {
  const MyPlaylistsView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LocalStore>();
    final lib = context.watch<LibraryService>();
    final autos = buildAutoPlaylists(lib.songs, store);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      children: [
        FilledButton.icon(
          onPressed: () async {
            final name = await askName(context, 'Nom de la playlist', hint: 'Ex : Road trip');
            if (name == null || name.trim().isEmpty || !context.mounted) return;
            final id = store.createPlaylist(name);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LocalPlaylistScreen(id: id)));
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Nouvelle playlist'),
        ),
        const SizedBox(height: 16),
        if (store.playlists.isEmpty)
          const Text('Crée ta première playlist : choisis tes sons et mets-les dans l\'ordre que tu veux.', style: mutedStyle),
        for (final p in store.playlists)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LocalPlaylistScreen(id: p.id))),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Cover(song: p.keys.map((k) => lib.byKey[k]).whereType<Song>().firstOrNull, size: 56, radius: 12),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      Text(plural(p.keys.length, 'son', 'sons'), style: mutedStyle),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 16),
        const Text('Playlists automatiques', style: sectionStyle),
        const SizedBox(height: 4),
        const Text('Créées pour toi selon tes écoutes, tes chanteurs, la langue et le genre de tes fichiers.', style: mutedStyle),
        const SizedBox(height: 12),
        if (autos.isEmpty) const Text('Écoute quelques sons pour que Sonoria te propose des playlists.', style: mutedStyle),
        for (final a in autos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(12)),
              child: Icon(a.icon, color: C.accent),
            ),
            title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${plural(a.songs.length, 'son', 'sons')} · ${a.subtitle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
            trailing: const Icon(Icons.chevron_right_rounded, color: C.muted),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AutoPlaylistScreen(playlist: a))),
          ),
      ],
    );
  }
}

class _PlayButtons extends StatelessWidget {
  const _PlayButtons({required this.songs});
  final List<Song> songs;
  @override
  Widget build(BuildContext context) {
    final player = context.read<PlayerService>();
    return Row(children: [
      Expanded(
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          onPressed: songs.isEmpty ? null : () => player.playQueue(songs, 0),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Lire'),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          onPressed: songs.isEmpty ? null : () => player.playQueue([...songs]..shuffle(), 0),
          icon: const Icon(Icons.shuffle_rounded),
          label: const Text('Aléatoire'),
        ),
      ),
    ]);
  }
}

class AutoPlaylistScreen extends StatelessWidget {
  const AutoPlaylistScreen({super.key, required this.playlist});
  final AutoPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    final songs = playlist.songs;
    return Scaffold(
      appBar: AppBar(title: Text(playlist.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _PlayButtons(songs: songs),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              final store = context.read<LocalStore>();
              final id = store.createPlaylist(playlist.title, keys: songs.map((s) => s.key));
              Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LocalPlaylistScreen(id: id)));
            },
            icon: const Icon(Icons.bookmark_add_rounded),
            label: const Text('Enregistrer comme ma playlist (modifiable)'),
          ),
          for (var i = 0; i < songs.length; i++) SongTile(song: songs[i], queue: songs, index: i, trailingText: fmt(songs[i].duration)),
        ],
      ),
    );
  }
}

class LocalPlaylistScreen extends StatelessWidget {
  const LocalPlaylistScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LocalStore>();
    final lib = context.watch<LibraryService>();
    final pl = store.playlist(id);
    if (pl == null) return const Scaffold(body: Center(child: Text('Playlist supprimée')));
    final songs = [for (final k in pl.keys) if (lib.byKey[k] != null) lib.byKey[k]!];

    return Scaffold(
      appBar: AppBar(
        title: Text(pl.name),
        actions: [
          PopupMenuButton<String>(
            color: C.surface2,
            onSelected: (v) async {
              if (v == 'rename') {
                final n = await askName(context, 'Renommer la playlist', initial: pl.name);
                if (n != null && n.trim().isNotEmpty) store.renamePlaylist(id, n);
              } else if (v == 'delete') {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    backgroundColor: C.surface,
                    title: const Text('Supprimer la playlist ?'),
                    content: const Text('Les sons restent sur ton téléphone, seule la playlist est supprimée.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer', style: TextStyle(color: C.error))),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  store.deletePlaylist(id);
                  Navigator.of(context).pop();
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Renommer')),
              PopupMenuItem(value: 'delete', child: Text('Supprimer la playlist')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(children: [
              _PlayButtons(songs: songs),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  final picked = await pickSongs(context, lib.songs, exclude: pl.keys.toSet());
                  if (picked != null && picked.isNotEmpty) store.addToPlaylist(id, picked.map((s) => s.key));
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Ajouter des sons'),
              ),
            ]),
          ),
          Expanded(
            child: songs.isEmpty
                ? const Padding(padding: EdgeInsets.all(20), child: Text('Cette playlist est vide. Ajoute des sons avec le bouton ci-dessus.', style: mutedStyle))
                : ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                    buildDefaultDragHandles: false,
                    itemCount: songs.length,
                    onReorder: (o, n) {
                      final list = [...songs.map((s) => s.key)];
                      if (n > o) n -= 1;
                      list.insert(n, list.removeAt(o));
                      store.setPlaylistKeys(id, list);
                    },
                    itemBuilder: (c, i) {
                      final s = songs[i];
                      return ListTile(
                        key: ValueKey(s.key),
                        leading: Cover(song: s, size: 48),
                        title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                        onTap: () => context.read<PlayerService>().playQueue(songs, i),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Retirer de la playlist',
                            icon: const Icon(Icons.remove_circle_outline_rounded, color: C.muted),
                            onPressed: () => store.removeFromPlaylist(id, s.key),
                          ),
                          ReorderableDragStartListener(
                            index: i,
                            child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle_rounded, color: C.muted)),
                          ),
                        ]),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Choisir plusieurs sons de ta bibliotheque.
Future<List<Song>?> pickSongs(BuildContext context, List<Song> all, {Set<String> exclude = const {}}) {
  return showModalBottomSheet<List<Song>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.surface,
    builder: (c) => _MultiPicker(songs: all.where((s) => !exclude.contains(s.key)).toList()),
  );
}

class _MultiPicker extends StatefulWidget {
  const _MultiPicker({required this.songs});
  final List<Song> songs;
  @override
  State<_MultiPicker> createState() => _MultiPickerState();
}

class _MultiPickerState extends State<_MultiPicker> {
  String q = '';
  final Set<int> chosen = {};

  @override
  Widget build(BuildContext context) {
    final f = fold(q.trim());
    final list = widget.songs.where((s) => f.isEmpty || fold(s.title).contains(f) || fold(s.artist).contains(f)).toList()
      ..sort((a, b) => fold(a.title).compareTo(fold(b.title)));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: const InputDecoration(hintText: 'Rechercher un son ou un chanteur', prefixIcon: Icon(Icons.search_rounded)),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (c, i) {
                final s = list[i];
                final on = chosen.contains(s.id);
                return CheckboxListTile(
                  value: on,
                  onChanged: (v) => setState(() => v == true ? chosen.add(s.id) : chosen.remove(s.id)),
                  secondary: Cover(song: s, size: 44, radius: 8),
                  title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: chosen.isEmpty ? null : () => Navigator.pop(context, widget.songs.where((s) => chosen.contains(s.id)).toList()),
              child: Text(chosen.isEmpty ? 'Choisis des sons' : 'Ajouter ${plural(chosen.length, 'son', 'sons')}'),
            ),
          ),
        ]),
      ),
    );
  }
}
