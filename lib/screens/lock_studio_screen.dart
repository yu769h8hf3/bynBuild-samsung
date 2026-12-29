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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final wp = _currentWallpaper;

    return Scaffold(
      appBar: AppBar(
        title: const Text('استوديو الساعة وشاشة القفل'),
        actions: [
          IconButton(
            tooltip: 'معاينة شاشة القفل الآن',
            onPressed: _busy ? null : () => _toggleFullOverlay(preview: true),
            icon: const Icon(Icons.visibility_rounded),
          ),
          IconButton(
            tooltip: 'حفظ',
            onPressed: () {
              widget.onSaveConfig(_cfg);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم حفظ التخصيص')),
              );
            },
            icon: const Icon(Icons.save_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 19,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: cs.outlineVariant,
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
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
          Expanded(
            flex: 5,
            child: Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top:
                      BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_rounded, size: 15, color: cs.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'الخلفية الحيّة وشاشة القفل متاحتان من هنا',
                            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                          ),
                        ),
                        if (_overlayRunning)
                          const Chip(
                            visualDensity: VisualDensity.compact,
                            avatar: Icon(Icons.lock_clock_rounded, size: 14),
                            label: Text('القفل يعمل', style: TextStyle(fontSize: 10)),
                          ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        _tabBtn(0, 'الساعة والمكان', Icons.access_time_rounded),
                        _tabBtn(1, 'الإشعارات', Icons.notifications_rounded),
                        _tabBtn(2, 'الشعار', Icons.auto_awesome_rounded),
                        _tabBtn(3, 'الخلفية', Icons.wallpaper_rounded),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: _buildControls(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _toggleFullOverlay(preview: false),
                            icon: Icon(
                              _overlayRunning
                                  ? Icons.stop_circle_rounded
                                  : Icons.lock_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _overlayRunning
                                  ? 'إيقاف شاشة القفل'
                                  : 'تشغيل شاشة القفل',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _applyLiveWallpaper,
                            icon: const Icon(Icons.wallpaper_rounded, size: 16),
                            label: const Text('تعيين خلفية حيّة'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(int idx, String label, IconData icon) {
    final selected = _tab == idx;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        avatar: Icon(icon, size: 16),
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _tab = idx),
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
