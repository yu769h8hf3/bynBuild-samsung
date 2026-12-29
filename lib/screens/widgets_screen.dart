import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
import '../services/native_bridge.dart';

/// Widgets Studio — Music Widget ONLY (Clock & Memories tabs removed per user request).
/// Mirrors the exact frosted-glass neon widget design from 1000107468.jpg.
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
  final ImagePicker _picker = ImagePicker();
  bool _busy = false;

  static const _widgetModes = <Map<String, String>>[
    {'key': 'glass', 'label': 'زجاجي نيون'},
    {'key': 'gradient', 'label': 'تدرّج ألوان'},
    {'key': 'dark', 'label': 'داكن'},
  ];

  @override
  void initState() {
    super.initState();
    _cfg = widget.config;
  }

  void _update(WidgetConfig next) {
    setState(() => _cfg = next);
    widget.onSaveConfig(next);
  }

  Future<void> _pickMusicBg() async {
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
      final ext = picked.path.contains('.')
          ? picked.path.split('.').last.toLowerCase()
          : 'jpg';
      final dest =
          File('${folder.path}/music_${DateTime.now().millisecondsSinceEpoch}.$ext');
      await File(picked.path).copy(dest.path);
      try {
        final pickerTemp = File(picked.path);
        if (await pickerTemp.exists()) await pickerTemp.delete();
      } catch (_) {}

      _update(_cfg.copyWith(musicBgImagePath: dest.path));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تعيين صورة الخلفية — اضغط «تحديث الويدجت الآن»'),
          ),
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
      if (!mounted) return;
      if (pin) {
        final ok = await NativeBridge.requestPinMusicWidget();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok
                ? 'تم إرسال طلب إضافة ويدجت الأغاني للشاشة الرئيسية'
                : 'اضغط مطوّلًا على الشاشة الرئيسية > الويدجتس > ستايل هوم'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(count > 0
                ? 'تم تحديث $count ويدجت أغاني على الشاشة الرئيسية ✨'
                : 'تم حفظ الإعدادات — اضغط زر الإضافة لوضعه على الشاشة الرئيسية'),
          ),
        );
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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasPhoto = _cfg.musicBgImagePath != null &&
        File(_cfg.musicBgImagePath!).existsSync();

    final c1 = Color(_cfg.musicColor1);
    final c2 = Color(_cfg.musicColor2);
    final useDarkGlass =
        (_cfg.musicWidgetStyle == 'glass' || _cfg.musicWidgetStyle == 'dark') &&
            !_cfg.musicRainbow;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(s.widgetsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // Live Preview mirroring 1000107468.jpg
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: NeonPalette.neonBorderGradient,
              boxShadow: [
                BoxShadow(
                  color: NeonPalette.neonPurple.withValues(alpha: 0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                children: [
                  if (hasPhoto)
                    Positioned.fill(
                      child: Image.file(
                        File(_cfg.musicBgImagePath!),
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _cfg.musicRainbow
                                ? [
                                    const Color(0xFFFF3B7F)
                                        .withValues(alpha: _cfg.musicBgOpacity),
                                    const Color(0xFF8B5CF6)
                                        .withValues(alpha: _cfg.musicBgOpacity),
                                    const Color(0xFF06B6D4)
                                        .withValues(alpha: _cfg.musicBgOpacity),
                                    const Color(0xFF10B981)
                                        .withValues(alpha: _cfg.musicBgOpacity),
                                  ]
                                : (useDarkGlass
                                    ? [
                                        const Color(0xFF212633).withValues(
                                            alpha: _cfg.musicBgOpacity),
                                        const Color(0xFF181826).withValues(
                                            alpha: _cfg.musicBgOpacity),
                                        const Color(0xFF281C32).withValues(
                                            alpha: _cfg.musicBgOpacity),
                                      ]
                                    : [
                                        c1.withValues(
                                            alpha: _cfg.musicBgOpacity),
                                        c2.withValues(
                                            alpha: _cfg.musicBgOpacity),
                                      ]),
                          ),
                        ),
                      ),
                    ),
                  // Diagonal glass sheen
                  if (!hasPhoto)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.14),
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.04),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF4ADEDE),
                                    Color(0xFFA855F7),
                                    Color(0xFFEC4899),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                              ),
                              child: const Icon(
                                Icons.music_note_rounded,
                                color: Colors.white,
                                size: 34,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Midnight Pulse',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Synthetic Echoes • Neon Horizon',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.78),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: 0.44,
                                      minHeight: 5,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.24),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        Color(0xFFFF4D94),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('1:42',
                                          style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.75),
                                              fontSize: 9.5)),
                                      Text('3:58',
                                          style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.75),
                                              fontSize: 9.5)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _previewSmallBtn(Icons.shuffle_rounded),
                            const Icon(Icons.skip_previous_rounded,
                                color: Colors.white, size: 30),
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFF6BA8),
                                    Color(0xFFFF2F7A),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFF2F7A)
                                        .withValues(alpha: 0.60),
                                    blurRadius: 18,
                                  ),
                                ],
                              ),
                              child: const Icon(Icons.pause_rounded,
                                  color: Colors.white, size: 30),
                            ),
                            const Icon(Icons.skip_next_rounded,
                                color: Colors.white, size: 30),
                            _previewSmallBtn(Icons.repeat_rounded),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Column(
                            children: [
                              _previewQueueRow('Starlight Drive', '03:45'),
                              const SizedBox(height: 6),
                              _previewQueueRow('Cyber Dreamer', '04:12'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Actions
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: NeonPalette.neonPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed:
                      _busy ? null : () => _pushMusicToNative(pin: true),
                  icon: const Icon(Icons.add_box_rounded, size: 19),
                  label: Text(s.addWidgetToHome,
                      style: const TextStyle(fontSize: 12.5)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed:
                      _busy ? null : () => _pushMusicToNative(pin: false),
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 19),
                  label: Text(s.updateWidgetNow,
                      style: const TextStyle(fontSize: 12.5)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Customization card: Mode + Spectrum Color Picker + Rainbow + Opacity + Photo BG
          Container(
            decoration: NeonPalette.glassCard(
              radius: 22,
              fill: isDark ? NeonPalette.cardFill : Colors.white,
              glow: isDark,
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'نمط خلفية الويدجت',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _widgetModes.map((m) {
                    final selected = _cfg.musicWidgetStyle == m['key'];
                    return ChoiceChip(
                      label: Text(m['label']!),
                      selected: selected,
                      onSelected: (_) =>
                          _update(_cfg.copyWith(musicWidgetStyle: m['key'])),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تدرّج قوس قزح (Rainbow)',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  value: _cfg.musicRainbow,
                  onChanged: (v) => _update(_cfg.copyWith(musicRainbow: v)),
                ),
                if (!_cfg.musicRainbow) ...[
                  const SizedBox(height: 6),
                  const Text('لون 1', style: TextStyle(fontSize: 12.5)),
                  const SizedBox(height: 6),
                  _HueSlider(
                    color: c1,
                    onChanged: (next) => _update(
                      _cfg.copyWith(
                        musicColor1: next.toARGB32(),
                        musicWidgetStyle: 'gradient',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('لون 2', style: TextStyle(fontSize: 12.5)),
                  const SizedBox(height: 6),
                  _HueSlider(
                    color: c2,
                    onChanged: (next) => _update(
                      _cfg.copyWith(
                        musicColor2: next.toARGB32(),
                        musicWidgetStyle: 'gradient',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('الشفافية', style: TextStyle(fontSize: 12.5)),
                    Text('${(_cfg.musicBgOpacity * 100).round()}%',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ],
                ),
                Slider(
                  min: 0.45,
                  max: 1.0,
                  value: _cfg.musicBgOpacity.clamp(0.45, 1.0),
                  onChanged: (v) => _update(_cfg.copyWith(musicBgOpacity: v)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickMusicBg,
                        icon: const Icon(Icons.photo_rounded, size: 18),
                        label: const Text('صورة خلفية من المعرض'),
                      ),
                    ),
                    if (hasPhoto) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'إزالة الصورة',
                        onPressed: () =>
                            _update(_cfg.copyWith(clearMusicBgImage: true)),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewSmallBtn(IconData icon) {
    return Container(
      width: 34,
      height: 32,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    );
  }

  Widget _previewQueueRow(String title, String dur) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: const LinearGradient(
              colors: [Color(0xFF38BDF8), Color(0xFFA855F7), Color(0xFFEC4899)],
            ),
          ),
          child: const Icon(Icons.play_arrow_rounded,
              color: Colors.white, size: 15),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          dur,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 11,
          ),
        ),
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
    return Container(
      height: 28,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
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
      ),
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 0,
          thumbColor: color,
          overlayColor: color.withValues(alpha: 0.25),
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
        ),
        child: Slider(
          min: 0,
          max: 360,
          value: hsv.hue.clamp(0, 360),
          onChanged: (hue) {
            onChanged(HSVColor.fromAHSV(1.0, hue, 0.85, 0.98).toColor());
          },
        ),
      ),
    );
  }
}
