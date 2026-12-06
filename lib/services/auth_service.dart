import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Comptes (Firebase Auth). Si Firebase n'est pas configure, `available` vaut false
/// et l'appli fonctionne quand meme, sans comptes ni playlists partagees.
class AuthService extends ChangeNotifier {
  AuthService(this.available) {
    if (available) {
      user = FirebaseAuth.instance.currentUser;
      _sub = FirebaseAuth.instance.userChanges().listen((u) {
        user = u;
        notifyListeners();
      });
    }
  }

  final bool available;
  User? user;
  StreamSubscription<User?>? _sub;

  bool get signedIn => user != null;
  String get uid => user?.uid ?? '';
  String get name {
    final n = user?.displayName;
    if (n != null && n.trim().isNotEmpty) return n;
    return user?.email?.split('@').first ?? 'Moi';
  }

  /// Retourne null si tout va bien, sinon le message d'erreur.
  Future<String?> signUp(String name, String email, String password) async {
    try {
      final c = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email.trim(), password: password);
      await c.user?.updateDisplayName(name.trim());
      await c.user?.reload();
      user = FirebaseAuth.instance.currentUser;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return _msg(e.code);
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  Future<String?> signIn(String email, String password) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email.trim(), password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _msg(e.code);
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  Future<void> signOut() => FirebaseAuth.instance.signOut();

  String _msg(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Cet e-mail a déjà un compte.';
      case 'invalid-email':
        return 'E-mail invalide.';
      case 'weak-password':
        return 'Mot de passe trop court (6 caractères minimum).';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-mail ou mot de passe incorrect.';
      case 'network-request-failed':
        return 'Pas de connexion internet.';
      default:
        return 'Erreur ($code).';
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
