import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'cover_models.dart';
import 'cover_textures.dart';

const double _kRefShort = 1200.0;

final _kVerticalRotate = Set<String>.from(
  '「」『』（）()《》〈〉【】[]{}—–-…~～·'.characters,
);
final _kVerticalNudge = Set<String>.from('。、，．,.'.characters);

bool isDarkColor(Color c) => c.computeLuminance() < 0.34;

FontWeight _fontWeightOf(int w) => switch (w) {
  <= 300 => FontWeight.w300,
  <= 400 => FontWeight.w400,
  <= 500 => FontWeight.w500,
  <= 600 => FontWeight.w600,
  <= 700 => FontWeight.w700,
  _ => FontWeight.w900,
};

CoverFontOption _resolveFont(String id, List<CoverFontOption> allFonts) {
  for (final f in allFonts) {
    if (f.id == id) return f;
  }
  return kBuiltInFonts.first;
}

ColorFilter? _colorFilterFor(String kind) {
  switch (kind) {
    case 'bw':
      return const ColorFilter.matrix(<double>[
        0.33, 0.59, 0.11, 0, -10,
        0.33, 0.59, 0.11, 0, -10,
        0.33, 0.59, 0.11, 0, -10,
        0, 0, 0, 1, 0,
      ]);
    case 'vintage':
      return const ColorFilter.matrix(<double>[
        0.98, 0.16, 0.04, 0, 6,
        0.08, 0.90, 0.04, 0, 2,
        0.04, 0.08, 0.78, 0, -4,
        0, 0, 0, 1, 0,
      ]);
    case 'airy':
      return const ColorFilter.matrix(<double>[
        0.96, 0.04, 0.04, 0, 14,
        0.04, 0.96, 0.04, 0, 14,
        0.04, 0.04, 0.98, 0, 14,
        0, 0, 0, 1, 0,
      ]);
    case 'vivid':
      return const ColorFilter.matrix(<double>[
        1.22, -0.08, -0.08, 0, -12,
        -0.08, 1.22, -0.08, 0, -12,
        -0.08, -0.08, 1.22, 0, -12,
        0, 0, 0, 1, 0,
      ]);
    default:
      return null;
  }
}

class CoverStudioPainter extends CustomPainter {
  const CoverStudioPainter({
    required this.state,
    required this.fonts,
    this.photo,
  });

  final CoverState state;
  final List<CoverFontOption> fonts;
  final ui.Image? photo;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    paintCoverCanvas(
      canvas: canvas,
      canvasSize: size,
      state: state,
      fonts: fonts,
      photo: photo,
    );
  }

  @override
  bool shouldRepaint(CoverStudioPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.photo != photo ||
      oldDelegate.fonts.length != fonts.length;
}

/// Renders the cover at exact pixel resolution (`state.width × state.height`)
/// and returns PNG bytes suitable for saving or transcoding to JPEG.
Future<Uint8List> exportCoverPngBytes({
  required CoverState state,
  required List<CoverFontOption> fonts,
  ui.Image? photo,
}) async {
  if (state.texture != 'none') {
    await CoverTextureBank.ensure(state.texture);
  }
  final w = state.width.clamp(400, 4000);
  final h = state.height.clamp(400, 4000);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
  );
  paintCoverCanvas(
    canvas: canvas,
    canvasSize: Size(w.toDouble(), h.toDouble()),
    state: state,
    fonts: fonts,
    photo: photo,
  );
  final picture = recorder.endRecording();
  ui.Image? image;
  try {
    image = await picture.toImage(w, h);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('无法编码导出图像');
    }
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  } finally {
    image?.dispose();
    picture.dispose();
  }
}

