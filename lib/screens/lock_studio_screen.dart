import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
import '../services/native_bridge.dart';
import '../services/wallpaper_renderer.dart';
import '../widgets/lock_preview_card.dart';
import '../widgets/wallpaper_canvas.dart';

class LockStudioScreen extends StatefulWidget {
  final LockScreenConfig config;
  final List<WallpaperItem> allWallpapers;
  final ValueChanged<LockScreenConfig> onSaveConfig;
  final VoidCallback onAddFromGallery;

  const LockStudioScreen({
    super.key,
    required this.config,
    required this.allWallpapers,
    required this.onSaveConfig,
    required this.onAddFromGallery,
  });

  @override
  State<LockStudioScreen> createState() => _LockStudioScreenState();
}

class _LockStudioScreenState extends State<LockStudioScreen> {
  final GlobalKey _exportKey = GlobalKey();
  late LockScreenConfig _cfg;
  late TextEditingController _logoCtrl;
  DateTime _now = DateTime.now();
  Timer? _timer;
  int _tab = 0;
  StateSetter? _activeSheetSetter;
  bool _busy = false;
  bool _overlayRunning = false;
  bool _liveBgTriggered = false;

  static const _clockColors = [
    0xFFFFFFFF,
    0xFF00E5FF,
    0xFFF472B6,
    0xFFFBBF24,
    0xFF34D399,
    0xFF9E7BFF,
    0xFFEF4444,
    0xFF18181B,
  ];

  static const _logoIcons = ['✦', '★', '☾', '⚡', '♥', '♛', '✿', '◈'];

