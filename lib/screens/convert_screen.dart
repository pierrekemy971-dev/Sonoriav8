import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/converter_service.dart';
import '../services/player_service.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/cover.dart';
import 'shell.dart';

class ConvertScreen extends StatefulWidget {
  const ConvertScreen({super.key});
  @override
  State<ConvertScreen> createState() => _ConvertScreenState();
}

class _ConvertScreenState extends State<ConvertScreen> {
  final _url = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData('text/plain');
    if (d?.text != null) setState(() => _url.text = d!.text!.trim());
  }

  Future<void> _go() async {
    final url = _url.text.trim();
    if (!url.startsWith('http')) {
      setState(() => _error = 'Colle un lien complet (https://…).');
      return;
    }
    setState(() => _error = null);
    try {
      await context.read<ConverterService>().convert(url);
      _url.clear();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final conv = context.watch<ConverterService>();
    final store = context.watch<LocalStore>();
    final noServer = store.serverUrl.isEmpty;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        children: [
          const Text('Convertir un lien', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text(
            'Colle un lien YouTube ou Spotify. Le son est converti en MP3, ajouté à ta bibliothèque (dossier Musique/Sonoria), et ses paroles sont cherchées automatiquement.',
            style: TextStyle(color: C.muted, height: 1.45),
          ),
          const SizedBox(height: 16),
          if (noServer)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Serveur de conversion non configuré', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('Le convertisseur a besoin de ton petit serveur (dossier "server" du projet).', style: mutedStyle),
                TextButton(onPressed: () => shellTab.value = 4, child: const Text('Configurer dans Profil')),
              ]),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _url,
            enabled: !conv.busy,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              hintText: 'https://youtube.com/watch?v=…',
              suffixIcon: IconButton(tooltip: 'Coller', icon: const Icon(Icons.content_paste_rounded), onPressed: _paste),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: conv.busy ? null : _go, child: const Text('Convertir en MP3')),
          if (conv.busy) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(conv.status, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ]),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: C.error)),
          ],
          const SizedBox(height: 8),
          const Text(
            'Pour un lien Spotify, le titre est retrouvé sur YouTube puis converti. À utiliser uniquement pour des contenus dont tu as le droit.',
            style: TextStyle(color: C.muted, fontSize: 12, height: 1.4),
          ),
          if (conv.history.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text('Convertis récemment', style: sectionStyle),
            const SizedBox(height: 8),
            for (final r in conv.history)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Cover(song: r.song, size: 52),
                title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(r.existed ? 'Déjà dans ta bibliothèque' : (r.artist.isEmpty ? 'Ajouté à ta bibliothèque' : r.artist), style: mutedStyle),
                trailing: r.song == null
                    ? null
                    : IconButton(
                        tooltip: 'Lire',
                        icon: const Icon(Icons.play_circle_fill_rounded, color: C.accent, size: 32),
                        onPressed: () => context.read<PlayerService>().playQueue([r.song!], 0),
                      ),
              ),
          ],
        ],
      ),
    );
  }
}
