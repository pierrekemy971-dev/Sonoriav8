import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'screens/shell.dart';
import 'services/auth_service.dart';
import 'services/converter_service.dart';
import 'services/library_service.dart';
import 'services/lyrics_service.dart';
import 'services/player_service.dart';
import 'services/playlist_service.dart';
import 'services/store.dart';
import 'theme.dart';

/// On affiche l'appli tout de suite, puis on prepare les services un par un.
/// Chaque etape a un delai maximum : un service qui bloque ne peut plus figer l'appli.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Boot());
}

class _Ready {
  _Ready(this.store, this.firebaseOk, this.notes);
  final LocalStore store;
  final bool firebaseOk;
  final List<String> notes;
}

class Boot extends StatefulWidget {
  const Boot({super.key});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  String step = 'Démarrage…';
  Object? fatal;
  _Ready? ready;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      fatal = null;
      step = 'Démarrage…';
    });
    final notes = <String>[];
    try {
      setState(() => step = 'Lecteur audio…');
      try {
        await JustAudioBackground.init(
          androidNotificationChannelId: 'com.sonoria.sonoria.audio',
          androidNotificationChannelName: 'Lecture Sonoria',
          androidNotificationOngoing: true,
        ).timeout(const Duration(seconds: 8));
      } catch (e) {
        notes.add('Contrôles de notification indisponibles : $e');
      }

      setState(() => step = 'Comptes…');
      var firebaseOk = false;
      try {
        await Firebase.initializeApp().timeout(const Duration(seconds: 8));
        firebaseOk = true;
      } catch (e) {
        notes.add('Firebase non actif : $e');
      }

      setState(() => step = 'Tes données…');
      final store = LocalStore();
      try {
        await store.load().timeout(const Duration(seconds: 8));
      } catch (e) {
        notes.add('Données locales : $e');
      }

      if (mounted) setState(() => ready = _Ready(store, firebaseOk, notes));
    } catch (e) {
      if (mounted) setState(() => fatal = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = ready;
    if (r != null) return SonoriaApp(store: r.store, firebaseOk: r.firebaseOk);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ClipRRect(borderRadius: BorderRadius.circular(24), child: Image.asset('assets/logo.png', width: 110, height: 110)),
              const SizedBox(height: 24),
              if (fatal == null) ...[
                const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
                const SizedBox(height: 14),
                Text(step, style: mutedStyle),
              ] else ...[
                const Text('Sonoria n\'a pas pu démarrer', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 8),
                SelectableText('$fatal', textAlign: TextAlign.center, style: const TextStyle(color: C.error, fontSize: 12)),
                const SizedBox(height: 12),
                FilledButton(onPressed: _run, child: const Text('Réessayer')),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class SonoriaApp extends StatelessWidget {
  const SonoriaApp({super.key, required this.store, required this.firebaseOk});
  final LocalStore store;
  final bool firebaseOk;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LocalStore>.value(value: store),
        ChangeNotifierProvider(create: (_) => LibraryService()),
        ChangeNotifierProvider(create: (_) => LyricsService(store)),
        ChangeNotifierProvider(create: (c) => PlayerService(store, c.read<LibraryService>())),
        ChangeNotifierProvider(create: (_) => AuthService(firebaseOk)),
        Provider<PlaylistService?>(create: (_) => firebaseOk ? PlaylistService() : null),
        ChangeNotifierProxyProvider2<LibraryService, LyricsService, ConverterService>(
          create: (c) => ConverterService(store, c.read<LibraryService>(), c.read<LyricsService>()),
          update: (c, lib, lyr, prev) => prev ?? ConverterService(store, lib, lyr),
        ),
      ],
      child: MaterialApp(
        title: 'Sonoria',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const Gate(),
      ),
    );
  }
}