  @override
  void initState() {
    super.initState();
    _cfg = widget.config;
    _logoCtrl = TextEditingController(text: _cfg.logoText);
    _checkOverlayState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _checkOverlayState() async {
    final running = await NativeBridge.isLockOverlayRunning();
    if (mounted) setState(() => _overlayRunning = running);
  }

  @override
  void didUpdateWidget(covariant LockStudioScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.selectedWallpaperId !=
        widget.config.selectedWallpaperId) {
      setState(() {
        _cfg = _cfg.copyWith(
            selectedWallpaperId: widget.config.selectedWallpaperId);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _logoCtrl.dispose();
    super.dispose();
  }

  WallpaperItem get _currentWallpaper {
    return widget.allWallpapers.firstWhere(
      (e) => e.id == _cfg.selectedWallpaperId,
      orElse: () => WallpaperItem.builtInPresets.first,
    );
  }

  void _update(LockScreenConfig next) {
    setState(() => _cfg = next);
    _activeSheetSetter?.call(() {});
    widget.onSaveConfig(next);
  }

  Future<void> _toggleFullOverlay({bool preview = false}) async {
    setState(() => _busy = true);
    try {
      if (!preview && _overlayRunning) {
        await NativeBridge.stopLockOverlay();
        if (mounted) {
          setState(() => _overlayRunning = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إيقاف شاشة القفل المخصصة')),
          );
        }
        return;
      }

      final hasPerm = await NativeBridge.hasOverlayPermission();
      if (!hasPerm) {
        await NativeBridge.requestOverlayPermission();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'فعّل إذن "الظهور فوق التطبيقات الأخرى" ثم ارجع واضغط التفعيل')),
          );
        }
        return;
      }

      final bgPath =
          await WallpaperRenderer.resolveWallpaperToFile(_currentWallpaper);
      await NativeBridge.startLockOverlay(
        bgPath: bgPath,
        clockStyle: _cfg.clockStyle.name,
        clockSize: _cfg.clockSize,
        clockY: _cfg.clockY,
        scrimOpacity: _cfg.scrimOpacity,
        clockColor: _cfg.clockColorValue,
        showDate: _cfg.showDate,
        showSeconds: _cfg.showSeconds,
        showLogo: _cfg.showLogo,
        logoIcon: _cfg.logoIcon,
        logoText: _cfg.logoText,
        notificationStyle: _cfg.notificationStyle.name,
        preview: preview,
      );
      if (mounted) {
        setState(() => _overlayRunning = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(preview
                ? 'تم فتح المعاينة — اسحب لأعلى للإغلاق'
                : 'تم تفعيل شاشة القفل الكاملة! عند قفل وفتح الشاشة ستظهر شاشتك'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر التفعيل: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyLiveWallpaper() async {
    setState(() {
      _busy = true;
      _liveBgTriggered = true;
    });
    try {
      final bgPath =
          await WallpaperRenderer.resolveWallpaperToFile(_currentWallpaper);
      await NativeBridge.applyLiveWallpaper(
        bgPath: bgPath,
        clockStyle: _cfg.clockStyle.name,
        clockSize: _cfg.clockSize,
        clockY: _cfg.clockY,
        scrimOpacity: _cfg.scrimOpacity,
        clockColor: _cfg.clockColorValue,
        showDate: _cfg.showDate,
        showSeconds: _cfg.showSeconds,
        showLogo: _cfg.showLogo,
        logoIcon: _cfg.logoIcon,
        logoText: _cfg.logoText,
        notificationStyle: _cfg.notificationStyle.name,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('اختر "تعيين الخلفية" ثم اختر شاشة القفل أو الشاشتين')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _liveBgTriggered = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تشغيل الخلفية الحيّة: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openTabSheet(int idx, String title) {
    setState(() => _tab = idx);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sCtx, setSheet) {
          _activeSheetSetter = setSheet;
          return DraggableScrollableSheet(
            initialChildSize: 0.62,
            minChildSize: 0.35,
            maxChildSize: 0.9,
            expand: false,
            builder: (_, controller) => ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xF01A1432), Color(0xF00F1224)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(
                      color: const Color(0x66A855F7),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                widget.onSaveConfig(_cfg);
                                Navigator.pop(ctx);
                              },
                              icon: const Icon(Icons.check_circle_rounded,
                                  color: Color(0xFF22D3EE)),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: Colors.white12, height: 1),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: controller,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                          child: _buildControls(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      _activeSheetSetter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final wp = _currentWallpaper;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: NeonPalette.screenBgGradient,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft ambient neon halos matching screenshot
            Positioned(
              top: 120,
              left: -80,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF22D3EE).withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 140,
              right: -70,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFA855F7).withValues(alpha: 0.18),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // Top Header: "Lock Studio" + glowing Preview & Save circle buttons
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Lock Studio',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        _neonCircleBtn(
                          icon: Icons.visibility_outlined,
                          tip: 'معاينة شاشة القفل الآن',
                          colors: const [Color(0xFF22D3EE), Color(0xFFA855F7)],
                          onTap: _busy
                              ? null
                              : () => _toggleFullOverlay(preview: true),
                        ),
                        const SizedBox(width: 10),
                        _neonCircleBtn(
                          icon: Icons.save_outlined,
                          tip: 'حفظ',
                          colors: const [Color(0xFF22D3EE), Color(0xFFD946EF)],
                          onTap: () {
                            widget.onSaveConfig(_cfg);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.verified_rounded, color: Color(0xFF2DD4BF), size: 20),
              SizedBox(width: 8),
              Text('تم حفظ التخصيص', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Centered Glowing Phone Preview Frame
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 6, 28, 16),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 9 / 19,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(34),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF22D3EE),
                                  Color(0xFF6366F1),
                                  Color(0xFFA855F7),
                                  Color(0xFFEC4899),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF22D3EE)
                                      .withValues(alpha: 0.24),
                                  blurRadius: 22,
                                  offset: const Offset(-6, -4),
                                ),
                                BoxShadow(
                                  color: const Color(0xFFD946EF)
                                      .withValues(alpha: 0.28),
                                  blurRadius: 24,
                                  offset: const Offset(6, 8),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(2.4),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A0914),
                                borderRadius: BorderRadius.circular(31.5),
                              ),
                              padding: const EdgeInsets.all(4.5),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(27),
                                child: RepaintBoundary(
                                  key: _exportKey,
                                  child: LockPreviewCard(
                                    wallpaper: wp,
                                    config: _cfg,
                                    now: _now,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Dual Toggle Pill Cards: "Enable Lock" & "Live BG"
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: _togglePillCard(
                            label: 'Enable Lock',
                            value: _overlayRunning,
                            activeColors: const [
                              Color(0xFF06B6D4),
                              Color(0xFF22D3EE),
                            ],
                            glowColor: const Color(0xFF22D3EE),
                            onTap: _busy
                                ? null
                                : () => _toggleFullOverlay(preview: false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _togglePillCard(
                            label: 'Live BG',
                            value: _liveBgTriggered,
                            activeColors: const [
                              Color(0xFF7C3AED),
                              Color(0xFFA855F7),
                            ],
                            glowColor: const Color(0xFFA855F7),
                            onTap: _busy ? null : _applyLiveWallpaper,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 4 Bottom Option Tiles: Style / Notifications / Logo / Wallpaper
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 98),
                    child: Row(
                      children: [
                        _optionTile(0, 'Style', Icons.brush_outlined),
                        const SizedBox(width: 8),
                        _optionTile(1, 'Notifications',
                            Icons.notifications_none_rounded),
                        const SizedBox(width: 8),
                        _optionTile(2, 'Logo', Icons.verified_outlined),
                        const SizedBox(width: 8),
                        _optionTile(3, 'Wallpaper', Icons.image_outlined),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _neonCircleBtn({
    required IconData icon,
    required String tip,
    required List<Color> colors,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            boxShadow: [
              BoxShadow(
                color: colors[1].withValues(alpha: 0.38),
                blurRadius: 12,
              ),
            ],
          ),
          padding: const EdgeInsets.all(1.5),
          child: Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF1A162D),
            ),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
        ),
      ),
    );
  }

  Widget _togglePillCard({
    required String label,
    required bool value,
    required List<Color> activeColors,
    required Color glowColor,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xC91A162E),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: value
                ? glowColor.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.14),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 44,
              height: 24,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(colors: activeColors),
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withValues(alpha: value ? 0.55 : 0.28),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Align(
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 19,
                  height: 19,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _optionTile(int idx, String label, IconData icon) {
    final active = _tab == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => _openTabSheet(idx, label),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: active
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF22D3EE), Color(0xFFA855F7)],
                  )
                : null,
            border: active
                ? null
                : Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 1.0,
                  ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: const Color(0xFF22D3EE).withValues(alpha: 0.26),
                      blurRadius: 12,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          padding: EdgeInsets.all(active ? 1.6 : 0),
          child: Container(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              color: active
                  ? const Color(0xE01F1C3A)
                  : const Color(0xBA1A162D),
              borderRadius: BorderRadius.circular(active ? 14.4 : 15),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: active
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.78),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: active
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.72),
                      fontSize: 11.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControls() {
    switch (_tab) {
      case 0:
        return _clockControls();
      case 1:
        return _notificationControls();
      case 2:
        return _logoAndShortcutControls();
      default:
        return _wallpaperPicker();
    }
  }

  Widget _clockControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('مكان الساعة (أعلى / أسفل)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('أعلى'),
              selected: _cfg.clockY <= 0.14,
              onSelected: (_) => _update(_cfg.copyWith(clockY: 0.06)),
            ),
            ChoiceChip(
              label: const Text('وسط'),
              selected: _cfg.clockY > 0.14 && _cfg.clockY < 0.42,
              onSelected: (_) => _update(_cfg.copyWith(clockY: 0.28)),
            ),
            ChoiceChip(
              label: const Text('أسفل'),
              selected: _cfg.clockY >= 0.42,
              onSelected: (_) => _update(_cfg.copyWith(clockY: 0.54)),
            ),
          ],
        ),
        Row(
          children: [
            const Text('الموضع'),
            Expanded(
              child: Slider(
                value: _cfg.clockY.clamp(0.04, 0.72),
                min: 0.04,
                max: 0.72,
                onChanged: (v) => _update(_cfg.copyWith(clockY: v)),
              ),
            ),
            Text('${(_cfg.clockY * 100).round()}%'),
          ],
        ),
        const SizedBox(height: 6),
        const Text('أنماط الساعة (10 أشكال)',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _clockStyleChip(LockClockStyle.stacked, 'مكدس'),
            _clockStyleChip(LockClockStyle.horizontal, 'أفقي'),
            _clockStyleChip(LockClockStyle.minimal, 'مينيمال'),
            _clockStyleChip(LockClockStyle.neon, 'نيون'),
            _clockStyleChip(LockClockStyle.analog, 'تناظري'),
            _clockStyleChip(LockClockStyle.glassPill, 'كبسولة زجاجية'),
            _clockStyleChip(LockClockStyle.outlined, 'مفرّغ'),
            _clockStyleChip(LockClockStyle.serifClassic, 'كلاسيكي'),
            _clockStyleChip(LockClockStyle.boldSplit, 'عريض مقسوم'),
            _clockStyleChip(LockClockStyle.compactBadge, 'شارة مدمجة'),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('الحجم'),
            Expanded(
              child: Slider(
                value: _cfg.clockSize,
                min: 28,
                max: 74,
                onChanged: (v) => _update(_cfg.copyWith(clockSize: v)),
              ),
            ),
            Text('${_cfg.clockSize.round()}'),
          ],
        ),
        Row(
          children: [
            const Text('تعتيم الخلفية'),
            Expanded(
              child: Slider(
                value: _cfg.scrimOpacity,
                min: 0.0,
                max: 0.65,
                onChanged: (v) => _update(_cfg.copyWith(scrimOpacity: v)),
              ),
            ),
            Text('${(_cfg.scrimOpacity * 100).round()}%'),
          ],
        ),
        const Text('المحاذاة', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('يمين'),
              selected: _cfg.clockAlign == TextAlign.right,
              onSelected: (_) =>
                  _update(_cfg.copyWith(clockAlign: TextAlign.right)),
            ),
            ChoiceChip(
              label: const Text('وسط'),
              selected: _cfg.clockAlign == TextAlign.center,
              onSelected: (_) =>
                  _update(_cfg.copyWith(clockAlign: TextAlign.center)),
            ),
            ChoiceChip(
              label: const Text('يسار'),
              selected: _cfg.clockAlign == TextAlign.left,
              onSelected: (_) =>
                  _update(_cfg.copyWith(clockAlign: TextAlign.left)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text('لون الساعة', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          children: _clockColors.map((c) {
            final selected = _cfg.clockColorValue == c;
            return GestureDetector(
              onTap: () => _update(_cfg.copyWith(clockColorValue: c)),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? Colors.amber : Colors.white24,
                    width: selected ? 3 : 1.2,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إظهار التاريخ'),
          value: _cfg.showDate,
          onChanged: (v) => _update(_cfg.copyWith(showDate: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إظهار الثواني'),
          value: _cfg.showSeconds,
          onChanged: (v) => _update(_cfg.copyWith(showSeconds: v)),
        ),
      ],
    );
  }

  Widget _clockStyleChip(LockClockStyle style, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _cfg.clockStyle == style,
      onSelected: (_) => _update(_cfg.copyWith(clockStyle: style)),
    );
  }

  Widget _notificationControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('نمط الإشعارات',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('أيقونات فقط'),
              selected: _cfg.notificationStyle == NotificationStyle.icons,
              onSelected: (_) => _update(
                  _cfg.copyWith(notificationStyle: NotificationStyle.icons)),
            ),
            ChoiceChip(
              label: const Text('بطاقات مدمجة'),
              selected: _cfg.notificationStyle == NotificationStyle.compact,
              onSelected: (_) => _update(
                  _cfg.copyWith(notificationStyle: NotificationStyle.compact)),
            ),
            ChoiceChip(
              label: const Text('مفصل'),
              selected: _cfg.notificationStyle == NotificationStyle.detailed,
              onSelected: (_) => _update(
                  _cfg.copyWith(notificationStyle: NotificationStyle.detailed)),
            ),
            ChoiceChip(
              label: const Text('مخفي'),
              selected: _cfg.notificationStyle == NotificationStyle.hidden,
              onSelected: (_) => _update(
                  _cfg.copyWith(notificationStyle: NotificationStyle.hidden)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Text('تعتيم البطاقات'),
            Expanded(
              child: Slider(
                value: _cfg.notificationOpacity,
                min: 0.1,
                max: 0.8,
                onChanged: (v) =>
                    _update(_cfg.copyWith(notificationOpacity: v)),
              ),
            ),
            Text('${(_cfg.notificationOpacity * 100).round()}%'),
          ],
        ),
      ],
    );
  }

  Widget _logoAndShortcutControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إظهار الشعار / التوقيع'),
          value: _cfg.showLogo,
          onChanged: (v) => _update(_cfg.copyWith(showLogo: v)),
        ),
        TextField(
          controller: _logoCtrl,
          decoration: const InputDecoration(
            labelText: 'نص الشعار أو اسمك',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => _update(_cfg.copyWith(logoText: v)),
        ),
        const SizedBox(height: 10),
        const Text('أيقونة الشعار',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: _logoIcons.map((ico) {
            return ChoiceChip(
              label: Text(ico, style: const TextStyle(fontSize: 16)),
              selected: _cfg.logoIcon == ico,
              onSelected: (_) => _update(_cfg.copyWith(logoIcon: ico)),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        const Text('اختصارات الأسفل',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('كاميرا / مصباح'),
              selected: _cfg.shortcuts == ShortcutPair.cameraFlash,
              onSelected: (_) =>
                  _update(_cfg.copyWith(shortcuts: ShortcutPair.cameraFlash)),
            ),
            ChoiceChip(
              label: const Text('هاتف / رسائل'),
              selected: _cfg.shortcuts == ShortcutPair.phoneMessages,
              onSelected: (_) =>
                  _update(_cfg.copyWith(shortcuts: ShortcutPair.phoneMessages)),
            ),
            ChoiceChip(
              label: const Text('مخفي'),
              selected: _cfg.shortcuts == ShortcutPair.none,
              onSelected: (_) =>
                  _update(_cfg.copyWith(shortcuts: ShortcutPair.none)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _wallpaperPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: widget.onAddFromGallery,
            icon: const Icon(Icons.add_photo_alternate_rounded),
            label: const Text('إضافة خلفية من المعرض'),
          ),
        ),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.allWallpapers.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final item = widget.allWallpapers[i];
              final selected = item.id == _cfg.selectedWallpaperId;
              return GestureDetector(
                onTap: () => _update(_cfg.copyWith(selectedWallpaperId: item.id)),
                child: Container(
                  width: 72,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: WallpaperView(item: item),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
