import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lgw;
import 'package:shared_preferences/shared_preferences.dart';
import 'engine/cover_textures.dart';
import 'ui/cover_studio_page.dart';
import 'ui/glass_kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await lgw.LiquidGlassWidgets.initialize();
  unawaited(CoverTextureBank.warmAll());
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final prefs = await SharedPreferences.getInstance();
  final savedDark = prefs.getBool('studio_dark_mode');
  runApp(WenkuCoverStudioApp(initialDarkMode: savedDark));
}

class WenkuCoverStudioApp extends StatefulWidget {
  const WenkuCoverStudioApp({super.key, this.initialDarkMode});
  final bool? initialDarkMode;

  @override
  State<WenkuCoverStudioApp> createState() => _WenkuCoverStudioAppState();
}

class _WenkuCoverStudioAppState extends State<WenkuCoverStudioApp> {
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = switch (widget.initialDarkMode) {
      true => ThemeMode.dark,
      false => ThemeMode.light,
      null => ThemeMode.system,
    };
  }

  Future<void> _toggleTheme(bool currentlyDark) async {
    final nextDark = !currentlyDark;
    setState(() => _themeMode = nextDark ? ThemeMode.dark : ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('studio_dark_mode', nextDark);
  }

  ThemeData _buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final p = dark ? StudioPalette.dark : StudioPalette.light;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'ReadingDisplay',
      scaffoldBackgroundColor: p.canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: brightness,
        surface: p.surface,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '墨页封面',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _themeMode,
      home: Builder(
        builder: (ctx) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
              statusBarIconBrightness:
                  isDark ? Brightness.light : Brightness.dark,
              systemNavigationBarIconBrightness:
                  isDark ? Brightness.light : Brightness.dark,
            ),
          );
          return CoverStudioPage(
            isDarkMode: isDark,
            onToggleTheme: () => _toggleTheme(isDark),
          );
        },
      ),
    );
  }
}
