import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'models/app_models.dart';
import 'screens/home_shell.dart';
import 'services/app_strings.dart';
import 'services/storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StyleHomeApp());
}

class StyleHomeApp extends StatefulWidget {
  const StyleHomeApp({super.key});

  @override
  State<StyleHomeApp> createState() => _StyleHomeAppState();
}

class _StyleHomeAppState extends State<StyleHomeApp> {
  final StorageService _storage = StorageService();
  HomeSettings _settings = const HomeSettings();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final s = await _storage.loadHomeSettings();
    if (mounted) setState(() => _settings = s);
  }

  Future<void> _updateSettings(HomeSettings next) async {
    setState(() => _settings = next);
    await _storage.saveHomeSettings(next);
  }

  ThemeMode get _themeMode {
    switch (_settings.themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  @override
  Widget build(BuildContext context) {
    final seed = Color(_settings.accentColorValue);
    final strings = AppStrings(_settings.appLocale);
    return MaterialApp(
      title: strings.appTitle,
      debugShowCheckedModeBanner: false,
      locale: strings.locale,
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
        Locale('ja'),
        Locale('zh'),
        Locale('ko'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: seed,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F5FA),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xEB0F1222),
          elevation: 8,
          insetPadding: const EdgeInsets.fromLTRB(26, 0, 26, 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: Color(0xB300F0FF), width: 1.25),
          ),
          contentTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
          actionTextColor: const Color(0xFF00F0FF),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: seed.withValues(alpha: 0.14)),
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: NeonPalette.bgTop,
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xEB0F1222),
          elevation: 8,
          insetPadding: const EdgeInsets.fromLTRB(26, 0, 26, 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: Color(0xB300F0FF), width: 1.25),
          ),
          contentTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
          actionTextColor: const Color(0xFF00F0FF),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.2,
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          margin: EdgeInsets.zero,
          color: NeonPalette.cardFill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: seed.withValues(alpha: 0.28), width: 1.05),
          ),
        ),
      ),
      home: Directionality(
        textDirection: strings.textDirection,
        child: HomeShell(
          storage: _storage,
          homeSettings: _settings,
          onHomeSettingsChanged: _updateSettings,
        ),
      ),
    );
  }
}
