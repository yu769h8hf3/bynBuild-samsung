import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_models.dart';
import '../services/storage_service.dart';
import 'lock_studio_screen.dart';
import 'settings_screen.dart';
import 'wallpapers_screen.dart';
import 'widgets_screen.dart';

class HomeShell extends StatefulWidget {
  final StorageService storage;
  final HomeSettings homeSettings;
  final ValueChanged<HomeSettings> onHomeSettingsChanged;

  const HomeShell({
    super.key,
    required this.storage,
    required this.homeSettings,
    required this.onHomeSettingsChanged,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final ImagePicker _picker = ImagePicker();
  int _index = 0;
  bool _loading = true;

  List<WallpaperItem> _customWallpapers = [];
  LockScreenConfig _lockConfig = const LockScreenConfig();
  WidgetConfig _widgetConfig = const WidgetConfig();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final customs = await widget.storage.loadCustomWallpapers();
      final lockCfg = await widget.storage.loadLockConfig();
      final widgetCfg = await widget.storage.loadWidgetConfig();
      if (mounted) {
        setState(() {
          _customWallpapers = customs;
          _lockConfig = lockCfg;
          _widgetConfig = widgetCfg;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<WallpaperItem> get _allWallpapers => [
        ..._customWallpapers,
        ...WallpaperItem.builtInPresets,
        ...WallpaperItem.onlineWallpapers,
      ];

  Future<void> _addFromGallery() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final item = await widget.storage.importWallpaperFile(
        File(picked.path),
        'خلفيتي ${_customWallpapers.length + 1}',
      );
      final updated = [item, ..._customWallpapers];
      await widget.storage.saveCustomWallpapers(updated);
      if (mounted) {
        setState(() {
          _customWallpapers = updated;
          _lockConfig = _lockConfig.copyWith(selectedWallpaperId: item.id);
        });
        await widget.storage.saveLockConfig(_lockConfig);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إضافة الخلفية إلى مضافاتك')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر استيراد الصورة: $e')),
        );
      }
    }
  }

  Future<void> _deleteCustom(String id) async {
    final target = _customWallpapers.where((e) => e.id == id).toList();
    if (target.isNotEmpty && target.first.localPath != null) {
      final f = File(target.first.localPath!);
      if (f.existsSync()) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
    final updated = _customWallpapers.where((e) => e.id != id).toList();
    await widget.storage.saveCustomWallpapers(updated);
    if (mounted) {
      setState(() => _customWallpapers = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف الخلفية')),
      );
    }
  }

  Future<void> _saveLockConfig(LockScreenConfig cfg) async {
    setState(() => _lockConfig = cfg);
    await widget.storage.saveLockConfig(cfg);
  }

  Future<void> _saveWidgetConfig(WidgetConfig cfg) async {
    setState(() => _widgetConfig = cfg);
    await widget.storage.saveWidgetConfig(cfg);
  }

  void _useInLockStudio(WallpaperItem item) {
    final next = _lockConfig.copyWith(selectedWallpaperId: item.id);
    _saveLockConfig(next);
    setState(() => _index = 1);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          WallpapersScreen(
            customWallpapers: _customWallpapers,
            onAddFromGallery: _addFromGallery,
            onDeleteCustom: _deleteCustom,
            onUseInLockStudio: _useInLockStudio,
          ),
          LockStudioScreen(
            config: _lockConfig,
            allWallpapers: _allWallpapers,
            onSaveConfig: _saveLockConfig,
            onAddFromGallery: _addFromGallery,
          ),
          WidgetsScreen(
            config: _widgetConfig,
            accentColorValue: widget.homeSettings.accentColorValue,
            onSaveConfig: _saveWidgetConfig,
          ),
          SettingsScreen(
            settings: widget.homeSettings,
            onSave: widget.onHomeSettingsChanged,
            onAddWallpaper: _addFromGallery,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wallpaper_outlined),
            selectedIcon: Icon(Icons.wallpaper_rounded),
            label: 'الخلفيات',
          ),
          NavigationDestination(
            icon: Icon(Icons.lock_clock_outlined),
            selectedIcon: Icon(Icons.lock_clock_rounded),
            label: 'القفل',
          ),
          NavigationDestination(
            icon: Icon(Icons.widgets_outlined),
            selectedIcon: Icon(Icons.widgets_rounded),
            label: 'الويدجتس',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'الرئيسية',
          ),
        ],
      ),
    );
  }
}
