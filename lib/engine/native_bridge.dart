import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cover_models.dart';

class PickedFileResult {
  const PickedFileResult({required this.name, required this.path});
  final String name;
  final String path;
}

abstract final class CoverStudioBridge {
  static const _channel = MethodChannel('org.mewx.wenku_cover_studio/native');
  static const _presetsKey = 'moye_cover_presets_v1';
  static const _customFontsKey = 'moye_custom_fonts_v1';

  static Future<PickedFileResult?> pickImage() async {
    final map = await _channel.invokeMapMethod<String, dynamic>('pickImage');
    if (map == null) return null;
    final path = map['path'] as String?;
    if (path == null || path.isEmpty) return null;
    return PickedFileResult(name: map['name'] as String? ?? '已选图片', path: path);
  }

  static Future<PickedFileResult?> pickFont() async {
    final map = await _channel.invokeMapMethod<String, dynamic>('pickFont');
    if (map == null) return null;
    final path = map['path'] as String?;
    if (path == null || path.isEmpty) return null;
    return PickedFileResult(name: map['name'] as String? ?? '自定义字体', path: path);
  }

  static Future<String> saveToGallery({
    required Uint8List pngBytes,
    required String name,
    required String format,
    int quality = 92,
  }) async {
    final saved = await _channel.invokeMethod<String>('saveToGallery', {
      'bytes': pngBytes,
      'name': name,
      'format': format,
      'quality': quality,
    });
    return saved ?? '已保存到系统相册';
  }

  static Future<void> shareImage({
    required Uint8List pngBytes,
    required String name,
    required String format,
    int quality = 92,
  }) async {
    await _channel.invokeMethod<bool>('shareImage', {
      'bytes': pngBytes,
      'name': name,
      'format': format,
      'quality': quality,
    });
  }

  static Future<ui.Image> decodeImageFile(String path) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  static Future<List<CoverFontOption>> loadSavedCustomFonts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_customFontsKey);
    if (raw == null || raw.isEmpty) return const [];
    final out = <CoverFontOption>[];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      for (final item in decoded) {
        if (item is! Map) continue;
        final id = item['id'] as String?;
        final name = item['name'] as String?;
        final path = item['path'] as String?;
        if (id == null || name == null || path == null) continue;
        final file = File(path);
        if (!await file.exists()) continue;
        final bytes = await file.readAsBytes();
        final loader = FontLoader(id)
          ..addFont(Future.value(ByteData.sublistView(bytes)));
        await loader.load();
        out.add(
          CoverFontOption(
            id: id,
            name: '$name · 已导入',
            family: id,
            fallback: const ['CoverSerifSC', 'sans-serif'],
            isCustom: true,
          ),
        );
      }
    } catch (_) {}
    return out;
  }

  static Future<CoverFontOption?> registerCustomFont(
    PickedFileResult picked,
  ) async {
    final file = File(picked.path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    final cleanName = picked.name.replaceAll(
      RegExp(r'\.(ttf|otf)$', caseSensitive: false),
      '',
    );
    final familyId = 'custom_font_${DateTime.now().millisecondsSinceEpoch}';
    final loader = FontLoader(familyId)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();

    final prefs = await SharedPreferences.getInstance();
    final existing = <Map<String, dynamic>>[];
    final raw = prefs.getString(_customFontsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        existing.addAll(
          (jsonDecode(raw) as List<dynamic>).whereType<Map>().map(
            (e) => Map<String, dynamic>.from(e),
          ),
        );
      } catch (_) {}
    }
    existing.add({'id': familyId, 'name': cleanName, 'path': picked.path});
    await prefs.setString(_customFontsKey, jsonEncode(existing));

    return CoverFontOption(
      id: familyId,
      name: '$cleanName · 已导入',
      family: familyId,
      fallback: const ['CoverSerifSC', 'sans-serif'],
      isCustom: true,
    );
  }

  static Future<List<SavedCoverPreset>> loadPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_presetsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => SavedCoverPreset.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> savePresets(List<SavedCoverPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _presetsKey,
      jsonEncode([for (final p in presets) p.toJson()]),
    );
  }
}
