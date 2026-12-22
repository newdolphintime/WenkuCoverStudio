import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lgw;
import '../engine/cover_models.dart';

/// Monochrome editorial palette reused from Wenku8_Flutter's ArchiveDesign.
class StudioPalette {
  const StudioPalette({
    required this.isDark,
    required this.canvas,
    required this.stage,
    required this.surface,
    required this.raised,
    required this.outline,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.accentFg,
    required this.glassFill,
    required this.glassBorder,
  });

  final bool isDark;
  final Color canvas;
  final Color stage;
  final Color surface;
  final Color raised;
  final Color outline;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color accentFg;
  final Color glassFill;
  final Color glassBorder;

  static const light = StudioPalette(
    isDark: false,
    canvas: Color(0xFFFFFFFF),
    stage: Color(0xFFF3F4F6),
    surface: Color(0xFFF7F8FA),
    raised: Color(0xFFFFFFFF),
    outline: Color(0xFFE4E6EC),
    ink: Color(0xFF141518),
    muted: Color(0xFF6B707B),
    accent: Color(0xFF141518),
    accentFg: Color(0xFFFFFFFF),
    glassFill: Color(0xCCFFFFFF),
    glassBorder: Color(0x1F000000),
  );

  static const dark = StudioPalette(
    isDark: true,
    canvas: Color(0xFF000000),
    stage: Color(0xFF0A0B0D),
    surface: Color(0xFF111214),
    raised: Color(0xFF1A1B1E),
    outline: Color(0xFF2A2C32),
    ink: Color(0xFFF5F6F8),
    muted: Color(0xFF8E929B),
    accent: Color(0xFFF5F6F8),
    accentFg: Color(0xFF0A0B0D),
    glassFill: Color(0xB81A1B1E),
    glassBorder: Color(0x2BFFFFFF),
  );

  static StudioPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class StudioGlassPill extends StatelessWidget {
  const StudioGlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.radius = 999,
    this.highlighted = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    final bg = highlighted ? p.accent : p.glassFill;
    final borderColor = highlighted ? Colors.transparent : p.glassBorder;
    final inner = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor, width: 0.8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: p.isDark ? 0.35 : 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: highlighted ? p.accentFg : p.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
            child: IconTheme.merge(
              data: IconThemeData(
                color: highlighted ? p.accentFg : p.ink,
                size: 16,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
    if (onTap == null) return inner;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        child: inner,
      ),
    );
  }
}

class StudioGlassIconButton extends StatelessWidget {
  const StudioGlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 38,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: StudioGlassPill(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 18),
        ),
      ),
    );
  }
}

class StudioSectionCard extends StatelessWidget {
  const StudioSectionCard({
    super.key,
    required this.title,
    this.trailing,
    required this.child,
  });

  final String title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.outline, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class StudioGlassSegments<T extends Object> extends StatelessWidget {
  const StudioGlassSegments({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.height = 38,
    this.scrollable = false,
  });

  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final double height;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    final idx = items.indexWhere((e) => e.$1 == value).clamp(0, items.length - 1);
    final segments = [
      for (final item in items) lgw.GlassSegment(label: item.$2),
    ];
    final selectedStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: p.ink,
      height: 1.2,
    );
    final unselectedStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w400,
      color: p.muted,
      height: 1.2,
    );
    final trackColor = p.isDark
        ? const Color(0x1AFFFFFF)
        : const Color(0x0E000000);

    void onSelect(int i) {
      final next = items[i].$1;
      if (next != value) {
        HapticFeedback.selectionClick();
        onChanged(next);
      }
    }

    if (scrollable || items.length > 5) {
      return lgw.GlassSegmentedControl.scrollable(
        segments: segments,
        selectedIndex: idx,
        onSegmentSelected: onSelect,
        height: height,
        useOwnLayer: true,
        backgroundColor: trackColor,
        selectedTextStyle: selectedStyle,
        unselectedTextStyle: unselectedStyle,
        indicatorLens: lgw.IndicatorLensOptics.native,
      );
    }
    return lgw.GlassSegmentedControl(
      segments: segments,
      selectedIndex: idx,
      onSegmentSelected: onSelect,
      height: height,
      useOwnLayer: true,
      backgroundColor: trackColor,
      selectedTextStyle: selectedStyle,
      unselectedTextStyle: unselectedStyle,
      indicatorLens: lgw.IndicatorLensOptics.native,
      indicatorJelly: lgw.IndicatorJellyPhysics.native,
    );
  }
}

