import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/cover_models.dart';
import '../engine/cover_painter.dart';
import '../engine/cover_textures.dart';
import '../engine/native_bridge.dart';
import 'glass_kit.dart';
import 'interactive_book_frame.dart';

class CoverStudioPage extends StatefulWidget {
  const CoverStudioPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  State<CoverStudioPage> createState() => _CoverStudioPageState();
}

class _CoverStudioPageState extends State<CoverStudioPage> {
  final _rng = math.Random();
  CoverState _state = const CoverState();
  ui.Image? _photo;
  List<CoverFontOption> _customFonts = const [];
  List<SavedCoverPreset> _presets = const [];
  int _tab = 0;
  bool _exporting = false;
  bool _inspectorCollapsed = false;

  // Text controllers synced with CoverState
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subtitleCtrl;
  late final TextEditingController _authorCtrl;
  late final TextEditingController _seriesCtrl;
  late final TextEditingController _publisherCtrl;
  late final TextEditingController _sealCtrl;
  late final TextEditingController _bandCtrl;

  // Gesture state for direct photo pan & pinch on the live canvas
  double _gestureStartScale = 100;
  double _gestureStartX = 0;
  double _gestureStartY = 0;
  Offset _gestureFocal = Offset.zero;

  List<CoverFontOption> get _allFonts => [...kBuiltInFonts, ..._customFonts];

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: _state.title);
    _subtitleCtrl = TextEditingController(text: _state.subtitle);
    _authorCtrl = TextEditingController(text: _state.author);
    _seriesCtrl = TextEditingController(text: _state.series);
    _publisherCtrl = TextEditingController(text: _state.publisher);
    _sealCtrl = TextEditingController(text: _state.sealText);
    _bandCtrl = TextEditingController(text: _state.bandText);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final results = await Future.wait<Object?>([
      CoverTextureBank.warmAll(),
      CoverStudioBridge.loadSavedCustomFonts(),
      CoverStudioBridge.loadPresets(),
    ]);
    if (!mounted) return;
    setState(() {
      _customFonts = results[1] as List<CoverFontOption>;
      _presets = results[2] as List<SavedCoverPreset>;
      // Force repaint after procedural textures finish warming
      _state = _state.copyWith();
    });
  }

  @override
  void dispose() {
    _photo?.dispose();
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _authorCtrl.dispose();
    _seriesCtrl.dispose();
    _publisherCtrl.dispose();
    _sealCtrl.dispose();
    _bandCtrl.dispose();
    super.dispose();
  }

  void _update(CoverState next) {
    setState(() => _state = next);
    if (next.texture != 'none' && CoverTextureBank.peek(next.texture) == null) {
      CoverTextureBank.ensure(next.texture).then((_) {
        if (mounted) setState(() => _state = _state.copyWith());
      });
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    final p = StudioPalette.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 600;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          width: isWide ? math.min(420.0, screenWidth - 48.0) : null,
          margin: isWide ? null : const EdgeInsets.fromLTRB(18, 0, 18, 16),
          duration: const Duration(milliseconds: 2200),
          content: Text(
            msg,
            style: TextStyle(
              color: p.accentFg,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await CoverStudioBridge.pickImage();
      if (picked == null) return;
      final img = await CoverStudioBridge.decodeImageFile(picked.path);
      if (!mounted) {
        img.dispose();
        return;
      }
      final prev = _photo;
      setState(() {
        _photo = img;
        _state = _state.copyWith(
          imagePath: picked.path,
          imageName: picked.name,
          imgScale: 100,
          imgX: 0,
          imgY: 0,
        );
      });
      prev?.dispose();
      _toast('已载入配图：${picked.name}');
    } catch (e) {
      _toast('图片载入失败：$e');
    }
  }

  void _removePhoto() {
    final prev = _photo;
    setState(() {
      _photo = null;
      _state = _state.copyWith(
        imagePath: '',
        imageName: '',
        imgScale: 100,
        imgX: 0,
        imgY: 0,
      );
    });
    prev?.dispose();
  }

  Future<void> _importFont() async {
    try {
      final picked = await CoverStudioBridge.pickFont();
      if (picked == null) return;
      final opt = await CoverStudioBridge.registerCustomFont(picked);
      if (opt == null || !mounted) return;
      setState(() {
        _customFonts = [..._customFonts, opt];
        _state = _state.copyWith(titleFont: opt.id);
      });
      _toast('已导入字体：${opt.name}');
    } catch (e) {
      _toast('字体导入失败：$e');
    }
  }

  String _exportBaseName() {
    final clean = _state.title
        .replaceAll(RegExp(r'[\s/\\:*?"<>|]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return clean.isEmpty ? '墨页封面' : clean;
  }

  Future<void> _export({required String format, required bool share}) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final png = await exportCoverPngBytes(
        state: _state,
        fonts: _allFonts,
        photo: _photo,
      );
      final name = '${_exportBaseName()}_${_state.width}x${_state.height}';
      if (share) {
        await CoverStudioBridge.shareImage(
          pngBytes: png,
          name: name,
          format: format,
        );
      } else {
        final msg = await CoverStudioBridge.saveToGallery(
          pngBytes: png,
          name: name,
          format: format,
        );
        _toast(msg);
      }
    } catch (e) {
      _toast('导出失败：$e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _openRatioSheet() {
    showStudioSheet(
      context: context,
      title: '画布比例与导出分辨率',
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final p = StudioPalette.of(ctx);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '清晰度档位',
                  style: TextStyle(
                    color: p.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                StudioGlassSegments<String>(
                  value: _state.quality,
                  items: const [
                    ('standard', '标准出版'),
                    ('hd', '高清 2K'),
                    ('uhd', '超清 4K'),
                  ],
                  onChanged: (q) {
                    _update(_state.applyRatio(_state.ratioId, q));
                    setModal(() {});
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  '常用图书比例',
                  style: TextStyle(
                    color: p.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (_, constraints) {
                    final twoCol = constraints.maxWidth >= 420;
                    final tileWidth = twoCol
                        ? (constraints.maxWidth - 8) / 2
                        : constraints.maxWidth;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in kCoverRatios)
                          Builder(
                            builder: (_) {
                              final selected = r.id == _state.ratioId;
                              final (w, h) = r.sizeFor(_state.quality);
                              return SizedBox(
                                width: tileWidth,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    _update(
                                      _state.applyRatio(r.id, _state.quality),
                                    );
                                    setModal(() {});
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected ? p.accent : p.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: selected ? p.accent : p.outline,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            r.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: selected
                                                  ? p.accentFg
                                                  : p.ink,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '$w×$h',
                                          style: TextStyle(
                                            color: selected
                                                ? p.accentFg.withValues(
                                                    alpha: 0.8,
                                                  )
                                                : p.muted,
                                            fontSize: 11.5,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openExportSheet() {
    showStudioSheet(
      context: context,
      title: '导出高清封面',
      builder: (ctx) {
        final p = StudioPalette.of(ctx);
        Widget actionTile({
          required IconData icon,
          required String title,
          required String subtitle,
          required VoidCallback onTap,
          bool primary = false,
        }) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Navigator.of(ctx).pop();
                onTap();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: primary ? p.accent : p.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primary ? p.accent : p.outline),
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 20,
                      color: primary ? p.accentFg : p.ink,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: primary ? p.accentFg : p.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              color: primary
                                  ? p.accentFg.withValues(alpha: 0.78)
                                  : p.muted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: primary ? p.accentFg : p.muted,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '当前输出规格：${_state.ratioId} · ${_state.width} × ${_state.height} px，保存路径为系统相册 Pictures/墨页封面。',
              style: TextStyle(color: p.muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 14),
            actionTile(
              icon: Icons.photo_library_outlined,
              title: '保存无损 PNG 到相册',
              subtitle: '最佳文字锐度与印刷细节，适合导入文库 / EPUB',
              primary: true,
              onTap: () => _export(format: 'png', share: false),
            ),
            actionTile(
              icon: Icons.image_outlined,
              title: '保存高清 JPG 到相册',
              subtitle: '92% 质量体积更轻巧，适合社交分享与快速传输',
              onTap: () => _export(format: 'jpeg', share: false),
            ),
            actionTile(
              icon: Icons.ios_share_rounded,
              title: '通过系统分享发送封面',
              subtitle: '直接发送到文库、微信、网盘或其他应用',
              onTap: () => _export(format: 'png', share: true),
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveCurrentPreset() async {
    final tplName = kCoverTemplates
        .firstWhere(
          (t) => t.id == _state.template,
          orElse: () => kCoverTemplates.first,
        )
        .name;
    final ctrl = TextEditingController(
      text: '$tplName · ${DateTime.now().month}/${DateTime.now().day}',
    );
    final confirmed = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final p = StudioPalette.of(ctx);
        return AlertDialog(
          backgroundColor: p.raised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            '保存封面样式方案',
            style: TextStyle(
              color: p.ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            style: TextStyle(color: p.ink, fontSize: 14),
            decoration: InputDecoration(
              hintText: '输入方案名称',
              hintStyle: TextStyle(color: p.muted),
              filled: true,
              fillColor: p.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: p.outline),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('取消', style: TextStyle(color: p.muted)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.accentFg,
              ),
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (confirmed == null || confirmed.isEmpty) return;
    final next = [
      SavedCoverPreset(name: confirmed, style: _state.toStyleJson()),
      ..._presets,
    ];
    setState(() => _presets = next);
    await CoverStudioBridge.savePresets(next);
    _toast('已保存方案：$confirmed');
  }

  Future<void> _deletePreset(int index) async {
    final next = [..._presets]..removeAt(index);
    setState(() => _presets = next);
    await CoverStudioBridge.savePresets(next);
  }

  @override
  Widget build(BuildContext context) {
    final p = StudioPalette.of(context);
    final media = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: p.canvas,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (ctx, constraints) {
          final vp = _StudioViewport(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            padding: media.padding,
            viewInsets: media.viewInsets,
          );

          if (vp.useSplitLayout) {
            final inspectorW = vp.splitInspectorWidth;
            return Column(
              children: [
                Container(
                  padding: EdgeInsets.only(top: vp.padding.top),
                  decoration: BoxDecoration(
                    color: p.stage,
                    border: Border(
                      bottom: BorderSide(color: p.outline, width: 0.7),
                    ),
                  ),
                  child: _buildTopBar(p, vp),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: _buildStage(p, vp)),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        width: _inspectorCollapsed ? 0 : inspectorW,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            minWidth: inspectorW,
                            maxWidth: inspectorW,
                            child: Container(
                              width: inspectorW,
                              decoration: BoxDecoration(
                                color: p.canvas,
                                border: Border(
                                  left: BorderSide(
                                    color: p.outline,
                                    width: 0.8,
                                  ),
                                ),
                              ),
                              child: _buildInspector(p, vp),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              // Upper Liquid Glass Top Bar + Live Cover Stage
              Container(
                padding: EdgeInsets.only(top: vp.padding.top),
                decoration: BoxDecoration(
                  color: p.stage,
                  border: Border(
                    bottom: BorderSide(color: p.outline, width: 0.7),
                  ),
                ),
                child: Column(
                  children: [_buildTopBar(p, vp), _buildStage(p, vp)],
                ),
              ),
              // Lower 4-Tab Liquid Glass Inspector
              Expanded(
                child: Container(
                  color: p.canvas,
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: vp.isTabletPortrait ? 880 : double.infinity,
                    ),
                    child: _buildInspector(p, vp),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInspector(StudioPalette p, _StudioViewport vp) {
    final hPad = vp.isTabletPortrait ? 20.0 : 14.0;
    final leftPad = vp.useSplitLayout ? 14.0 : math.max(hPad, vp.padding.left);
    final rightPad = vp.useSplitLayout
        ? math.max(14.0, vp.padding.right + 10.0)
        : math.max(hPad, vp.padding.right);
    final bottomPad = math.max(vp.padding.bottom, vp.viewInsets.bottom) + 22.0;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(leftPad, 10, rightPad, 8),
          child: StudioGlassSegments<int>(
            value: _tab,
            height: vp.isTablet ? 40 : 38,
            items: const [
              (0, '版式配色'),
              (1, '文案字体'),
              (2, '图片光影'),
              (3, '装帧预设'),
            ],
            onChanged: (next) => setState(() => _tab = next),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: ListView(
              key: ValueKey(_tab),
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(leftPad, 4, rightPad, bottomPad),
              children: switch (_tab) {
                0 => _buildLayoutColorTab(p, vp),
                1 => _buildTextFontTab(p, vp),
                2 => _buildImageLightTab(p, vp),
                _ => _buildBindingPresetTab(p, vp),
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(StudioPalette p, _StudioViewport vp) {
    final isWideBar = vp.width >= 600;
    final showTextActions = vp.width >= 820;
    final baseHPad = vp.isTablet ? 20.0 : 14.0;
    final leftPad = math.max(baseHPad, vp.padding.left + 10.0);
    final rightPad = math.max(baseHPad, vp.padding.right + 10.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        leftPad,
        vp.useSplitLayout ? 8 : 8,
        rightPad,
        vp.useSplitLayout ? 8 : 6,
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/branding/app-icon.png',
              width: isWideBar ? 32 : 30,
              height: isWideBar ? 32 : 30,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 9),
          if (isWideBar) ...[
            Text(
              '墨页封面',
              style: TextStyle(
                color: p.ink,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(width: 10),
            StudioGlassPill(
              onTap: _openRatioSheet,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.aspect_ratio_rounded, size: 14),
                  const SizedBox(width: 5),
                  Text(
                    _state.ratioTag,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 15),
                ],
              ),
            ),
            const Spacer(),
          ] else
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '墨页封面',
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                  GestureDetector(
                    onTap: _openRatioSheet,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _state.ratioTag,
                          style: TextStyle(
                            color: p.muted,
                            fontSize: 11,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: p.muted,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (vp.useSplitLayout) ...[
            StudioGlassPill(
              onTap: () =>
                  setState(() => _inspectorCollapsed = !_inspectorCollapsed),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _inspectorCollapsed
                        ? Icons.view_sidebar_rounded
                        : Icons.fullscreen_rounded,
                    size: 16,
                  ),
                  if (showTextActions) ...[
                    const SizedBox(width: 5),
                    Text(
                      _inspectorCollapsed ? '展开面板' : '专注预览',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (showTextActions)
            StudioGlassPill(
              onTap: () {
                _update(_state.randomize(_rng));
                _toast('已生成一组新的版式与配色灵感');
              },
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 16),
                  SizedBox(width: 5),
                  Text('随机灵感', style: TextStyle(fontSize: 12)),
                ],
              ),
            )
          else
            StudioGlassIconButton(
              icon: Icons.auto_awesome_rounded,
              tooltip: '随机灵感',
              onTap: () {
                _update(_state.randomize(_rng));
                _toast('已生成一组新的版式与配色灵感');
              },
            ),
          const SizedBox(width: 7),
          StudioGlassIconButton(
            icon: widget.isDarkMode
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded,
            tooltip: widget.isDarkMode ? '切换日间模式' : '切换夜间模式',
            onTap: widget.onToggleTheme,
          ),
          const SizedBox(width: 7),
          StudioGlassPill(
            highlighted: true,
            onTap: _exporting ? null : _openExportSheet,
            padding: EdgeInsets.symmetric(
              horizontal: showTextActions ? 15 : 13,
              vertical: 9,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_exporting)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.accentFg,
                    ),
                  )
                else
                  const Icon(Icons.download_rounded, size: 16),
                const SizedBox(width: 5),
                Text(
                  _exporting ? '渲染中' : (showTextActions ? '导出封面' : '导出'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStage(StudioPalette p, _StudioViewport vp) {
    final aspect = _state.width / _state.height;
    final hasPhotoTransform =
        _photo != null &&
        (_state.imgScale != 100 || _state.imgX != 0 || _state.imgY != 0);
    final leftSafe = vp.padding.left;
    final rightSafe = vp.useSplitLayout && !_inspectorCollapsed
        ? 0.0
        : vp.padding.right;

    final canvasPadding = vp.useSplitLayout
        ? EdgeInsets.fromLTRB(
            leftSafe + (vp.isTablet ? 34 : 18),
            vp.isTablet ? 22 : 12,
            rightSafe + (vp.isTablet ? 34 : 18),
            10,
          )
        : EdgeInsets.fromLTRB(
            leftSafe + (vp.isTablet ? 36 : 26),
            vp.isTablet ? 14 : 10,
            rightSafe + (vp.isTablet ? 36 : 26),
            8,
          );

    final hudPadding = EdgeInsets.fromLTRB(
      math.max(vp.isTablet ? 20.0 : 14.0, leftSafe + 10.0),
      2,
      math.max(vp.isTablet ? 20.0 : 14.0, rightSafe + 10.0),
      vp.useSplitLayout ? math.max(vp.padding.bottom, 14.0) : 10.0,
    );

    final stageContent = Stack(
      alignment: Alignment.center,
      children: [
        // Subtle gallery radial glow behind book
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.06),
                radius: 0.78,
                colors: [
                  p.isDark
                      ? const Color(0xFF1A1C22)
                      : const Color(0xFFFFFFFF),
                  p.stage,
                ],
              ),
            ),
          ),
        ),
        Column(
          children: [
            // Live Book Canvas (never overlapped by bottom HUD pills)
            Expanded(
              child: Padding(
                padding: canvasPadding,
                child: LayoutBuilder(
                  builder: (ctx, box) {
                    var drawH = box.maxHeight;
                    var drawW = drawH * aspect;
                    if (drawW > box.maxWidth) {
                      drawW = box.maxWidth;
                      drawH = drawW / aspect;
                    }
                    return InteractiveBookStage(
                      bookWidth: drawW,
                      bookHeight: drawH,
                      mockup3d: _state.mockup3d,
                      isDark: p.isDark,
                      coverColor: _state.bg,
                      hasPhoto: _photo != null,
                      onPhotoScaleStart: _photo == null
                          ? null
                          : (d) {
                              _gestureStartScale = _state.imgScale;
                              _gestureStartX = _state.imgX;
                              _gestureStartY = _state.imgY;
                              _gestureFocal = d.localFocalPoint;
                            },
                      onPhotoScaleUpdate: _photo == null
                          ? null
                          : (d) {
                              final dx =
                                  (d.localFocalPoint.dx - _gestureFocal.dx) /
                                  math.max(1, drawW) *
                                  180;
                              final dy =
                                  (d.localFocalPoint.dy - _gestureFocal.dy) /
                                  math.max(1, drawH) *
                                  180;
                              final nextScale = (_gestureStartScale * d.scale)
                                  .clamp(60.0, 260.0);
                              _update(
                                _state.copyWith(
                                  imgScale: nextScale,
                                  imgX: (_gestureStartX + dx).clamp(
                                    -100.0,
                                    100.0,
                                  ),
                                  imgY: (_gestureStartY + dy).clamp(
                                    -100.0,
                                    100.0,
                                  ),
                                ),
                              );
                            },
                      child: CustomPaint(
                        size: Size(drawW, drawH),
                        painter: CoverStudioPainter(
                          state: _state,
                          fonts: _allFonts,
                          photo: _photo,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            // Dedicated Bottom Stage HUD
            Padding(
              padding: hudPadding,
              child: Row(
                children: [
                  StudioGlassPill(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _update(_state.copyWith(mockup3d: !_state.mockup3d));
                    },
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _state.mockup3d
                              ? Icons.menu_book_rounded
                              : Icons.crop_portrait_rounded,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _state.mockup3d ? '精装 3D' : '平面画布',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  if (vp.isTablet && _photo != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '单指拖拽构图 · 双指缩放',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.muted, fontSize: 11.5),
                      ),
                    ),
                  ] else if (_state.mockup3d && _photo == null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '滑动微调 3D 视角',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.muted, fontSize: 11),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  if (hasPhotoTransform) ...[
                    StudioGlassPill(
                      onTap: () => _update(
                        _state.copyWith(imgScale: 100, imgX: 0, imgY: 0),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.center_focus_strong_rounded, size: 14),
                          SizedBox(width: 4),
                          Text('归位', style: TextStyle(fontSize: 11.5)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  StudioGlassPill(
                    onTap: _pickPhoto,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _photo == null
                              ? Icons.add_photo_alternate_outlined
                              : Icons.swap_horiz_rounded,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _photo == null ? '加配图' : '换配图',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );

    if (vp.useSplitLayout) {
      return SizedBox.expand(child: stageContent);
    }
    return SizedBox(
      height: vp.portraitStageHeight,
      width: double.infinity,
      child: stageContent,
    );
  }

  Widget _buildAdaptiveSliderGrid(List<Widget> sliders) {
    return LayoutBuilder(
      builder: (_, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(children: sliders);
        }
        final rows = <Widget>[];
        for (var i = 0; i < sliders.length; i += 2) {
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: sliders[i]),
                const SizedBox(width: 16),
                Expanded(
                  child: i + 1 < sliders.length
                      ? sliders[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  // =========================================================================
  // Tab 1: 版式与配色
  // =========================================================================
  List<Widget> _buildLayoutColorTab(StudioPalette p, _StudioViewport vp) {
    Widget buildTemplateCard(CoverTemplate tpl, {double? width}) {
      final selected = tpl.id == _state.template;
      final defPal = kCoverPalettes.firstWhere(
        (pal) => pal.id == tpl.defaults.palette,
        orElse: () => kCoverPalettes.first,
      );
      return GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          _update(_state.applyTemplate(tpl));
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: width,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: selected ? p.accent : p.raised,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? p.accent : p.outline,
              width: selected ? 1.4 : 0.8,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox.expand(
                    child: TemplateMiniPreview(
                      template: tpl,
                      palette: defPal,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tpl.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? p.accentFg : p.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return [
      StudioSectionCard(
        title: '出版级版式模板（${kCoverTemplates.length} 款）',
        child: LayoutBuilder(
          builder: (_, constraints) {
            if (constraints.maxWidth >= 520) {
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: kCoverTemplates.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.72,
                ),
                itemBuilder: (_, i) => buildTemplateCard(kCoverTemplates[i]),
              );
            }
            return SizedBox(
              height: vp.isTablet ? 126 : 118,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: kCoverTemplates.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => buildTemplateCard(
                  kCoverTemplates[i],
                  width: vp.isTablet ? 86 : 82,
                ),
              ),
            );
          },
        ),
      ),
      StudioSectionCard(
        title: '大师色板（12 组出版配色）',
        child: LayoutBuilder(
          builder: (_, constraints) {
            final cols = constraints.maxWidth >= 540
                ? 4
                : (constraints.maxWidth >= 260 ? 3 : 2);
            final spacing = 8.0;
            final itemWidth =
                (constraints.maxWidth - (cols - 1) * spacing) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final pal in kCoverPalettes)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _update(_state.applyPalette(pal));
                    },
                    child: Container(
                      width: itemWidth,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p.raised,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _state.bg.toARGB32() == pal.bg.toARGB32() &&
                                  _state.accent.toARGB32() ==
                                      pal.accent.toARGB32()
                              ? p.ink
                              : p.outline,
                          width: _state.bg.toARGB32() == pal.bg.toARGB32() &&
                                  _state.accent.toARGB32() ==
                                      pal.accent.toARGB32()
                              ? 1.5
                              : 0.8,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _swatchDot(pal.bg, p),
                              const SizedBox(width: 4),
                              _swatchDot(pal.text, p),
                              const SizedBox(width: 4),
                              _swatchDot(pal.accent, p),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            pal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      StudioSectionCard(
        title: '背景模式与精细调色',
        child: Column(
          children: [
            StudioGlassSegments<String>(
              value: _state.bgMode,
              items: const [
                ('solid', '纯色'),
                ('gradient', '线性渐变'),
                ('radial', '径向光晕'),
              ],
              onChanged: (v) => _update(_state.copyWith(bgMode: v)),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (_, constraints) {
                final cols = constraints.maxWidth >= 500 ? 3 : 2;
                return GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 54,
                  ),
                  children: [
                    StudioColorCell(
                      label: '背景主色',
                      color: _state.bg,
                      onChanged: (c) => _update(_state.copyWith(bg: c)),
                    ),
                    StudioColorCell(
                      label: '渐变副色',
                      color: _state.bg2,
                      onChanged: (c) => _update(_state.copyWith(bg2: c)),
                    ),
                    StudioColorCell(
                      label: '主文字色',
                      color: _state.text,
                      allowTransparent: _state.textBgEnabled,
                      isTransparent:
                          _state.textBgEnabled && _state.textTransparent,
                      onTransparentChanged: (v) =>
                          _update(_state.copyWith(textTransparent: v)),
                      onChanged: (c) => _update(
                        _state.copyWith(text: c, textTransparent: false),
                      ),
                    ),
                    StudioColorCell(
                      label: '辅助字色',
                      color: _state.subtext,
                      onChanged: (c) => _update(_state.copyWith(subtext: c)),
                    ),
                    StudioColorCell(
                      label: '强调点缀',
                      color: _state.accent,
                      onChanged: (c) => _update(_state.copyWith(accent: c)),
                    ),
                    StudioColorCell(
                      label: '腰封色块',
                      color: _state.bandBg,
                      onChanged: (c) => _update(_state.copyWith(bandBg: c)),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            StudioSwitchRow(
              label: '显示模板点缀细线',
              subtitle: '关闭后去掉各版式内置的装饰分割线与细框',
              value: _state.accentLinesEnabled,
              onChanged: (v) =>
                  _update(_state.copyWith(accentLinesEnabled: v)),
            ),
          ],
        ),
      ),
      StudioSectionCard(
        title: '纸张与装帧纹理',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudioChipWrap<String>(
              value: _state.texture,
              items: const [
                ('none', '无纹理'),
                ('xuan', '宣纸纤维'),
                ('linen', '细布精装'),
                ('grain', '胶片颗粒'),
                ('grid', '建筑细格'),
                ('dots', '点阵画布'),
              ],
              onChanged: (v) => _update(_state.copyWith(texture: v)),
            ),
            if (_state.texture != 'none') ...[
              const SizedBox(height: 10),
              StudioSliderRow(
                label: '纹理质感强度',
                valueText: '${_state.textureAlpha.round()}%',
                value: _state.textureAlpha,
                min: 0,
                max: 100,
                onChanged: (v) => _update(_state.copyWith(textureAlpha: v)),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _swatchDot(Color c, StudioPalette p) => Container(
    width: 14,
    height: 14,
    decoration: BoxDecoration(
      color: c,
      shape: BoxShape.circle,
      border: Border.all(color: p.ink.withValues(alpha: 0.16), width: 0.8),
    ),
  );

  // =========================================================================
  // Tab 2: 文案与字体
  // =========================================================================
  List<Widget> _buildTextFontTab(StudioPalette p, _StudioViewport vp) {
    Widget field({
      required String label,
      required TextEditingController controller,
      required ValueChanged<String> onChanged,
      int maxLines = 1,
      String? hint,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          maxLines: maxLines,
          onChanged: onChanged,
          style: TextStyle(color: p.ink, fontSize: 13.5),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            labelStyle: TextStyle(color: p.muted, fontSize: 12),
            hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.6)),
            filled: true,
            fillColor: p.raised,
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
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: p.ink, width: 1.2),
            ),
          ),
        ),
      );
    }

    return [
      StudioSectionCard(
        title: '封面文案',
        child: LayoutBuilder(
          builder: (_, constraints) {
            final twoCol = constraints.maxWidth >= 520;
            return Column(
              children: [
                field(
                  label: '主书名（支持换行）',
                  controller: _titleCtrl,
                  maxLines: 2,
                  onChanged: (v) => _update(_state.copyWith(title: v)),
                ),
                if (twoCol)
                  Row(
                    children: [
                      Expanded(
                        child: field(
                          label: '副标题',
                          controller: _subtitleCtrl,
                          onChanged: (v) =>
                              _update(_state.copyWith(subtitle: v)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: field(
                          label: '出版社 / 落款',
                          controller: _publisherCtrl,
                          onChanged: (v) =>
                              _update(_state.copyWith(publisher: v)),
                        ),
                      ),
                    ],
                  )
                else
                  field(
                    label: '副标题',
                    controller: _subtitleCtrl,
                    onChanged: (v) => _update(_state.copyWith(subtitle: v)),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: field(
                        label: '作者',
                        controller: _authorCtrl,
                        onChanged: (v) => _update(_state.copyWith(author: v)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: field(
                        label: '丛书 / 卷标',
                        controller: _seriesCtrl,
                        onChanged: (v) => _update(_state.copyWith(series: v)),
                      ),
                    ),
                  ],
                ),
                if (!twoCol)
                  field(
                    label: '出版社 / 落款',
                    controller: _publisherCtrl,
                    onChanged: (v) => _update(_state.copyWith(publisher: v)),
                  ),
              ],
            );
          },
        ),
      ),
      StudioSectionCard(
        title: '字体选择与本机导入',
        trailing: StudioGlassPill(
          onTap: _importFont,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 14),
              SizedBox(width: 3),
              Text('导入字体', style: TextStyle(fontSize: 11.5)),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '主标题字体',
              style: TextStyle(color: p.muted, fontSize: 11.5),
            ),
            const SizedBox(height: 6),
            StudioChipWrap<String>(
              value: _state.titleFont,
              items: [
                for (final f in _allFonts) (f.id, f.name.split(' · ').first),
              ],
              onChanged: (v) => _update(_state.copyWith(titleFont: v)),
            ),
            const SizedBox(height: 12),
            Text(
              '辅助信息字体',
              style: TextStyle(color: p.muted, fontSize: 11.5),
            ),
            const SizedBox(height: 6),
            StudioChipWrap<String>(
              value: _state.subFont,
              items: [
                for (final f in _allFonts) (f.id, f.name.split(' · ').first),
              ],
              onChanged: (v) => _update(_state.copyWith(subFont: v)),
            ),
          ],
        ),
      ),
      StudioSectionCard(
        title: '排版方向、对齐与特效',
        trailing: StudioGlassPill(
          onTap: () {
            _update(
              _state.copyWith(
                align: 'center',
                vAlign: 'center',
                offsetX: 0,
                offsetY: 0,
              ),
            );
            _toast('书名已水平与垂直居中');
          },
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.center_focus_strong_rounded, size: 14),
              SizedBox(width: 4),
              Text('一键居中', style: TextStyle(fontSize: 11.5)),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('排列方向', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioGlassSegments<String>(
              value: _state.direction,
              items: const [
                ('auto', '模板默认'),
                ('horizontal', '横排'),
                ('vertical', '竖排'),
              ],
              onChanged: (v) => _update(_state.copyWith(direction: v)),
            ),
            const SizedBox(height: 12),
            Text('水平对齐', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioGlassSegments<String>(
              value: _state.align,
              items: const [
                ('auto', '默认'),
                ('left', '左对齐'),
                ('center', '居中'),
                ('right', '右对齐'),
              ],
              onChanged: (v) => _update(_state.copyWith(align: v)),
            ),
            const SizedBox(height: 12),
            Text('纵向位置', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioGlassSegments<String>(
              value: _state.vAlign,
              items: const [
                ('auto', '默认'),
                ('top', '偏上'),
                ('center', '居中'),
                ('bottom', '偏下'),
              ],
              onChanged: (v) => _update(_state.copyWith(vAlign: v)),
            ),
            const SizedBox(height: 12),
            Text('标题字重', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioChipWrap<int>(
              value: _state.titleWeight,
              items: const [
                (300, '纤细 300'),
                (400, '常规 400'),
                (600, '半粗 600'),
                (700, '粗体 700'),
                (900, '特粗 900'),
              ],
              onChanged: (v) => _update(_state.copyWith(titleWeight: v)),
            ),
            const SizedBox(height: 12),
            Text('文字工艺特效', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioChipWrap<String>(
              value: _state.textEffect,
              items: const [
                ('none', '纯印'),
                ('shadow', '柔和浮影'),
                ('outline', '精致描边'),
                ('gold', '烫金质感'),
              ],
              onChanged: (v) => _update(_state.copyWith(textEffect: v)),
            ),
          ],
        ),
      ),
      StudioSectionCard(
        title: '文字背景与透明镂空',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudioSwitchRow(
              label: '启用标题文字背景',
              subtitle: '为主书名增加可调底色、圆角与透明度的铭牌底块',
              value: _state.textBgEnabled,
              onChanged: (v) => _update(
                _state.copyWith(
                  textBgEnabled: v,
                  textTransparent: v ? _state.textTransparent : false,
                ),
              ),
            ),
            if (_state.textBgEnabled) ...[
              const SizedBox(height: 10),
              StudioSwitchRow(
                label: '字体透明镂空',
                subtitle: '开启后主书名变为透明镂空，直接透出封面底图或纸纹',
                value: _state.textTransparent,
                onChanged: (v) =>
                    _update(_state.copyWith(textTransparent: v)),
              ),
              const SizedBox(height: 10),
              StudioColorCell(
                label: '文字背景色',
                color: _state.textBgColor,
                onChanged: (c) => _update(_state.copyWith(textBgColor: c)),
              ),
              const SizedBox(height: 10),
              _buildAdaptiveSliderGrid([
                StudioSliderRow(
                  label: '背景不透明度',
                  valueText: '${_state.textBgOpacity.round()}%',
                  value: _state.textBgOpacity,
                  min: 10,
                  max: 100,
                  onChanged: (v) =>
                      _update(_state.copyWith(textBgOpacity: v)),
                ),
                StudioSliderRow(
                  label: '背景内边距',
                  valueText: '${_state.textBgPadding.round()} px',
                  value: _state.textBgPadding,
                  min: 8,
                  max: 64,
                  onChanged: (v) =>
                      _update(_state.copyWith(textBgPadding: v)),
                ),
                StudioSliderRow(
                  label: '背景圆角',
                  valueText: '${_state.textBgRadius.round()} px',
                  value: _state.textBgRadius,
                  min: 0,
                  max: 64,
                  onChanged: (v) =>
                      _update(_state.copyWith(textBgRadius: v)),
                ),
              ]),
            ],
          ],
        ),
      ),
      StudioSectionCard(
        title: '字号与版面微调',
        trailing: TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => _update(
            _state.copyWith(
              titleSize: 112,
              subSize: 30,
              letterSpacing: 10,
              lineHeight: 1.28,
              offsetX: 0,
              offsetY: 0,
            ),
          ),
          child: Text('重置', style: TextStyle(color: p.muted, fontSize: 12)),
        ),
        child: _buildAdaptiveSliderGrid([
          StudioSliderRow(
            label: '主标题字号',
            valueText: '${_state.titleSize.round()} px',
            value: _state.titleSize,
            min: 44,
            max: 240,
            onChanged: (v) => _update(_state.copyWith(titleSize: v)),
          ),
          StudioSliderRow(
            label: '副标题字号',
            valueText: '${_state.subSize.round()} px',
            value: _state.subSize,
            min: 16,
            max: 72,
            onChanged: (v) => _update(_state.copyWith(subSize: v)),
          ),
          StudioSliderRow(
            label: '字符间距',
            valueText: '${_state.letterSpacing.round()} px',
            value: _state.letterSpacing,
            min: -8,
            max: 60,
            onChanged: (v) => _update(_state.copyWith(letterSpacing: v)),
          ),
          StudioSliderRow(
            label: '行高比例',
            valueText: _state.lineHeight.toStringAsFixed(2),
            value: _state.lineHeight,
            min: 0.9,
            max: 2.0,
            onChanged: (v) => _update(_state.copyWith(lineHeight: v)),
          ),
          StudioSliderRow(
            label: '标题水平偏移',
            valueText: '${_state.offsetX.round()}%',
            value: _state.offsetX,
            min: -45,
            max: 45,
            onChanged: (v) => _update(_state.copyWith(offsetX: v)),
          ),
          StudioSliderRow(
            label: '标题垂直偏移',
            valueText: '${_state.offsetY.round()}%',
            value: _state.offsetY,
            min: -45,
            max: 45,
            onChanged: (v) => _update(_state.copyWith(offsetY: v)),
          ),
        ]),
      ),
    ];
  }

  // =========================================================================
  // Tab 3: 图片与光影
  // =========================================================================
  List<Widget> _buildImageLightTab(StudioPalette p, _StudioViewport vp) {
    return [
      StudioSectionCard(
        title: '背景配图',
        trailing: _photo == null
            ? null
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  _state.imageName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.muted, fontSize: 11.5),
                ),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.accentFg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    onPressed: _pickPhoto,
                    icon: const Icon(Icons.photo_outlined, size: 18),
                    label: Text(_photo == null ? '从相册选择配图' : '更换配图'),
                  ),
                ),
                if (_photo != null) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.ink,
                      side: BorderSide(color: p.outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                    ),
                    onPressed: _removePhoto,
                    child: const Text('移除'),
                  ),
                ],
              ],
            ),
            if (_photo != null) ...[
              const SizedBox(height: 8),
              Text(
                vp.useSplitLayout
                    ? '提示：可直接在左侧封面预览上单指拖拽构图、双指缩放配图。'
                    : '提示：可直接在上方封面预览上单指拖拽构图、双指缩放配图。',
                style: TextStyle(color: p.muted, fontSize: 11.5),
              ),
            ],
          ],
        ),
      ),
      StudioSectionCard(
        title: '画框裁切与构图',
        trailing: TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => _update(
            _state.copyWith(imgScale: 100, imgX: 0, imgY: 0, imgRadius: 12),
          ),
          child: Text('重置构图', style: TextStyle(color: p.muted, fontSize: 12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudioChipWrap<String>(
              value: _state.imageFit,
              items: const [
                ('auto', '模板自动'),
                ('full', '全幅铺满'),
                ('card', '居中方框'),
                ('arch', '诗意拱门'),
                ('circle', '圆形画窗'),
                ('top', '上半幅'),
                ('bottom', '下半幅'),
              ],
              onChanged: (v) => _update(_state.copyWith(imageFit: v)),
            ),
            const SizedBox(height: 12),
            _buildAdaptiveSliderGrid([
              StudioSliderRow(
                label: '图片缩放',
                valueText: '${_state.imgScale.round()}%',
                value: _state.imgScale,
                min: 60,
                max: 260,
                onChanged: (v) => _update(_state.copyWith(imgScale: v)),
              ),
              StudioSliderRow(
                label: '画框圆角',
                valueText: '${_state.imgRadius.round()} px',
                value: _state.imgRadius,
                min: 0,
                max: 140,
                onChanged: (v) => _update(_state.copyWith(imgRadius: v)),
              ),
              StudioSliderRow(
                label: '水平平移',
                valueText: '${_state.imgX.round()}%',
                value: _state.imgX,
                min: -100,
                max: 100,
                onChanged: (v) => _update(_state.copyWith(imgX: v)),
              ),
              StudioSliderRow(
                label: '垂直平移',
                valueText: '${_state.imgY.round()}%',
                value: _state.imgY,
                min: -100,
                max: 100,
                onChanged: (v) => _update(_state.copyWith(imgY: v)),
              ),
            ]),
          ],
        ),
      ),
      StudioSectionCard(
        title: '暗角压字遮罩与电影滤镜',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('渐变遮罩方向', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioChipWrap<String>(
              value: _state.overlayDir,
              items: const [
                ('auto', '默认'),
                ('none', '无遮罩'),
                ('bottom', '底部渐暗'),
                ('top', '顶部渐暗'),
                ('left', '左侧渐暗'),
                ('uniform', '全局压暗'),
                ('vignette', '电影暗角'),
              ],
              onChanged: (v) => _update(_state.copyWith(overlayDir: v)),
            ),
            const SizedBox(height: 10),
            StudioSliderRow(
              label: '遮罩强度',
              valueText: '${_state.overlayOpacity.round()}%',
              value: _state.overlayOpacity,
              min: 0,
              max: 90,
              onChanged: (v) => _update(_state.copyWith(overlayOpacity: v)),
            ),
            const SizedBox(height: 8),
            Text('色彩滤镜', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioChipWrap<String>(
              value: _state.imgFilter,
              items: const [
                ('none', '原色'),
                ('bw', '黑白胶片'),
                ('vintage', '复古暖调'),
                ('airy', '清透空气感'),
                ('vivid', '高反差电影'),
              ],
              onChanged: (v) => _update(_state.copyWith(imgFilter: v)),
            ),
            const SizedBox(height: 10),
            StudioSliderRow(
              label: '背景柔焦虚化',
              valueText: '${_state.imgBlur.round()} px',
              value: _state.imgBlur,
              min: 0,
              max: 24,
              onChanged: (v) => _update(_state.copyWith(imgBlur: v)),
            ),
          ],
        ),
      ),
    ];
  }

  // =========================================================================
  // Tab 4: 装帧与预设
  // =========================================================================
  List<Widget> _buildBindingPresetTab(StudioPalette p, _StudioViewport vp) {
    return [
      StudioSectionCard(
        title: '东方朱文印章',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudioSwitchRow(
              label: '启用印章落款',
              subtitle: '支持 1～4 字朱文/白文/圆印自动排印',
              value: _state.sealEnabled,
              onChanged: (v) => _update(_state.copyWith(sealEnabled: v)),
            ),
            if (_state.sealEnabled) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _sealCtrl,
                      maxLength: 4,
                      onChanged: (v) => _update(_state.copyWith(sealText: v)),
                      style: TextStyle(color: p.ink, fontSize: 13.5),
                      decoration: InputDecoration(
                        labelText: '印章文字（1-4字）',
                        counterText: '',
                        labelStyle: TextStyle(color: p.muted, fontSize: 12),
                        filled: true,
                        fillColor: p.raised,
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
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 130,
                    child: StudioColorCell(
                      label: '印泥色',
                      color: _state.sealColor,
                      onChanged: (c) => _update(_state.copyWith(sealColor: c)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              StudioGlassSegments<String>(
                value: _state.sealStyle,
                items: const [
                  ('solid', '白文方印'),
                  ('outline', '朱文细框'),
                  ('circle', '圆形朱印'),
                ],
                onChanged: (v) => _update(_state.copyWith(sealStyle: v)),
              ),
              const SizedBox(height: 10),
              StudioChipWrap<String>(
                value: _state.sealPos,
                items: const [
                  ('auto', '自动位置'),
                  ('tl', '左上角'),
                  ('tr', '右上角'),
                  ('bl', '左下角'),
                  ('br', '右下角'),
                ],
                onChanged: (v) => _update(_state.copyWith(sealPos: v)),
              ),
            ],
          ],
        ),
      ),
      StudioSectionCard(
        title: '装帧边框与几何图形装饰',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudioSwitchRow(
              label: '模板点缀细线',
              subtitle: '显示或去掉各版式内置的点缀分割线与细框',
              value: _state.accentLinesEnabled,
              onChanged: (v) =>
                  _update(_state.copyWith(accentLinesEnabled: v)),
            ),
            const SizedBox(height: 12),
            Text('封面外框装帧', style: TextStyle(color: p.muted, fontSize: 11.5)),
            const SizedBox(height: 6),
            StudioChipWrap<String>(
              value: _state.frame,
              items: const [
                ('none', '无边框'),
                ('thin', '极细线框'),
                ('double', '经典双框'),
                ('brackets', '四角画框'),
                ('topbar', '顶部出版线'),
                ('spine', '精装书脊线'),
              ],
              onChanged: (v) => _update(_state.copyWith(frame: v)),
            ),
            const SizedBox(height: 12),
            Text(
              '无图背景几何装饰',
              style: TextStyle(color: p.muted, fontSize: 11.5),
            ),
            const SizedBox(height: 6),
            StudioChipWrap<String>(
              value: _state.motif,
              items: const [
                ('none', '无装饰'),
                ('mountain', '水墨远山'),
                ('watermark', '巨字水印'),
                ('rings', '同心圆环'),
                ('sun', '浮世朝日'),
                ('orbits', '星体轨道'),
                ('blocks', '色块构成'),
              ],
              onChanged: (v) => _update(_state.copyWith(motif: v)),
            ),
          ],
        ),
      ),
      StudioSectionCard(
        title: '图书腰封（Obi 纸带）',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StudioSwitchRow(
              label: '启用腰封层',
              subtitle: '模拟实体精装书的纸带或半透明硫酸纸腰封',
              value: _state.bandEnabled,
              onChanged: (v) => _update(_state.copyWith(bandEnabled: v)),
            ),
            if (_state.bandEnabled) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _bandCtrl,
                onChanged: (v) => _update(_state.copyWith(bandText: v)),
                style: TextStyle(color: p.ink, fontSize: 13.5),
                decoration: InputDecoration(
                  labelText: '腰封宣传文案',
                  labelStyle: TextStyle(color: p.muted, fontSize: 12),
                  filled: true,
                  fillColor: p.raised,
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
              ),
              const SizedBox(height: 10),
              StudioGlassSegments<String>(
                value: _state.bandStyle,
                items: const [
                  ('solid', '实体纸带'),
                  ('vellum', '半透明硫酸纸'),
                ],
                onChanged: (v) => _update(_state.copyWith(bandStyle: v)),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: StudioColorCell(
                      label: '腰封底色',
                      color: _state.bandBg,
                      onChanged: (c) => _update(_state.copyWith(bandBg: c)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StudioColorCell(
                      label: '腰封字色',
                      color: _state.bandTextColor,
                      onChanged: (c) =>
                          _update(_state.copyWith(bandTextColor: c)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildAdaptiveSliderGrid([
                StudioSliderRow(
                  label: '腰封纵向位置',
                  valueText: '${_state.bandY.round()}%',
                  value: _state.bandY,
                  min: 18,
                  max: 86,
                  onChanged: (v) => _update(_state.copyWith(bandY: v)),
                ),
                StudioSliderRow(
                  label: '腰封高度',
                  valueText: '${_state.bandHeight.round()}%',
                  value: _state.bandHeight,
                  min: 8,
                  max: 34,
                  onChanged: (v) => _update(_state.copyWith(bandHeight: v)),
                ),
              ]),
            ],
          ],
        ),
      ),
      StudioSectionCard(
        title: '我的封面方案',
        trailing: StudioGlassPill(
          onTap: _saveCurrentPreset,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_add_outlined, size: 14),
              SizedBox(width: 4),
              Text('保存当前样式', style: TextStyle(fontSize: 11.5)),
            ],
          ),
        ),
        child: _presets.isEmpty
            ? Text(
                '暂无保存的封面样式。调好版式、色彩与装帧后可一键保存，方便为同一系列书稿批量套用。',
                style: TextStyle(color: p.muted, fontSize: 12, height: 1.45),
              )
            : Column(
                children: [
                  for (var i = 0; i < _presets.length; i++)
                    Container(
                      margin: EdgeInsets.only(
                        bottom: i == _presets.length - 1 ? 0 : 8,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: p.raised,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.outline),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _presets[i].name,
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              _update(_state.mergeStyleJson(_presets[i].style));
                              _toast('已套用方案：${_presets[i].name}');
                            },
                            child: Text(
                              '套用',
                              style: TextStyle(
                                color: p.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: p.muted,
                            ),
                            onPressed: () => _deletePreset(i),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    ];
  }
}

/// Responsive viewport metrics tuned for compact 3:2 tablets (such as
/// OPPO Pad Mini 8.8" 2520×1680), standard tablets, landscape phones, and
/// portrait phones / multi-window sizes.
class _StudioViewport {
  const _StudioViewport({
    required this.width,
    required this.height,
    required this.padding,
    required this.viewInsets,
  });

  final double width;
  final double height;
  final EdgeInsets padding;
  final EdgeInsets viewInsets;

  double get shortestSide => math.min(width, height);
  bool get isLandscape => width > height;
  bool get isTablet => shortestSide >= 580;

  bool get useSplitLayout =>
      (width >= 760 && width > height * 1.05) ||
      (width >= 660 && height < 520 && isLandscape);

  bool get isTabletPortrait => isTablet && !useSplitLayout;

  double get splitInspectorWidth {
    if (isTablet) {
      return (width * 0.42).clamp(396.0, 470.0);
    }
    return (width * 0.47).clamp(316.0, 410.0);
  }

  double get portraitStageHeight {
    if (isTabletPortrait) {
      return (height * 0.43).clamp(360.0, 500.0);
    }
    return (height * 0.37).clamp(240.0, 350.0);
  }
}
