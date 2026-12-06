import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../services/auth_service.dart';
import '../services/converter_service.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import '../services/playlist_service.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/cover.dart';
import 'my_playlists_screen.dart';
import 'shell.dart';

void _snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

/// Menu "Ajouter a une playlist partagee" d'un son.
Future<void> addSongToSharedPlaylist(BuildContext context, Song song) async {
  final auth = context.read<AuthService>();
  if (!auth.available || !auth.signedIn) {
    _snack(context, 'Connecte-toi dans Profil pour utiliser les playlists partagées.');
    return;
  }
  final svc = context.read<PlaylistService?>();
  if (svc == null) return;
  final store = context.read<LocalStore>();
  final lists = await svc.mine(auth.uid).first;
  if (lists.isEmpty) {
    _snack(context, 'Crée d\'abord une playlist partagée.');
    return;
  }
  final chosen = await showModalBottomSheet<SharedPlaylist>(
    context: context,
    backgroundColor: C.surface,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('Ajouter à…', style: sectionStyle)),
        for (final p in lists) ListTile(title: Text(p.name), onTap: () => Navigator.pop(c, p)),
      ]),
    ),
  );
  if (chosen == null) return;
  await svc.addTrack(chosen.id, auth.uid, auth.name, song, sourceUrl: store.sources[song.key]);
  _snack(context, 'Ajouté à ${chosen.name}');
}

class SharedPlaylistsView extends StatelessWidget {
  const SharedPlaylistsView({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final svc = context.read<PlaylistService?>();

    Widget body;
    if (!auth.available || svc == null) {
      body = const _Notice(title: 'Comptes non configurés', text: 'Pour utiliser les playlists partagées, ajoute ton fichier google-services.json (voir le README), puis recompile l\'appli.');
    } else if (!auth.signedIn) {
      body = _Notice(
        title: 'Connecte-toi pour partager',
        text: 'Crée ton compte pour faire des playlists avec tes amis.',
        action: TextButton(onPressed: () => shellTab.value = 4, child: const Text('Aller dans Profil')),
      );
    } else {
      body = StreamBuilder<List<SharedPlaylist>>(
        stream: svc.mine(auth.uid),
        builder: (c, snap) {
          if (snap.hasError) return _Notice(title: 'Erreur', text: '${snap.error}');
          final lists = snap.data ?? [];
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              for (final p in lists)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlaylistDetailScreen(id: p.id))),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        Cover(song: null, size: 56, radius: 12),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                            Text(plural(p.members.length, 'membre', 'membres'), style: mutedStyle),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              OutlinedButton(onPressed: () => _create(context, svc, auth), child: const Text('+ Nouvelle playlist partagée')),
              const SizedBox(height: 8),
              TextButton(onPressed: () => _join(context, svc, auth), child: const Text('Rejoindre avec un code')),
            ],
          );
        },
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Text('Chacun ajoute ses propres sons, et tous les membres voient la playlist.', style: TextStyle(color: C.muted, height: 1.4)),
      ),
      Expanded(child: body),
    ]);
  }

  Future<void> _create(BuildContext context, PlaylistService svc, AuthService auth) async {
    final name = await _askText(context, 'Nom de la playlist', 'Ex : Road trip');
    if (name == null || name.trim().isEmpty) return;
    await svc.create(auth.uid, auth.name, name);
  }

  Future<void> _join(BuildContext context, PlaylistService svc, AuthService auth) async {
    final code = await _askText(context, 'Code de la playlist', 'Ex : K7M2QX');
    if (code == null || code.trim().isEmpty) return;
    try {
      final err = await svc.join(auth.uid, auth.name, code);
      if (err != null) _snack(context, err);
    } catch (e) {
      _snack(context, 'Impossible de rejoindre : $e');
    }
  }
}

Future<String?> _askText(BuildContext context, String title, String hint) {
  final ctl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: C.surface,
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
        TextButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('OK')),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.title, required this.text, this.action});
  final String title;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(text, style: mutedStyle.copyWith(height: 1.4)),
            if (action != null) action!,
          ]),
        ),
      );
}

class PlaylistDetailScreen extends StatelessWidget {
  const PlaylistDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final svc = context.read<PlaylistService?>()!;
    final auth = context.watch<AuthService>();
    final lib = context.watch<LibraryService>();
    final store = context.read<LocalStore>();

