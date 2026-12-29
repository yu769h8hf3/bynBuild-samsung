import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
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
    0xFFA855F7,
    0xFF22D3EE,
    0xFFEC4899,
    0xFF3B82F6,
    0xFF10B981,
    0xFFF59E0B,
    0xFFEF4444,
  ];

  static const _samsungTools = [
    _SamsungTool(
      name: 'Good Lock',
      subtitle: 'Samsung customization suite',
      packageName: 'com.samsung.android.goodlock',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.goodlock',
      icon: Icons.extension_rounded,
    ),
    _SamsungTool(
      name: 'Fine Lock',
      subtitle: 'Launcher for Good Lock modules',
      packageName: 'yuh.yuh.finelock',
      storeUrl: 'https://play.google.com/store/apps/details?id=yuh.yuh.finelock',
      icon: Icons.tune_rounded,
    ),
    _SamsungTool(
      name: 'Theme Park',
      subtitle: 'Create custom themes & icons',
      packageName: 'com.samsung.android.themedesigner',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.themedesigner',
      icon: Icons.palette_rounded,
    ),
    _SamsungTool(
      name: 'LockStar',
      subtitle: 'Customize Samsung lock screen',
      packageName: 'com.samsung.systemui.lockstar',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.systemui.lockstar',
      icon: Icons.lock_clock_rounded,
    ),
    _SamsungTool(
      name: 'ClockFace',
      subtitle: 'Lock screen & AOD clock styles',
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
          SnackBar(content: Text('${tool.name} — opened store page')),
        );
      } else if (status == 'missing') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not find ${tool.name}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening ${tool.name}: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardDeco = NeonPalette.glassCard(
      radius: 22,
      fill: isDark ? NeonPalette.cardFill : cs.surface.withValues(alpha: 0.92),
      borderColor: isDark
          ? NeonPalette.neonPurple.withValues(alpha: 0.30)
          : cs.primary.withValues(alpha: 0.16),
      glow: isDark,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(s.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // App Language Switcher (AR / EN / JA / ZH / KO)
          Container(
            decoration: cardDeco,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.language_rounded,
                        color: NeonPalette.neonCyan, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      s.appLanguageTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppStrings.supported.map((lang) {
                    final selected = widget.settings.appLocale == lang.code;
                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => widget.onSave(
                        widget.settings.copyWith(appLocale: lang.code),
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          gradient: selected
                              ? const LinearGradient(
                                  colors: [
                                    NeonPalette.neonPurple,
                                    NeonPalette.neonPink,
                                  ],
                                )
                              : null,
                          color: selected
                              ? null
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : cs.surfaceContainerHighest),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected
                                ? NeonPalette.neonCyan.withValues(alpha: 0.7)
                                : Colors.white.withValues(alpha: 0.14),
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: NeonPalette.neonPink
                                        .withValues(alpha: 0.35),
                                    blurRadius: 12,
                                  )
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(lang.flag,
                                style: const TextStyle(fontSize: 15)),
                            const SizedBox(width: 6),
                            Text(
                              lang.nativeName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: selected
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.85)
                                        : cs.onSurface),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Samsung Integration
          Container(
            decoration: cardDeco,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded,
                        color: NeonPalette.neonPurple),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.samsungIntegrationTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: s.refreshTooltip,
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
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: isInstalled
                                ? const LinearGradient(colors: [
                                    NeonPalette.neonPurple,
                                    NeonPalette.neonCyan,
                                  ])
                                : null,
                            color: isInstalled
                                ? null
                                : Colors.white.withValues(alpha: 0.08),
                          ),
                          child: Icon(
                            tool.icon,
                            size: 20,
                            color: isInstalled
                                ? Colors.white
                                : (isDark
                                    ? Colors.white70
                                    : cs.onSurfaceVariant),
                          ),
                        ),
                        title: Text(tool.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${tool.subtitle} • ${isInstalled ? s.installedLabel : s.notInstalledLabel}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: FilledButton.tonal(
                          onPressed: () => _openTool(tool),
                          child:
                              Text(isInstalled ? s.openLabel : s.installLabel),
                        ),
                      ),
                      if (tool != _samsungTools.last)
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                    ],
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Appearance & Accent Color
          Container(
            decoration: cardDeco,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.appearanceTitle,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'dark', label: Text(s.themeDark)),
                    ButtonSegment(value: 'light', label: Text(s.themeLight)),
                    ButtonSegment(value: 'system', label: Text(s.themeSystem)),
                  ],
                  selected: {widget.settings.themeMode},
                  onSelectionChanged: (sel) => widget
                      .onSave(widget.settings.copyWith(themeMode: sel.first)),
                ),
                const SizedBox(height: 16),
                Text(
                  s.accentColorTitle,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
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
                            color:
                                selected ? Colors.white : Colors.transparent,
                            width: 3,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: Color(val).withValues(alpha: 0.55),
                                    blurRadius: 12,
                                  )
                                ]
                              : null,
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
          const SizedBox(height: 14),

          // About Style Home Card
          Container(
            decoration: cardDeco,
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.aboutAppTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Style Home  •  v1.0.0',
                            style: TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Divider(
                  height: 22,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
                Text(
                  s.developerTitle,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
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
                    label: Text(s.whatsappLabel),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
