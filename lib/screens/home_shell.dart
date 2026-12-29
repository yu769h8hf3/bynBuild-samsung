import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_models.dart';
import '../services/storage_service.dart';
import '../services/native_bridge.dart';
import '../services/wallpaper_renderer.dart';
import 'bot_screen.dart';
import 'lock_studio_screen.dart';
import 'music_screen.dart';
import 'translator_screen.dart';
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
  List<SongItem> _songs = [];
  LockScreenConfig _lockConfig = const LockScreenConfig();
  WidgetConfig _widgetConfig = const WidgetConfig();
  MemoriesConfig _memoriesConfig = const MemoriesConfig();
  RobotConfig _robotConfig = const RobotConfig();
  String? _pendingBotVoiceText;
  int _botVoiceSequence = 0;

  @override
  void initState() {
    super.initState();
    // Prune only renderer-owned temporary exports; never touch user files.
    WallpaperRenderer.cleanupTemporaryFiles();
    NativeBridge.setVoiceTranscriptHandler((text) async {
      if (!mounted) return;
      setState(() {
        _pendingBotVoiceText = text;
        _botVoiceSequence++;
        _index = 4;
      });
    });
    _loadAll();
  }

  @override
  void dispose() {
    NativeBridge.setVoiceTranscriptHandler(null);
    super.dispose();
  }

  Future<void> _loadAll() async {
    try {
      final customs = await widget.storage.loadCustomWallpapers();
      final songs = await widget.storage.loadSongs();
      final lockCfg = await widget.storage.loadLockConfig();
      final widgetCfg = await widget.storage.loadWidgetConfig();
      final memoriesCfg = await widget.storage.loadMemoriesConfig();
      final robotCfg = await widget.storage.loadRobotConfig();
      if (mounted) {
        setState(() {
          _customWallpapers = customs;
          _songs = songs;
          _lockConfig = lockCfg;
          _widgetConfig = widgetCfg;
          _memoriesConfig = memoriesCfg;
          _robotConfig = robotCfg;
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
      // image_picker stores a temporary copy in cache. The app has copied it
      // into its permanent wallpapers folder, so remove the picker copy.
      try {
        final pickedFile = File(picked.path);
        if (await pickedFile.exists()) await pickedFile.delete();
      } catch (_) {}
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

  Future<void> _saveMemoriesConfig(MemoriesConfig cfg) async {
    setState(() => _memoriesConfig = cfg);
    await widget.storage.saveMemoriesConfig(cfg);
  }

  Future<void> _saveRobotConfig(RobotConfig cfg) async {
    setState(() => _robotConfig = cfg);
    await widget.storage.saveRobotConfig(cfg);
  }

  Future<void> _saveSongs(List<SongItem> songs) async {
    setState(() => _songs = songs);
    await widget.storage.saveSongs(songs);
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
          MusicScreen(
            songs: _songs,
            onSongsChanged: _saveSongs,
          ),
          WidgetsScreen(
            config: _widgetConfig,
            memoriesConfig: _memoriesConfig,
            accentColorValue: widget.homeSettings.accentColorValue,
            onSaveConfig: _saveWidgetConfig,
            onSaveMemoriesConfig: _saveMemoriesConfig,
          ),
          BotScreen(
            config: _robotConfig,
            onSaveConfig: _saveRobotConfig,
            onNavigateTab: (i) => setState(() => _index = i),
            initialVoiceText: _pendingBotVoiceText,
            voiceSequence: _botVoiceSequence,
          ),
          SettingsScreen(
            settings: widget.homeSettings,
            onSave: widget.onHomeSettingsChanged,
            onAddWallpaper: _addFromGallery,
          ),
          const TranslatorScreen(),
        ],
      ),
      extendBody: true,
      bottomNavigationBar: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: NavigationBar(
            height: 76,
            backgroundColor: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xCC171923)
                : const Color(0xCCFFFFFF),
            surfaceTintColor: Colors.transparent,
            indicatorColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
            labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
            selectedIndex: _index,
            onDestinationSelected: (i) {
              setState(() => _index = i);
            },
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
            icon: Icon(Icons.music_note_outlined),
            selectedIcon: Icon(Icons.music_note_rounded),
            label: 'الأغاني',
          ),
          NavigationDestination(
            icon: Icon(Icons.widgets_outlined),
            selectedIcon: Icon(Icons.widgets_rounded),
            label: 'ويدجت',
          ),
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy_rounded),
            label: 'البوت',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'الإعدادات',
          ),
          NavigationDestination(
            icon: Icon(Icons.translate_outlined),
            selectedIcon: Icon(Icons.translate_rounded),
            label: 'الترجمة',
          ),
        ],
          ),
        ),
      ),
    );
  }
}
