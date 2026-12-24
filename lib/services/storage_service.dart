import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_models.dart';

class StorageService {
  static const _keyCustomWallpapers = 'custom_wallpapers';
  static const _keyLockConfig = 'lock_screen_config';
  static const _keyWidgetConfig = 'widget_config';
  static const _keyHomeSettings = 'home_settings';

  Future<List<WallpaperItem>> loadCustomWallpapers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCustomWallpapers);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    final items = <WallpaperItem>[];
    for (final e in list) {
      final item = WallpaperItem.fromJson(e as Map<String, dynamic>);
      if (item.localPath != null && File(item.localPath!).existsSync()) {
        items.add(item);
      }
    }
    return items;
  }

  Future<void> saveCustomWallpapers(List<WallpaperItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_keyCustomWallpapers, encoded);
  }

  Future<WallpaperItem> importWallpaperFile(File sourceFile, String title) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/wallpapers');
    if (!folder.existsSync()) {
      folder.createSync(recursive: true);
    }
    final id = 'cust_${DateTime.now().millisecondsSinceEpoch}';
    final ext = sourceFile.path.contains('.')
        ? sourceFile.path.split('.').last.toLowerCase()
        : 'jpg';
    final dest = File('${folder.path}/$id.$ext');
    await sourceFile.copy(dest.path);
    return WallpaperItem(
      id: id,
      title: title,
      category: WallpaperCategory.custom,
      localPath: dest.path,
    );
  }

  Future<LockScreenConfig> loadLockConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLockConfig);
    if (raw == null || raw.isEmpty) return const LockScreenConfig();
    return LockScreenConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveLockConfig(LockScreenConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLockConfig, jsonEncode(config.toJson()));
  }

  Future<WidgetConfig> loadWidgetConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyWidgetConfig);
    if (raw == null || raw.isEmpty) return const WidgetConfig();
    return WidgetConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveWidgetConfig(WidgetConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyWidgetConfig, jsonEncode(config.toJson()));
  }

  Future<HomeSettings> loadHomeSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyHomeSettings);
    if (raw == null || raw.isEmpty) return const HomeSettings();
    return HomeSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveHomeSettings(HomeSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyHomeSettings, jsonEncode(settings.toJson()));
  }
}
