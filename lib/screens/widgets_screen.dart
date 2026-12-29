import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_models.dart';
import '../services/native_bridge.dart';

class WidgetsScreen extends StatefulWidget {
  final WidgetConfig config;
  final MemoriesConfig memoriesConfig;
  final int accentColorValue;
  final ValueChanged<WidgetConfig> onSaveConfig;
  final ValueChanged<MemoriesConfig> onSaveMemoriesConfig;

  const WidgetsScreen({
    super.key,
    required this.config,
    required this.memoriesConfig,
    required this.accentColorValue,
    required this.onSaveConfig,
    required this.onSaveMemoriesConfig,
  });

  @override
  State<WidgetsScreen> createState() => _WidgetsScreenState();
}

class _WidgetsScreenState extends State<WidgetsScreen> {
  late WidgetConfig _cfg;
  late MemoriesConfig _memCfg;
  late TextEditingController _titleCtrl;
  late TextEditingController _subCtrl;
  late TextEditingController _memTitleCtrl;
  int _memPreviewIdx = 0;
  final ImagePicker _picker = ImagePicker();
  int _battery = -1;
  DateTime _now = DateTime.now();
  Timer? _timer;
  bool _busy = false;
  int _activeTab = 0; // 0 = Clock widget, 1 = Music widget

  static const _logos = ['✦', '★', '☾', '⚡', '♥', '♛', '✿', '◈'];

  static const _widgetColors = <Map<String, String>>[
    {'hex': '#7C4DFF', 'name': 'بنفسجي'},
    {'hex': '#00E5FF', 'name': 'سماوي'},
    {'hex': '#3B82F6', 'name': 'أزرق'},
    {'hex': '#10B981', 'name': 'زمردي'},
    {'hex': '#F59E0B', 'name': 'ذهبي'},
    {'hex': '#F97316', 'name': 'برتقالي'},
    {'hex': '#EC4899', 'name': 'وردي'},
    {'hex': '#FFFFFF', 'name': 'أبيض'},
  ];

  static const _clockLayouts = <Map<String, String>>[
    {'key': 'samsungTransparent', 'label': 'سامسونج شفافة كبيرة'},
    {'key': 'horizontal', 'label': 'أفقي'},
    {'key': 'stacked', 'label': 'تكديس رأسي'},
    {'key': 'minimal', 'label': 'بسيط'},
    {'key': 'block', 'label': 'بلوك جديد'},
    {'key': 'dateFirst', 'label': 'التاريخ أولاً'},
  ];

  static const _clockThemes = <Map<String, String>>[
    {'key': 'transparent', 'label': 'شفاف'},
    {'key': 'clear_glass', 'label': 'زجاجي شفاف'},
    {'key': 'glass', 'label': 'زجاجي داكن'},
    {'key': 'dark', 'label': 'داكن'},
    {'key': 'light', 'label': 'فاتح'},
    {'key': 'block', 'label': 'بلوك بإطار'},
    {'key': 'neon', 'label': 'نيون'},
    {'key': 'gradient_purple', 'label': 'متدرج بنفسجي'},
    {'key': 'gradient_ocean', 'label': 'متدرج أزرق'},
    {'key': 'gradient_sunset', 'label': 'متدرج غروب'},
    {'key': 'gradient_emerald', 'label': 'متدرج زمردي'},
  ];

  static const _musicStyles = <Map<String, String>>[
    {'key': 'transparent', 'label': 'شفاف تماماً'},
    {'key': 'clear_glass', 'label': 'زجاجي شفاف'},
    {'key': 'glass', 'label': 'زجاجي داكن'},
    {'key': 'dark', 'label': 'داكن'},
    {'key': 'block', 'label': 'بلوك جديد'},
  ];

