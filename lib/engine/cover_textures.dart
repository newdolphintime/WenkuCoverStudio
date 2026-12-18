import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Generates and caches seamless high-DPI tile images for paper, cloth, film
/// grain, architectural grid, and dot textures so live cover previews run at
/// 120Hz with zero per-frame procedural cost.
abstract final class CoverTextureBank {
  static final _tiles = <String, ui.Image>{};
  static final _pending = <String, Future<ui.Image?>>{};

  static ui.Image? peek(String kind) => _tiles[kind];

  static Future<ui.Image?> ensure(String kind) {
    if (kind.isEmpty || kind == 'none') return Future.value(null);
    final hit = _tiles[kind];
    if (hit != null) return Future.value(hit);
    return _pending.putIfAbsent(kind, () async {
      try {
        final image = await _buildTile(kind);
        if (image != null) _tiles[kind] = image;
        return image;
      } finally {
        _pending.remove(kind);
      }
    });
  }

  static Future<void> warmAll() async {
    await Future.wait([
      ensure('xuan'),
      ensure('linen'),
      ensure('grain'),
      ensure('grid'),
      ensure('dots'),
    ]);
  }

  static Future<ui.Image?> _buildTile(String kind) async {
    final recorder = ui.PictureRecorder();
    final int size;
    if (kind == 'xuan') {
      size = 240;
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      );
      var seed = 1337;
      double rand() {
        seed = (seed * 16807) % 2147483647;
        return (seed - 1) / 2147483646.0;
      }

      final speckleLight = Paint()..color = const Color(0x16FFFDF8);
      final speckleDark = Paint()..color = const Color(0x143C362E);
      for (var i = 0; i < 650; i++) {
        final x = rand() * size;
        final y = rand() * size;
        final r = 0.6 + rand() * 1.1;
        canvas.drawCircle(
          Offset(x, y),
          r,
          rand() > 0.5 ? speckleLight : speckleDark,
        );
      }
      // Delicate mulberry fibers
      for (var i = 0; i < 72; i++) {
        final x = rand() * size;
        final y = rand() * size;
        final len = 8 + rand() * 26;
        final ang = rand() * math.pi * 2;
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.85
          ..color = rand() > 0.4
              ? const Color(0x245A4A34)
              : const Color(0x36FFFFFF);
        final path = Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(
            x + math.cos(ang + 0.4) * len * 0.5,
            y + math.sin(ang + 0.4) * len * 0.5,
            x + math.cos(ang) * len,
            y + math.sin(ang) * len,
          );
        canvas.drawPath(path, p);
      }
    } else if (kind == 'linen') {
      size = 16;
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 16, 16));
      final hl = Paint()..color = const Color(0x14FFFFFF);
      final dk = Paint()..color = const Color(0x14000000);
      final hlV = Paint()..color = const Color(0x10FFFFFF);
      final dkV = Paint()..color = const Color(0x12000000);
      for (var y = 0.0; y < 16; y += 4) {
        canvas.drawRect(Rect.fromLTWH(0, y, 16, 1), hl);
        canvas.drawRect(Rect.fromLTWH(0, y + 2, 16, 1), dk);
      }
      for (var x = 0.0; x < 16; x += 4) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 1, 16), hlV);
        canvas.drawRect(Rect.fromLTWH(x + 2, 0, 1, 16), dkV);
      }
    } else if (kind == 'grain') {
      size = 160;
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 160, 160));
      var seed = 9001;
      double rand() {
        seed = (seed * 48271) % 2147483647;
        return (seed - 1) / 2147483646.0;
      }

      for (var i = 0; i < 1200; i++) {
        final x = rand() * size;
        final y = rand() * size;
        final alpha = (rand() * 34).floor().clamp(4, 34);
        final light = rand() > 0.5;
        final paint = Paint()
          ..color = Color.fromARGB(
            alpha,
            light ? 255 : 0,
            light ? 255 : 0,
            light ? 255 : 0,
          );
        canvas.drawRect(Rect.fromLTWH(x, y, 1.4, 1.4), paint);
      }
    } else if (kind == 'grid') {
      size = 60;
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 60, 60));
      final p = Paint()
        ..color = const Color(0x28808080)
        ..strokeWidth = 1.0;
      canvas.drawLine(const Offset(0.5, 0), const Offset(0.5, 60), p);
      canvas.drawLine(const Offset(0, 0.5), const Offset(60, 0.5), p);
    } else if (kind == 'dots') {
      size = 36;
      final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 36, 36));
      final p = Paint()..color = const Color(0x38808080);
      canvas.drawCircle(const Offset(18, 18), 1.8, p);
    } else {
      return null;
    }
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(size, size);
    } finally {
      picture.dispose();
    }
  }
}
