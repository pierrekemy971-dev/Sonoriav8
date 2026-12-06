String fmt(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

const _from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
const _to = 'aaaaaaceeeeiiiinooooouuuuyy';

/// Minuscules sans accents, pour les tris et les recherches.
String fold(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = _from.indexOf(c);
    b.write(i >= 0 ? _to[i] : c);
  }
  return b.toString();
}

/// Lettre d'en-tete pour le tri alphabetique.
String letterOf(String title) {
  final f = fold(title.trim());
  if (f.isEmpty) return '#';
  final c = f[0];
  if (RegExp(r'[0-9]').hasMatch(c)) return '#';
  return c.toUpperCase();
}

String plural(int n, String one, String many) => n <= 1 ? '$n $one' : '$n $many';