class StudioSliderRow extends StatelessWidget {
  const StudioSliderRow({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    final clamped = value.clamp(min, max);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: p.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                valueText,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          SizedBox(
            height: 36,
            child: Center(
              child: lgw.GlassSlider(
                value: clamped,
                min: min,
                max: max,
                divisions: divisions,
                useOwnLayer: true,
                onChanged: onChanged,
                activeColor: p.ink,
                inactiveColor: p.isDark
                    ? const Color(0x29FFFFFF)
                    : const Color(0x1C000000),
                thumbColor: p.isDark ? Colors.white : const Color(0xFF141518),
                trackHeight: 4.5,
                thumbRadius: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StudioSwitchRow extends StatelessWidget {
  const StudioSwitchRow({
    super.key,
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(color: p.muted, fontSize: 11.5),
                ),
              ],
            ],
          ),
        ),
        lgw.GlassSwitch(
          value: value,
          useOwnLayer: true,
          onChanged: (next) {
            HapticFeedback.selectionClick();
            onChanged(next);
          },
          activeColor: p.ink,
          inactiveColor: p.isDark
              ? const Color(0x28FFFFFF)
              : const Color(0x1A000000),
          thumbColor: p.isDark ? const Color(0xFF141518) : Colors.white,
          width: 52,
          height: 28,
        ),
      ],
    );
  }
}

