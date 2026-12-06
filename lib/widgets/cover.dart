import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../services/library_service.dart';

const _palettes = [
  [Color(0xFF243B9E), Color(0xFFE86F51)],
  [Color(0xFF7A1F46), Color(0xFFF2A65A)],
  [Color(0xFF0E5C4A), Color(0xFF8FD3B6)],
  [Color(0xFF3B2A63), Color(0xFFC4A3F2)],
  [Color(0xFF12303F), Color(0xFF2E86AB)],
  [Color(0xFF5B1F0E), Color(0xFFE4572E)],
  [Color(0xFF17301B), Color(0xFF7FB069)],
  [Color(0xFF2A35D8), Color(0xFF86CFCF)],
];

/// Pochette du son : l'image integree au fichier MP3 si elle existe,
/// sinon une pochette generee (toujours la meme pour un meme son).
class Cover extends StatelessWidget {
  const Cover({super.key, required this.song, this.size = 52, this.radius = 10});
  final Song? song;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fallback = _Fallback(seed: song?.key ?? 'sonoria', size: size);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: song == null
            ? fallback
            : FutureBuilder<Uint8List?>(
                future: context.read<LibraryService>().artwork(song!),
                builder: (c, snap) {
                  final b = snap.data;
                  if (b == null) return fallback;
                  return Image.memory(
                    b,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    cacheWidth: (size * 2).round().clamp(96, 900).toInt(),
                    errorBuilder: (_, __, ___) => fallback,
                  );
                },
              ),
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.seed, required this.size});
  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = _palettes[seed.hashCode.abs() % _palettes.length];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: pal),
      ),
      child: Center(child: Icon(Icons.music_note_rounded, color: Colors.white70, size: size * 0.42)),
    );
  }
}
