import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
import '../services/native_bridge.dart';

class _SamsungTool {
  final String name;
  final String packageName;
  final String storeUrl;
  final IconData icon;
  final List<Color> colors;

  const _SamsungTool({
    required this.name,
    required this.packageName,
    required this.storeUrl,
    required this.icon,
    required this.colors,
  });
}

/// Settings Screen — rebuilt to match 1000107510.jpg exactly.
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
    0xFF22D3EE,
    0xFFA855F7,
    0xFFEC4899,
    0xFFF43F5E,
    0xFF3B82F6,
    0xFF6366F1,
    0xFF22C55E,
  ];

  static const _langPills = [
    ('ar', 'AR'),
    ('en', 'EN'),
    ('ja', 'JA'),
    ('zh', 'ZH'),
    ('ko', 'KO'),
  ];

  static const _samsungTools = [
    _SamsungTool(
      name: 'Good Lock',
      packageName: 'com.samsung.android.goodlock',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.goodlock',
      icon: Icons.extension_rounded,
      colors: [Color(0xFF3B82F6), Color(0xFFEC4899)],
    ),
    _SamsungTool(
      name: 'Fine Lock',
      packageName: 'yuh.yuh.finelock',
      storeUrl: 'https://play.google.com/store/apps/details?id=yuh.yuh.finelock',
      icon: Icons.key_rounded,
      colors: [Color(0xFF2563EB), Color(0xFF38BDF8)],
    ),
    _SamsungTool(
      name: 'Theme Park',
      packageName: 'com.samsung.android.themedesigner',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.themedesigner',
      icon: Icons.palette_rounded,
      colors: [Color(0xFFF97316), Color(0xFFEC4899)],
    ),
    _SamsungTool(
      name: 'LockStar',
      packageName: 'com.samsung.systemui.lockstar',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.systemui.lockstar',
      icon: Icons.lock_rounded,
      colors: [Color(0xFF6366F1), Color(0xFFEC4899)],
    ),
    _SamsungTool(
      name: 'ClockFace',
      packageName: 'com.samsung.android.app.clockface',
      storeUrl: 'https://galaxystore.samsung.com/detail/com.samsung.android.app.clockface',
      icon: Icons.access_time_filled_rounded,
      colors: [Color(0xFF3B82F6), Color(0xFF818CF8)],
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header row + thin cyan-purple-pink neon divider (1000107510.jpg)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 10),
              child: Row(
                children: [
                  Text(
                    s.settingsTitle,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: s.refreshTooltip,
                    onPressed: _checking ? null : _refreshApps,
                    icon: _checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: NeonPalette.neonCyan,
                            ),
                          )
                        : const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white70,
                            size: 22,
                          ),
                  ),
                ],
              ),
            ),
            Container(
              height: 1.2,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0x0022D3EE),
                    NeonPalette.neonCyan,
                    NeonPalette.neonPurple,
                    NeonPalette.neonPink,
                    Color(0x00EC4899),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 98),
                children: [
                  // 1. Samsung Integration Card
                  _NeonBorderCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.samsungIntegrationTitle.split('(').first.trim(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ..._samsungTools.map((tool) {
                          final isInstalled =
                              _installed[tool.packageName] ?? false;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: tool.colors,
                                    ),
                                  ),
                                  child: Icon(
                                    tool.icon,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    tool.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                _GradientPillButton(
                                  label: isInstalled
                                      ? s.openLabel
                                      : s.installLabel,
                                  onTap: () => _openTool(tool),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. App Language Card (AR / EN / JA / ZH / KO in one crisp row)
                  _NeonBorderCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.appLanguageTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: _langPills.map((pair) {
                            final code = pair.$1;
                            final label = pair.$2;
                            final selected =
                                widget.settings.appLocale == code;
                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: GestureDetector(
                                  onTap: () => widget.onSave(
                                    widget.settings.copyWith(appLocale: code),
                                  ),
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 180),
                                    height: 36,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? const Color(0xFF282046)
                                          : const Color(0xFF232231),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: selected
                                            ? NeonPalette.neonPurple
                                            : Colors.white
                                                .withValues(alpha: 0.14),
                                        width: selected ? 1.4 : 0.9,
                                      ),
                                      boxShadow: selected
                                          ? [
                                              BoxShadow(
                                                color: NeonPalette.neonPurple
                                                    .withValues(alpha: 0.45),
                                                blurRadius: 12,
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        color: selected
                                            ? Colors.white
                                            : Colors.white70,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3. Appearance Card (Dark / Light / System pill + Accent Color dots)
                  _NeonBorderCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.appearanceTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          height: 40,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2B2A3A),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: Row(
                            children: [
                              _themeSegment('dark', s.themeDark),
                              _themeSegment('light', s.themeLight),
                              _themeSegment('system', s.themeSystem),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Text(
                              s.accentColorTitle.split(' ').take(2).join(' '),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            ..._accents.map((val) {
                              final selected =
                                  widget.settings.accentColorValue == val;
                              return GestureDetector(
                                onTap: () => widget.onSave(
                                  widget.settings
                                      .copyWith(accentColorValue: val),
                                ),
                                child: Container(
                                  margin:
                                      const EdgeInsetsDirectional.only(start: 6),
                                  width: selected ? 26 : 22,
                                  height: selected ? 26 : 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(val),
                                    border: selected
                                        ? Border.all(
                                            color: Colors.white,
                                            width: 2.2,
                                          )
                                        : null,
                                    boxShadow: selected
                                        ? [
                                            BoxShadow(
                                              color: Color(val)
                                                  .withValues(alpha: 0.75),
                                              blurRadius: 12,
                                            ),
                                          ]
                                        : null,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Text(
                              widget.settings.appLocale == 'ar' ? 'الشريط السفلي' : 'Nav Bar',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            for (int idx = 0; idx < 3; idx++)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(start: 6),
                                child: GestureDetector(
                                  onTap: () => widget.onSave(
                                    widget.settings.copyWith(navBarStyle: idx),
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      gradient: widget.settings.navBarStyle == idx
                                          ? const LinearGradient(
                                              colors: [Color(0xFF7C3AED), Color(0xFF22D3EE)],
                                            )
                                          : null,
                                      color: widget.settings.navBarStyle == idx
                                          ? null
                                          : const Color(0xFF241E3A),
                                      border: Border.all(
                                        color: widget.settings.navBarStyle == idx
                                            ? const Color(0xFF67E8F9)
                                            : Colors.white.withValues(alpha: 0.16),
                                        width: 1.0,
                                      ),
                                      boxShadow: widget.settings.navBarStyle == idx
                                          ? [
                                              BoxShadow(
                                                color: const Color(0xFFA855F7).withValues(alpha: 0.42),
                                                blurRadius: 10,
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Text(
                                      widget.settings.appLocale == 'ar'
                                          ? 'نمط ${idx + 1}'
                                          : 'Style ${idx + 1}',
                                      style: TextStyle(
                                        color: widget.settings.navBarStyle == idx
                                            ? Colors.white
                                            : Colors.white.withValues(alpha: 0.72),
                                        fontSize: 11.5,
                                        fontWeight: widget.settings.navBarStyle == idx
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. About Style Home Card
                  _NeonBorderCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.aboutAppTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                'assets/app/app_icon.png',
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Style Home',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'يوسف سعيد عبد المقصود حافظ',
                                    style: TextStyle(
                                      color: NeonPalette.textMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Text(
                              'v5.9.96',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        GestureDetector(
                          onTap: () async {
                            final freedMb = await NativeBridge.clearAppCache();
                            if (!mounted) return;
                            final msg = freedMb >= 0.1
                                ? 'تم تنظيف ${freedMb.toStringAsFixed(1)} MB من الكاش المؤقت (حزم الترجمة أوفلاين محفوظة)'
                                : 'الكاش المؤقت نظيف بالفعل (حزم الترجمة أوفلاين محفوظة)';
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          },
                          child: Container(
                            height: 44,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: NeonPalette.neonCyan.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: NeonPalette.neonCyan.withValues(alpha: 0.45),
                                width: 1.1,
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.cleaning_services_rounded,
                                  color: NeonPalette.neonCyan,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'تنظيف الكاش المؤقت',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () {
                            NativeBridge.launchApp(
                              packageName: 'com.example.open_whatsapp_chat',
                              fallbackUrl: 'https://wa.me/201557234235',
                            );
                          },
                          child: Container(
                            height: 44,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFF22C55E),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF22C55E)
                                      .withValues(alpha: 0.42),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.chat_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  s.whatsappLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

  Widget _themeSegment(String mode, String label) {
    final selected = widget.settings.themeMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () =>
            widget.onSave(widget.settings.copyWith(themeMode: mode)),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF2D1C4A) : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: NeonPalette.neonPurple.withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white70,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _NeonBorderCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _NeonBorderCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(1.25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF38BDF8),
            Color(0xFFA855F7),
            Color(0xFFEC4899),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFA855F7).withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18.8),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xF01B1829),
              Color(0xF0141221),
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

class _GradientPillButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _GradientPillButton({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(1.1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            colors: [
              Color(0xFF38BDF8),
              Color(0xFFA855F7),
            ],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            color: const Color(0xFF1A1E30),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF7DD3FC),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
