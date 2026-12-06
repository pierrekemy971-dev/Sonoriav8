import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../screens/playlists_screen.dart';
import '../services/player_service.dart';
import '../services/store.dart';
import '../theme.dart';
import 'cover.dart';
import 'song_actions.dart';

class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.queue,
    required this.index,
    this.trailingText,
    this.showAlbum = false,
    this.selectionMode = false,
    this.selected = false,
    this.onSelect,
  });

  final Song song;
  final List<Song> queue;
  final int index;
  final String? trailingText;
  final bool showAlbum;
  final bool selectionMode; // true : un toucher coche / decoche le son
  final bool selected;
  final VoidCallback? onSelect; // appele par un appui long, ou un toucher en mode selection

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LocalStore>();
    final player = context.watch<PlayerService>();
    final isCurrent = player.current?.id == song.id;
    final fav = store.isFav(song.key);
    return Material(
      color: selected ? C.surface2 : (isCurrent ? C.surface : Colors.transparent),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: selectionMode ? onSelect : () => context.read<PlayerService>().playQueue(queue, index),
        onLongPress: onSelect,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              selectionMode
                  ? Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: selected ? C.accent : C.muted)
                  : const SizedBox.shrink(),
              if (selectionMode) const SizedBox(width: 10),
              Cover(song: song, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: isCurrent ? C.accent : C.text)),
                    Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                  ],
                ),
              ),
              if (trailingText != null) Text(trailingText!, style: mutedStyle.copyWith(fontSize: 12)),
              if (!selectionMode)
              IconButton(
                tooltip: fav ? 'Retirer des favoris' : 'Ajouter aux favoris',
                onPressed: () => context.read<LocalStore>().toggleFav(song.key),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? C.accent : C.muted),
              ),
              if (!selectionMode)
              PopupMenuButton<String>(
                tooltip: 'Plus',
                icon: const Icon(Icons.more_vert, color: C.muted),
                color: C.surface2,
                onSelected: (v) {
                  if (v == 'next') {
                    context.read<PlayerService>().playNext(song);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ajouté à la suite')));
                  } else if (v == 'mine') {
                    addToLocalPlaylistFlow(context, [song]);
                  } else if (v == 'playlist') {
                    addSongToSharedPlaylist(context, song);
                  } else if (v == 'delete') {
                    deleteSongsFlow(context, [song]);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'next', child: Text('Lire ensuite')),
                  PopupMenuItem(value: 'mine', child: Text('Ajouter à une playlist')),
                  PopupMenuItem(value: 'playlist', child: Text('Ajouter à une playlist partagée')),
                  PopupMenuItem(value: 'delete', child: Text('Supprimer du téléphone', style: TextStyle(color: C.error))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
