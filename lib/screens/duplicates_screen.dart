import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../services/duplicates.dart';
import '../services/library_service.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/cover.dart';
import '../widgets/song_actions.dart';

/// Liste les sons en double et supprime les exemplaires en trop.
/// Par defaut, on garde le plus gros fichier (meilleure qualite) de chaque groupe.
class DuplicatesScreen extends StatefulWidget {
  const DuplicatesScreen({super.key});
  @override
  State<DuplicatesScreen> createState() => _DuplicatesScreenState();
}

class _DuplicatesScreenState extends State<DuplicatesScreen> {
  Set<int>? _del; // ids coches "a supprimer"

  String _size(Song s) => s.size <= 0 ? '' : '${(s.size / 1048576).toStringAsFixed(1)} Mo';

  String _folder(Song s) {
    if (s.folder.isEmpty) return 'Dossier inconnu';
    final parts = s.folder.split('/').where((e) => e.isNotEmpty).toList();
    return parts.length <= 2 ? parts.join('/') : parts.sublist(parts.length - 2).join('/');
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryService>();
    final groups = findDuplicates(lib.songs);
    final allIds = {for (final g in groups) for (final s in g.songs) s.id};
    // premiere ouverture (ou apres une suppression) : on coche les exemplaires en trop
    _del = (_del ?? {for (final g in groups) ...g.extras.map((s) => s.id)}).intersection(allIds);
    final del = _del!;
    final toDelete = lib.songs.where((s) => del.contains(s.id)).toList();

    void toggle(DupGroup g, Song s) {
      setState(() {
        if (del.contains(s.id)) {
          _del = {...del}..remove(s.id);
        } else {
          final left = g.songs.where((x) => !del.contains(x.id) && x.id != s.id).length;
          if (left == 0) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Garde au moins un exemplaire de chaque son')));
            return;
          }
          _del = {...del, s.id};
        }
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Doublons')),
      body: groups.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Aucun doublon dans ta bibliothèque. 🎉', textAlign: TextAlign.center, style: mutedStyle)))
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  '${plural(groups.length, 'son existe', 'sons existent')} en plusieurs exemplaires. Les copies cochées seront supprimées ; le plus gros fichier (meilleure qualité) est gardé par défaut. Touche un exemplaire pour changer.',
                  style: mutedStyle.copyWith(height: 1.4),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    for (final g in groups) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
                        child: Text('${g.keep.title} · ${g.keep.artist}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      for (final s in g.songs)
                        Material(
                          color: del.contains(s.id) ? C.surface2 : C.surface,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => toggle(g, s),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Row(children: [
                                Icon(del.contains(s.id) ? Icons.delete_rounded : Icons.check_circle_rounded, color: del.contains(s.id) ? C.error : C.ok),
                                const SizedBox(width: 10),
                                Cover(song: s, size: 44, radius: 8),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(_folder(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                    Text([fmt(s.duration), _size(s)].where((e) => e.isNotEmpty).join(' · '), style: mutedStyle.copyWith(fontSize: 12)),
                                  ]),
                                ),
                                Text(del.contains(s.id) ? 'À supprimer' : 'Gardé', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: del.contains(s.id) ? C.error : C.ok)),
                              ]),
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: FilledButton(
                    onPressed: toDelete.isEmpty
                        ? null
                        : () async {
                            await deleteSongsFlow(context, toDelete);
                            if (mounted) setState(() => _del = null);
                          },
                    child: Text(toDelete.isEmpty ? 'Rien à supprimer' : 'Supprimer ${plural(toDelete.length, 'copie', 'copies')}'),
                  ),
                ),
              ),
            ]),
    );
  }
}
