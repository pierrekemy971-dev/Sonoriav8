import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../services/library_service.dart';
import '../services/lyrics_service.dart';
import '../services/store.dart';
import '../theme.dart';
import 'import_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool signup = true;
  bool busy = false;
  String? error;
  final _name = TextEditingController();
  final _mail = TextEditingController();
  final _pw = TextEditingController();
  late final TextEditingController _server;
  late final TextEditingController _key;

  @override
  void initState() {
    super.initState();
    final s = context.read<LocalStore>();
    _server = TextEditingController(text: s.serverUrl);
    _key = TextEditingController(text: s.serverKey);
  }

  @override
  void dispose() {
    _name.dispose();
    _mail.dispose();
    _pw.dispose();
    _server.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthService>();
    setState(() {
      busy = true;
      error = null;
    });
    final err = signup ? await auth.signUp(_name.text, _mail.text, _pw.text) : await auth.signIn(_mail.text, _pw.text);
    if (mounted) {
      setState(() {
        busy = false;
        error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final lib = context.watch<LibraryService>();
    final store = context.watch<LocalStore>();
    final lyrics = context.watch<LyricsService>();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          const Text('Mon compte', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          if (!auth.available)
            _card(const Text('Comptes non configurés dans cet APK (Firebase absent). L\'appli fonctionne quand même en local : bibliothèque, paroles, favoris et stats.', style: TextStyle(color: C.muted, height: 1.4)))
          else if (auth.signedIn)
            _card(Row(children: [
              CircleAvatar(radius: 28, backgroundColor: C.accent, child: Text(auth.name.characters.first.toUpperCase(), style: const TextStyle(color: C.onAccent, fontWeight: FontWeight.w800, fontSize: 22))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(auth.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                  Text('${lib.songs.length} sons · ${lib.artists.length} chanteurs · ${store.favs.length} favoris', style: mutedStyle),
                ]),
              ),
            ]))
          else
            _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(signup ? 'Créer mon compte' : 'Connexion', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              const SizedBox(height: 4),
              const Text('Un compte pour partager des playlists avec tes amis.', style: mutedStyle),
              const SizedBox(height: 12),
              if (signup) ...[TextField(controller: _name, decoration: const InputDecoration(hintText: 'Pseudo')), const SizedBox(height: 10)],
              TextField(controller: _mail, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'E-mail')),
              const SizedBox(height: 10),
              TextField(controller: _pw, obscureText: true, decoration: const InputDecoration(hintText: 'Mot de passe')),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: C.error))),
              const SizedBox(height: 12),
              FilledButton(onPressed: busy ? null : _submit, child: Text(signup ? 'Créer mon compte' : 'Se connecter')),
              TextButton(
                onPressed: () => setState(() {
                  signup = !signup;
                  error = null;
                }),
                child: Text(signup ? 'J\'ai déjà un compte' : 'Pas encore de compte ? En créer un'),
              ),
            ])),
          const SizedBox(height: 14),
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Samsung Music', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              lyrics.running
                  ? '${lib.songs.length} sons importés · paroles ${lyrics.done}/${lyrics.total}'
                  : '${lib.songs.length} sons importés depuis ton téléphone',
              style: mutedStyle,
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImportScreen())),
              child: const Text('Gérer l\'import Samsung Music'),
            ),
          ])),
          const SizedBox(height: 14),
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Serveur de conversion', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Adresse de ton petit serveur (voir le dossier "server").', style: mutedStyle),
            const SizedBox(height: 10),
            TextField(controller: _server, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://mon-serveur.exemple.com')),
            const SizedBox(height: 10),
            TextField(controller: _key, obscureText: true, decoration: const InputDecoration(hintText: 'Clé secrète (SONORIA_API_KEY)')),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                store.setServer(_server.text, _key.text);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Serveur enregistré')));
              },
              child: const Text('Enregistrer'),
            ),
          ])),
          if (auth.available && auth.signedIn) ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: auth.signOut, child: const Text('Se déconnecter')),
          ],
        ],
      ),
    );
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
        child: child,
      );
}
