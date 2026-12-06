import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/library_service.dart';
import '../services/lyrics_service.dart';
import '../services/store.dart';
import '../widgets/mini_player.dart';
import 'convert_screen.dart';
import 'home_screen.dart';
import 'import_screen.dart';
import 'library_screen.dart';
import 'playlists_screen.dart';
import 'profile_screen.dart';

/// Onglet affiche (0 Accueil, 1 Biblio, 2 Convertir, 3 Playlists, 4 Profil).
final shellTab = ValueNotifier<int>(0);

/// Premier lancement : ecran d'import. Ensuite : l'appli.
class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  /// Au lancement et au retour dans l'appli : prend en compte les nouveaux sons.
  Future<void> _refresh() async {
    final store = context.read<LocalStore>();
    final lib = context.read<LibraryService>();
    final lyrics = context.read<LyricsService>();
    if (!store.onboarded || !store.autoImport) return;
    if (!await lib.hasPermission()) return;
    await lib.scan();
    lyrics.prefetch(lib.songs);
  }

  @override
  Widget build(BuildContext context) {
    final onboarded = context.select<LocalStore, bool>((s) => s.onboarded);
    return onboarded ? const Shell() : const ImportScreen(onboarding: true);
  }
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: shellTab,
      builder: (context, tab, _) => Scaffold(
        body: IndexedStack(
          index: tab,
          children: const [HomeScreen(), LibraryScreen(), ConvertScreen(), PlaylistsScreen(), ProfileScreen()],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => shellTab.value = i,
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Accueil'),
                NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music_rounded), label: 'Biblio'),
                NavigationDestination(icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download_rounded), label: 'Convertir'),
                NavigationDestination(icon: Icon(Icons.group_outlined), selectedIcon: Icon(Icons.group_rounded), label: 'Playlists'),
                NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
