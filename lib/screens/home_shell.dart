import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
import '../services/native_bridge.dart';
import '../services/storage_service.dart';
import '../services/wallpaper_renderer.dart';
import 'bot_screen.dart';
import 'lock_studio_screen.dart';
import 'music_screen.dart';
import 'settings_screen.dart';
import 'translator_screen.dart';
import 'videos_screen.dart';
import 'wallpapers_screen.dart';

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
  static const List<int> _navOrder = [0, 1, 2, 7, 4, 6, 5];
  int _index = 0;
  bool _loading = true;
  bool _musicNavHidden = false;

  List<WallpaperItem> _customWallpapers = [];
  List<SongItem> _songs = [];
  LockScreenConfig _lockConfig = const LockScreenConfig();
  RobotConfig _robotConfig = const RobotConfig();
  String? _pendingBotVoiceText;
  int _botVoiceSequence = 0;

  @override
  void initState() {
    super.initState();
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
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    try {
      final customs = await widget.storage.loadCustomWallpapers();
      final songs = await widget.storage.loadSongs();
      final lockCfg = await widget.storage.loadLockConfig();
      final robotCfg = await widget.storage.loadRobotConfig();
      if (mounted) {
        setState(() {
          _customWallpapers = customs;
          _songs = songs;
          _lockConfig = lockCfg;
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
    final hideForMusic = logicalIdx == 2;
    if (_index != logicalIdx || _musicNavHidden != hideForMusic) {
      setState(() {
        _index = logicalIdx;
        _musicNavHidden = hideForMusic;
      });
    }
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: NeonPalette.bgTop,
        body: Center(
          child: CircularProgressIndicator(color: NeonPalette.neonPurple),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true,
      backgroundColor: isDark ? NeonPalette.bgTop : null,
      body: Stack(
        children: [
          if (isDark)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: NeonPalette.screenBgGradient,
                ),
              ),
            ),
          if (isDark)
            Positioned(
              top: -120,
              left: -80,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      NeonPalette.neonPurple.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          if (isDark)
            Positioned(
              bottom: 60,
              right: -100,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      NeonPalette.neonCyan.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          PageView(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (page) {
              if (page >= 0 && page < _navOrder.length) {
                final next = _navOrder[page];
                if (_index != next || (next != 2 && _musicNavHidden)) {
                  setState(() {
                    _index = next;
                    if (next != 2) _musicNavHidden = false;
                  });
                }
              }
            },
            children: [
              _KeepAliveTab(
                child: WallpapersScreen(
                  customWallpapers: _customWallpapers,
                  onAddFromGallery: _addFromGallery,
                  onDeleteCustom: _deleteCustom,
                  onUseInLockStudio: _useInLockStudio,
                ),
              ),
              _KeepAliveTab(
                child: LockStudioScreen(
                  config: _lockConfig,
                  allWallpapers: _allWallpapers,
                  onSaveConfig: _saveLockConfig,
                  onAddFromGallery: _addFromGallery,
                ),
              ),
              _KeepAliveTab(
                child: MusicScreen(
                  songs: _songs,
                  onSongsChanged: _saveSongs,
                ),
              ),
              const _KeepAliveTab(child: VideosScreen()),
              _KeepAliveTab(
                child: BotScreen(
                  config: _robotConfig,
                  onSaveConfig: _saveRobotConfig,
                  onNavigateTab: _goToTab,
                  initialVoiceText: _pendingBotVoiceText,
                  voiceSequence: _botVoiceSequence,
                ),
              ),
              const _KeepAliveTab(child: TranslatorScreen()),
              _KeepAliveTab(
                child: SettingsScreen(
                  settings: widget.homeSettings,
                  onSave: widget.onHomeSettingsChanged,
                  onAddWallpaper: _addFromGallery,
                ),
              ),
            ],
          ),
          if (_index == 2 && _musicNavHidden)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 44,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) < -120) {
                    setState(() => _musicNavHidden = false);
                  }
                },
                onVerticalDragUpdate: (details) {
                  if (details.delta.dy < -8) {
                    setState(() => _musicNavHidden = false);
                  }
                },
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: 48,
                    height: 4.5,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: Colors.white.withValues(alpha: 0.45),
                      boxShadow: [
                        BoxShadow(
                          color: NeonPalette.neonCyan.withValues(alpha: 0.35),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: (_index == 2 && _musicNavHidden)
          ? null
          : _buildFloatingNavBar(isDark),
    );
  }

  Widget _buildFloatingNavBar(bool isDark) {
    final style = widget.homeSettings.navBarStyle; // 0, 1, 2
    final isStyle3 = style == 2;
    final outerBorderGradient = isStyle3
        ? const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0xFF22D3EE),
              Color(0xFF818CF8),
              Color(0xFFEC4899),
            ],
          )
        : LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: isDark
                ? style == 0
                    ? const [Color(0x99A855F7), Color(0x44818CF8), Color(0x9922D3EE)]
                    : const [Color(0x55FFFFFF), Color(0x33FFFFFF), Color(0x55FFFFFF)]
                : [
                    NeonPalette.neonPurple.withValues(alpha: 0.30),
                    NeonPalette.neonCyan.withValues(alpha: 0.30),
                  ],
          );

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          gradient: outerBorderGradient,
          boxShadow: [
            if (isStyle3) ...[
              BoxShadow(
                color: const Color(0xFF22D3EE).withValues(alpha: 0.24),
                blurRadius: 18,
                offset: const Offset(-8, 2),
              ),
              BoxShadow(
                color: const Color(0xFFEC4899).withValues(alpha: 0.24),
                blurRadius: 18,
                offset: const Offset(8, 2),
              ),
            ] else ...[
              BoxShadow(
                color: NeonPalette.neonPurple.withValues(alpha: isDark ? 0.26 : 0.14),
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ],
          ],
        ),
        padding: EdgeInsets.all(isStyle3 ? 1.6 : 1.15),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32.5),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: style == 1 ? 64 : 60,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [
                          Color(isStyle3 ? 0xEB151226 : 0xD81A162D),
                          Color(isStyle3 ? 0xEB0E0D1C : 0xD8121024),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.92),
                          const Color(0xF0F1EEFF),
                        ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(32.5),
              ),
              // 7-icon floating capsule bar (Widgets completely removed)
              child: Row(
                children: [
                  Expanded(child: _navIconItem(0, Icons.image_outlined, Icons.image_rounded, style, isDark)),
                  Expanded(child: _navIconItem(1, Icons.lock_outline_rounded, Icons.lock_rounded, style, isDark)),
                  Expanded(child: _navIconItem(2, Icons.music_note_outlined, Icons.music_note_rounded, style, isDark)),
                  Expanded(child: _navIconItem(7, Icons.video_library_outlined, Icons.video_library_rounded, style, isDark)),
                  Expanded(child: _navIconItem(4, Icons.smart_toy_outlined, Icons.smart_toy_rounded, style, isDark)),
                  Expanded(child: _navIconItem(6, Icons.translate_outlined, Icons.translate_rounded, style, isDark)),
                  Expanded(child: _navIconItem(5, Icons.settings_outlined, Icons.settings_rounded, style, isDark)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navIconItem(int idx, IconData icon, IconData activeIcon, int style, bool isDark) {
    final active = _index == idx;
    final idleColor = isDark
        ? const Color(0xFFBDB7D8).withValues(alpha: 0.78)
        : const Color(0xFF524B72);

    // STYLE 2 (1000107694.jpg): Elevated glowing cyan-purple circle orb behind active icon
    if (style == 1) {
      return InkWell(
        onTap: () => _goToTab(idx),
        borderRadius: BorderRadius.circular(28),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: active ? 46 : 40,
            height: active ? 46 : 40,
            decoration: active
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF22D3EE), Color(0xFFA855F7)],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.55),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF22D3EE).withValues(alpha: 0.48),
                        blurRadius: 14,
                        offset: const Offset(0, -3),
                      ),
                      BoxShadow(
                        color: const Color(0xFFA855F7).withValues(alpha: 0.55),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  )
                : null,
            child: Icon(
              active ? activeIcon : icon,
              size: active ? 23 : 21,
              color: active ? Colors.white : idleColor,
            ),
          ),
        ),
      );
    }

    // STYLE 3 (1000107693.jpg): Glowing rounded pill badge + tiny neon dot underneath
    if (style == 2) {
      return InkWell(
        onTap: () => _goToTab(idx),
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: EdgeInsets.symmetric(horizontal: active ? 10 : 6, vertical: active ? 6 : 4),
                decoration: active
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF22D3EE).withValues(alpha: 0.28),
                            const Color(0xFFA855F7).withValues(alpha: 0.34),
                          ],
                        ),
                        border: Border.all(
                          color: const Color(0xFF67E8F9).withValues(alpha: 0.85),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFA855F7).withValues(alpha: 0.42),
                            blurRadius: 12,
                          ),
                        ],
                      )
                    : null,
                child: Icon(
                  active ? activeIcon : icon,
                  size: 21,
                  color: active ? const Color(0xFFF0ABFC) : idleColor,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: active ? 5 : 0,
                height: active ? 5 : 0,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF22D3EE), Color(0xFFA855F7)],
                  ),
                  boxShadow: [
                    BoxShadow(color: Color(0xFF22D3EE), blurRadius: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // STYLE 1 (1000107695.jpg): Sleek neon glass capsule + horizontal glowing underline bar
    return InkWell(
      onTap: () => _goToTab(idx),
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: 54,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: active ? 1.14 : 1.0,
              duration: const Duration(milliseconds: 180),
              child: Icon(
                active ? activeIcon : icon,
                size: 22,
                color: active ? const Color(0xFFE879F9) : idleColor,
                shadows: active
                    ? const [
                        Shadow(color: Color(0xFFA855F7), blurRadius: 14),
                        Shadow(color: Color(0xFF22D3EE), blurRadius: 8),
                      ]
                    : null,
              ),
            ),
            const SizedBox(height: 5),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: active ? 24 : 0,
              height: 3,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: const LinearGradient(
                  colors: [NeonPalette.neonPurple, NeonPalette.neonCyan],
                ),
                boxShadow: active
                    ? const [BoxShadow(color: Color(0xFF22D3EE), blurRadius: 10)]
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  final Widget child;
  const _KeepAliveTab({required this.child});

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
