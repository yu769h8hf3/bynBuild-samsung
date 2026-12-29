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
import 'videos_screen.dart';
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
  final PageController _pageController = PageController();
  static const List<int> _navOrder = [0, 1, 2, 7, 3, 4, 6, 5];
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
        _goToTab(4);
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
    _goToTab(1);
  }

  void _goToTab(int logicalIdx) {
    final page = _navOrder.indexOf(logicalIdx);
    if (page < 0) return;
    if (_index != logicalIdx) {
      setState(() => _index = logicalIdx);
    }
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: PageView(
        controller: _pageController,
        physics: const BouncingScrollPhysics(),
        onPageChanged: (page) {
          if (page >= 0 && page < _navOrder.length) {
            final next = _navOrder[page];
            if (_index != next) {
              setState(() => _index = next);
            }
          }
        },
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
          const VideosScreen(),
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
            onNavigateTab: _goToTab,
            initialVoiceText: _pendingBotVoiceText,
            voiceSequence: _botVoiceSequence,
          ),
          const TranslatorScreen(),
          SettingsScreen(
            settings: widget.homeSettings,
            onSave: widget.onHomeSettingsChanged,
            onAddWallpaper: _addFromGallery,
          ),
        ],
      ),
      extendBody: true,
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xC91C1633), Color(0xC912152A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: const Color(0x66A855F7),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.28),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final items = [
                    _navItemRaw(0, Icons.image_outlined, Icons.image_rounded, 'الخلفيات'),
                    _navItemRaw(1, Icons.lock_outline_rounded, Icons.lock_rounded, 'القفل'),
                    _navItemRaw(2, Icons.music_note_outlined, Icons.music_note_rounded, 'الأغاني'),
                    _navItemRaw(7, Icons.video_library_outlined, Icons.video_library_rounded, 'الفيديوهات'),
                    _navItemRaw(3, Icons.grid_view_outlined, Icons.grid_view_rounded, 'الويدجت'),
                    _navItemRaw(4, Icons.smart_toy_outlined, Icons.smart_toy_rounded, 'البوت'),
                    _navItemRaw(6, Icons.translate_outlined, Icons.translate_rounded, 'المترجم'),
                    _navItemRaw(5, Icons.settings_outlined, Icons.settings_rounded, 'الإعدادات'),
                  ];
                  final rowChildren = <Widget>[];
                  for (int i = 0; i < items.length; i++) {
                    if (i > 0) rowChildren.add(_navDivider());
                    rowChildren.add(
                      constraints.maxWidth >= 460
                          ? Expanded(child: items[i])
                          : SizedBox(width: 58, child: items[i]),
                    );
                  }
                  if (constraints.maxWidth >= 460) {
                    return Row(children: rowChildren);
                  }
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(children: rowChildren),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navDivider() {
    return Container(
      width: 0.7,
      height: 28,
      color: Colors.white.withValues(alpha: 0.14),
    );
  }

  Widget _navItemRaw(int idx, IconData icon, IconData activeIcon, String label) {
    final active = _index == idx;
    return InkWell(
        onTap: () => _goToTab(idx),
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                active ? activeIcon : icon,
                size: active ? 22 : 20,
                color: active ? const Color(0xFFE879F9) : const Color(0xFFC4B5FD).withValues(alpha: 0.78),
                shadows: active
                    ? const [Shadow(color: Color(0xFF9333EA), blurRadius: 12)]
                    : null,
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: active ? FontWeight.bold : FontWeight.w500,
                    color: active ? Colors.white : const Color(0xFFD4D4D8).withValues(alpha: 0.78),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: active ? 24 : 0,
                height: 3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFC026D3), Color(0xFF818CF8)],
                  ),
                  boxShadow: active
                      ? const [BoxShadow(color: Color(0xFFD946EF), blurRadius: 8)]
                      : null,
                ),
              ),
            ],
          ),
        ),
    );
  }
}
