import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku_cover_studio/engine/cover_models.dart';
import 'package:wenku_cover_studio/engine/cover_painter.dart';

void main() {
  test('CoverState serializes accentLinesEnabled, vAlign, and text backdrop fields', () {
    final s = const CoverState().copyWith(
      direction: 'vertical',
      align: 'center',
      vAlign: 'center',
      accentLinesEnabled: false,
      textBgEnabled: true,
      textBgColor: const Color(0xFFFFFFFF),
      textBgOpacity: 85,
      textBgPadding: 30,
      textBgRadius: 16,
      textTransparent: true,
    );
    final json = s.toStyleJson();
    final restored = const CoverState().mergeStyleJson(
      Map<String, dynamic>.from(json),
    );
    expect(restored.direction, 'vertical');
    expect(restored.align, 'center');
    expect(restored.vAlign, 'center');
    expect(restored.accentLinesEnabled, isFalse);
    expect(restored.textBgEnabled, isTrue);
    expect(restored.textBgColor.toARGB32(), const Color(0xFFFFFFFF).toARGB32());
    expect(restored.textBgOpacity, 85);
    expect(restored.textBgPadding, 30);
    expect(restored.textBgRadius, 16);
    expect(restored.textTransparent, isTrue);
  });

  testWidgets('paintCoverCanvas renders horizontal/vertical centered and knockout text across all templates', (
    tester,
  ) async {
    for (final tpl in kCoverTemplates) {
      for (final dir in const ['horizontal', 'vertical']) {
        for (final hAlign in const ['left', 'center', 'right']) {
          for (final vAlign in const ['top', 'center', 'bottom']) {
            final state = const CoverState().applyTemplate(tpl).copyWith(
              direction: dir,
              align: hAlign,
              vAlign: vAlign,
              accentLinesEnabled: false,
              textBgEnabled: true,
              textBgColor: const Color(0xFFFFFFFF),
              textBgOpacity: 90,
              textBgPadding: 24,
              textBgRadius: 12,
              textTransparent: true,
            );
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 400, 600));
            paintCoverCanvas(
              canvas: canvas,
              canvasSize: const Size(400, 600),
              state: state,
              fonts: kBuiltInFonts,
            );
            final picture = recorder.endRecording();
            picture.dispose();
          }
        }
      }
    }
  });
}
