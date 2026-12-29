import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'models/app_models.dart';
import 'screens/home_shell.dart';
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
    return MaterialApp(
      title: 'ستايل هوم',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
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
            side: BorderSide(color: seed.withValues(alpha: 0.10)),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          elevation: 0,
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          )),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0D0D14),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          margin: EdgeInsets.zero,
          color: Color(0xCC1C1D29),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: Color(0x227C7CFF)),
          ),
        ),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: HomeShell(
          storage: _storage,
          homeSettings: _settings,
          onHomeSettingsChanged: _updateSettings,
        ),
      ),
    );
  }
}