void paintCoverCanvas({
  required Canvas canvas,
  required Size canvasSize,
  required CoverState state,
  required List<CoverFontOption> fonts,
  ui.Image? photo,
}) {
  final scale = math.min(canvasSize.width, canvasSize.height) / _kRefShort;
  final w = canvasSize.width / scale;
  final h = canvasSize.height / scale;

  canvas.save();
  canvas.clipRect(Offset.zero & canvasSize);
  canvas.scale(scale, scale);

  // 1. Base background
  final fullRect = Rect.fromLTWH(0, 0, w, h);
  if (state.bgMode == 'solid') {
    canvas.drawRect(fullRect, Paint()..color = state.bg);
  } else if (state.bgMode == 'radial') {
    final shader = ui.Gradient.radial(
      Offset(w * 0.5, h * 0.35),
      math.max(w, h) * 0.78,
      [state.bg, state.bg2],
      const [0.0, 1.0],
    );
    canvas.drawRect(fullRect, Paint()..shader = shader);
  } else {
    final shader = ui.Gradient.linear(
      Offset.zero,
      Offset(w * 0.35, h),
      [state.bg, state.bg2],
      const [0.0, 1.0],
    );
    canvas.drawRect(fullRect, Paint()..shader = shader);
  }

  final tpl = state.template;
  final titleFont = _resolveFont(state.titleFont, fonts);
  final subFont = _resolveFont(state.subFont, fonts);
  final ox = (state.offsetX / 100.0) * (w * 0.27);
  final oy = (state.offsetY / 100.0) * (h * 0.25);
  final hasImg = photo != null;
  final fit = state.imageFit;
  final tplDef = kCoverTemplates.firstWhere(
    (t) => t.id == tpl,
    orElse: () => kCoverTemplates.first,
  );
  final scrimDir = state.overlayDir == 'auto'
      ? tplDef.defaults.overlayDir
      : state.overlayDir;
  final isVert =
      state.direction == 'vertical' ||
      (state.direction == 'auto' &&
          (tpl == 'oriental-vertical' ||
              tpl == 'belly-band' ||
              tpl == 'letterpress-card'));

  var autoSealPos = Offset(w - 140, h - 160);

  // Helper: draw overridden photo framing
  bool drawOverriddenPhoto() {
    if (!hasImg || fit == 'auto') return false;
    if (fit == 'full') {
      _drawPhotoInRect(canvas, photo, state, fullRect, shape: 'rect', radius: 0);
      _drawScrim(canvas, fullRect, scrimDir, state.overlayOpacity, state.bg);
    } else if (fit == 'top') {
      final r = Rect.fromLTWH(0, 0, w, h * 0.56);
      _drawPhotoInRect(canvas, photo, state, r, shape: 'rect', radius: 0);
      _drawScrim(canvas, r, scrimDir, state.overlayOpacity * 0.7, state.bg);
    } else if (fit == 'bottom') {
      final r = Rect.fromLTWH(0, h * 0.44, w, h * 0.56);
      _drawPhotoInRect(canvas, photo, state, r, shape: 'rect', radius: 0);
      _drawScrim(canvas, r, scrimDir, state.overlayOpacity * 0.7, state.bg);
    } else if (fit == 'card') {
      final r = Rect.fromLTWH(
        (w * 0.11).roundToDouble(),
        (h * 0.085).roundToDouble(),
        (w * 0.78).roundToDouble(),
        (h * 0.51).roundToDouble(),
      );
      _drawPhotoInRect(
        canvas,
        photo,
        state,
        r,
        shape: 'rect',
        radius: state.imgRadius,
      );
    } else if (fit == 'arch') {
      final r = Rect.fromLTWH(
        (w * 0.14).roundToDouble(),
        (h * 0.08).roundToDouble(),
        (w * 0.72).roundToDouble(),
        (h * 0.53).roundToDouble(),
      );
      _drawPhotoInRect(canvas, photo, state, r, shape: 'arch', radius: 0);
    } else if (fit == 'circle') {
      final d = math.min(w * 0.65, h * 0.52).roundToDouble();
      final r = Rect.fromLTWH(((w - d) / 2).roundToDouble(), (h * 0.11).roundToDouble(), d, d);
      _drawPhotoInRect(canvas, photo, state, r, shape: 'circle', radius: 0);
    }
    return true;
  }

  final drewOverride = drawOverriddenPhoto();
  final titleBackdrop = state.textBgEnabled
      ? _TextBackdropSpec(
          color: state.textBgColor,
          opacity: state.textBgOpacity,
          padding: state.textBgPadding,
          radius: state.textBgRadius,
          transparentText: state.textTransparent,
        )
      : null;

  ({double y, String vAnchor}) resolveTitleY({
    required double defaultY,
    required double topY,
    required double centerY,
    required double bottomY,
    double oyScale = 1.0,
  }) => switch (state.vAlign) {
    'top' => (y: topY + oy * oyScale, vAnchor: 'top'),
    'center' => (y: centerY + oy * oyScale, vAnchor: 'center'),
    'bottom' => (y: bottomY + oy * oyScale, vAnchor: 'bottom'),
    _ => (y: defaultY + oy * oyScale, vAnchor: 'top'),
  };

  double resolveTitleX(
    String align, {
    required double leftX,
    required double centerX,
    required double rightX,
    double oxScale = 1.0,
  }) => switch (align) {
    'left' => leftX + ox * oxScale,
    'right' => rightX + ox * oxScale,
    _ => centerX + ox * oxScale,
  };

  // ---- 10 Template Compositions ----
  if (tpl == 'oriental-vertical') {
    if (!drewOverride) {
      if (hasImg) {
        _drawPhotoInRect(canvas, photo, state, fullRect, shape: 'rect', radius: 0);
        _drawScrim(canvas, fullRect, scrimDir, state.overlayOpacity, state.bg);
      } else {
        _drawMotif(canvas, Rect.fromLTWH(0, h * 0.45, w, h * 0.55), state, titleFont);
      }
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: 118,
        y: (h * 0.052).roundToDouble(),
        maxWidth: math.min(500, w * 0.45),
        fontSize: 22,
        weight: FontWeight.w500,
        font: subFont,
        color: state.subtext,
        align: 'left',
        spacing: 5,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (isVert) {
      final align = state.align == 'auto' ? 'right' : state.align;
      final tx = resolveTitleX(
        align,
        leftX: 118.0,
        centerX: w / 2,
        rightX: w - (w * 0.116).roundToDouble(),
      );
      final ty = resolveTitleY(
        defaultY: (h * 0.105).roundToDouble(),
        topY: (h * 0.105).roundToDouble(),
        centerY: h * 0.48,
        bottomY: h * 0.84,
      );
      final titleSizeClamped = math.min(state.titleSize, h * 0.082);
      final res = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: h * 0.62,
        fontSize: titleSizeClamped,
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        anchor: align,
        spacing: state.letterSpacing,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      final titleVisualTop = res.bottomY - res.height;
      final ruleX = align == 'left'
          ? math.min(w - 120.0, res.rightX + (state.accentLinesEnabled ? 54 : 36))
          : math.max(120.0, res.leftX - (state.accentLinesEnabled ? 54 : 36));
      if (state.accentLinesEnabled) {
        canvas.drawRect(
          Rect.fromLTWH(
            ruleX,
            titleVisualTop + 10,
            2.5,
            math.min(h * 0.28, math.max(140.0, res.height * 0.6)),
          ),
          Paint()..color = state.accent.withValues(alpha: 0.55),
        );
      }
      if (state.subtitle.isNotEmpty) {
        _drawVerticalBlock(
          canvas,
          state.subtitle,
          x: align == 'left' ? ruleX + 28 : ruleX - 28,
          y: titleVisualTop + 28,
          maxHeight: h * 0.52,
          fontSize: state.subSize,
          weight: FontWeight.w400,
          font: subFont,
          color: state.subtext,
          anchor: align == 'left' ? 'left' : 'right',
          spacing: math.max(4.0, state.letterSpacing * 0.5),
          textEffect: 'none',
        );
      }
      if (state.author.isNotEmpty) {
        _drawVerticalBlock(
          canvas,
          '${state.author}  著',
          x: 166,
          y: h * 0.68,
          maxHeight: h * 0.24,
          fontSize: math.max(24.0, state.subSize + 2),
          weight: FontWeight.w500,
          font: subFont,
          color: state.text,
          anchor: 'left',
          spacing: 8,
          textEffect: 'none',
        );
      }
      autoSealPos = Offset(
        align == 'center'
            ? (res.leftX + res.rightX) / 2
            : res.rightX - titleSizeClamped / 2,
        math.min(h - 120, res.bottomY + 58),
      );
    } else {
      final align = state.align == 'auto' ? 'right' : state.align;
      final tx = resolveTitleX(
        align,
        leftX: 118.0,
        centerX: w / 2,
        rightX: w - 108,
      );
      final ty = resolveTitleY(
        defaultY: h * 0.15,
        topY: h * 0.13,
        centerY: h * 0.48,
        bottomY: h * 0.78,
      );
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 220,
        fontSize: math.min(state.titleSize, h * 0.088),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      if (state.subtitle.isNotEmpty) {
        _drawHorizontalBlock(
          canvas,
          state.subtitle,
          x: tx,
          y: res.lastY + 34,
          maxWidth: w - 220,
          fontSize: state.subSize,
          weight: FontWeight.w400,
          font: subFont,
          color: state.subtext,
          align: align,
          spacing: 4,
          lineHeight: 1.28,
          textEffect: 'none',
        );
      }
      if (state.author.isNotEmpty) {
        _drawHorizontalBlock(
          canvas,
          state.author,
          x: 118,
          y: h - 166,
          maxWidth: math.min(600, w * 0.55),
          fontSize: state.subSize + 4,
          weight: FontWeight.w500,
          font: subFont,
          color: state.text,
          align: 'left',
          spacing: 5,
          lineHeight: 1.28,
          textEffect: 'none',
        );
      }
      autoSealPos = Offset(w - 140, h - 140);
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: 118,
        y: h - 88,
        maxWidth: w - 280,
        fontSize: 20,
        weight: FontWeight.w400,
        font: subFont,
        color: state.subtext.withValues(alpha: 0.82),
        align: 'left',
        spacing: 4,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
  } else if (tpl == 'swiss-marber') {
    final bandH = math.max(430.0, (h * 0.333).roundToDouble());
    canvas.drawRect(Rect.fromLTWH(0, 0, w, bandH), Paint()..color = state.bandBg);
    if (!drewOverride) {
      final artRect = Rect.fromLTWH(0, bandH, w, h - bandH);
      if (hasImg) {
        _drawPhotoInRect(canvas, photo, state, artRect, shape: 'rect', radius: 0);
        _drawScrim(canvas, artRect, scrimDir, state.overlayOpacity * 0.6, state.bg);
      } else {
        _drawMotif(canvas, artRect, state, titleFont);
      }
    }
    if (state.accentLinesEnabled) {
      canvas.drawRect(
        Rect.fromLTWH(0, bandH - 4, w, 4),
        Paint()..color = state.bandTextColor,
      );
      canvas.drawRect(
        Rect.fromLTWH(88, 122, w - 176, 2),
        Paint()..color = state.bandTextColor.withValues(alpha: 0.2),
      );
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: 88,
        y: 68,
        maxWidth: w * 0.54,
        fontSize: 22,
        weight: FontWeight.w600,
        font: subFont,
        color: state.bandTextColor.withValues(alpha: 0.72),
        align: 'left',
        spacing: 5,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.author.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.author,
        x: w - 88,
        y: 68,
        maxWidth: w * 0.36,
        fontSize: 24,
        weight: FontWeight.w600,
        font: subFont,
        color: state.bandTextColor,
        align: 'right',
        spacing: 3,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    final align = state.align == 'auto' ? 'left' : state.align;
    final tx = resolveTitleX(align, leftX: 88.0, centerX: w / 2, rightX: w - 88);
    final ty = resolveTitleY(
      defaultY: bandH * 0.28,
      topY: 144.0,
      centerY: (132.0 + bandH - 28.0) / 2,
      bottomY: bandH - 42.0,
      oyScale: 0.45,
    );
    final double titleBottomY;
    if (isVert) {
      final vRes = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: math.max(160.0, bandH - 170),
        fontSize: math.min(state.titleSize, bandH * 0.145),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.bandTextColor,
        anchor: align,
        spacing: math.min(state.letterSpacing, 12),
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleBottomY = vRes.bottomY;
    } else {
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 176,
        fontSize: math.min(state.titleSize, bandH * 0.22),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.bandTextColor,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleBottomY = res.lastY;
    }
    if (state.subtitle.isNotEmpty && !isVert) {
      _drawHorizontalBlock(
        canvas,
        state.subtitle,
        x: tx,
        y: math.min(bandH - 68, titleBottomY + 22),
        maxWidth: w - 176,
        fontSize: state.subSize,
        weight: FontWeight.w400,
        font: subFont,
        color: state.bandTextColor.withValues(alpha: 0.68),
        align: align,
        spacing: 3,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      final pubColor = hasImg
          ? Colors.white
          : (isDarkColor(state.bg) ? const Color(0xFFF4EFE6) : state.text);
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: 88,
        y: h - 82,
        maxWidth: w - 176,
        fontSize: 22,
        weight: FontWeight.w500,
        font: subFont,
        color: pubColor.withValues(alpha: 0.85),
        align: 'left',
        spacing: 5,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    autoSealPos = Offset(w - 126, bandH - 88);
  } else if (tpl == 'gallery-window') {
    final winX = (w * 0.123).roundToDouble();
    final winY = (h * 0.09).roundToDouble();
    final winW = w - winX * 2;
    final winH = (h * 0.51).roundToDouble();
    final winRect = Rect.fromLTWH(winX, winY, winW, winH);
    final winRRect = RRect.fromRectAndRadius(
      winRect,
      Radius.circular(state.imgRadius),
    );
    if (!drewOverride) {
      if (hasImg) {
        canvas.drawRRect(
          winRRect.shift(const Offset(0, 12)),
          Paint()
            ..color = const Color(0x24000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
        );
        canvas.drawRRect(winRRect, Paint()..color = state.bg2);
        _drawPhotoInRect(
          canvas,
          photo,
          state,
          winRect,
          shape: 'rect',
          radius: state.imgRadius,
        );
        canvas.drawRRect(
          winRRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = state.text.withValues(alpha: 0.14),
        );
      } else {
        canvas.drawRRect(
          winRRect,
          Paint()..color = state.bg2.withValues(alpha: 0.72),
        );
        canvas.drawRRect(
          winRRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = state.text.withValues(alpha: 0.14),
        );
        _drawMotif(canvas, winRect, state, titleFont);
      }
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: w / 2,
        y: h * 0.046,
        maxWidth: w - 200,
        fontSize: 21,
        weight: FontWeight.w500,
        font: subFont,
        color: state.subtext,
        align: 'center',
        spacing: 8,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    final align = state.align == 'auto' ? 'center' : state.align;
    final tx = resolveTitleX(align, leftX: winX, centerX: w / 2, rightX: w - winX);
    final zoneTop = winY + winH + h * 0.032;
    final zoneBottom = h - math.max(150.0, h * 0.11);
    final ty = resolveTitleY(
      defaultY: winY + winH + h * 0.04,
      topY: zoneTop,
      centerY: (zoneTop + zoneBottom) / 2,
      bottomY: zoneBottom,
      oyScale: 0.5,
    );
    final double titleLastY;
    if (isVert) {
      final vRes = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: math.max(180.0, zoneBottom - zoneTop + 20),
        fontSize: math.min(state.titleSize, h * 0.052),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        anchor: align,
        spacing: math.min(state.letterSpacing, 12),
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = vRes.bottomY;
    } else {
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 220,
        fontSize: math.min(state.titleSize, h * 0.072),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = res.lastY;
    }
    if (state.accentLinesEnabled) {
      final rx = align == 'left'
          ? winX
          : align == 'right'
              ? w - winX - 80
              : w / 2 - 40;
      canvas.drawRect(
        Rect.fromLTWH(rx, titleLastY + 22, 80, 3),
        Paint()..color = state.accent,
      );
    }
    if (state.subtitle.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.subtitle,
        x: tx,
        y: titleLastY + (state.accentLinesEnabled ? 44 : 24),
        maxWidth: w - 240,
        fontSize: state.subSize,
        weight: FontWeight.w400,
        font: subFont,
        color: state.subtext,
        align: align,
        spacing: 3,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.author.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.author,
        x: w / 2,
        y: h - math.max(140.0, h * 0.1),
        maxWidth: w - 240,
        fontSize: state.subSize + 4,
        weight: FontWeight.w600,
        font: subFont,
        color: state.text,
        align: 'center',
        spacing: 6,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: w / 2,
        y: h - 82,
        maxWidth: w - 240,
        fontSize: 20,
        weight: FontWeight.w400,
        font: subFont,
        color: state.subtext.withValues(alpha: 0.78),
        align: 'center',
        spacing: 5,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    autoSealPos = Offset(w - winX - 30, winY + winH + 54);
  } else if (tpl == 'cinema-bleed') {
    if (!drewOverride) {
      if (hasImg) {
        _drawPhotoInRect(canvas, photo, state, fullRect, shape: 'rect', radius: 0);
        _drawScrim(
          canvas,
          fullRect,
          scrimDir,
          math.max(24.0, state.overlayOpacity),
          state.bg,
        );
      } else {
        _drawMotif(canvas, Rect.fromLTWH(0, h * 0.067, w, h * 0.6), state, titleFont);
      }
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: w / 2,
        y: h * 0.062,
        maxWidth: w - 180,
        fontSize: 22,
        weight: FontWeight.w500,
        font: subFont,
        color: state.text.withValues(alpha: 0.78),
        align: 'center',
        spacing: 10,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    final align = state.align == 'auto' ? 'center' : state.align;
    final tx = resolveTitleX(align, leftX: 104.0, centerX: w / 2, rightX: w - 104);
    if (isVert) {
      final ty = resolveTitleY(
        defaultY: h * 0.165,
        topY: h * 0.14,
        centerY: h * 0.48,
        bottomY: h * 0.80,
      );
      final res = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: h * 0.54,
        fontSize: math.min(state.titleSize, h * 0.082),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        anchor: align,
        spacing: state.letterSpacing,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      autoSealPos = Offset(
        (res.leftX + res.rightX) / 2,
        math.min(h - 180, res.bottomY + 62),
      );
    } else {
      final ty = resolveTitleY(
        defaultY: h * 0.58,
        topY: h * 0.16,
        centerY: h * 0.48,
        bottomY: h * 0.76,
      );
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 180,
        fontSize: math.min(state.titleSize, h * 0.088),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      if (state.accentLinesEnabled) {
        final rx = align == 'left'
            ? 104.0
            : align == 'right'
                ? w - 224
                : w / 2 - 60;
        canvas.drawRect(
          Rect.fromLTWH(rx, res.lastY + 24, 120, 3),
          Paint()..color = state.accent,
        );
      }
      if (state.subtitle.isNotEmpty) {
        _drawHorizontalBlock(
          canvas,
          state.subtitle,
          x: tx,
          y: res.lastY + (state.accentLinesEnabled ? 48 : 26),
          maxWidth: w - 200,
          fontSize: state.subSize,
          weight: FontWeight.w400,
          font: subFont,
          color: state.subtext,
          align: align,
          spacing: 4,
          lineHeight: 1.28,
          textEffect: 'none',
        );
      }
      autoSealPos = Offset(w - 140, 150);
    }
    if (state.author.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.author,
        x: tx,
        y: h - math.max(150.0, h * 0.122),
        maxWidth: w - 200,
        fontSize: state.subSize + 6,
        weight: FontWeight.w500,
        font: subFont,
        color: state.text,
        align: align,
        spacing: 8,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: w / 2,
        y: h - 86,
        maxWidth: w - 200,
        fontSize: 20,
        weight: FontWeight.w400,
        font: subFont,
        color: state.text.withValues(alpha: 0.68),
        align: 'center',
        spacing: 6,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
  } else if (tpl == 'editorial-split') {
    final splitY = (h * 0.578).roundToDouble();
    final bottomH = h - splitY;
    if (!drewOverride) {
      if (hasImg) {
        final topRect = Rect.fromLTWH(0, 0, w, splitY);
        _drawPhotoInRect(canvas, photo, state, topRect, shape: 'rect', radius: 0);
        _drawScrim(canvas, topRect, scrimDir, state.overlayOpacity * 0.45, state.bg);
      } else {
        _drawMotif(
          canvas,
          Rect.fromLTWH(0, h * 0.045, w, splitY - h * 0.068),
          state,
          titleFont,
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(0, splitY, w, bottomH),
      Paint()..color = state.bandBg,
    );
    if (state.accentLinesEnabled) {
      canvas.drawRect(
        Rect.fromLTWH(0, splitY, w, 8),
        Paint()..color = state.accent,
      );
    }
    if (state.series.isNotEmpty) {
      final tagW = (state.series.length * 18.0 + 52).clamp(180.0, 480.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(88, 72, tagW, 46),
          const Radius.circular(999),
        ),
        Paint()..color = state.accent,
      );
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: 88 + tagW / 2,
        y: 83,
        maxWidth: tagW - 24,
        fontSize: 20,
        weight: FontWeight.w600,
        font: subFont,
        color: isDarkColor(state.accent)
            ? Colors.white
            : const Color(0xFF181A1F),
        align: 'center',
        spacing: 3,
        lineHeight: 1.2,
        textEffect: 'none',
      );
    }
    final align = state.align == 'auto' ? 'left' : state.align;
    final tx = resolveTitleX(align, leftX: 92.0, centerX: w / 2, rightX: w - 92);
    final ty = resolveTitleY(
      defaultY: splitY + bottomH * 0.115,
      topY: splitY + 36.0,
      centerY: splitY + (bottomH - 110) * 0.5,
      bottomY: h - 130.0,
      oyScale: 0.4,
    );
    final double titleLastY;
    if (isVert) {
      final vRes = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: math.max(180.0, bottomH - 150),
        fontSize: math.min(state.titleSize, bottomH * 0.125),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.bandTextColor,
        anchor: align,
        spacing: math.min(state.letterSpacing, 12),
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = vRes.bottomY;
    } else {
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 184,
        fontSize: math.min(state.titleSize, bottomH * 0.175),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.bandTextColor,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = res.lastY;
    }
    if (state.subtitle.isNotEmpty && !isVert) {
      _drawHorizontalBlock(
        canvas,
        state.subtitle,
        x: tx,
        y: titleLastY + 24,
        maxWidth: w - 184,
        fontSize: state.subSize,
        weight: FontWeight.w400,
        font: subFont,
        color: state.bandTextColor.withValues(alpha: 0.72),
        align: align,
        spacing: 3,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.author.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.author,
        x: 92,
        y: h - 108,
        maxWidth: w * 0.46,
        fontSize: state.subSize + 4,
        weight: FontWeight.w600,
        font: subFont,
        color: state.bandTextColor,
        align: 'left',
        spacing: 4,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: w - 92,
        y: h - 104,
        maxWidth: w * 0.42,
        fontSize: 21,
        weight: FontWeight.w400,
        font: subFont,
        color: state.bandTextColor.withValues(alpha: 0.65),
        align: 'right',
        spacing: 4,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    autoSealPos = Offset(w - 138, splitY + 124);
  } else if (tpl == 'classic-frame') {
    if (!drewOverride && hasImg) {
      final inner = Rect.fromLTWH(72, 72, w - 144, h - 144);
      _drawPhotoInRect(canvas, photo, state, inner, shape: 'rect', radius: 0);
      _drawScrim(
        canvas,
        inner,
        scrimDir,
        math.max(42.0, state.overlayOpacity),
        state.bg,
      );
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: w / 2,
        y: h * 0.093,
        maxWidth: w - 280,
        fontSize: 22,
        weight: FontWeight.w500,
        font: subFont,
        color: state.accent,
        align: 'center',
        spacing: 9,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    final align = state.align == 'auto' ? 'center' : state.align;
    final tx = resolveTitleX(align, leftX: 140.0, centerX: w / 2, rightX: w - 140);
    final ty = resolveTitleY(
      defaultY: isVert ? h * 0.175 : h * 0.245,
      topY: h * 0.16,
      centerY: h * 0.46,
      bottomY: h * 0.72,
    );
    final double titleLastY;
    if (isVert) {
      final vRes = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: h * 0.50,
        fontSize: math.min(state.titleSize, h * 0.08),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        anchor: align,
        spacing: state.letterSpacing,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = vRes.bottomY;
    } else {
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 260,
        fontSize: math.min(state.titleSize, h * 0.088),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = res.lastY;
    }
    final divY = titleLastY + h * 0.032;
    if (state.accentLinesEnabled) {
      final linePaint = Paint()
        ..color = state.accent.withValues(alpha: 0.65)
        ..strokeWidth = 2;
      canvas.drawLine(Offset(w / 2 - 190, divY), Offset(w / 2 - 26, divY), linePaint);
      canvas.drawLine(Offset(w / 2 + 26, divY), Offset(w / 2 + 190, divY), linePaint);
      final diamond = Path()
        ..moveTo(w / 2, divY - 12)
        ..lineTo(w / 2 + 12, divY)
        ..lineTo(w / 2, divY + 12)
        ..lineTo(w / 2 - 12, divY)
        ..close();
      canvas.drawPath(diamond, Paint()..color = state.accent);
    }

    if (state.subtitle.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.subtitle,
        x: tx,
        y: state.accentLinesEnabled ? divY + 42 : titleLastY + 34,
        maxWidth: w - 280,
        fontSize: state.subSize,
        weight: FontWeight.w400,
        font: subFont,
        color: state.subtext,
        align: align,
        spacing: 4,
        lineHeight: 1.55,
        textEffect: 'none',
      );
    }
    if (state.author.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.author,
        x: w / 2,
        y: h - math.max(210.0, h * 0.183),
        maxWidth: w - 280,
        fontSize: state.subSize + 8,
        weight: FontWeight.w500,
        font: titleFont,
        color: state.text,
        align: 'center',
        spacing: 10,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: w / 2,
        y: h - math.max(120.0, h * 0.1),
        maxWidth: w - 280,
        fontSize: 21,
        weight: FontWeight.w400,
        font: subFont,
        color: state.accent.withValues(alpha: 0.85),
        align: 'center',
        spacing: 7,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    autoSealPos = Offset(w / 2, h - math.max(280.0, h * 0.24));
  } else if (tpl == 'poster-typo') {
    if (!drewOverride) {
      if (hasImg) {
        _drawPhotoInRect(canvas, photo, state, fullRect, shape: 'rect', radius: 0);
        _drawScrim(
          canvas,
          fullRect,
          scrimDir,
          math.max(45.0, state.overlayOpacity),
          state.bg,
        );
      } else {
        _drawMotif(canvas, fullRect, state, titleFont);
      }
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: 84,
        y: h * 0.058,
        maxWidth: w - 168,
        fontSize: 24,
        weight: FontWeight.w600,
        font: subFont,
        color: state.accent,
        align: 'left',
        spacing: 6,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    final align = state.align == 'auto' ? 'left' : state.align;
    final tx = resolveTitleX(align, leftX: 84.0, centerX: w / 2, rightX: w - 84);
    final ty = resolveTitleY(
      defaultY: h * 0.13,
      topY: h * 0.12,
      centerY: h * 0.46,
      bottomY: h * 0.76,
    );
    final double titleLastY;
    if (isVert) {
      final vRes = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: h * 0.56,
        fontSize: math.min(state.titleSize * 1.15, h * 0.092),
        weight: _fontWeightOf(math.max(700, state.titleWeight)),
        font: titleFont,
        color: state.text,
        anchor: align,
        spacing: math.max(-2.0, state.letterSpacing - 2),
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = vRes.bottomY;
    } else {
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 168,
        fontSize: math.min(state.titleSize * 1.28, h * 0.115),
        weight: _fontWeightOf(math.max(700, state.titleWeight)),
        font: titleFont,
        color: state.text,
        align: align,
        spacing: math.max(-2.0, state.letterSpacing - 4),
        lineHeight: math.max(0.98, state.lineHeight - 0.14),
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = res.lastY;
    }
    if (state.accentLinesEnabled) {
      canvas.drawRect(
        Rect.fromLTWH(84, titleLastY + 40, w - 168, 6),
        Paint()..color = state.accent,
      );
    }
    if (state.subtitle.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.subtitle,
        x: tx,
        y: titleLastY + (state.accentLinesEnabled ? 76 : 36),
        maxWidth: w - 168,
        fontSize: state.subSize + 4,
        weight: FontWeight.w400,
        font: subFont,
        color: state.subtext,
        align: align,
        spacing: 2,
        lineHeight: 1.5,
        textEffect: 'none',
      );
    }
    if (state.accentLinesEnabled) {
      canvas.drawRect(
        Rect.fromLTWH(84, h - 172, w - 168, 2),
        Paint()..color = state.text.withValues(alpha: 0.22),
      );
    }
    if (state.author.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.author,
        x: 84,
        y: h - 134,
        maxWidth: w * 0.48,
        fontSize: state.subSize + 6,
        weight: FontWeight.w600,
        font: subFont,
        color: state.text,
        align: 'left',
        spacing: 3,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: w - 84,
        y: h - 128,
        maxWidth: w * 0.42,
        fontSize: 22,
        weight: FontWeight.w500,
        font: subFont,
        color: state.subtext,
        align: 'right',
        spacing: 4,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    autoSealPos = Offset(w - 132, 120);
  } else if (tpl == 'belly-band') {
    if (!drewOverride) {
      if (hasImg) {
        _drawPhotoInRect(canvas, photo, state, fullRect, shape: 'rect', radius: 0);
        _drawScrim(canvas, fullRect, scrimDir, state.overlayOpacity * 0.55, state.bg);
      } else {
        _drawMotif(
          canvas,
          Rect.fromLTWH(80, h * 0.068, w - 160, h * 0.6),
          state,
          titleFont,
        );
      }
    }
    final bandCenterY = state.bandEnabled
        ? math.max(h * 0.24, h * (state.bandY / 100) * 0.5)
        : h * 0.48;
    if (isVert) {
      final align = state.align == 'auto' ? 'right' : state.align;
      final tx = resolveTitleX(
        align,
        leftX: 118.0,
        centerX: w / 2,
        rightX: w - w * 0.13,
      );
      final ty = resolveTitleY(
        defaultY: h * 0.09,
        topY: h * 0.09,
        centerY: bandCenterY,
        bottomY: state.bandEnabled ? h * (state.bandY / 100) - 36 : h * 0.80,
      );
      final titleSizeClamped = math.min(state.titleSize, h * 0.08);
      final res = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: h * 0.52,
        fontSize: titleSizeClamped,
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        anchor: align,
        spacing: state.letterSpacing,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      if (state.author.isNotEmpty) {
        _drawVerticalBlock(
          canvas,
          state.author,
          x: align == 'left' ? res.rightX + 54 : res.leftX - 54,
          y: res.bottomY - res.height + 24,
          maxHeight: h * 0.34,
          fontSize: state.subSize + 4,
          weight: FontWeight.w500,
          font: subFont,
          color: state.subtext,
          anchor: align == 'left' ? 'left' : 'right',
          spacing: 8,
          textEffect: 'none',
        );
      }
      autoSealPos = Offset(
        align == 'center'
            ? (res.leftX + res.rightX) / 2
            : res.rightX - titleSizeClamped / 2,
        math.min(h * 0.64, res.bottomY + 56),
      );
    } else {
      final align = state.align == 'auto' ? 'center' : state.align;
      final tx = resolveTitleX(align, leftX: 110.0, centerX: w / 2, rightX: w - 110);
      final ty = resolveTitleY(
        defaultY: h * 0.16,
        topY: h * 0.12,
        centerY: bandCenterY,
        bottomY: state.bandEnabled ? h * (state.bandY / 100) - 54 : h * 0.78,
      );
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: w - 220,
        fontSize: math.min(state.titleSize, h * 0.088),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      if (state.author.isNotEmpty) {
        _drawHorizontalBlock(
          canvas,
          state.author,
          x: tx,
          y: res.lastY + 38,
          maxWidth: w - 220,
          fontSize: state.subSize + 4,
          weight: FontWeight.w500,
          font: subFont,
          color: state.subtext,
          align: align,
          spacing: 6,
          lineHeight: 1.28,
          textEffect: 'none',
        );
      }
      autoSealPos = Offset(w - 140, 150);
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: 118,
        y: h * 0.06,
        maxWidth: math.min(500, w * 0.45),
        fontSize: 21,
        weight: FontWeight.w500,
        font: subFont,
        color: state.subtext,
        align: 'left',
        spacing: 5,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
  } else if (tpl == 'zine-diagonal') {
    final artX = (w * 0.093).roundToDouble();
    final artY = (h * 0.372).roundToDouble();
    final artW = w - artX * 2;
    final artH = (h * 0.456).roundToDouble();
    final artRect = Rect.fromLTWH(artX, artY, artW, artH);
    final artRRect = RRect.fromRectAndRadius(
      artRect,
      Radius.circular(state.imgRadius),
    );
    if (!drewOverride) {
      if (hasImg) {
        _drawPhotoInRect(
          canvas,
          photo,
          state,
          artRect,
          shape: 'rect',
          radius: state.imgRadius,
        );
        canvas.drawRRect(
          artRRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = state.accent.withValues(alpha: 0.55),
        );
      } else {
        canvas.drawRRect(
          artRRect,
          Paint()..color = state.bg2.withValues(alpha: 0.85),
        );
        canvas.drawRRect(
          artRRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = state.accent.withValues(alpha: 0.38),
        );
        _drawMotif(canvas, artRect, state, titleFont);
      }
    }
    if (state.series.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.series,
        x: artX,
        y: h * 0.068,
        maxWidth: w * 0.6,
        fontSize: 22,
        weight: FontWeight.w600,
        font: subFont,
        color: state.accent,
        align: 'left',
        spacing: 6,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    final align = state.align == 'auto' ? 'left' : state.align;
    final tx = resolveTitleX(align, leftX: artX, centerX: w / 2, rightX: w - artX);
    final ty = resolveTitleY(
      defaultY: h * 0.11,
      topY: h * 0.105,
      centerY: (h * 0.105 + artY - 24) / 2,
      bottomY: artY - 32,
      oyScale: 0.45,
    );
    final double titleLastY;
    if (isVert) {
      final vRes = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: math.max(180.0, artY - h * 0.11 - 24),
        fontSize: math.min(state.titleSize, h * 0.055),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        anchor: align,
        spacing: math.min(state.letterSpacing, 10),
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = vRes.bottomY;
    } else {
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: artW,
        fontSize: math.min(state.titleSize, h * 0.075),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.text,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      titleLastY = res.lastY;
    }
    if (state.subtitle.isNotEmpty && !isVert) {
      _drawHorizontalBlock(
        canvas,
        state.subtitle,
        x: tx,
        y: math.min(artY - 64, titleLastY + 22),
        maxWidth: artW,
        fontSize: state.subSize,
        weight: FontWeight.w400,
        font: subFont,
        color: state.subtext,
        align: align,
        spacing: 3,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.author.isNotEmpty) {
      _drawHorizontalBlock(
        canvas,
        state.author,
        x: artX,
        y: h - math.max(120.0, h * 0.088),
        maxWidth: w * 0.44,
        fontSize: state.subSize + 4,
        weight: FontWeight.w600,
        font: subFont,
        color: state.text,
        align: 'left',
        spacing: 4,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: w - artX,
        y: h - math.max(116.0, h * 0.086),
        maxWidth: w * 0.42,
        fontSize: 21,
        weight: FontWeight.w500,
        font: subFont,
        color: state.subtext,
        align: 'right',
        spacing: 4,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
    autoSealPos = Offset(w - 150, 150);
  } else if (tpl == 'letterpress-card') {
    if (!drewOverride && hasImg) {
      _drawPhotoInRect(canvas, photo, state, fullRect, shape: 'rect', radius: 0);
      _drawScrim(
        canvas,
        fullRect,
        scrimDir,
        math.max(36.0, state.overlayOpacity),
        state.bg,
      );
    }
    final cardW = math.min(w - 180, isVert ? w * 0.45 : w * 0.68);
    final cardH = math.min(h - 260, isVert ? h * 0.58 : h * 0.46);
    final cardX = (w - cardW) / 2 + ox * 0.5;
    final cardY = (h - cardH) * 0.42 + oy * 0.5;
    final cardRect = Rect.fromLTWH(cardX, cardY, cardW, cardH);
    final cardRRect = RRect.fromRectAndRadius(cardRect, const Radius.circular(10));
    canvas.drawRRect(
      cardRRect.shift(const Offset(0, 16)),
      Paint()
        ..color = const Color(0x56000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    canvas.drawRRect(cardRRect, Paint()..color = state.bandBg);
    if (state.accentLinesEnabled) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(cardRect.deflate(20), const Radius.circular(6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = state.bandTextColor.withValues(alpha: 0.28),
      );
    }
    final align = state.align == 'auto' ? 'center' : state.align;
    if (isVert) {
      final tx = switch (align) {
        'left' => cardX + 72.0,
        'right' => cardX + cardW - 72.0,
        _ => cardX + cardW * 0.5,
      };
      final ty = resolveTitleY(
        defaultY: cardY + cardH * 0.092,
        topY: cardY + cardH * 0.092,
        centerY: cardY + cardH * 0.48,
        bottomY: cardY + cardH - 72.0,
        oyScale: 0.35,
      );
      final titleSizeClamped = math.min(state.titleSize, cardH * 0.105);
      final res = _drawVerticalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxHeight: cardH - cardH * 0.27,
        fontSize: titleSizeClamped,
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.bandTextColor,
        anchor: align,
        spacing: state.letterSpacing,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      if (state.author.isNotEmpty) {
        _drawVerticalBlock(
          canvas,
          state.author,
          x: cardX + math.max(76.0, cardW * 0.17),
          y: cardY + cardH - math.min(440.0, cardH * 0.42),
          maxHeight: math.min(340.0, cardH * 0.34),
          fontSize: math.max(24.0, state.subSize),
          weight: FontWeight.w500,
          font: subFont,
          color: state.bandTextColor.withValues(alpha: 0.72),
          anchor: 'left',
          spacing: 8,
          textEffect: 'none',
        );
      }
      autoSealPos = Offset(
        (res.leftX + res.rightX) / 2,
        math.min(cardY + cardH - 76, res.bottomY + 58),
      );
    } else {
      final tx = switch (align) {
        'left' => cardX + 60.0,
        'right' => cardX + cardW - 60.0,
        _ => cardX + cardW / 2,
      };
      final ty = resolveTitleY(
        defaultY: cardY + cardH * 0.18,
        topY: cardY + cardH * 0.12,
        centerY: cardY + cardH * 0.46,
        bottomY: cardY + cardH - 130.0,
        oyScale: 0.35,
      );
      final res = _drawHorizontalBlock(
        canvas,
        state.title,
        x: tx,
        y: ty.y,
        vAnchor: ty.vAnchor,
        maxWidth: cardW - 120,
        fontSize: math.min(state.titleSize, cardH * 0.16),
        weight: _fontWeightOf(state.titleWeight),
        font: titleFont,
        color: state.bandTextColor,
        align: align,
        spacing: state.letterSpacing,
        lineHeight: state.lineHeight,
        textEffect: state.textEffect,
        backdrop: titleBackdrop,
      );
      if (state.subtitle.isNotEmpty) {
        _drawHorizontalBlock(
          canvas,
          state.subtitle,
          x: tx,
          y: res.lastY + 28,
          maxWidth: cardW - 140,
          fontSize: state.subSize,
          weight: FontWeight.w400,
          font: subFont,
          color: state.bandTextColor.withValues(alpha: 0.68),
          align: align,
          spacing: 3,
          lineHeight: 1.28,
          textEffect: 'none',
        );
      }
      if (state.author.isNotEmpty) {
        _drawHorizontalBlock(
          canvas,
          state.author,
          x: cardX + cardW / 2,
          y: cardY + cardH - 108,
          maxWidth: cardW - 120,
          fontSize: state.subSize + 4,
          weight: FontWeight.w600,
          font: subFont,
          color: state.bandTextColor,
          align: 'center',
          spacing: 6,
          lineHeight: 1.28,
          textEffect: 'none',
        );
      }
      autoSealPos = Offset(cardX + cardW - 86, cardY + cardH - 86);
    }
    if (state.publisher.isNotEmpty && !state.bandEnabled) {
      _drawHorizontalBlock(
        canvas,
        state.publisher,
        x: w / 2,
        y: h - math.max(92.0, h * 0.075),
        maxWidth: w - 200,
        fontSize: 22,
        weight: FontWeight.w500,
        font: subFont,
        color: state.text.withValues(alpha: 0.78),
        align: 'center',
        spacing: 6,
        lineHeight: 1.28,
        textEffect: 'none',
      );
    }
  }

  // 2. Paper / Cloth / Film Texture Overlay
  if (state.texture != 'none' && state.textureAlpha > 0) {
    final tile = CoverTextureBank.peek(state.texture);
    if (tile != null) {
      final matrix = Float64List.fromList([
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1,
      ]);
      final shader = ui.ImageShader(
        tile,
        TileMode.repeated,
        TileMode.repeated,
        matrix,
      );
      canvas.drawRect(
        fullRect,
        Paint()
          ..shader = shader
          ..color = Color.fromARGB(
            ((state.textureAlpha / 100.0) * 255).round().clamp(0, 255),
            255,
            255,
            255,
          ),
      );
    }
  }

  // 3. Editorial Frame / Spine Crease
  _drawFrame(canvas, w, h, state);

  // 4. Optional Belly Band
  _drawBellyBand(canvas, w, h, state, titleFont, subFont);

  // 5. Vermilion Seal
  final sealPos = switch (state.sealPos) {
    'bottom-left' => Offset(148, h - 150),
    'bottom-right' => Offset(w - 148, h - 150),
    'top-right' => Offset(w - 148, 150),
    _ => autoSealPos,
  };
  _drawSeal(canvas, sealPos, state);

  canvas.restore();
}

void _drawPhotoInRect(
  Canvas canvas,
  ui.Image photo,
  CoverState state,
  Rect rect, {
  required String shape,
  required double radius,
}) {
  canvas.save();
  if (shape == 'circle') {
    final r = math.min(rect.width, rect.height) / 2;
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: rect.center, radius: r)),
    );
  } else if (shape == 'arch') {
    final rad = rect.width / 2;
    final path = Path()
      ..moveTo(rect.left, rect.bottom)
      ..lineTo(rect.left, rect.top + rad)
      ..arcTo(
        Rect.fromLTWH(rect.left, rect.top, rect.width, rect.width),
        math.pi,
        math.pi,
        false,
      )
      ..lineTo(rect.right, rect.bottom)
      ..close();
    canvas.clipPath(path);
  } else if (radius > 0) {
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
    );
  } else {
    canvas.clipRect(rect);
  }

  final iw = photo.width.toDouble();
  final ih = photo.height.toDouble();
  final baseScale = math.max(rect.width / iw, rect.height / ih);
  final s = baseScale * (state.imgScale / 100.0);
  final dw = iw * s;
  final dh = ih * s;
  final dx =
      rect.left + (rect.width - dw) / 2 + (state.imgX / 100.0) * (rect.width * 0.55);
  final dy =
      rect.top + (rect.height - dh) / 2 + (state.imgY / 100.0) * (rect.height * 0.55);

  final paint = Paint()
    ..filterQuality = FilterQuality.high
    ..isAntiAlias = true;
  final cf = _colorFilterFor(state.imgFilter);
  if (cf != null) paint.colorFilter = cf;
  if (state.imgBlur > 0) {
    paint.imageFilter = ui.ImageFilter.blur(
      sigmaX: state.imgBlur * 1.1,
      sigmaY: state.imgBlur * 1.1,
    );
  }
  canvas.drawImageRect(
    photo,
    Rect.fromLTWH(0, 0, iw, ih),
    Rect.fromLTWH(dx, dy, dw, dh),
    paint,
  );
  canvas.restore();
}

void _drawScrim(
  Canvas canvas,
  Rect rect,
  String dir,
  double opacityPct,
  Color baseBg,
) {
  final a = (opacityPct / 100.0).clamp(0.0, 0.9);
  if (a <= 0 || dir == 'none') return;
  final dark = isDarkColor(baseBg) ? baseBg : const Color(0xFF0D0F14);
  if (dir == 'uniform') {
    canvas.drawRect(rect, Paint()..color = dark.withValues(alpha: a));
  } else if (dir == 'bottom') {
    final shader = ui.Gradient.linear(
      Offset(rect.left, rect.top + rect.height * 0.22),
      Offset(rect.left, rect.bottom),
      [
        dark.withValues(alpha: 0),
        dark.withValues(alpha: a * 0.55),
        dark.withValues(alpha: math.min(0.95, a * 1.25)),
      ],
      const [0.0, 0.55, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = shader);
  } else if (dir == 'top') {
    final shader = ui.Gradient.linear(
      Offset(rect.left, rect.top),
      Offset(rect.left, rect.top + rect.height * 0.72),
      [
        dark.withValues(alpha: math.min(0.95, a * 1.2)),
        dark.withValues(alpha: a * 0.45),
        dark.withValues(alpha: 0),
      ],
      const [0.0, 0.55, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = shader);
  } else if (dir == 'left') {
    final shader = ui.Gradient.linear(
      Offset(rect.left + rect.width * 0.15, rect.top),
      Offset(rect.right, rect.top),
      [
        baseBg.withValues(alpha: 0),
        baseBg.withValues(alpha: a * 0.65),
        baseBg.withValues(alpha: math.min(0.95, a * 1.15)),
      ],
      const [0.0, 0.55, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = shader);
  } else if (dir == 'vignette') {
    final shader = ui.Gradient.radial(
      rect.center,
      math.max(rect.width, rect.height) * 0.78,
      [
        dark.withValues(alpha: a * 0.12),
        dark.withValues(alpha: math.min(0.92, a * 1.25)),
      ],
      const [0.25, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = shader);
  }
}

void _drawMotif(
  Canvas canvas,
  Rect rect,
  CoverState state,
  CoverFontOption titleFont,
) {
  final kind = state.motif;
  if (kind.isEmpty || kind == 'none') return;
  final cx = rect.center.dx;
  final cy = rect.center.dy;
  final w = rect.width;
  final h = rect.height;

  canvas.save();
  if (kind == 'watermark') {
    final trimmed = state.title.trim();
    final glyph = trimmed.isEmpty ? '墨' : trimmed.characters.first;
    final tp = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontSize: math.min(w, h) * 0.88,
          fontWeight: FontWeight.w700,
          fontFamily: titleFont.family,
          fontFamilyFallback: titleFont.fallback,
          color: state.text.withValues(alpha: 0.055),
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2 + 20));
    tp.dispose();
  } else if (kind == 'rings') {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = state.accent.withValues(alpha: 0.32);
    final maxR = math.min(w, h) * 0.42;
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(Offset(cx, cy), maxR * i / 4, stroke);
    }
    canvas.drawCircle(
      Offset(cx, cy),
      maxR * 0.34,
      Paint()..color = state.accent.withValues(alpha: 0.14),
    );
  } else if (kind == 'sun') {
    final r = math.min(w, h) * 0.28;
    canvas.drawCircle(
      Offset(cx, cy - r * 0.18),
      r,
      Paint()..color = state.accent.withValues(alpha: 0.85),
    );
    final linePaint = Paint()
      ..color = state.text.withValues(alpha: 0.35)
      ..strokeWidth = 2.0;
    for (var i = 0; i < 6; i++) {
      final ly = cy + r * 0.45 + i * 26;
      final half = r * (1.25 - i * 0.14);
      canvas.drawLine(Offset(cx - half, ly), Offset(cx + half, ly), linePaint);
    }
  } else if (kind == 'mountain') {
    final baseY = rect.bottom;
    final back = Path()
      ..moveTo(rect.left, baseY)
      ..quadraticBezierTo(
        rect.left + w * 0.26,
        baseY - h * 0.34,
        rect.left + w * 0.56,
        baseY - h * 0.14,
      )
      ..quadraticBezierTo(
        rect.left + w * 0.80,
        baseY - h * 0.28,
        rect.right,
        baseY - h * 0.08,
      )
      ..lineTo(rect.right, baseY)
      ..close();
    canvas.drawPath(back, Paint()..color = state.text.withValues(alpha: 0.065));

    final front = Path()
      ..moveTo(rect.left, baseY)
      ..quadraticBezierTo(
        rect.left + w * 0.32,
        baseY - h * 0.19,
        rect.left + w * 0.64,
        baseY - h * 0.08,
      )
      ..quadraticBezierTo(
        rect.left + w * 0.84,
        baseY - h * 0.16,
        rect.right,
        baseY - h * 0.02,
      )
      ..lineTo(rect.right, baseY)
      ..close();
    canvas.drawPath(front, Paint()..color = state.text.withValues(alpha: 0.10));

    canvas.drawCircle(
      Offset(rect.left + w * 0.24, baseY - h * 0.32),
      34,
      Paint()..color = state.accent.withValues(alpha: 0.72),
    );
  } else if (kind == 'orbits') {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = state.accent.withValues(alpha: 0.30);
    for (var i = 0; i < 3; i++) {
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate((i - 1) * 0.48);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w * 0.88, height: h * 0.32),
        stroke,
      );
      canvas.restore();
    }
    canvas.drawCircle(Offset(cx, cy), 10, Paint()..color = state.accent);
  } else if (kind == 'blocks') {
    canvas.drawRect(
      Rect.fromLTWH(rect.left + w * 0.16, rect.top + h * 0.18, w * 0.38, h * 0.46),
      Paint()..color = state.accent.withValues(alpha: 0.82),
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.left + w * 0.44, rect.top + h * 0.34, w * 0.40, h * 0.44),
      Paint()..color = state.text.withValues(alpha: 0.14),
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.left + w * 0.30, rect.top + h * 0.26, w * 0.36, h * 0.40),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = state.text.withValues(alpha: 0.45),
    );
  }
  canvas.restore();
}

void _drawFrame(Canvas canvas, double w, double h, CoverState state) {
  final f = state.frame;
  if (f.isEmpty || f == 'none') return;
  if (f == 'thin') {
    canvas.drawRect(
      Rect.fromLTWH(56, 56, w - 112, h - 112),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = state.text.withValues(alpha: 0.28),
    );
  } else if (f == 'double') {
    final c = state.accent.withValues(alpha: 0.72);
    canvas.drawRect(
      Rect.fromLTWH(54, 54, w - 108, h - 108),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = c,
    );
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = c;
    canvas.drawRect(Rect.fromLTWH(72, 72, w - 144, h - 144), innerPaint);
    const sz = 18.0;
    for (final pt in [
      const Offset(54, 54),
      Offset(w - 54 - sz, 54),
      Offset(54, h - 54 - sz),
      Offset(w - 54 - sz, h - 54 - sz),
    ]) {
      canvas.drawRect(Rect.fromLTWH(pt.dx, pt.dy, sz, sz), innerPaint);
    }
  } else if (f == 'brackets') {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = state.accent;
    const m = 64.0;
    const l = 68.0;
    for (final c in [
      (m, m, 1.0, 1.0),
      (w - m, m, -1.0, 1.0),
      (m, h - m, 1.0, -1.0),
      (w - m, h - m, -1.0, -1.0),
    ]) {
      final path = Path()
        ..moveTo(c.$1, c.$2 + c.$4 * l)
        ..lineTo(c.$1, c.$2)
        ..lineTo(c.$1 + c.$3 * l, c.$2);
      canvas.drawPath(path, p);
    }
  } else if (f == 'topbar') {
    final p = Paint()..color = state.accent;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, 24), p);
    canvas.drawRect(Rect.fromLTWH(0, h - 12, w, 12), p);
  } else if (f == 'spine') {
    final shader = ui.Gradient.linear(
      Offset.zero,
      const Offset(76, 0),
      const [
        Color(0x29000000),
        Color(0x08000000),
        Color(0x29FFFFFF),
        Color(0x1F000000),
        Color(0x00000000),
      ],
      const [0.0, 0.55, 0.75, 0.84, 1.0],
    );
    canvas.drawRect(Rect.fromLTWH(0, 0, 76, h), Paint()..shader = shader);
  }
}

void _drawBellyBand(
  Canvas canvas,
  double w,
  double h,
  CoverState state,
  CoverFontOption titleFont,
  CoverFontOption subFont,
) {
  if (!state.bandEnabled) return;
  final bh = math.max(150.0, (state.bandHeight / 100.0) * h);
  final by = math.min(h - bh - 24, (state.bandY / 100.0) * h);
  final rect = Rect.fromLTWH(0, by, w, bh);

  canvas.drawRect(
    rect.shift(const Offset(0, 6)),
    Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
  );
  canvas.drawRect(
    rect,
    Paint()
      ..color = state.bandStyle == 'vellum'
          ? state.bandBg.withValues(alpha: 0.78)
          : state.bandBg,
  );
  final hairline = Paint()..color = state.bandTextColor.withValues(alpha: 0.16);
  canvas.drawRect(Rect.fromLTWH(0, by, w, 2), hairline);
  canvas.drawRect(Rect.fromLTWH(0, by + bh - 2, w, 2), hairline);

  canvas.drawRect(
    Rect.fromLTWH(72, by + 30, 6, math.max(40.0, bh - 60)),
    Paint()..color = state.accent,
  );

  final bandCopy = state.bandText.isNotEmpty ? state.bandText : state.subtitle;
  if (bandCopy.isNotEmpty) {
    _drawHorizontalBlock(
      canvas,
      bandCopy,
      x: 108,
      y: by + math.max(26.0, (bh - 86) / 2),
      maxWidth: w - 220,
      fontSize: (state.subSize + 4).clamp(24.0, 40.0),
      weight: FontWeight.w600,
      font: titleFont,
      color: state.bandTextColor,
      align: 'left',
      spacing: 3,
      lineHeight: 1.4,
      textEffect: 'none',
    );
  }
  if (state.publisher.isNotEmpty) {
    _drawHorizontalBlock(
      canvas,
      state.publisher,
      x: w - 76,
      y: by + bh - 52,
      maxWidth: math.min(460.0, w * 0.45),
      fontSize: 21,
      weight: FontWeight.w500,
      font: subFont,
      color: state.bandTextColor.withValues(alpha: 0.65),
      align: 'right',
      spacing: 3,
      lineHeight: 1.2,
      textEffect: 'none',
    );
  }
}

void _drawSeal(Canvas canvas, Offset center, CoverState state) {
  if (!state.sealEnabled) return;
  final chars = state.sealText.trim().characters.take(4).toList();
  if (chars.isEmpty) return;
  final size = chars.length == 1 ? 66.0 : chars.length == 2 ? 70.0 : 80.0;
  final color = state.sealColor;

  canvas.save();
  canvas.translate(center.dx, center.dy);
  late final Color textColor;
  if (state.sealStyle == 'circle') {
    canvas.drawCircle(
      Offset.zero,
      size / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..color = color,
    );
    textColor = color;
  } else if (state.sealStyle == 'outline') {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size, height: size),
        const Radius.circular(8),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = color,
    );
    textColor = color;
  } else {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size, height: size),
        const Radius.circular(8),
      ),
      Paint()..color = color,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size - 10, height: size - 10),
        const Radius.circular(5),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x47FFFFFF),
    );
    textColor = const Color(0xFFFDF8F2);
  }

  void paintGlyph(String ch, double fs, Offset pos) {
    final tp = TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          fontSize: fs,
          fontWeight: FontWeight.w700,
          fontFamily: 'CoverSerifSC',
          fontFamilyFallback: const ['Noto Serif CJK SC', 'Songti SC', 'serif'],
          color: textColor,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
    tp.dispose();
  }

  if (chars.length == 1) {
    paintGlyph(chars[0], size * 0.56, const Offset(0, 1));
  } else if (chars.length == 2) {
    final fs = size * 0.36;
    paintGlyph(chars[0], fs, Offset(0, -size * 0.2));
    paintGlyph(chars[1], fs, Offset(0, size * 0.21));
  } else {
    final fs = size * 0.34;
    final pts = [
      Offset(size * 0.21, -size * 0.2),
      Offset(size * 0.21, size * 0.21),
      Offset(-size * 0.21, -size * 0.2),
      Offset(-size * 0.21, size * 0.21),
    ];
    for (var i = 0; i < chars.length; i++) {
      paintGlyph(chars[i], fs, pts[i]);
    }
  }
  canvas.restore();
}

TextStyle _buildTextStyle({
  required double fontSize,
  required FontWeight weight,
  required CoverFontOption font,
  required Color color,
  required double letterSpacing,
  required double lineHeight,
  required String textEffect,
  required Rect effectBounds,
}) {
  List<Shadow>? shadows;
  Paint? foreground;
  if (textEffect == 'shadow') {
    shadows = [
      Shadow(
        color: isDarkColor(color)
            ? const Color(0x47FFFFFF)
            : const Color(0x6B000000),
        blurRadius: 18,
        offset: const Offset(0, 5),
      ),
    ];
  } else if (textEffect == 'gold') {
    foreground = Paint()
      ..shader = ui.Gradient.linear(
        effectBounds.topLeft,
        Offset(
          effectBounds.left + math.max(200, effectBounds.width),
          effectBounds.top + math.max(120, effectBounds.height),
        ),
        const [
          Color(0xFFF5DFA3),
          Color(0xFFD4AE63),
          Color(0xFFF8E7B8),
          Color(0xFFA97E34),
        ],
        const [0.0, 0.45, 0.75, 1.0],
      );
    shadows = const [
      Shadow(color: Color(0x47000000), blurRadius: 10, offset: Offset(0, 3)),
    ];
  }
  return TextStyle(
    fontSize: fontSize,
    fontWeight: weight,
    fontFamily: font.family,
    fontFamilyFallback: font.fallback,
    color: foreground == null ? color : null,
    foreground: foreground,
    letterSpacing: letterSpacing,
    height: lineHeight,
    shadows: shadows,
    decoration: TextDecoration.none,
  );
}

class _TextBackdropSpec {
  const _TextBackdropSpec({
    required this.color,
    required this.opacity,
    required this.padding,
    required this.radius,
    required this.transparentText,
  });

  final Color color;
  final double opacity;
  final double padding;
  final double radius;
  final bool transparentText;
}

({double height, double lastY}) _drawHorizontalBlock(
  Canvas canvas,
  String text, {
  required double x,
  required double y,
  String vAnchor = 'top',
  required double maxWidth,
  required double fontSize,
  required FontWeight weight,
  required CoverFontOption font,
  required Color color,
  required String align,
  required double spacing,
  required double lineHeight,
  required String textEffect,
  _TextBackdropSpec? backdrop,
}) {
  if (text.trim().isEmpty || maxWidth <= 1) return (height: 0, lastY: y);
  final textAlign = switch (align) {
    'left' => TextAlign.left,
    'right' => TextAlign.right,
    _ => TextAlign.center,
  };
  final bounds = Rect.fromLTWH(x - maxWidth / 2, y, maxWidth, fontSize * 2);
  final style = _buildTextStyle(
    fontSize: fontSize,
    weight: weight,
    font: font,
    color: color,
    letterSpacing: spacing,
    lineHeight: lineHeight,
    textEffect: textEffect,
    effectBounds: bounds,
  );
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textAlign: textAlign,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);

  final drawX = switch (align) {
    'left' => x,
    'right' => x - tp.width,
    _ => x - tp.width / 2,
  };
  final actualY = switch (vAnchor) {
    'center' => y - tp.height / 2,
    'bottom' => y - tp.height,
    _ => y,
  };

  if (backdrop != null) {
    final padX = backdrop.padding;
    final padY = backdrop.padding * 0.72;
    final plateRect = Rect.fromLTWH(
      drawX - padX,
      actualY - padY,
      tp.width + padX * 2,
      tp.height + padY * 2,
    );
    final plateRRect = RRect.fromRectAndRadius(
      plateRect,
      Radius.circular(backdrop.radius),
    );
    final platePaint = Paint()
      ..color = backdrop.color.withValues(
        alpha: (backdrop.opacity / 100).clamp(0.0, 1.0),
      );

    if (backdrop.transparentText) {
      canvas.saveLayer(plateRect.inflate(4), Paint());
      canvas.drawRRect(plateRRect, platePaint);
      final knockoutPaint = Paint()..blendMode = BlendMode.clear;
      final knockoutTp = TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(
            color: null,
            shadows: null,
            foreground: knockoutPaint,
          ),
        ),
        textAlign: textAlign,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);
      knockoutTp.paint(canvas, Offset(drawX, actualY));
      knockoutTp.dispose();
      canvas.restore();
      final totalH = tp.height + padY * 2;
      tp.dispose();
      return (height: totalH, lastY: plateRect.bottom);
    }

    canvas.drawRRect(plateRRect, platePaint);
  }

  if (textEffect == 'outline') {
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, fontSize * 0.032)
      ..strokeJoin = StrokeJoin.round
      ..color = isDarkColor(color)
          ? const Color(0xCCFFFFFF)
          : const Color(0xA6000000);
    final outlineTp = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(color: null, foreground: strokePaint),
      ),
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    outlineTp.paint(canvas, Offset(drawX, actualY));
    outlineTp.dispose();
  }

  tp.paint(canvas, Offset(drawX, actualY));
  final extraBottom = backdrop != null ? backdrop.padding * 0.72 : 0.0;
  final tpHeight = tp.height;
  final totalH = tpHeight + extraBottom * 2;
  tp.dispose();
  return (height: totalH, lastY: actualY + tpHeight + extraBottom);
}

