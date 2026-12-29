import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/native_bridge.dart';

class _SamsungTool {
  final String name;
  final String subtitle;
  final String packageName;
  final String storeUrl;
  final IconData icon;

  const _SamsungTool({
    required this.name,
    required this.subtitle,
    required this.packageName,
    required this.storeUrl,
    required this.icon,
  });
}

class SettingsScreen extends StatefulWidget {
  final HomeSettings settings;
  final ValueChanged<HomeSettings> onSave;
  final VoidCallback onAddWallpaper;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onSave,
    required this.onAddWallpaper,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _accents = [
    0xFF7C4DFF,
    0xFF2563EB,
    0xFF06B6D4,
    0xFF10B981,
    0xFFEC4899,
    0xFFF59E0B,
    0xFFEF4444,
  ];

  static const _samsungTools = [
    _SamsungTool(
      name: 'Good Lock',
      subtitle: 'حزمة تخصيص سامسونج الرسمية',
      packageName: 'com.samsung.android.goodlock',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.goodlock',
      icon: Icons.extension_rounded,
    ),
    _SamsungTool(
      name: 'Fine Lock',
      subtitle: 'مشغّل وحدات Good Lock لكل المناطق',
      packageName: 'yuh.yuh.finelock',
      storeUrl: 'https://play.google.com/store/apps/details?id=yuh.yuh.finelock',
      icon: Icons.tune_rounded,
    ),
    _SamsungTool(
      name: 'Theme Park',
      subtitle: 'إنشاء الثيمات والأيقونات والألوان',
      packageName: 'com.samsung.android.themedesigner',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.themedesigner',
      icon: Icons.palette_rounded,
    ),
    _SamsungTool(
      name: 'LockStar',
      subtitle: 'تعديل شاشة القفل الأصلية في سامسونج',
      packageName: 'com.samsung.systemui.lockstar',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.systemui.lockstar',
      icon: Icons.lock_clock_rounded,
    ),
    _SamsungTool(
      name: 'ClockFace',
      subtitle: 'أنماط ساعات شاشة القفل و AOD',
      packageName: 'com.samsung.android.app.clockface',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.app.clockface',
      icon: Icons.access_time_filled_rounded,
    ),
  ];

  Map<String, bool> _installed = {};
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _refreshApps();
  }

  Future<void> _refreshApps() async {
    setState(() => _checking = true);
    final res = await NativeBridge.getInstalledSamsungApps();
    if (mounted) {
      setState(() {
        _installed = res;
        _checking = false;
      });
    }
  }

  Future<void> _openTool(_SamsungTool tool) async {
    try {
      final status = await NativeBridge.launchApp(
        packageName: tool.packageName,
        fallbackUrl: tool.storeUrl,
      );
      if (!mounted) return;
      if (status == 'store') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('التطبيق غير مثبت، تم فتح صفحة ${tool.name}')),
        );
      } else if (status == 'missing') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر العثور على ${tool.name}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر فتح ${tool.name}: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cols = widget.settings.gridPreset.startsWith('5') ? 5 : 4;

    return Scaffold(
      appBar: AppBar(title: const Text('إعدادات الواجهة الرئيسية')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: cs.primary),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'تكامل سامسونج (Good Lock / Fine Lock / Theme Park)',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      IconButton(
                        tooltip: 'تحديث الحالة',
                        onPressed: _checking ? null : _refreshApps,
                        icon: _checking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ..._samsungTools.map((tool) {
                    final isInstalled = _installed[tool.packageName] ?? false;
                    return Column(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: isInstalled
                                ? cs.primaryContainer
                                : cs.surfaceContainerHighest,
                            child: Icon(
                              tool.icon,
                              size: 20,
                              color: isInstalled
                                  ? cs.onPrimaryContainer
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                          title: Text(tool.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            '${tool.subtitle} • ${isInstalled ? "مثبّت" : "غير مثبّت"}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: () => _openTool(tool),
                            child: Text(isInstalled ? 'فتح' : 'تثبيت'),
                          ),
                        ),
                        if (tool != _samsungTools.last)
                          const Divider(height: 1),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مظهر التطبيق',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'dark', label: Text('داكن')),
                      ButtonSegment(value: 'light', label: Text('فاتح')),
                      ButtonSegment(value: 'system', label: Text('النظام')),
                    ],
                    selected: {widget.settings.themeMode},
                    onSelectionChanged: (s) => widget
                        .onSave(widget.settings.copyWith(themeMode: s.first)),
                  ),
                  const SizedBox(height: 16),
                  const Text('اللون الأساسي للواجهة والويدجت',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _accents.map((val) {
                      final selected = widget.settings.accentColorValue == val;
                      return GestureDetector(
                        onTap: () => widget.onSave(
                            widget.settings.copyWith(accentColorValue: val)),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(val),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected
                                  ? cs.onSurface
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: selected
                              ? const Icon(Icons.check,
                                  color: Colors.white, size: 18)
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('معاينة تخطيط أيقونات الرئيسية',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('واسع 4×5'),
                        selected: widget.settings.gridPreset == '4x5',
                        onSelected: (_) => widget
                            .onSave(widget.settings.copyWith(gridPreset: '4x5')),
                      ),
                      ChoiceChip(
                        label: const Text('متوازن 4×6'),
                        selected: widget.settings.gridPreset == '4x6',
                        onSelected: (_) => widget
                            .onSave(widget.settings.copyWith(gridPreset: '4x6')),
                      ),
                      ChoiceChip(
                        label: const Text('مكثف 5×6'),
                        selected: widget.settings.gridPreset == '5x6',
                        onSelected: (_) => widget
                            .onSave(widget.settings.copyWith(gridPreset: '5x6')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: cols * 2,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemBuilder: (_, i) => Container(
                      decoration: BoxDecoration(
                        color: cs.primaryContainer.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        [
                          Icons.photo_rounded,
                          Icons.camera_alt_rounded,
                          Icons.message_rounded,
                          Icons.music_note_rounded,
                          Icons.settings_rounded,
                          Icons.alarm_rounded,
                          Icons.star_rounded,
                          Icons.palette_rounded,
                          Icons.apps_rounded,
                          Icons.explore_rounded,
                        ][i % 10],
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.add_photo_alternate_rounded),
                  title: const Text('إضافة خلفية جديدة من المعرض'),
                  onTap: widget.onAddWallpaper,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.wallpaper_rounded),
                  title: const Text('فتح منتقي خلفيات النظام'),
                  onTap: () => NativeBridge.openWallpaperPicker(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.display_settings_rounded),
                  title: const Text('إعدادات الشاشة والعرض في أندرويد'),
                  onTap: () => NativeBridge.openDisplaySettings(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/app/app_icon.png',
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'حول التطبيق',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Style Home  •  v1.0.0',
                              style: TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  const Text(
                    'المطوّر / Developer',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'يوسف سعيد عبد المقصود حافظ',
                    style: TextStyle(fontSize: 14),
                  ),
                  const Text(
                    'Youssef Saeed Abdelmaksoud Hafez',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        NativeBridge.launchApp(
                          packageName: 'com.example.open_whatsapp_chat',
                          fallbackUrl: 'https://wa.me/201557234235',
                        );
                      },
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: const Text('واتساب: +201557234235'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 88),
        ],
      ),
    );
  }
}
