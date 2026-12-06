import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../services/library_service.dart';
import '../services/player_service.dart';
import '../services/store.dart';
import '../theme.dart';

Future<String?> askName(BuildContext context, String title, {String hint = '', String initial = ''}) {
  final ctl = TextEditingController(text: initial);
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

/// Supprime des sons du telephone, apres confirmation (puis Android redemande l'autorisation).
Future<void> deleteSongsFlow(BuildContext context, List<Song> songs) async {
  if (songs.isEmpty) return;
  final lib = context.read<LibraryService>();
  final store = context.read<LocalStore>();
  final player = context.read<PlayerService>();
  final messenger = ScaffoldMessenger.of(context);
  final many = songs.length > 1;

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: C.surface,
      title: Text(many ? 'Supprimer ${songs.length} sons ?' : 'Supprimer ce son ?'),
      content: Text(
        many
            ? 'Ces fichiers seront supprimés de ton téléphone : ils disparaîtront aussi de Samsung Music et de tes playlists. Cette action est définitive.'
            : '« ${songs.first.title} » sera supprimé de ton téléphone : il disparaîtra aussi de Samsung Music et de tes playlists. Cette action est définitive.',
        style: const TextStyle(height: 1.4),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer', style: TextStyle(color: C.error))),
      ],
    ),
  );
  if (ok != true) return;

  await player.stopIfDeleted(songs.map((s) => s.id).toSet());
  final done = await lib.deleteSongs(songs);
  if (done) {
    store.forget(songs.map((s) => s.key).where((k) => !lib.byKey.containsKey(k)));
    messenger.showSnackBar(SnackBar(content: Text(many ? '${songs.length} sons supprimés' : 'Son supprimé')));
  } else {
    messenger.showSnackBar(const SnackBar(content: Text('Suppression annulée')));
  }
}

/// Ajoute des sons a une de tes playlists (ou en cree une).
Future<void> addToLocalPlaylistFlow(BuildContext context, List<Song> songs) async {
  if (songs.isEmpty) return;
  final store = context.read<LocalStore>();
  final messenger = ScaffoldMessenger.of(context);

  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: C.surface,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('Ajouter à une playlist', style: sectionStyle)),
        ListTile(
          leading: const Icon(Icons.add_rounded, color: C.accent),
          title: const Text('Nouvelle playlist'),
          onTap: () => Navigator.pop(c, '__new__'),
        ),
        for (final p in store.playlists)
          ListTile(
            leading: const Icon(Icons.queue_music_rounded),
            title: Text(p.name),
            subtitle: Text('${p.keys.length} sons', style: mutedStyle),
            onTap: () => Navigator.pop(c, p.id),
          ),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;

  String id;
  if (choice == '__new__') {
    final name = await askName(context, 'Nom de la playlist', hint: 'Ex : Sport');
    if (name == null || name.trim().isEmpty) return;
    id = store.createPlaylist(name);
  } else {
    id = choice;
  }
  final n = store.addToPlaylist(id, songs.map((s) => s.key));
  final name = store.playlist(id)?.name ?? 'la playlist';
  messenger.showSnackBar(SnackBar(content: Text(n == 0 ? 'Déjà dans $name' : '$n ajouté${n > 1 ? 's' : ''} à $name')));
}