  @override
  void initState() {
    super.initState();
    _cfg = widget.config;
    _memCfg = widget.memoriesConfig;
    _titleCtrl = TextEditingController(text: _cfg.title);
    _subCtrl = TextEditingController(text: _cfg.subtitle);
    _memTitleCtrl = TextEditingController(text: _memCfg.title);
    _loadBattery();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _loadBattery() async {
    final level = await NativeBridge.getBatteryLevel();
    if (mounted) setState(() => _battery = level);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _titleCtrl.dispose();
    _subCtrl.dispose();
    _memTitleCtrl.dispose();
    super.dispose();
  }

  Color _parseHex(String hex) {
    final clean = hex.replaceFirst('#', '');
    final val = int.tryParse(clean, radix: 16);
    if (val == null) return Color(widget.accentColorValue);
    return Color(0xFF000000 | val);
  }

  void _update(WidgetConfig next) {
    setState(() => _cfg = next);
    widget.onSaveConfig(next);
  }

  Future<void> _pickWidgetBg({required bool isMusic}) async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/widget_bgs');
      if (!folder.existsSync()) folder.createSync(recursive: true);
      final tag = isMusic ? 'music' : 'clock';
      final ext = picked.path.contains('.')
          ? picked.path.split('.').last.toLowerCase()
          : 'jpg';
      final dest =
          File('${folder.path}/${tag}_${DateTime.now().millisecondsSinceEpoch}.$ext');
      await File(picked.path).copy(dest.path);
      // The selected image is now safely stored in app documents; discard the
      // image_picker cache copy to prevent repeated imports from accumulating.
      try {
        final pickerTemp = File(picked.path);
        if (await pickerTemp.exists()) await pickerTemp.delete();
      } catch (_) {}

      if (isMusic) {
        _update(_cfg.copyWith(musicBgImagePath: dest.path));
      } else {
        _update(_cfg.copyWith(bgImagePath: dest.path));
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تعيين صورة الخلفية للويدجت، اضغط تحديث لتطبيقها')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر اختيار الصورة: $e')),
        );
      }
    }
  }

  Future<void> _pushClockToNative({bool pin = false}) async {
    setState(() => _busy = true);
    try {
      final count = await NativeBridge.updateWidget(
        title: _cfg.title,
        subtitle: _cfg.subtitle,
        logo: _cfg.logo,
        style: _cfg.style,
        clockLayout: _cfg.clockLayout,
        musicWidgetStyle: _cfg.musicWidgetStyle,
        bgImagePath: _cfg.bgImagePath,
        bgDim: _cfg.bgDim,
        showDate: _cfg.showDate,
        showBattery: _cfg.showBattery,
        accentHex: _cfg.widgetAccentHex,
      );
      if (pin) {
        final ok = await NativeBridge.requestPinWidget();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ok
                  ? 'تم إرسال طلب إضافة ويدجت الساعة إلى الشاشة الرئيسية'
                  : 'اضغط مطوّلًا على الشاشة الرئيسية > الويدجتس > ستايل هوم - الساعة'),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(count > 0
                  ? 'تم تحديث $count ويدجت ساعة على الشاشة الرئيسية'
                  : 'تم حفظ الإعدادات. أضف الويدجت من زر الإضافة أدناه'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تحديث الويدجت: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pushMusicToNative({bool pin = false}) async {
    setState(() => _busy = true);
    try {
      final count = await NativeBridge.updateMusicWidget(
        style: _cfg.musicWidgetStyle,
        bgImagePath: _cfg.musicBgImagePath,
        bgDim: _cfg.musicBgDim,
        color1: _cfg.musicColor1,
        color2: _cfg.musicColor2,
        rainbow: _cfg.musicRainbow,
        bgOpacity: _cfg.musicBgOpacity,
      );
      if (pin) {
        final ok = await NativeBridge.requestPinMusicWidget();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ok
                  ? 'تم إرسال طلب إضافة ويدجت الأغاني الشفاف للشاشة الرئيسية'
                  : 'اضغط مطوّلًا على الشاشة الرئيسية > الويدجتس > ستايل هوم - الأغاني (شفاف)'),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(count > 0
                  ? 'تم تحديث $count ويدجت أغاني على الشاشة الرئيسية'
                  : 'تم حفظ نمط ويدجت الأغاني. أضفه من زر الإضافة أدناه'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تحديث ويدجت الأغاني: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _pad(int v) => v.toString().padLeft(2, '0');

  bool _fileExists(String? path) => path != null && path.isNotEmpty && File(path).existsSync();

  BoxDecoration _clockBgDecoration(Color accent, bool hasPhoto) {
    if (hasPhoto) {
      return BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
      );
    }
    switch (_cfg.style) {
      case 'transparent':
        return BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        );
      case 'clear_glass':
        return BoxDecoration(
          color: const Color(0x2EFFFFFF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x55FFFFFF)),
        );
      case 'glass':
        return BoxDecoration(
          color: const Color(0x88181B2A),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white38),
        );
      case 'light':
        return BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF8F9FC), Color(0xFFE5E9F4)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.black12),
        );
      case 'block':
        return BoxDecoration(
          color: const Color(0xFF1E1E2E),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent, width: 3),
        );
      case 'neon':
        return BoxDecoration(
          color: const Color(0xD9090B14),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: accent, width: 2),
          boxShadow: [
            BoxShadow(color: accent.withOpacity(0.4), blurRadius: 14),
          ],
        );
      case 'accent':
      case 'gradient_purple':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF7C4DFF), Color(0xFFC026D3)],
          ),
          borderRadius: BorderRadius.circular(24),
        );
      case 'gradient_ocean':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0284C7), Color(0xFF1E3A8A)],
          ),
          borderRadius: BorderRadius.circular(24),
        );
      case 'gradient_sunset':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF97316), Color(0xFFDB2777)],
          ),
          borderRadius: BorderRadius.circular(24),
        );
      case 'gradient_emerald':
        return BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF059669), Color(0xFF0F766E)],
          ),
          borderRadius: BorderRadius.circular(24),
        );
      default:
        return BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF191926), Color(0xFF0E0E14)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white24),
        );
    }
  }

  BoxDecoration _musicBgDecoration(Color accent, bool hasPhoto) {
    if (hasPhoto) {
      return BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
      );
    }
    switch (_cfg.musicWidgetStyle) {
      case 'clear_glass':
        return BoxDecoration(
          color: const Color(0x2EFFFFFF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x55FFFFFF)),
        );
      case 'glass':
        return BoxDecoration(
          color: const Color(0x88181B2A),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white38),
        );
      case 'dark':
        return BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF191926), Color(0xFF0E0E14)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white24),
        );
      case 'block':
        return BoxDecoration(
          color: const Color(0xFF1E1E2E),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent, width: 3),
        );
      default:
        return BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        );
    }
  }

  Widget _buildClockPreviewContent(Color accent, bool hasPhoto) {
    final isLight = !hasPhoto && _cfg.style == 'light';
    final isGradient = !hasPhoto && (_cfg.style.startsWith('gradient_') || _cfg.style == 'accent');
    final fg = isLight
        ? const Color(0xFF18181B)
        : (!hasPhoto && _cfg.style == 'neon'
            ? accent
            : (_cfg.clockLayout == 'samsungTransparent'
                ? const Color(0xE6FFFFFF)
                : Colors.white));
    final subFg = isLight ? const Color(0xFF52525B) : const Color(0xE0FFFFFF);
    final badgeFg = (isGradient || hasPhoto) ? Colors.white : accent;
    final hh = _pad(_now.hour);
    final mm = _pad(_now.minute);
    final dateStr = '${_now.day}/${_now.month}/${_now.year}';
    final batStr = _battery >= 0 ? '$_battery%' : '--%';
    final shadows = (hasPhoto || _cfg.style == 'transparent' || _cfg.clockLayout == 'samsungTransparent')
        ? const [Shadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 2))]
        : null;

    switch (_cfg.clockLayout) {
      case 'samsungTransparent':
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$hh:$mm',
                style: TextStyle(
                  color: fg,
                  fontSize: 62,
                  fontWeight: FontWeight.w300,
                  letterSpacing: 1.5,
                  height: 1.0,
                  shadows: shadows,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_cfg.showDate)
                    Text(dateStr, style: TextStyle(color: subFg, fontSize: 14, fontWeight: FontWeight.w500, shadows: shadows)),
                  if (_cfg.showBattery)
                    Text(' • $batStr', style: TextStyle(color: badgeFg, fontSize: 12, fontWeight: FontWeight.bold, shadows: shadows)),
                ],
              ),
              if (_cfg.title.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(_cfg.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: subFg.withOpacity(0.8), fontSize: 11, shadows: shadows)),
                ),
            ],
          ),
        );

      case 'stacked':
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_cfg.logo.isNotEmpty)
                Text(_cfg.logo, style: TextStyle(color: badgeFg, fontSize: 15, fontWeight: FontWeight.bold)),
              Text(hh, style: TextStyle(color: fg, fontSize: 44, fontWeight: FontWeight.w800, height: 0.9, shadows: shadows)),
              Text(mm, style: TextStyle(color: subFg, fontSize: 44, fontWeight: FontWeight.w800, height: 0.9, shadows: shadows)),
              if (_cfg.showDate)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(dateStr, style: TextStyle(color: subFg, fontSize: 12, shadows: shadows)),
                ),
              if (_cfg.showBattery)
                Text(batStr, style: TextStyle(color: badgeFg, fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ),
        );

      case 'minimal':
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$hh:$mm', style: TextStyle(color: fg, fontSize: 50, fontWeight: FontWeight.w800, height: 1.0, shadows: shadows)),
              if (_cfg.showDate)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(dateStr, style: TextStyle(color: subFg, fontSize: 13, shadows: shadows)),
                ),
              if (_cfg.subtitle.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(_cfg.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: subFg, fontSize: 11, shadows: shadows)),
                ),
            ],
          ),
        );

      case 'block':
        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(_cfg.logo, style: TextStyle(color: badgeFg, fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(_cfg.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 13, shadows: shadows)),
                      ),
                    ],
                  ),
                  if (_cfg.showDate)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(dateStr, style: TextStyle(color: subFg, fontSize: 12, shadows: shadows)),
                    ),
                  Text(_cfg.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: subFg, fontSize: 11, shadows: shadows)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$hh:$mm', style: TextStyle(color: fg, fontSize: 38, fontWeight: FontWeight.w800, height: 1.0, shadows: shadows)),
                if (_cfg.showBattery)
                  Text(batStr, style: TextStyle(color: badgeFg, fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        );

      case 'dateFirst':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(_cfg.logo, style: TextStyle(color: badgeFg, fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(_cfg.showDate ? dateStr : _cfg.title, style: TextStyle(color: subFg, fontWeight: FontWeight.bold, fontSize: 13, shadows: shadows)),
                ),
                if (_cfg.showBattery)
                  Text(batStr, style: TextStyle(color: badgeFg, fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 4),
            Text('$hh:$mm', style: TextStyle(color: fg, fontSize: 46, fontWeight: FontWeight.w800, height: 1.0, shadows: shadows)),
            Text(_cfg.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: subFg, fontSize: 12, shadows: shadows)),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(_cfg.logo, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: badgeFg)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_cfg.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 15, shadows: shadows)),
                ),
                if (_cfg.showBattery)
                  Text(batStr, style: TextStyle(color: badgeFg, fontWeight: FontWeight.bold, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 8),
            Text('$hh:$mm', style: TextStyle(color: fg, fontSize: 42, fontWeight: FontWeight.w800, height: 1.0, shadows: shadows)),
            if (_cfg.showDate)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(dateStr, style: TextStyle(color: subFg, fontSize: 12, shadows: shadows)),
              ),
            const SizedBox(height: 6),
            Text(_cfg.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: subFg, fontSize: 13, shadows: shadows)),
          ],
        );
    }
  }

  Widget _wrapWithPhotoPreview({
    required String? imagePath,
    required double dim,
    required BoxDecoration decoration,
    required EdgeInsets padding,
    required Widget child,
  }) {
    final hasPhoto = _fileExists(imagePath);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          if (hasPhoto)
            Positioned.fill(
              child: Image.file(
                File(imagePath!),
                fit: BoxFit.cover,
              ),
            ),
          if (hasPhoto)
            Positioned.fill(
              child: Container(color: Colors.black.withOpacity(dim)),
            ),
          Container(
            width: double.infinity,
            padding: padding,
            decoration: decoration,
            child: child,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = _parseHex(_cfg.widgetAccentHex);

    return Scaffold(
      appBar: AppBar(title: const Text('استوديو الويدجتس')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.access_time_rounded, size: 18),
                label: Text('الساعة', style: TextStyle(fontSize: 12)),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.music_note_rounded, size: 18),
                label: Text('الأغاني', style: TextStyle(fontSize: 12)),
              ),
              ButtonSegment(
                value: 2,
                icon: Icon(Icons.photo_library_rounded, size: 18),
                label: Text('الذكريات', style: TextStyle(fontSize: 12)),
              ),
            ],
            selected: {_activeTab},
            onSelectionChanged: (s) => setState(() => _activeTab = s.first),
          ),
          const SizedBox(height: 16),
          if (_activeTab == 0)
            _buildClockTab(accent)
          else if (_activeTab == 1)
            _buildMusicTab(accent)
          else
            _buildMemoriesTab(),
        ],
      ),
    );
  }

  Widget _buildClockTab(Color accent) {
    final hasPhoto = _fileExists(_cfg.bgImagePath);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3B1D5E), Color(0xFF0E3A5C), Color(0xFF1A1038)],
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: _wrapWithPhotoPreview(
            imagePath: _cfg.bgImagePath,
            dim: _cfg.bgDim,
            decoration: _clockBgDecoration(accent, hasPhoto),
            padding: const EdgeInsets.all(18),
            child: _buildClockPreviewContent(accent, hasPhoto),
          ),
        ),
        const SizedBox(height: 16),
        const Text('تخطيط الساعة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: _clockLayouts.map((item) {
            final key = item['key']!;
            return ChoiceChip(
              label: Text(item['label']!),
              selected: _cfg.clockLayout == key,
              onSelected: (_) => _update(_cfg.copyWith(clockLayout: key)),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        const Text('صورة خلفية الويدجت (من جهازك)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _pickWidgetBg(isMusic: false),
                icon: const Icon(Icons.image_rounded),
                label: Text(hasPhoto ? 'تغيير صورة الخلفية' : 'اختيار صورة للويدجت'),
              ),
            ),
            if (hasPhoto) ...[
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'إزالة الصورة',
                onPressed: () => _update(_cfg.copyWith(clearBgImage: true)),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ],
        ),
        if (hasPhoto) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Text('تعتيم الصورة', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _cfg.bgDim,
                  min: 0.0,
                  max: 0.75,
                  onChanged: (v) => _update(_cfg.copyWith(bgDim: v)),
                ),
              ),
              Text('${(_cfg.bgDim * 100).round()}%', style: const TextStyle(fontSize: 12)),
            ],
          ),
        ],
        const SizedBox(height: 14),
        const Text('نمط الخلفية (شفاف • داكن • بلوك • ألوان)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: _clockThemes.map((item) {
            final key = item['key']!;
            return ChoiceChip(
              label: Text(item['label']!),
              selected: !hasPhoto && _cfg.style == key,
              onSelected: (_) => _update(_cfg.copyWith(style: key, clearBgImage: true)),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        const Text('لون التمييز والساعة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: _widgetColors.map((c) {
            final hex = c['hex']!;
            final color = _parseHex(hex);
            final selected = _cfg.widgetAccentHex.toUpperCase() == hex;
            return InkWell(
              onTap: () => _update(_cfg.copyWith(widgetAccentHex: hex)),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? Colors.white : Colors.white24,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check, size: 18, color: hex == '#FFFFFF' ? Colors.black : Colors.white)
                    : null,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'العنوان / الاسم',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => _update(_cfg.copyWith(title: v)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _subCtrl,
          decoration: const InputDecoration(
            labelText: 'النص الفرعي',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => _update(_cfg.copyWith(subtitle: v)),
        ),
        const SizedBox(height: 14),
        const Text('شعار الويدجت', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _logos.map((l) {
            return ChoiceChip(
              label: Text(l, style: const TextStyle(fontSize: 16)),
              selected: _cfg.logo == l,
              onSelected: (_) => _update(_cfg.copyWith(logo: l)),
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
          title: const Text('إظهار نسبة البطارية الحقيقية'),
          value: _cfg.showBattery,
          onChanged: (v) => _update(_cfg.copyWith(showBattery: v)),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : () => _pushClockToNative(pin: true),
          icon: const Icon(Icons.add_box_rounded),
          label: const Text('إضافة ويدجت الساعة للشاشة الرئيسية'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _pushClockToNative(pin: false),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('تحديث ويدجت الساعة المثبّت الآن'),
        ),
      ],
    );
  }

  Widget _buildMusicTab(Color accent) {
    final hasPhoto = _fileExists(_cfg.musicBgImagePath);
    final c1 = Color(_cfg.musicColor1);
    final c2 = Color(_cfg.musicColor2);
    final useSpectrum = !hasPhoto &&
        (_cfg.musicRainbow ||
            _cfg.musicWidgetStyle == 'spectrum' ||
            _cfg.musicWidgetStyle == 'gradient');
    final op = _cfg.musicBgOpacity.clamp(0.0, 1.0);

    final BoxDecoration previewDeco = hasPhoto
        ? _musicBgDecoration(accent, true)
        : useSpectrum
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _cfg.musicRainbow
                      ? [
                          const Color(0xFFFF3B7F).withValues(alpha: op),
                          const Color(0xFFFF9800).withValues(alpha: op),
                          const Color(0xFFFFEB3B).withValues(alpha: op),
                          const Color(0xFF00E676).withValues(alpha: op),
                          const Color(0xFF00B0FF).withValues(alpha: op),
                          const Color(0xFF7C4DFF).withValues(alpha: op),
                        ]
                      : [
                          c1.withValues(alpha: op),
                          c2.withValues(alpha: op),
                        ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: (op * 0.45).clamp(0.18, 0.55)),
                  width: 1.4,
                ),
              )
            : _musicBgDecoration(accent, false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live Music Widget Preview (no redundant bottom nav bar)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF23133D), Color(0xFF0E2942), Color(0xFF140D28)],
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: _wrapWithPhotoPreview(
            imagePath: _cfg.musicBgImagePath,
            dim: _cfg.musicBgDim,
            decoration: previewDeco,
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00E5FF), Color(0xFFEC4899)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white38),
                      ),
                      child: const Text('♪',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ستايل هوم • الأغاني',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                            ),
                          ),
                          const Text(
                            'كلمات الأغنية بتظهر هنا لايف...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xE6FFFFFF),
                              fontSize: 11,
                              shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: const LinearProgressIndicator(
                              value: 0.45,
                              minHeight: 4.5,
                              color: Color(0xFFFF5AC8),
                              backgroundColor: Colors.white24,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('01:24',
                                  style: TextStyle(color: Colors.white70, fontSize: 9)),
                              Text('03:18',
                                  style: TextStyle(color: Colors.white70, fontSize: 9)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _miniWidgetBtn('🔀', 32, 30),
                    const SizedBox(width: 6),
                    _miniWidgetBtn('⏮', 32, 30),
                    const SizedBox(width: 8),
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFFFF4DA6), Color(0xFF9C4DFF)],
                        ),
                      ),
                      child: const Text('❚❚',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 8),
                    _miniWidgetBtn('⏭', 32, 30),
                    const SizedBox(width: 6),
                    _miniWidgetBtn('🔁', 32, 30),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Column(
                    children: [
                      _PreviewQueueRow(title: 'الأغنية القادمة', tag: 'التالي'),
                      SizedBox(height: 4),
                      _PreviewQueueRow(title: 'الأغنية اللي بعدها', tag: 'بعدها'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Free Spectrum Color Picker (ألوان الطيف)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Theme.of(context).colorScheme.surfaceContainerHigh.withValues(alpha: 0.72),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('ألوان الطيف (دمج لونين أو قوس قزح)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const Spacer(),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c1,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c2,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('وضع قوس قزح (Rainbow)',
                    style: TextStyle(fontSize: 13)),
                value: _cfg.musicRainbow,
                onChanged: (v) => _update(_cfg.copyWith(
                  musicRainbow: v,
                  musicWidgetStyle: 'spectrum',
                  clearMusicBgImage: true,
                )),
              ),
              if (!_cfg.musicRainbow) ...[
                const SizedBox(height: 4),
                const Text('حرّك صباعك لاختيار لون 1:', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 6),
                _HueSlider(
                  color: c1,
                  onChanged: (col) => _update(_cfg.copyWith(
                    musicColor1: col.toARGB32(),
                    musicWidgetStyle: 'spectrum',
                    clearMusicBgImage: true,
                  )),
                ),
                const SizedBox(height: 10),
                const Text('حرّك صباعك لاختيار لون 2 (للدمج):', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 6),
                _HueSlider(
                  color: c2,
                  onChanged: (col) => _update(_cfg.copyWith(
                    musicColor2: col.toARGB32(),
                    musicWidgetStyle: 'spectrum',
                    clearMusicBgImage: true,
                  )),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('شفافية الخلفية:', style: TextStyle(fontSize: 12.5)),
                  Expanded(
                    child: Slider(
                      value: op,
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      onChanged: (v) => _update(_cfg.copyWith(musicBgOpacity: v)),
                    ),
                  ),
                  Text('${(op * 100).round()}%', style: const TextStyle(fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('صورة خلفية ويدجت الأغاني (اختياري)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _pickWidgetBg(isMusic: true),
                icon: const Icon(Icons.image_rounded),
                label: Text(hasPhoto ? 'تغيير صورة الخلفية' : 'اختيار صورة لويدجت الأغاني'),
              ),
            ),
            if (hasPhoto) ...[
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'إزالة الصورة',
                onPressed: () => _update(_cfg.copyWith(clearMusicBgImage: true)),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ],
        ),
        if (hasPhoto) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Text('تعتيم الصورة', style: TextStyle(fontSize: 13)),
              Expanded(
                child: Slider(
                  value: _cfg.musicBgDim,
                  min: 0.0,
                  max: 0.75,
                  onChanged: (v) => _update(_cfg.copyWith(musicBgDim: v)),
                ),
              ),
              Text('${(_cfg.musicBgDim * 100).round()}%', style: const TextStyle(fontSize: 12)),
            ],
          ),
        ],
        const SizedBox(height: 12),
        const Text('أنماط سريعة لويدجت الأغاني',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('ألوان الطيف'),
              selected: !hasPhoto && _cfg.musicWidgetStyle == 'spectrum',
              onSelected: (_) => _update(_cfg.copyWith(
                  musicWidgetStyle: 'spectrum', clearMusicBgImage: true)),
            ),
            ..._musicStyles.map((item) {
              final key = item['key']!;
              return ChoiceChip(
                label: Text(item['label']!),
                selected: !hasPhoto && _cfg.musicWidgetStyle == key && !_cfg.musicRainbow,
                onSelected: (_) => _update(_cfg.copyWith(
                    musicWidgetStyle: key,
                    musicRainbow: false,
                    clearMusicBgImage: true)),
              );
            }),
          ],
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : () => _pushMusicToNative(pin: true),
          icon: const Icon(Icons.add_box_rounded),
          label: const Text('إضافة ويدجت الأغاني للشاشة الرئيسية'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _pushMusicToNative(pin: false),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('تحديث ويدجت الأغاني المثبّت الآن'),
        ),
      ],
    );
  }

  Widget _miniWidgetBtn(String glyph, double w, double h) {
    return Container(
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(glyph, style: const TextStyle(color: Colors.white, fontSize: 12)),
    );
  }

  void _updateMem(MemoriesConfig next) {
    setState(() {
      _memCfg = next;
      if (_memCfg.imagePaths.isEmpty) {
        _memPreviewIdx = 0;
      } else {
        _memPreviewIdx = _memPreviewIdx % _memCfg.imagePaths.length;
      }
    });
    widget.onSaveMemoriesConfig(next);
  }

  Future<void> _pickMemoriesPhotos() async {
    try {
      final picked = await _picker.pickMultiImage(
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (picked.isEmpty) return;
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/memories_photos');
      if (!folder.existsSync()) folder.createSync(recursive: true);

      final added = <String>[];
      for (final x in picked) {
        final ext = x.path.contains('.')
            ? x.path.split('.').last.toLowerCase()
            : 'jpg';
        final dest = File(
          '${folder.path}/mem_${DateTime.now().microsecondsSinceEpoch}.$ext',
        );
        await File(x.path).copy(dest.path);
        added.add(dest.path);
        // The permanent copy is in memories_photos; remove the picker cache.
        try {
          final pickerTemp = File(x.path);
          if (await pickerTemp.exists()) await pickerTemp.delete();
        } catch (_) {}
      }
      _updateMem(_memCfg.copyWith(imagePaths: [..._memCfg.imagePaths, ...added]));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تمت إضافة ${added.length} صورة للذكريات')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر إضافة الصور: $e')),
        );
      }
    }
  }

  Future<void> _pushMemoriesToNative({bool pin = false}) async {
    setState(() => _busy = true);
    try {
      final count = await NativeBridge.updateMemoriesWidget(
        title: _memCfg.title,
        style: _memCfg.style,
        intervalMinutes: _memCfg.intervalMinutes,
        paths: _memCfg.imagePaths,
      );
      if (pin) {
        final ok = await NativeBridge.requestPinMemoriesWidget();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ok
                  ? 'تم إرسال طلب إضافة ويدجت الذكريات الشفاف للشاشة الرئيسية'
                  : 'اضغط مطوّلًا على الشاشة الرئيسية > الويدجتس > ستايل هوم - الذكريات (شفاف)'),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(count > 0
                  ? 'تم تحديث $count ويدجت ذكريات على الشاشة الرئيسية'
                  : 'تم حفظ إعدادات الذكريات. أضف الويدجت من زر الإضافة أدناه'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تحديث ويدجت الذكريات: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildMemoriesTab() {
    final validPaths =
        _memCfg.imagePaths.where((p) => File(p).existsSync()).toList();
    final curIdx =
        validPaths.isEmpty ? 0 : (_memPreviewIdx % validPaths.length);
    final hasImg = validPaths.isNotEmpty;

    const memStyles = [
      {'key': 'transparent', 'label': 'شفاف تماماً'},
      {'key': 'clear_glass', 'label': 'زجاجي شفاف'},
      {'key': 'glass', 'label': 'زجاجي داكن'},
      {'key': 'dark', 'label': 'داكن'},
    ];

    const intervals = [
      {'min': 0, 'label': 'يدوي فقط'},
      {'min': 5, 'label': 'كل 5 د'},
      {'min': 15, 'label': 'كل 15 د'},
      {'min': 30, 'label': 'كل 30 د'},
      {'min': 60, 'label': 'كل ساعة'},
      {'min': 1440, 'label': 'كل يوم'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 220,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3B1D5E), Color(0xFF0E3A5C), Color(0xFF1A1038)],
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasImg)
                  Image.file(File(validPaths[curIdx]), fit: BoxFit.cover)
                else
                  Container(
                    color: _memCfg.style == 'transparent'
                        ? Colors.transparent
                        : const Color(0x2EFFFFFF),
                    alignment: Alignment.center,
                    child: const Text(
                      'أضف صور ذكرياتك لتبدأ التقليب ✨',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
                if (hasImg)
                  Container(color: Colors.black.withOpacity(0.14)),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0x44FFFFFF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0x66FFFFFF)),
                        ),
                        child: Text(
                          hasImg
                              ? '✨ ${_memCfg.title} • ${curIdx + 1}/${validPaths.length}'
                              : '✨ ${_memCfg.title}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 4)
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          InkWell(
                            onTap: hasImg
                                ? () => setState(() => _memPreviewIdx =
                                    (curIdx - 1 + validPaths.length) %
                                        validPaths.length)
                                : null,
                            child: Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0x44FFFFFF),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: const Color(0x66FFFFFF)),
                              ),
                              child: const Text('‹',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'اضغط ‹ › للتقليب',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xE6FFFFFF),
                                fontSize: 11,
                                shadows: [
                                  Shadow(color: Colors.black54, blurRadius: 4)
                                ],
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: hasImg
                                ? () => setState(() => _memPreviewIdx =
                                    (curIdx + 1) % validPaths.length)
                                : null,
                            child: Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0x44FFFFFF),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: const Color(0x66FFFFFF)),
                              ),
                              child: const Text('›',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.tonalIcon(
          onPressed: _pickMemoriesPhotos,
          icon: const Icon(Icons.add_photo_alternate_rounded),
          label: Text(validPaths.isEmpty
              ? 'إضافة صور الذكريات (متعدد)'
              : 'إضافة صور أكتر (${validPaths.length} صورة)'),
        ),
        if (validPaths.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: validPaths.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                return Stack(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _memPreviewIdx = i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          File(validPaths[i]),
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () {
                          final copy = List<String>.from(_memCfg.imagePaths)
                            ..remove(validPaths[i]);
                          _updateMem(_memCfg.copyWith(imagePaths: copy));
                        },
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.black87,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close,
                              size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _memTitleCtrl,
          decoration: const InputDecoration(
            labelText: 'عنوان الذكريات',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => _updateMem(_memCfg.copyWith(title: v)),
        ),
        const SizedBox(height: 14),
        const Text('خلفية ويدجت الذكريات',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: memStyles.map((item) {
            final key = item['key']!;
            return ChoiceChip(
              label: Text(item['label']!),
              selected: _memCfg.style == key,
              onSelected: (_) => _updateMem(_memCfg.copyWith(style: key)),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        const Text('سرعة تقليب الصور تلقائياً',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: intervals.map((item) {
            final mins = item['min'] as int;
            return ChoiceChip(
              label: Text(item['label'] as String),
              selected: _memCfg.intervalMinutes == mins,
              onSelected: (_) =>
                  _updateMem(_memCfg.copyWith(intervalMinutes: mins)),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : () => _pushMemoriesToNative(pin: true),
          icon: const Icon(Icons.add_box_rounded),
          label: const Text('إضافة ويدجت الذكريات الشفاف للشاشة الرئيسية'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _pushMemoriesToNative(pin: false),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('تحديث ويدجت الذكريات المثبّت الآن'),
        ),
      ],
    );
  }
}


class _PreviewQueueRow extends StatelessWidget {
  final String title;
  final String tag;
  const _PreviewQueueRow({required this.title, required this.tag});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Text('▶', style: TextStyle(color: Colors.white, fontSize: 9)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ),
        Text(tag, style: const TextStyle(color: Colors.white70, fontSize: 9.5)),
      ],
    );
  }
}

class _HueSlider extends StatelessWidget {
  final Color color;
  final ValueChanged<Color> onChanged;

  const _HueSlider({required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(color);
    final hue = hsv.hue.clamp(0.0, 360.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth > 0 ? constraints.maxWidth : 240.0;
        void updateAt(double dx) {
          final t = (dx / w).clamp(0.0, 1.0);
          onChanged(HSVColor.fromAHSV(1.0, t * 360.0, 0.85, 1.0).toColor());
        }

        return GestureDetector(
          onHorizontalDragUpdate: (d) => updateAt(d.localPosition.dx),
          onTapDown: (d) => updateAt(d.localPosition.dx),
          child: SizedBox(
            height: 28,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFF0000),
                        Color(0xFFFFFF00),
                        Color(0xFF00FF00),
                        Color(0xFF00FFFF),
                        Color(0xFF0000FF),
                        Color(0xFFFF00FF),
                        Color(0xFFFF0000),
                      ],
                    ),
                    border: Border.all(color: Colors.white30),
                  ),
                ),
                Positioned(
                  left: ((hue / 360.0) * (w - 22)).clamp(0.0, (w - 22).clamp(0.0, w)),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: const [
                        BoxShadow(color: Colors.black38, blurRadius: 4),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