class StudioChipWrap<T> extends StatelessWidget {
  const StudioChipWrap({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final (key, label) in items)
          GestureDetector(
            onTap: () {
              if (key != value) {
                HapticFeedback.selectionClick();
                onChanged(key);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: key == value ? p.accent : p.raised,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: key == value ? p.accent : p.outline,
                  width: 0.9,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: key == value ? FontWeight.w600 : FontWeight.w500,
                  color: key == value ? p.accentFg : p.ink,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class StudioColorCell extends StatelessWidget {
  const StudioColorCell({
    super.key,
    required this.label,
    required this.color,
    required this.onChanged,
    this.allowTransparent = false,
    this.isTransparent = false,
    this.onTransparentChanged,
  });

  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;
  final bool allowTransparent;
  final bool isTransparent;
  final ValueChanged<bool>? onTransparentChanged;

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    final showTransparent = allowTransparent && isTransparent;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showStudioColorPicker(
        context: context,
        title: label,
        initial: color,
        allowTransparent: allowTransparent,
        initialTransparent: showTransparent,
        onTransparentChanged: onTransparentChanged,
        onSelected: onChanged,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: p.raised,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.outline, width: 0.8),
        ),
        child: Row(
          children: [
            if (showTransparent)
              ClipOval(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CustomPaint(
                    painter: _CheckerboardPainter(isDark: p.isDark),
                  ),
                ),
              )
            else
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: p.ink.withValues(alpha: 0.18),
                    width: 1,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    showTransparent ? '透明镂空' : _hexOf(color),
                    style: TextStyle(
                      color: p.muted,
                      fontSize: 10,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckerboardPainter extends CustomPainter {
  const _CheckerboardPainter({required this.isDark});
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final c1 = Paint()
      ..color = isDark ? const Color(0xFF3A3D45) : const Color(0xFFD5D8E0);
    final c2 = Paint()
      ..color = isDark ? const Color(0xFF1E2025) : const Color(0xFFFFFFFF);
    const cell = 5.5;
    for (double y = 0; y < size.height; y += cell) {
      for (double x = 0; x < size.width; x += cell) {
        final odd = (((x / cell).floor() + (y / cell).floor()) & 1) == 1;
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), odd ? c1 : c2);
      }
    }
    canvas.drawCircle(
      size.center(Offset.zero),
      math.min(size.width, size.height) / 2 - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.2),
    );
  }

  @override
  bool shouldRepaint(covariant _CheckerboardPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

String _hexOf(Color c) {
  final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
  final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
  final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
  return '#$r$g$b'.toUpperCase();
}

Future<void> showStudioSheet({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
}) {
  final p = StudioPalette.of(context);
  final media = MediaQuery.of(context);
  final isWide = media.size.width >= 600;
  final maxSheetWidth = isWide
      ? math.min(540.0, media.size.width - 48.0)
      : media.size.width;
  final maxSheetHeight = media.size.height * (isWide ? 0.86 : 0.88);
  final borderRadius = isWide
      ? BorderRadius.circular(26)
      : const BorderRadius.vertical(top: Radius.circular(26));

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(maxWidth: maxSheetWidth),
    builder: (ctx) {
      final modalMedia = MediaQuery.of(ctx);
      final bottomInset = modalMedia.viewInsets.bottom;
      final bottomSafe = modalMedia.padding.bottom;
      final outerMargin = isWide
          ? EdgeInsets.fromLTRB(
              16,
              16,
              16,
              math.max(bottomInset, bottomSafe) + 16,
            )
          : EdgeInsets.zero;

      return Padding(
        padding: outerMargin,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: ClipRRect(
            borderRadius: borderRadius,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Container(
                decoration: BoxDecoration(
                  color: p.isDark
                      ? const Color(0xEB111214)
                      : const Color(0xF5FFFFFF),
                  borderRadius: borderRadius,
                  border: isWide
                      ? Border.all(color: p.glassBorder, width: 0.9)
                      : Border(
                          top: BorderSide(color: p.glassBorder, width: 0.8),
                        ),
                  boxShadow: isWide
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: p.isDark ? 0.45 : 0.14,
                            ),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ]
                      : null,
                ),
                padding: EdgeInsets.fromLTRB(
                  isWide ? 22 : 18,
                  10,
                  isWide ? 22 : 18,
                  isWide ? 20 : bottomInset + bottomSafe + 18,
                ),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: p.muted.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      Text(
                        title,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      builder(ctx),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showStudioColorPicker({
  required BuildContext context,
  required String title,
  required Color initial,
  required ValueChanged<Color> onSelected,
  bool allowTransparent = false,
  bool initialTransparent = false,
  ValueChanged<bool>? onTransparentChanged,
}) {
  final hexController = TextEditingController(text: _hexOf(initial));
  final extraSwatches = <Color>[
    ...kCustomColorSwatches,
    const Color(0xFFFFFFFF),
    const Color(0xFFDAD5CC),
    const Color(0xFF9DA2AF),
    const Color(0xFF5D6472),
    const Color(0xFF2D4A3E),
    const Color(0xFF8C3B2B),
    const Color(0xFFD4A373),
    const Color(0xFF3A506B),
  ];

  return showStudioSheet(
    context: context,
    title: '选择 $title',
    builder: (ctx) {
      var current = initial;
      var transparent = allowTransparent && initialTransparent;
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final p = StudioPalette.of(ctx);
          final hsv = HSVColor.fromColor(current);
          void selectColor(Color next) {
            setModalState(() {
              transparent = false;
              current = next;
              hexController.text = _hexOf(next);
            });
            onTransparentChanged?.call(false);
            onSelected(next);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (allowTransparent) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    final next = !transparent;
                    setModalState(() => transparent = next);
                    onTransparentChanged?.call(next);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: transparent ? p.accent : p.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: transparent ? p.accent : p.outline,
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipOval(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CustomPaint(
                              painter: _CheckerboardPainter(isDark: p.isDark),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '透明镂空色',
                                style: TextStyle(
                                  color: transparent ? p.accentFg : p.ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '穿透文字背景，露出底层封面图像或纸纹',
                                style: TextStyle(
                                  color: transparent
                                      ? p.accentFg.withValues(alpha: 0.78)
                                      : p.muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          transparent
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: transparent ? p.accentFg : p.muted,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  if (transparent)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: CustomPaint(
                          painter: _CheckerboardPainter(isDark: p.isDark),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: current,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.outline),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: hexController,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        labelText: 'HEX 色值',
                        labelStyle: TextStyle(color: p.muted, fontSize: 12),
                        filled: true,
                        fillColor: p.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: p.outline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: p.outline),
                        ),
                      ),
                      onSubmitted: (raw) {
                        final cleaned = raw.trim().replaceFirst('#', '');
                        if (cleaned.length == 6) {
                          final parsed = int.tryParse(cleaned, radix: 16);
                          if (parsed != null) {
                            selectColor(Color(0xFF000000 | parsed));
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final swatch in extraSwatches)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        selectColor(swatch);
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: swatch,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: !transparent &&
                                    swatch.toARGB32() == current.toARGB32()
                                ? p.ink
                                : p.outline,
                            width: !transparent &&
                                    swatch.toARGB32() == current.toARGB32()
                                ? 2.4
                                : 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              StudioSliderRow(
                label: '色相',
                valueText: '${hsv.hue.round()}°',
                value: hsv.hue,
                min: 0,
                max: 360,
                onChanged: (v) => selectColor(hsv.withHue(v).toColor()),
              ),
              StudioSliderRow(
                label: '饱和度',
                valueText: '${(hsv.saturation * 100).round()}%',
                value: hsv.saturation,
                min: 0,
                max: 1,
                onChanged: (v) => selectColor(hsv.withSaturation(v).toColor()),
              ),
              StudioSliderRow(
                label: '明度',
                valueText: '${(hsv.value * 100).round()}%',
                value: hsv.value,
                min: 0,
                max: 1,
                onChanged: (v) => selectColor(hsv.withValue(v).toColor()),
              ),
            ],
          );
        },
      );
    },
  ).whenComplete(hexController.dispose);
}

/// Compact architectural thumbnail for each of the 10 cover layout templates.
class TemplateMiniPreview extends StatelessWidget {
  const TemplateMiniPreview({
    super.key,
    required this.template,
    required this.palette,
  });

  final CoverTemplate template;
  final CoverPalette palette;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TemplateThumbPainter(template.id, palette),
    );
  }
}

class _TemplateThumbPainter extends CustomPainter {
  const _TemplateThumbPainter(this.id, this.palette);
  final String id;
  final CoverPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.bg, palette.bg2],
        ).createShader(rect),
    );
    final ink = Paint()..color = palette.text;
    final sub = Paint()..color = palette.subtext.withValues(alpha: 0.7);
    final acc = Paint()..color = palette.accent;

    switch (id) {
      case 'oriental-vertical':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.68, h * 0.14, w * 0.12, h * 0.48),
            const Radius.circular(2),
          ),
          ink,
        );
        canvas.drawRect(Rect.fromLTWH(w * 0.56, h * 0.22, w * 0.04, h * 0.3), sub);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.2, h * 0.68, w * 0.14, w * 0.14),
            const Radius.circular(2),
          ),
          acc,
        );
      case 'swiss-marber':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.36), Paint()..color = palette.bandBg);
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.12, w * 0.58, h * 0.06), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.22, w * 0.34, h * 0.03), sub);
        canvas.drawCircle(Offset(w * 0.5, h * 0.68), w * 0.2, acc..style = PaintingStyle.stroke..strokeWidth = 2);
      case 'gallery-window':
        canvas.drawRect(
          Rect.fromLTWH(w * 0.16, h * 0.12, w * 0.68, h * 0.44),
          Paint()..color = palette.accent.withValues(alpha: 0.25),
        );
        canvas.drawRect(Rect.fromLTWH(w * 0.24, h * 0.66, w * 0.52, h * 0.06), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.32, h * 0.77, w * 0.36, h * 0.03), sub);
      case 'cinema-bleed':
        canvas.drawRect(
          Rect.fromLTWH(0, h * 0.48, w, h * 0.52),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.65)],
            ).createShader(Rect.fromLTWH(0, h * 0.48, w, h * 0.52)),
        );
        canvas.drawRect(Rect.fromLTWH(w * 0.14, h * 0.66, w * 0.64, h * 0.07), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.14, h * 0.78, w * 0.4, h * 0.03), sub);
      case 'editorial-split':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.46), Paint()..color = palette.bandBg);
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.56, w * 0.62, h * 0.07), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.68, w * 0.38, h * 0.03), acc);
      case 'arch-poetic':
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(w * 0.18, h * 0.1, w * 0.64, h * 0.48),
            topLeft: Radius.circular(w * 0.32),
            topRight: Radius.circular(w * 0.32),
          ),
          Paint()..color = palette.accent.withValues(alpha: 0.3),
        );
        canvas.drawRect(Rect.fromLTWH(w * 0.22, h * 0.68, w * 0.56, h * 0.06), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.34, h * 0.79, w * 0.32, h * 0.03), sub);
      case 'belly-band':
        canvas.drawRect(Rect.fromLTWH(w * 0.16, h * 0.16, w * 0.58, h * 0.07), ink);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.64, w, h * 0.2), Paint()..color = palette.bandBg);
        canvas.drawRect(
          Rect.fromLTWH(w * 0.18, h * 0.72, w * 0.64, h * 0.04),
          Paint()..color = palette.bandText,
        );
      case 'minimal-typo':
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.14, w * 0.72, h * 0.1), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.28, w * 0.48, h * 0.08), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.44, w * 0.22, h * 0.02), acc);
        canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.82, w * 0.34, h * 0.03), sub);
      case 'editorial-magazine':
        canvas.drawRect(Rect.fromLTWH(w * 0.1, h * 0.1, w * 0.8, h * 0.08), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.1, h * 0.22, w * 0.8, 1), acc);
        canvas.drawRect(
          Rect.fromLTWH(w * 0.1, h * 0.28, w * 0.8, h * 0.46),
          Paint()..color = palette.accent.withValues(alpha: 0.22),
        );
        canvas.drawRect(Rect.fromLTWH(w * 0.1, h * 0.82, w * 0.46, h * 0.04), sub);
      case 'classic-frame':
      default:
        canvas.drawRect(
          Rect.fromLTWH(w * 0.1, h * 0.08, w * 0.8, h * 0.84),
          Paint()
            ..color = palette.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        canvas.drawRect(
          Rect.fromLTWH(w * 0.14, h * 0.12, w * 0.72, h * 0.76),
          Paint()
            ..color = palette.accent.withValues(alpha: 0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        canvas.drawRect(Rect.fromLTWH(w * 0.44, h * 0.22, w * 0.12, h * 0.42), ink);
        canvas.drawRect(Rect.fromLTWH(w * 0.43, h * 0.72, w * 0.14, w * 0.14), acc);
    }
  }

  @override
  bool shouldRepaint(covariant _TemplateThumbPainter oldDelegate) =>
      oldDelegate.id != id || oldDelegate.palette.id != palette.id;
}