({double width, double height, double bottomY, double leftX, double rightX})
_drawVerticalBlock(
  Canvas canvas,
  String text, {
  required double x,
  required double y,
  String vAnchor = 'top',
  required double maxHeight,
  required double fontSize,
  required FontWeight weight,
  required CoverFontOption font,
  required Color color,
  required String anchor,
  required double spacing,
  required String textEffect,
  _TextBackdropSpec? backdrop,
}) {
  if (text.trim().isEmpty) {
    return (width: 0, height: 0, bottomY: y, leftX: x, rightX: x);
  }
  final stepY = fontSize + spacing;
  final maxPerCol = math.max(2, (maxHeight / math.max(1.0, stepY)).floor());
  final cols = <List<String>>[];
  for (final para in text.split('\n')) {
    final chars = para.characters.toList();
    if (chars.isEmpty) continue;
    for (var i = 0; i < chars.length; i += maxPerCol) {
      cols.add(chars.sublist(i, math.min(i + maxPerCol, chars.length)));
    }
  }
  if (cols.isEmpty) {
    return (width: 0, height: 0, bottomY: y, leftX: x, rightX: x);
  }
  final stepX = fontSize * 1.42;
  final totalW = (cols.length - 1) * stepX + fontSize;
  var maxLen = 0;
  for (final c in cols) {
    if (c.length > maxLen) maxLen = c.length;
  }
  final totalH = maxLen * stepY;
  final tightH = math.max(fontSize, totalH - spacing);
  final actualY = switch (vAnchor) {
    'center' => y - tightH / 2,
    'bottom' => y - tightH,
    _ => y,
  };
  final startColX = switch (anchor) {
    'center' => x + ((cols.length - 1) * stepX) / 2,
    'left' => x + (cols.length - 1) * stepX + fontSize / 2,
    _ => x - fontSize / 2,
  };
  final rawLeftX = startColX - (cols.length - 1) * stepX - fontSize / 2;
  final rawRightX = startColX + fontSize / 2;
  final effectBounds = Rect.fromLTWH(rawLeftX, actualY, totalW, tightH);

  final knockout = backdrop != null && backdrop.transparentText;
  final padX = backdrop != null ? backdrop.padding * 0.85 : 0.0;
  final padY = backdrop != null ? backdrop.padding : 0.0;
  Rect? plateRect;

  if (backdrop != null) {
    plateRect = Rect.fromLTRB(
      rawLeftX - padX,
      actualY - padY,
      rawRightX + padX,
      actualY + tightH + padY,
    );
    final plateRRect = RRect.fromRectAndRadius(
      plateRect,
      Radius.circular(backdrop.radius),
    );
    final platePaint = Paint()
      ..color = backdrop.color.withValues(
        alpha: (backdrop.opacity / 100).clamp(0.0, 1.0),
      );
    if (knockout) {
      canvas.saveLayer(plateRect.inflate(4), Paint());
    }
    canvas.drawRRect(plateRRect, platePaint);
  }

  final style = knockout
      ? TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          fontFamily: font.family,
          fontFamilyFallback: font.fallback,
          foreground: Paint()..blendMode = BlendMode.clear,
          letterSpacing: 0,
          height: 1.0,
          decoration: TextDecoration.none,
        )
      : _buildTextStyle(
          fontSize: fontSize,
          weight: weight,
          font: font,
          color: color,
          letterSpacing: 0,
          lineHeight: 1.0,
          textEffect: textEffect,
          effectBounds: effectBounds,
        );
  TextStyle? outlineStyle;
  if (!knockout && textEffect == 'outline') {
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, fontSize * 0.032)
      ..strokeJoin = StrokeJoin.round
      ..color = isDarkColor(color)
          ? const Color(0xCCFFFFFF)
          : const Color(0xA6000000);
    outlineStyle = style.copyWith(color: null, foreground: strokePaint);
  }

  for (var ci = 0; ci < cols.length; ci++) {
    final col = cols[ci];
    final cx = startColX - ci * stepX;
    for (var ri = 0; ri < col.length; ri++) {
      final ch = col[ri];
      final cy = actualY + fontSize / 2 + ri * stepY;
      final tp = TextPainter(
        text: TextSpan(text: ch, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      TextPainter? otp;
      if (outlineStyle != null) {
        otp = TextPainter(
          text: TextSpan(text: ch, style: outlineStyle),
          textDirection: TextDirection.ltr,
        )..layout();
      }
      if (_kVerticalRotate.contains(ch)) {
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(math.pi / 2);
        otp?.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
      } else if (_kVerticalNudge.contains(ch)) {
        final pt = Offset(
          cx + fontSize * 0.24 - tp.width / 2,
          cy - fontSize * 0.24 - tp.height / 2,
        );
        otp?.paint(canvas, pt);
        tp.paint(canvas, pt);
      } else {
        final pt = Offset(cx - tp.width / 2, cy - tp.height / 2);
        otp?.paint(canvas, pt);
        tp.paint(canvas, pt);
      }
      otp?.dispose();
      tp.dispose();
    }
  }

  if (knockout) {
    canvas.restore();
  }

  return (
    width: totalW + padX * 2,
    height: tightH + padY * 2,
    bottomY: (plateRect?.bottom ?? (actualY + tightH)),
    leftX: rawLeftX - padX,
    rightX: rawRightX + padX,
  );
}
