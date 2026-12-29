import 'dart:ui' as ui;
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_models.dart';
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
    setState(() => _busy = true);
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xE61A1432), Color(0xE60F1224)],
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
                                color: Color(0xFFC084FC)),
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
      backgroundColor: const Color(0xFF0A0816),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Fast lightweight neon atmospheric backdrop (zero GPU lag)
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF140D2A), Color(0xFF0A0818), Color(0xFF0B132B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.85, 0.35),
                  radius: 1.0,
                  colors: [
                    const Color(0xFF0EA5E9).withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.9, 0.42),
                  radius: 1.0,
                  colors: [
                    const Color(0xFFD946EF).withValues(alpha: 0.30),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Main layout matching the neon glassmorphic Lock Studio design
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Frosted Glass Top Header Pill
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0x551F1938),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            // Glowing Couple Avatar
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFC026D3),
                                    Color(0xFF6366F1)
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFA855F7)
                                        .withValues(alpha: 0.5),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/characters/anime_couple.gif',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.lock_rounded,
                                      color: Color(0xFFD946EF), size: 22),
                                  SizedBox(width: 8),
                                  Text(
                                    'استوديو القفل',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                      shadows: [
                                        Shadow(
                                          color: Color(0x88A855F7),
                                          blurRadius: 10,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Quick Preview & Save circular buttons
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _headerCircleBtn(
                                  Icons.visibility_rounded,
                                  'معاينة شاشة القفل الآن',
                                  _busy
                                      ? null
                                      : () =>
                                          _toggleFullOverlay(preview: true),
                                ),
                                const SizedBox(width: 4),
                                _headerCircleBtn(
                                  Icons.save_rounded,
                                  'حفظ',
                                  () {
                                    widget.onSaveConfig(_cfg);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text('تم حفظ التخصيص')),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Center Glowing Phone Lock-Screen Preview
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(26, 6, 26, 10),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 9 / 19,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            border: Border.all(
                              color: const Color(0xFF9333EA),
                              width: 2.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7C3AED)
                                    .withValues(alpha: 0.45),
                                blurRadius: 26,
                                spreadRadius: 1,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.55),
                                blurRadius: 22,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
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

                // Vibrant Dual Gradient Pill Action Buttons
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _gradientActionBtn(
                          label: _overlayRunning
                              ? 'إيقاف شاشة القفل'
                              : 'تفعيل شاشة القفل',
                          icon: _overlayRunning
                              ? Icons.stop_circle_rounded
                              : Icons.lock_rounded,
                          colors: _overlayRunning
                              ? const [Color(0xFFEF4444), Color(0xFFB91C1C)]
                              : const [Color(0xFF2563EB), Color(0xFF0284C7)],
                          glowColor: _overlayRunning
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF38BDF8),
                          onTap: _busy
                              ? null
                              : () => _toggleFullOverlay(preview: false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _gradientActionBtn(
                          label: 'خلفية حيّة',
                          icon: Icons.image_outlined,
                          colors: const [Color(0xFF9333EA), Color(0xFFC026D3)],
                          glowColor: const Color(0xFFD946EF),
                          onTap: _busy ? null : _applyLiveWallpaper,
                        ),
                      ),
                    ],
                  ),
                ),

                // 4 Frosted Glass Quick-Option Cards
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 96),
                  child: Row(
                    children: [
                      _glassTile(0, 'الساعة والمكان', Icons.access_time_filled_rounded),
                      const SizedBox(width: 8),
                      _glassTile(1, 'الإشعارات', Icons.notifications_rounded),
                      const SizedBox(width: 8),
                      _glassTile(2, 'الشعار', Icons.stars_rounded),
                      const SizedBox(width: 8),
                      _glassTile(3, 'الخلفية', Icons.palette_rounded),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerCircleBtn(IconData icon, String tip, VoidCallback? onTap) {
    return Tooltip(
      message: tip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }

  Widget _gradientActionBtn({
    required String label,
    required IconData icon,
    required List<Color> colors,
    required Color glowColor,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.28),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: glowColor.withValues(alpha: 0.36),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 19),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glassTile(int idx, String label, IconData icon) {
    final active = _tab == idx;
    return Expanded(
      child: InkWell(
        onTap: () => _openTabSheet(idx, label),
        borderRadius: BorderRadius.circular(18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: Container(
              height: 70,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: active
                    ? const Color(0x664C1D95)
                    : const Color(0x55221C3A),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: active
                      ? const Color(0xFFD946EF)
                      : Colors.white.withValues(alpha: 0.16),
                  width: active ? 1.4 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 22,
                    color: active ? const Color(0xFFF0ABFC) : Colors.white,
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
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
