import 'dart:math' as math;
import 'package:flutter/material.dart';

class CoverAspectRatio {
  const CoverAspectRatio({
    required this.id,
    required this.label,
    required this.standard,
    required this.hd,
    required this.uhd,
  });

  final String id;
  final String label;
  final (int, int) standard;
  final (int, int) hd;
  final (int, int) uhd;

  (int, int) sizeFor(String quality) => switch (quality) {
    'hd' => hd,
    'uhd' => uhd,
    _ => standard,
  };
}

class CoverFontOption {
  const CoverFontOption({
    required this.id,
    required this.name,
    required this.family,
    this.fallback = const [],
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String family;
  final List<String> fallback;
  final bool isCustom;
}

class CoverPalette {
  const CoverPalette({
    required this.id,
    required this.name,
    required this.bg,
    required this.bg2,
    required this.accent,
    required this.text,
    required this.subtext,
    required this.bandBg,
    required this.bandText,
  });

  final String id;
  final String name;
  final Color bg;
  final Color bg2;
  final Color accent;
  final Color text;
  final Color subtext;
  final Color bandBg;
  final Color bandText;
}

class CoverTemplateDefaults {
  const CoverTemplateDefaults({
    required this.palette,
    required this.titleFont,
    required this.subFont,
    required this.direction,
    required this.texture,
    required this.sealEnabled,
    required this.frame,
    required this.bandEnabled,
    required this.motif,
    required this.overlayDir,
  });

  final String palette;
  final String titleFont;
  final String subFont;
  final String direction;
  final String texture;
  final bool sealEnabled;
  final String frame;
  final bool bandEnabled;
  final String motif;
  final String overlayDir;
}

class CoverTemplate {
  const CoverTemplate({
    required this.id,
    required this.name,
    required this.desc,
    required this.defaults,
  });

  final String id;
  final String name;
  final String desc;
  final CoverTemplateDefaults defaults;
}

const kCoverRatios = <CoverAspectRatio>[
  CoverAspectRatio(
    id: '2:3',
    label: '2:3 标准 EPUB',
    standard: (1200, 1800),
    hd: (1600, 2400),
    uhd: (2000, 3000),
  ),
  CoverAspectRatio(
    id: '30:41',
    label: '30:41 文库精装',
    standard: (1200, 1640),
    hd: (1500, 2050),
    uhd: (1800, 2460),
  ),
  CoverAspectRatio(
    id: '5:8',
    label: '5:8 Kindle / 豆瓣',
    standard: (1200, 1920),
    hd: (1600, 2560),
    uhd: (2000, 3200),
  ),
  CoverAspectRatio(
    id: '3:4',
    label: '3:4 精装画册',
    standard: (1200, 1600),
    hd: (1500, 2000),
    uhd: (1800, 2400),
  ),
  CoverAspectRatio(
    id: '7:10',
    label: '7:10 16开出版',
    standard: (1260, 1800),
    hd: (1680, 2400),
    uhd: (2100, 3000),
  ),
  CoverAspectRatio(
    id: '9:16',
    label: '9:16 手机竖屏',
    standard: (1080, 1920),
    hd: (1440, 2560),
    uhd: (1800, 3200),
  ),
  CoverAspectRatio(
    id: '1:1',
    label: '1:1 方形诗集',
    standard: (1200, 1200),
    hd: (1600, 1600),
    uhd: (2000, 2000),
  ),
  CoverAspectRatio(
    id: '4:3',
    label: '4:3 横版绘本',
    standard: (1600, 1200),
    hd: (2000, 1500),
    uhd: (2400, 1800),
  ),
];

const kBuiltInFonts = <CoverFontOption>[
  CoverFontOption(
    id: 'songti',
    name: '思源雅宋 · 现代出版衬线',
    family: 'CoverSerifSC',
    fallback: ['Noto Serif CJK SC', 'Songti SC', 'STSong', 'serif'],
  ),
  CoverFontOption(
    id: 'serif_display',
    name: '典藏粗宋 · 精装大标题',
    family: 'ReadingSerifDisplay',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC', 'serif'],
  ),
  CoverFontOption(
    id: 'reading_sans',
    name: '文库黑体 · 瑞士现代无衬线',
    family: 'ReadingDisplay',
    fallback: ['Noto Sans CJK SC', 'PingFang SC', 'sans-serif'],
  ),
  CoverFontOption(
    id: 'xuanzong',
    name: '玄宗体 · 古典书法标题',
    family: 'XuanZongTi',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC', 'serif'],
  ),
  CoverFontOption(
    id: 'eva_mingti',
    name: 'EVA明体简体 · 锐利极粗明朝',
    family: 'EVAMingTiSC',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC', 'serif'],
  ),
  CoverFontOption(
    id: 'yunfeng_hanchan',
    name: '云峰寒蝉体 · 飘逸行楷手书',
    family: 'YunFengHanChan',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC', 'serif'],
  ),
  CoverFontOption(
    id: 'bailu_tongtong',
    name: '白路彤彤手写体 · 温润手写随笔',
    family: 'BaiLuTongTong',
    fallback: ['CoverSerifSC', 'Noto Sans CJK SC', 'sans-serif'],
  ),
  CoverFontOption(
    id: 'xiangcui_jixue',
    name: '香萃积雪宋 · 清雅文学宋体',
    family: 'XiangCuiJiXueSong',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC', 'serif'],
  ),
  CoverFontOption(
    id: 'genryumin_el',
    name: '源流明体细 · 纤雅极细明朝',
    family: 'GenRyuMinTWEL',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC', 'serif'],
  ),
  CoverFontOption(
    id: 'genryumin_b',
    name: '源流明体粗 · 厚重典藏明朝',
    family: 'GenRyuMinTWB',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC', 'serif'],
  ),
  CoverFontOption(
    id: 'system_sans',
    name: '极简黑 · 系统无衬线',
    family: 'sans-serif',
    fallback: ['Noto Sans CJK SC', 'PingFang SC'],
  ),
  CoverFontOption(
    id: 'system_serif',
    name: '典藏衬线 · 系统衬线',
    family: 'serif',
    fallback: ['CoverSerifSC', 'Noto Serif CJK SC'],
  ),
  CoverFontOption(
    id: 'mono',
    name: '先锋等宽 · 独立出版',
    family: 'monospace',
    fallback: ['ReadingDisplay', 'Noto Sans CJK SC'],
  ),
];

const kCoverPalettes = <CoverPalette>[
  CoverPalette(
    id: 'xuan',
    name: '宣纸墨韵',
    bg: Color(0xFFF4EFE4),
    bg2: Color(0xFFE7DEC8),
    accent: Color(0xFFB43326),
    text: Color(0xFF1F1D1A),
    subtext: Color(0xFF6A6256),
    bandBg: Color(0xFF1F1D1A),
    bandText: Color(0xFFF4EFE4),
  ),
  CoverPalette(
    id: 'swiss',
    name: '素雪清简',
    bg: Color(0xFFFAFBFD),
    bg2: Color(0xFFEAEFF6),
    accent: Color(0xFF2463EB),
    text: Color(0xFF181A1F),
    subtext: Color(0xFF5D6472),
    bandBg: Color(0xFF181A1F),
    bandText: Color(0xFFFAFBFD),
  ),
  CoverPalette(
    id: 'penguin',
    name: '企鹅橘白',
    bg: Color(0xFFE66828),
    bg2: Color(0xFFC94E14),
    accent: Color(0xFF1B1917),
    text: Color(0xFF1B1917),
    subtext: Color(0xFF58524C),
    bandBg: Color(0xFFFAF6EE),
    bandText: Color(0xFF1B1917),
  ),
  CoverPalette(
    id: 'obsidian',
    name: '松烟鎏金',
    bg: Color(0xFF15171B),
    bg2: Color(0xFF232730),
    accent: Color(0xFFC8A461),
    text: Color(0xFFF4EFE6),
    subtext: Color(0xFFA59E92),
    bandBg: Color(0xFFC8A461),
    bandText: Color(0xFF15171B),
  ),
  CoverPalette(
    id: 'indigo',
    name: '青黛深海',
    bg: Color(0xFF162838),
    bg2: Color(0xFF0D1924),
    accent: Color(0xFFD96B52),
    text: Color(0xFFF2F5F8),
    subtext: Color(0xFF9AB0C4),
    bandBg: Color(0xFFF2F5F8),
    bandText: Color(0xFF162838),
  ),
  CoverPalette(
    id: 'celadon',
    name: '竹青茶白',
    bg: Color(0xFFE5ECE5),
    bg2: Color(0xFFCFDCD0),
    accent: Color(0xFFB45A3C),
    text: Color(0xFF1B2E24),
    subtext: Color(0xFF536A5D),
    bandBg: Color(0xFF1B2E24),
    bandText: Color(0xFFE5ECE5),
  ),
  CoverPalette(
    id: 'burgundy',
    name: '绛红典藏',
    bg: Color(0xFF571D24),
    bg2: Color(0xFF371016),
    accent: Color(0xFFDFBD7E),
    text: Color(0xFFFAF2E4),
    subtext: Color(0xFFD3B6AE),
    bandBg: Color(0xFFFAF2E4),
    bandText: Color(0xFF571D24),
  ),
  CoverPalette(
    id: 'plum',
    name: '烟紫暮色',
    bg: Color(0xFF251E30),
    bg2: Color(0xFF15111D),
    accent: Color(0xFFDA969E),
    text: Color(0xFFF5EFFA),
    subtext: Color(0xFFABA0B8),
    bandBg: Color(0xFFF5EFFA),
    bandText: Color(0xFF251E30),
  ),
  CoverPalette(
    id: 'terracotta',
    name: '陶土大地',
    bg: Color(0xFFC66647),
    bg2: Color(0xFF9E472D),
    accent: Color(0xFFFBF5EC),
    text: Color(0xFFFBF5EC),
    subtext: Color(0xFFF2D8CB),
    bandBg: Color(0xFFFBF5EC),
    bandText: Color(0xFF2C1E18),
  ),
  CoverPalette(
    id: 'nordic',
    name: '雾蓝诗集',
    bg: Color(0xFFDAE4EC),
    bg2: Color(0xFFC3D3E0),
    accent: Color(0xFFC07A2B),
    text: Color(0xFF1B2733),
    subtext: Color(0xFF55687A),
    bandBg: Color(0xFF1B2733),
    bandText: Color(0xFFF2F6FA),
  ),
  CoverPalette(
    id: 'forest',
    name: '墨绿精装',
    bg: Color(0xFF183027),
    bg2: Color(0xFF0F201A),
    accent: Color(0xFFC9A45A),
    text: Color(0xFFF2ECE0),
    subtext: Color(0xFF9AB0A4),
    bandBg: Color(0xFFF2ECE0),
    bandText: Color(0xFF183027),
  ),
  CoverPalette(
    id: 'carbon',
    name: '极黑先锋',
    bg: Color(0xFF0E0F12),
    bg2: Color(0xFF1B1D24),
    accent: Color(0xFFE53935),
    text: Color(0xFFFFFFFF),
    subtext: Color(0xFF9DA2AF),
    bandBg: Color(0xFFE53935),
    bandText: Color(0xFFFFFFFF),
  ),
];

const kCoverTemplates = <CoverTemplate>[
  CoverTemplate(
    id: 'oriental-vertical',
    name: '墨韵竖排',
    desc: '东方留白 · 竖排印章',
    defaults: CoverTemplateDefaults(
      palette: 'xuan',
      titleFont: 'songti',
      subFont: 'songti',
      direction: 'vertical',
      texture: 'xuan',
      sealEnabled: true,
      frame: 'none',
      bandEnabled: false,
      motif: 'mountain',
      overlayDir: 'left',
    ),
  ),
  CoverTemplate(
    id: 'swiss-marber',
    name: '瑞士企鹅',
    desc: 'Marber 三分格 · 经典',
    defaults: CoverTemplateDefaults(
      palette: 'penguin',
      titleFont: 'reading_sans',
      subFont: 'reading_sans',
      direction: 'horizontal',
      texture: 'grain',
      sealEnabled: false,
      frame: 'none',
      bandEnabled: false,
      motif: 'rings',
      overlayDir: 'bottom',
    ),
  ),
  CoverTemplate(
    id: 'gallery-window',
    name: '画廊视窗',
    desc: '宽幅留白 · 精装嵌图',
    defaults: CoverTemplateDefaults(
      palette: 'swiss',
      titleFont: 'serif_display',
      subFont: 'reading_sans',
      direction: 'horizontal',
      texture: 'xuan',
      sealEnabled: false,
      frame: 'thin',
      bandEnabled: false,
      motif: 'sun',
      overlayDir: 'none',
    ),
  ),
  CoverTemplate(
    id: 'cinema-bleed',
    name: '电影满幅',
    desc: '全出血视觉 · 渐变压暗',
    defaults: CoverTemplateDefaults(
      palette: 'obsidian',
      titleFont: 'songti',
      subFont: 'reading_sans',
      direction: 'horizontal',
      texture: 'grain',
      sealEnabled: false,
      frame: 'none',
      bandEnabled: false,
      motif: 'orbits',
      overlayDir: 'bottom',
    ),
  ),
  CoverTemplate(
    id: 'editorial-split',
    name: '现代二分',
    desc: '上下拼色 · 都市文学',
    defaults: CoverTemplateDefaults(
      palette: 'celadon',
      titleFont: 'reading_sans',
      subFont: 'reading_sans',
      direction: 'horizontal',
      texture: 'linen',
      sealEnabled: false,
      frame: 'none',
      bandEnabled: false,
      motif: 'blocks',
      overlayDir: 'none',
    ),
  ),
  CoverTemplate(
    id: 'classic-frame',
    name: '古典双框',
    desc: '典藏精装 · 对称铭文',
    defaults: CoverTemplateDefaults(
      palette: 'burgundy',
      titleFont: 'songti',
      subFont: 'serif_display',
      direction: 'horizontal',
      texture: 'linen',
      sealEnabled: false,
      frame: 'double',
      bandEnabled: false,
      motif: 'none',
      overlayDir: 'uniform',
    ),
  ),
  CoverTemplate(
    id: 'poster-typo',
    name: '巨字海报',
    desc: '纯字张力 · 瑞士网格',
    defaults: CoverTemplateDefaults(
      palette: 'carbon',
      titleFont: 'reading_sans',
      subFont: 'mono',
      direction: 'horizontal',
      texture: 'grid',
      sealEnabled: false,
      frame: 'topbar',
      bandEnabled: false,
      motif: 'watermark',
      overlayDir: 'uniform',
    ),
  ),
  CoverTemplate(
    id: 'belly-band',
    name: '精装腰封',
    desc: '实体书衣 · 对比腰封层',
    defaults: CoverTemplateDefaults(
      palette: 'nordic',
      titleFont: 'songti',
      subFont: 'reading_sans',
      direction: 'vertical',
      texture: 'xuan',
      sealEnabled: true,
      frame: 'spine',
      bandEnabled: true,
      motif: 'none',
      overlayDir: 'none',
    ),
  ),
  CoverTemplate(
    id: 'zine-diagonal',
    name: '独立画册',
    desc: '角标括号 · 先锋非对称',
    defaults: CoverTemplateDefaults(
      palette: 'indigo',
      titleFont: 'reading_sans',
      subFont: 'mono',
      direction: 'horizontal',
      texture: 'dots',
      sealEnabled: false,
      frame: 'brackets',
      bandEnabled: false,
      motif: 'orbits',
      overlayDir: 'top',
    ),
  ),
  CoverTemplate(
    id: 'letterpress-card',
    name: '书签铭牌',
    desc: '布面精装 · 粘贴题签卡',
    defaults: CoverTemplateDefaults(
      palette: 'forest',
      titleFont: 'songti',
      subFont: 'songti',
      direction: 'vertical',
      texture: 'linen',
      sealEnabled: true,
      frame: 'spine',
      bandEnabled: false,
      motif: 'none',
      overlayDir: 'uniform',
    ),
  ),
];

const kCustomColorSwatches = <Color>[
  Color(0xFFF4EFE4),
  Color(0xFFFAFBFD),
  Color(0xFFE5ECE5),
  Color(0xFFDAE4EC),
  Color(0xFFE66828),
  Color(0xFFC66647),
  Color(0xFFB43326),
  Color(0xFF571D24),
  Color(0xFF2463EB),
  Color(0xFF162838),
  Color(0xFF183027),
  Color(0xFF251E30),
  Color(0xFFC8A461),
  Color(0xFFDFBD7E),
  Color(0xFF1F1D1A),
  Color(0xFF0E0F12),
];

class CoverState {
  const CoverState({
    this.template = 'oriental-vertical',
    this.ratioId = '2:3',
    this.quality = 'standard',
    this.width = 1200,
    this.height = 1800,
    this.title = '墨页书稿',
    this.subtitle = '一部值得静心品读的文学佳作',
    this.author = '佚名',
    this.series = 'MOYE EDITION · 01',
    this.publisher = '墨页出版 · MOYE PRESS',
    this.bandText = '精选精装典藏版 · 完整图文修订本',
    this.bgMode = 'gradient',
    this.bg = const Color(0xFFF4EFE4),
    this.bg2 = const Color(0xFFE7DEC8),
    this.accent = const Color(0xFFB43326),
    this.text = const Color(0xFF1F1D1A),
    this.subtext = const Color(0xFF6A6256),
    this.bandBg = const Color(0xFF1F1D1A),
    this.bandTextColor = const Color(0xFFF4EFE4),
    this.texture = 'xuan',
    this.textureAlpha = 38,
    this.titleFont = 'songti',
    this.subFont = 'songti',
    this.direction = 'auto',
    this.align = 'auto',
    this.vAlign = 'auto',
    this.titleSize = 112,
    this.subSize = 30,
    this.letterSpacing = 10,
    this.lineHeight = 1.28,
    this.titleWeight = 700,
    this.offsetX = 0,
    this.offsetY = 0,
    this.textEffect = 'none',
    this.textBgEnabled = false,
    this.textBgColor = const Color(0xFFFAF7F2),
    this.textBgOpacity = 92,
    this.textBgPadding = 24,
    this.textBgRadius = 10,
    this.textTransparent = false,
    this.accentLinesEnabled = true,
    this.imagePath = '',
    this.imageName = '',
    this.imageFit = 'auto',
    this.imgScale = 100,
    this.imgX = 0,
    this.imgY = 0,
    this.imgRadius = 12,
    this.imgFilter = 'none',
    this.imgBlur = 0,
    this.overlayDir = 'auto',
    this.overlayOpacity = 36,
    this.sealEnabled = true,
    this.sealText = '墨',
    this.sealStyle = 'solid',
    this.sealColor = const Color(0xFFB43326),
    this.sealPos = 'auto',
    this.frame = 'none',
    this.bandEnabled = false,
    this.bandStyle = 'solid',
    this.bandY = 74,
    this.bandHeight = 17,
    this.motif = 'mountain',
    this.mockup3d = true,
  });

  final String template;
  final String ratioId;
  final String quality;
  final int width;
  final int height;
  final String title;
  final String subtitle;
  final String author;
  final String series;
  final String publisher;
  final String bandText;
  final String bgMode;
  final Color bg;
  final Color bg2;
  final Color accent;
  final Color text;
  final Color subtext;
  final Color bandBg;
  final Color bandTextColor;
  final String texture;
  final double textureAlpha;
  final String titleFont;
  final String subFont;
  final String direction;
  final String align;
  final String vAlign;
  final double titleSize;
  final double subSize;
  final double letterSpacing;
  final double lineHeight;
  final int titleWeight;
  final double offsetX;
  final double offsetY;
  final String textEffect;
  final bool textBgEnabled;
  final Color textBgColor;
  final double textBgOpacity;
  final double textBgPadding;
  final double textBgRadius;
  final bool textTransparent;
  final bool accentLinesEnabled;
  final String imagePath;
  final String imageName;
  final String imageFit;
  final double imgScale;
  final double imgX;
  final double imgY;
  final double imgRadius;
  final String imgFilter;
  final double imgBlur;
  final String overlayDir;
  final double overlayOpacity;
  final bool sealEnabled;
  final String sealText;
  final String sealStyle;
  final Color sealColor;
  final String sealPos;
  final String frame;
  final bool bandEnabled;
  final String bandStyle;
  final double bandY;
  final double bandHeight;
  final String motif;
  final bool mockup3d;

  String get ratioTag => '$ratioId · $width×$height';

  CoverState copyWith({
    String? template,
    String? ratioId,
    String? quality,
    int? width,
    int? height,
    String? title,
    String? subtitle,
    String? author,
    String? series,
    String? publisher,
    String? bandText,
    String? bgMode,
    Color? bg,
    Color? bg2,
    Color? accent,
    Color? text,
    Color? subtext,
    Color? bandBg,
    Color? bandTextColor,
    String? texture,
    double? textureAlpha,
    String? titleFont,
    String? subFont,
    String? direction,
    String? align,
    String? vAlign,
    double? titleSize,
    double? subSize,
    double? letterSpacing,
    double? lineHeight,
    int? titleWeight,
    double? offsetX,
    double? offsetY,
    String? textEffect,
    bool? textBgEnabled,
    Color? textBgColor,
    double? textBgOpacity,
    double? textBgPadding,
    double? textBgRadius,
    bool? textTransparent,
    bool? accentLinesEnabled,
    String? imagePath,
    String? imageName,
    String? imageFit,
    double? imgScale,
    double? imgX,
    double? imgY,
    double? imgRadius,
    String? imgFilter,
    double? imgBlur,
    String? overlayDir,
    double? overlayOpacity,
    bool? sealEnabled,
    String? sealText,
    String? sealStyle,
    Color? sealColor,
    String? sealPos,
    String? frame,
    bool? bandEnabled,
    String? bandStyle,
    double? bandY,
    double? bandHeight,
    String? motif,
    bool? mockup3d,
  }) => CoverState(
    template: template ?? this.template,
    ratioId: ratioId ?? this.ratioId,
    quality: quality ?? this.quality,
    width: width ?? this.width,
    height: height ?? this.height,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    author: author ?? this.author,
    series: series ?? this.series,
    publisher: publisher ?? this.publisher,
    bandText: bandText ?? this.bandText,
    bgMode: bgMode ?? this.bgMode,
    bg: bg ?? this.bg,
    bg2: bg2 ?? this.bg2,
    accent: accent ?? this.accent,
    text: text ?? this.text,
    subtext: subtext ?? this.subtext,
    bandBg: bandBg ?? this.bandBg,
    bandTextColor: bandTextColor ?? this.bandTextColor,
    texture: texture ?? this.texture,
    textureAlpha: textureAlpha ?? this.textureAlpha,
    titleFont: titleFont ?? this.titleFont,
    subFont: subFont ?? this.subFont,
    direction: direction ?? this.direction,
    align: align ?? this.align,
    vAlign: vAlign ?? this.vAlign,
    titleSize: titleSize ?? this.titleSize,
    subSize: subSize ?? this.subSize,
    letterSpacing: letterSpacing ?? this.letterSpacing,
    lineHeight: lineHeight ?? this.lineHeight,
    titleWeight: titleWeight ?? this.titleWeight,
    offsetX: offsetX ?? this.offsetX,
    offsetY: offsetY ?? this.offsetY,
    textEffect: textEffect ?? this.textEffect,
    textBgEnabled: textBgEnabled ?? this.textBgEnabled,
    textBgColor: textBgColor ?? this.textBgColor,
    textBgOpacity: textBgOpacity ?? this.textBgOpacity,
    textBgPadding: textBgPadding ?? this.textBgPadding,
    textBgRadius: textBgRadius ?? this.textBgRadius,
    textTransparent: textTransparent ?? this.textTransparent,
    accentLinesEnabled: accentLinesEnabled ?? this.accentLinesEnabled,
    imagePath: imagePath ?? this.imagePath,
    imageName: imageName ?? this.imageName,
    imageFit: imageFit ?? this.imageFit,
    imgScale: imgScale ?? this.imgScale,
    imgX: imgX ?? this.imgX,
    imgY: imgY ?? this.imgY,
    imgRadius: imgRadius ?? this.imgRadius,
    imgFilter: imgFilter ?? this.imgFilter,
    imgBlur: imgBlur ?? this.imgBlur,
    overlayDir: overlayDir ?? this.overlayDir,
    overlayOpacity: overlayOpacity ?? this.overlayOpacity,
    sealEnabled: sealEnabled ?? this.sealEnabled,
    sealText: sealText ?? this.sealText,
    sealStyle: sealStyle ?? this.sealStyle,
    sealColor: sealColor ?? this.sealColor,
    sealPos: sealPos ?? this.sealPos,
    frame: frame ?? this.frame,
    bandEnabled: bandEnabled ?? this.bandEnabled,
    bandStyle: bandStyle ?? this.bandStyle,
    bandY: bandY ?? this.bandY,
    bandHeight: bandHeight ?? this.bandHeight,
    motif: motif ?? this.motif,
    mockup3d: mockup3d ?? this.mockup3d,
  );

  CoverState applyPalette(CoverPalette p) => copyWith(
    bg: p.bg,
    bg2: p.bg2,
    accent: p.accent,
    text: p.text,
    subtext: p.subtext,
    bandBg: p.bandBg,
    bandTextColor: p.bandText,
    textBgColor: textBgEnabled
        ? textBgColor
        : (p.text.computeLuminance() < 0.34
            ? const Color(0xFFFAF7F2)
            : const Color(0xFF15171B)),
  );

  CoverState applyTemplate(CoverTemplate tpl) {
    final d = tpl.defaults;
    final palette = kCoverPalettes.firstWhere(
      (p) => p.id == d.palette,
      orElse: () => kCoverPalettes.first,
    );
    return applyPalette(palette).copyWith(
      template: tpl.id,
      titleFont: d.titleFont,
      subFont: d.subFont,
      direction: 'auto',
      align: 'auto',
      vAlign: 'auto',
      texture: d.texture,
      sealEnabled: d.sealEnabled,
      frame: d.frame,
      bandEnabled: d.bandEnabled,
      motif: d.motif,
      overlayDir: 'auto',
      offsetX: 0,
      offsetY: 0,
    );
  }

  CoverState applyRatio(String nextRatioId, String nextQuality) {
    final r = kCoverRatios.firstWhere(
      (item) => item.id == nextRatioId,
      orElse: () => kCoverRatios.first,
    );
    final (w, h) = r.sizeFor(nextQuality);
    return copyWith(ratioId: r.id, quality: nextQuality, width: w, height: h);
  }

  CoverState randomize(math.Random rng) {
    final tpl = kCoverTemplates[rng.nextInt(kCoverTemplates.length)];
    final pal = kCoverPalettes[rng.nextInt(kCoverPalettes.length)];
    const textures = ['xuan', 'linen', 'grain', 'grid', 'dots', 'none'];
    const motifs = [
      'mountain',
      'watermark',
      'rings',
      'sun',
      'orbits',
      'blocks',
      'none',
    ];
    const frames = ['none', 'thin', 'double', 'brackets', 'topbar', 'spine'];
    return applyTemplate(tpl).applyPalette(pal).copyWith(
      texture: textures[rng.nextInt(textures.length)],
      motif: motifs[rng.nextInt(motifs.length)],
      frame: frames[rng.nextInt(frames.length)],
      sealEnabled: rng.nextBool(),
      bandEnabled: tpl.id == 'belly-band' ? true : rng.nextDouble() < 0.25,
    );
  }

  Map<String, Object?> toStyleJson() => {
    'template': template,
    'ratioId': ratioId,
    'quality': quality,
    'bgMode': bgMode,
    'bg': bg.toARGB32(),
    'bg2': bg2.toARGB32(),
    'accent': accent.toARGB32(),
    'text': text.toARGB32(),
    'subtext': subtext.toARGB32(),
    'bandBg': bandBg.toARGB32(),
    'bandTextColor': bandTextColor.toARGB32(),
    'texture': texture,
    'textureAlpha': textureAlpha,
    'titleFont': titleFont,
    'subFont': subFont,
    'direction': direction,
    'align': align,
    'vAlign': vAlign,
    'titleSize': titleSize,
    'subSize': subSize,
    'letterSpacing': letterSpacing,
    'lineHeight': lineHeight,
    'titleWeight': titleWeight,
    'offsetX': offsetX,
    'offsetY': offsetY,
    'textEffect': textEffect,
    'textBgEnabled': textBgEnabled,
    'textBgColor': textBgColor.toARGB32(),
    'textBgOpacity': textBgOpacity,
    'textBgPadding': textBgPadding,
    'textBgRadius': textBgRadius,
    'textTransparent': textTransparent,
    'accentLinesEnabled': accentLinesEnabled,
    'imageFit': imageFit,
    'imgRadius': imgRadius,
    'imgFilter': imgFilter,
    'imgBlur': imgBlur,
    'overlayDir': overlayDir,
    'overlayOpacity': overlayOpacity,
    'sealEnabled': sealEnabled,
    'sealStyle': sealStyle,
    'sealColor': sealColor.toARGB32(),
    'sealPos': sealPos,
    'frame': frame,
    'bandEnabled': bandEnabled,
    'bandStyle': bandStyle,
    'bandY': bandY,
    'bandHeight': bandHeight,
    'motif': motif,
  };

  CoverState mergeStyleJson(Map<String, dynamic> j) {
    Color color(String key, Color fallback) {
      final raw = j[key];
      return raw is int ? Color(raw) : fallback;
    }

    double numVal(String key, double fallback) {
      final raw = j[key];
      return raw is num ? raw.toDouble() : fallback;
    }

    final nextRatio = j['ratioId'] as String? ?? ratioId;
    final nextQual = j['quality'] as String? ?? quality;
    return applyRatio(nextRatio, nextQual).copyWith(
      template: j['template'] as String? ?? template,
      bgMode: j['bgMode'] as String? ?? bgMode,
      bg: color('bg', bg),
      bg2: color('bg2', bg2),
      accent: color('accent', accent),
      text: color('text', text),
      subtext: color('subtext', subtext),
      bandBg: color('bandBg', bandBg),
      bandTextColor: color('bandTextColor', bandTextColor),
      texture: j['texture'] as String? ?? texture,
      textureAlpha: numVal('textureAlpha', textureAlpha),
      titleFont: j['titleFont'] as String? ?? titleFont,
      subFont: j['subFont'] as String? ?? subFont,
      direction: j['direction'] as String? ?? direction,
      align: j['align'] as String? ?? align,
      vAlign: j['vAlign'] as String? ?? vAlign,
      titleSize: numVal('titleSize', titleSize),
      subSize: numVal('subSize', subSize),
      letterSpacing: numVal('letterSpacing', letterSpacing),
      lineHeight: numVal('lineHeight', lineHeight),
      titleWeight: (j['titleWeight'] as num?)?.toInt() ?? titleWeight,
      offsetX: numVal('offsetX', offsetX),
      offsetY: numVal('offsetY', offsetY),
      textEffect: j['textEffect'] as String? ?? textEffect,
      textBgEnabled: j['textBgEnabled'] as bool? ?? textBgEnabled,
      textBgColor: color('textBgColor', textBgColor),
      textBgOpacity: numVal('textBgOpacity', textBgOpacity),
      textBgPadding: numVal('textBgPadding', textBgPadding),
      textBgRadius: numVal('textBgRadius', textBgRadius),
      textTransparent: j['textTransparent'] as bool? ?? textTransparent,
      accentLinesEnabled:
          j['accentLinesEnabled'] as bool? ?? accentLinesEnabled,
      imageFit: j['imageFit'] as String? ?? imageFit,
      imgRadius: numVal('imgRadius', imgRadius),
      imgFilter: j['imgFilter'] as String? ?? imgFilter,
      imgBlur: numVal('imgBlur', imgBlur),
      overlayDir: j['overlayDir'] as String? ?? overlayDir,
      overlayOpacity: numVal('overlayOpacity', overlayOpacity),
      sealEnabled: j['sealEnabled'] as bool? ?? sealEnabled,
      sealStyle: j['sealStyle'] as String? ?? sealStyle,
      sealColor: color('sealColor', sealColor),
      sealPos: j['sealPos'] as String? ?? sealPos,
      frame: j['frame'] as String? ?? frame,
      bandEnabled: j['bandEnabled'] as bool? ?? bandEnabled,
      bandStyle: j['bandStyle'] as String? ?? bandStyle,
      bandY: numVal('bandY', bandY),
      bandHeight: numVal('bandHeight', bandHeight),
      motif: j['motif'] as String? ?? motif,
    );
  }
}

class SavedCoverPreset {
  const SavedCoverPreset({required this.name, required this.style});
  final String name;
  final Map<String, dynamic> style;

  Map<String, Object?> toJson() => {'name': name, 'style': style};

  factory SavedCoverPreset.fromJson(Map<String, dynamic> json) =>
      SavedCoverPreset(
        name: json['name'] as String? ?? '未命名方案',
        style: Map<String, dynamic>.from(json['style'] as Map? ?? const {}),
      );
}