    return StreamBuilder<SharedPlaylist>(
      stream: svc.one(id),
      builder: (c, psnap) {
        final pl = psnap.data;
        return Scaffold(
          appBar: AppBar(title: Text(pl?.name ?? 'Playlist')),
          body: pl == null
              ? const Center(child: CircularProgressIndicator())
              : StreamBuilder<List<SharedTrack>>(
                  stream: svc.tracks(id),
                  builder: (c, tsnap) {
                    final tracks = tsnap.data ?? [];
                    final local = [for (final t in tracks) if (lib.byKey[t.key] != null) lib.byKey[t.key]!];
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      children: [
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final n in pl.members.values) Chip(avatar: CircleAvatar(child: Text(n.isEmpty ? '?' : n[0].toUpperCase())), label: Text(n)),
                        ]),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: pl.code));
                                _snack(context, 'Code ${pl.code} copié : envoie-le à tes amis');
                              },
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: Text('Code ${pl.code}'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                              onPressed: () => _addMine(context, svc, auth, pl, store),
                              child: const Text('Ajouter mon son'),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        if (tracks.isEmpty) const Text('Aucun son pour l\'instant.', style: mutedStyle),
                        for (final t in tracks) _TrackRow(track: t, pl: pl, local: lib.byKey[t.key], queue: local, svc: svc, uid: auth.uid),
                      ],
                    );
                  },
                ),
        );
      },
    );
  }

  Future<void> _addMine(BuildContext context, PlaylistService svc, AuthService auth, SharedPlaylist pl, LocalStore store) async {
    final lib = context.read<LibraryService>();
    final song = await showModalBottomSheet<Song>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.surface,
      builder: (c) => _SongPicker(songs: lib.songs),
    );
    if (song == null) return;
    await svc.addTrack(pl.id, auth.uid, auth.name, song, sourceUrl: store.sources[song.key]);
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({required this.track, required this.pl, required this.local, required this.queue, required this.svc, required this.uid});
  final SharedTrack track;
  final SharedPlaylist pl;
  final Song? local;
  final List<Song> queue;
  final PlaylistService svc;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final mine = track.addedBy == uid;
    Widget? trailing;
    if (local == null) {
      trailing = track.sourceUrl != null
          ? IconButton(
              tooltip: 'Ajouter à ma bibliothèque',
              icon: const Icon(Icons.download_rounded, color: C.accent),
              onPressed: () async {
                _snack(context, 'Conversion lancée…');
                try {
                  await context.read<ConverterService>().convert(track.sourceUrl!);
                  _snack(context, 'Ajouté à ta bibliothèque');
                } catch (e) {
                  _snack(context, '$e');
                }
              },
            )
          : const Text('Pas sur ton\ntéléphone', textAlign: TextAlign.right, style: TextStyle(color: C.muted, fontSize: 11));
    } else if (mine) {
      trailing = IconButton(tooltip: 'Retirer', icon: const Icon(Icons.close_rounded, color: C.muted), onPressed: () => svc.removeTrack(pl.id, track.id));
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: local != null,
      leading: Cover(song: local, size: 52),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${track.artist} · par ${mine ? 'moi' : track.addedByName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
      trailing: trailing,
      onTap: local == null ? null : () => context.read<PlayerService>().playQueue(queue, queue.indexWhere((s) => s.id == local!.id)),
    );
  }
}

class _SongPicker extends StatefulWidget {
  const _SongPicker({required this.songs});
  final List<Song> songs;
  @override
  State<_SongPicker> createState() => _SongPickerState();
}

class _SongPickerState extends State<_SongPicker> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final f = fold(q.trim());
    final list = widget.songs.where((s) => f.isEmpty || fold(s.title).contains(f) || fold(s.artist).contains(f)).toList()
      ..sort((a, b) => fold(a.title).compareTo(fold(b.title)));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => q = v),
              decoration: const InputDecoration(hintText: 'Choisir un de mes sons', prefixIcon: Icon(Icons.search_rounded)),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (c, i) => ListTile(
                leading: Cover(song: list[i], size: 44, radius: 8),
                title: Text(list[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(list[i].artist, style: mutedStyle),
                onTap: () => Navigator.pop(c, list[i]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Onglet Playlists : les tiennes (et automatiques) ou celles partagees avec tes amis.
class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key});
  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  bool shared = false;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Text('Playlists', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Mes playlists')),
                ButtonSegment(value: true, label: Text('Partagées')),
              ],
              selected: {shared},
              onSelectionChanged: (v) => setState(() => shared = v.first),
            ),
          ),
        ),
        Expanded(child: shared ? const SharedPlaylistsView() : const MyPlaylistsView()),
      ]),
    );
  }
}
