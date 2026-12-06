import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/library_service.dart';
import '../services/lyrics_service.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/cover.dart';

/// Recupere les sons deja presents sur le telephone (ceux de Samsung Music).
/// Sert d'ecran de bienvenue au premier lancement, puis de page de gestion de l'import.
class ImportScreen extends StatelessWidget {
  const ImportScreen({super.key, this.onboarding = false});
  final bool onboarding;

  Future<void> _start(BuildContext context) async {
    final lib = context.read<LibraryService>();
    final lyrics = context.read<LyricsService>();
    final ok = await lib.requestPermission();
    if (!ok) return;
    await lib.scan();
    lyrics.prefetch(lib.songs);
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryService>();
    final lyrics = context.watch<LyricsService>();
    final store = context.watch<LocalStore>();
    final ready = lib.state == LibState.ready;
    final scanning = lib.state == LibState.scanning;
    final artists = lib.artists.length;

    return Scaffold(
      appBar: onboarding ? null : AppBar(title: const Text('Import Samsung Music')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          children: [
            if (onboarding)
              Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/logo.png', width: 48, height: 48)),
                const SizedBox(width: 12),
                const Text('Sonoria', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              ]),
            const SizedBox(height: 16),
            const Text('Récupère tes sons Samsung Music', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.15)),
            const SizedBox(height: 20),
            if (!ready && !scanning) ...[
              const _Step(n: 1, title: 'Autorise l\'accès à tes fichiers audio', text: 'Sonoria lit les mêmes fichiers que Samsung Music. Rien n\'est déplacé, copié ni supprimé.'),
              const _Step(n: 2, title: 'Sonoria scanne ton téléphone', text: 'Musique, Téléchargements et carte SD.'),
              const _Step(n: 3, title: 'Tes sons arrivent avec leur pochette', text: 'Titre, chanteur et image sont repris de chaque fichier, et les paroles sont cherchées pour chaque son.'),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => _start(context), child: const Text('Autoriser et importer mes sons')),
              if (lib.state == LibState.denied) ...[
                const SizedBox(height: 12),
                const Text('Sans cette autorisation, Sonoria ne peut pas voir tes sons.', style: TextStyle(color: C.error)),
                TextButton(onPressed: openAppSettings, child: const Text('Ouvrir les réglages du téléphone')),
              ],
              if (lib.state == LibState.error) Text('Erreur : ${lib.error}', style: const TextStyle(color: C.error)),
            ],
            if (scanning)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
                child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Analyse de ton téléphone…', style: TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(height: 12),
                  LinearProgressIndicator(),
                ]),
              ),
            if (ready) ...[
              Row(children: [
                _Stat(value: '${lib.songs.length}', label: 'sons importés'),
                const SizedBox(width: 10),
                _Stat(value: '$artists', label: 'chanteurs'),
                const SizedBox(width: 10),
                _Stat(value: lyrics.running ? '${lyrics.done}/${lyrics.total}' : '✓', label: 'paroles'),
              ]),
              const SizedBox(height: 14),
              SwitchListTile(
                tileColor: C.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                title: const Text('Ajouter automatiquement les nouveaux sons', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                subtitle: const Text('Dès qu\'un MP3 arrive sur ton téléphone', style: mutedStyle),
                value: store.autoImport,
                onChanged: store.setAutoImport,
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  if (onboarding) {
                    store.setOnboarded();
                  } else {
                    Navigator.of(context).pop();
                  }
                },
                child: Text(onboarding ? 'Ouvrir ma bibliothèque' : 'Terminé'),
              ),
              TextButton(onPressed: () => _start(context), child: const Text('Rescanner maintenant')),
              const SizedBox(height: 8),
              for (final s in lib.songs.take(40))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Cover(song: s, size: 48),
                  title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                  trailing: lyrics.hasCached(s) && (store.lyricsCache[s.key]?['none'] != true)
                      ? const Icon(Icons.check_circle_rounded, color: C.ok, size: 20)
                      : const Icon(Icons.hourglass_empty_rounded, color: C.muted, size: 18),
                ),
              if (lib.songs.length > 40) Padding(padding: const EdgeInsets.only(top: 8), child: Text('… et ${lib.songs.length - 40} autres sons', style: mutedStyle)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.title, required this.text});
  final int n;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(radius: 14, backgroundColor: C.accent, child: Text('$n', style: const TextStyle(color: C.onAccent, fontWeight: FontWeight.w800))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            const SizedBox(height: 2),
            Text(text, style: mutedStyle.copyWith(height: 1.4)),
          ]),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          Text(label, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      ),
    );
  }
}
