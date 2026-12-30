import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
import '../services/native_bridge.dart';

class _ChatMsg {
  final String text;
  final bool isUser;
  const _ChatMsg(this.text, this.isUser);
}

/// Robo Bot Screen — rebuilt to match 1000107513.jpg exactly.
class BotScreen extends StatefulWidget {
  final RobotConfig config;
  final ValueChanged<RobotConfig> onSaveConfig;
  final ValueChanged<int> onNavigateTab;
  final String? initialVoiceText;
  final int voiceSequence;

  const BotScreen({
    super.key,
    required this.config,
    required this.onSaveConfig,
    required this.onNavigateTab,
    this.initialVoiceText,
    this.voiceSequence = 0,
  });

  @override
  State<BotScreen> createState() => _BotScreenState();
}

class _BotScreenState extends State<BotScreen> {
  late RobotConfig _cfg;
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<_ChatMsg> _messages = [];
  final List<String> _attachments = [];
  bool _robotRunning = false;
  bool _busy = false;
  bool _voiceReplyEnabled = true;

  static const _shapes = <Map<String, String>>[
    {'key': 'anime_couple', 'label': 'الولد والبنت'},
    {'key': 'anime_boy', 'label': 'الولد'},
    {'key': 'anime_girl', 'label': 'البنت 1'},
    {'key': 'anime_girl_hands', 'label': 'البنت 2'},
    {'key': 'anime_girl_standing', 'label': 'البنت 3'},
  ];

  static const _bodyColors = <int>[
    0xFF22D3EE,
    0xFFEC4899,
    0xFF9333EA,
    0xFFF59E0B,
    0xFF22C55E,
  ];

  static const _quickPills = <Map<String, dynamic>>[
    {'label': 'البطارية', 'cmd': 'البطارية كام؟', 'icon': Icons.battery_std_rounded, 'color': Color(0xFF22C55E)},
    {'label': 'الأغاني', 'cmd': 'افتح الأغاني', 'icon': Icons.music_note_rounded, 'color': Color(0xFFEC4899)},
    {'label': 'الساعة', 'cmd': 'الساعة كام؟', 'icon': Icons.access_time_rounded, 'color': Color(0xFF38BDF8)},
    {'label': 'الخلفيات', 'cmd': 'افتح الخلفيات', 'icon': Icons.image_rounded, 'color': Color(0xFFA855F7)},
    {'label': 'الشاشة', 'cmd': 'اطلع على الشاشة', 'icon': Icons.smart_toy_rounded, 'color': Color(0xFF22D3EE)},
  ];

  String _characterAsset(String shape) {
    switch (shape) {
      case 'anime_boy':
        return 'assets/characters/anime_boy.gif';
      case 'anime_girl':
        return 'assets/characters/anime_girl.gif';
      case 'anime_girl_hands':
        return 'assets/characters/anime_girl_hands.gif';
      case 'anime_girl_standing':
        return 'assets/characters/anime_girl_standing.gif';
      default:
        return 'assets/characters/anime_couple.gif';
    }
  }

  @override
  void initState() {
    super.initState();
    const validShapes = {
      'anime_couple',
      'anime_boy',
      'anime_girl',
      'anime_girl_hands',
      'anime_girl_standing',
    };
    final safeShape = validShapes.contains(widget.config.shape)
        ? widget.config.shape
        : 'anime_couple';
    _cfg = widget.config.copyWith(shape: safeShape);
    _messages.add(_ChatMsg(
      'أهلاً بيك! أنا ${_cfg.name} ✨\nقولي أو اكتب أي أمر: البطارية كام، الساعة كام، افتح الأغاني، اطلع على الشاشة...',
      false,
    ));
    _checkRunning();
    if ((widget.initialVoiceText ?? '').trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleUserText(widget.initialVoiceText!.trim());
      });
    }
  }

  @override
  void didUpdateWidget(covariant BotScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.voiceSequence != oldWidget.voiceSequence &&
        (widget.initialVoiceText ?? '').trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleUserText(widget.initialVoiceText!.trim());
      });
    }
  }

  Future<void> _checkRunning() async {
    final running = await NativeBridge.isRobotOverlayRunning();
    if (mounted) setState(() => _robotRunning = running);
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _updateCfg(RobotConfig next) {
    setState(() => _cfg = next);
    widget.onSaveConfig(next);
    if (_robotRunning) {
      NativeBridge.updateRobotConfig(
        shape: next.shape,
        name: next.name,
        color: next.colorValue,
        bubbleBgColor: next.bubbleBgValue,
        roaming: next.roaming,
      );
    }
  }

  Future<void> _toggleRobot({String? greeting}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_robotRunning) {
        await NativeBridge.stopRobotOverlay();
        if (mounted) setState(() => _robotRunning = false);
      } else {
        final hasPerm = await NativeBridge.hasOverlayPermission();
        if (!hasPerm) {
          await NativeBridge.requestOverlayPermission();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    'فعّل إذن «الظهور فوق التطبيقات» عشان الروبوت يطلع على الشاشة'),
              ),
            );
          }
          return;
        }
        final micGranted = await NativeBridge.requestRobotMicPermission();
        if (!micGranted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('اسمح باستخدام الميكروفون للتحدث مع الروبوت'),
              ),
            );
          }
          return;
        }
        final ok = await NativeBridge.startRobotOverlay(
          shape: _cfg.shape,
          name: _cfg.name,
          color: _cfg.colorValue,
          bubbleBgColor: _cfg.bubbleBgValue,
          roaming: _cfg.roaming,
          greeting: greeting ?? 'أهلاً! أنا ${_cfg.name} ✨',
        );
        if (mounted) setState(() => _robotRunning = ok);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تشغيل الروبوت: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startVoice() async {
    try {
      final spoken = await NativeBridge.startVoiceInput();
      if (spoken != null && spoken.trim().isNotEmpty) {
        _handleUserText(spoken.trim());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تشغيل الميكروفون')),
        );
      }
    }
  }

  Future<void> _pickAttachment() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1A172B),
      builder: (context) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: Colors.white),
            title: const Text('اختيار صورة', style: TextStyle(color: Colors.white)),
            onTap: () => Navigator.pop(context, 'image'),
          ),
          ListTile(
            leading: const Icon(Icons.insert_drive_file_outlined, color: Colors.white),
            title: const Text('اختيار ملف', style: TextStyle(color: Colors.white)),
            onTap: () => Navigator.pop(context, 'files'),
          ),
        ]),
      ),
    );
    if (choice == null) return;
    try {
      if (choice == 'image') {
        final image = await ImagePicker()
            .pickImage(source: ImageSource.gallery, imageQuality: 88);
        if (image != null && mounted) {
          setState(() => _attachments.add(image.path));
        }
      } else {
        final result = await FilePicker.platform
            .pickFiles(allowMultiple: true, withData: false);
        if (result != null && mounted) {
          setState(() => _attachments
              .addAll(result.files.map((f) => f.path).whereType<String>()));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر إرفاق الملف: $e')),
        );
      }
    }
  }

  void _sendWithAttachments() {
    final names = _attachments.map((p) => p.split('/').last).join('، ');
    final typed = _inputCtrl.text.trim();
    final message = [
      if (typed.isNotEmpty) typed,
      if (_attachments.isNotEmpty) 'المرفقات: $names',
    ].join('\n');
    _attachments.clear();
    _handleUserText(message);
  }

  void _addMsg(String text, bool isUser) {
    setState(() => _messages.add(_ChatMsg(text, isUser)));
    Future.delayed(const Duration(milliseconds: 60), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleUserText(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    _addMsg(text, true);

    final q = text.toLowerCase();
    String reply;

    if (q.contains('اختفي') || q.contains('اخفي') || q.contains('انزل')) {
      if (_robotRunning) {
        await NativeBridge.stopRobotOverlay();
        setState(() => _robotRunning = false);
        reply = 'حاضر، نزلت من على الشاشة 👋';
      } else {
        reply = 'أنا مستخبي جوه التطبيق هنا بالفعل 😄';
      }
    } else if (q.contains('اطلع') || q.contains('اظهر') || q.contains('على الشاشة')) {
      if (!_robotRunning) {
        await _toggleRobot(greeting: 'جيتلك أهو! أنا ${_cfg.name} ✨');
      }
      reply = _robotRunning
          ? 'طلعتلك على الشاشة وبتمشى! اضغط عليا أو اسحبني في أي مكان ✨'
          : 'محتاج إذن الظهور فوق التطبيقات عشان أطلع على الشاشة.';
    } else if (q.contains('خلفيات') || q.contains('خلفية')) {
      widget.onNavigateTab(0);
      reply = 'فتحتلك قسم الخلفيات 🎨';
    } else if (q.contains('قفل')) {
      widget.onNavigateTab(1);
      reply = 'ودّيتك على استوديو شاشة القفل 🔒';
    } else if (q.contains('اغنية') || q.contains('أغنية') || q.contains('اغاني') || q.contains('أغاني') || q.contains('موسيقى')) {
      if (q.contains('وقف') || q.contains('وقّف')) {
        await NativeBridge.stopMusic();
        reply = 'وقّفت الأغنية ⏹';
      } else {
        widget.onNavigateTab(2);
        reply = 'فتحتلك قسم الأغاني ♪';
      }
    } else if (q.contains('بطاري') || q.contains('شحن')) {
      final level = await NativeBridge.getBatteryLevel();
      reply = level >= 0 ? 'بطارية جهازك دلوقتي $level% 🔋' : 'مقدرتش أقرأ البطارية.';
    } else if (q.contains('ساعة') || q.contains('وقت')) {
      final now = DateTime.now();
      reply = 'الساعة دلوقتي ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} ⏰';
    } else if (q.contains('اعدادات') || q.contains('إعدادات')) {
      widget.onNavigateTab(5);
      reply = 'ودّيتك على الإعدادات ⚙️';
    } else if (q.contains('ترجم')) {
      widget.onNavigateTab(6);
      reply = 'فتحتلك الترجمة بدون نت 🌐';
    } else {
      reply = 'سمعتك! تقدر تقولي: البطارية كام، الساعة كام، افتح الأغاني، افتح الخلفيات، أو اطلع على الشاشة ✨';
    }

    _addMsg(reply, false);
    if (_voiceReplyEnabled) {
      NativeBridge.botSpeak(reply);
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
            // 1. Top capsule header with Robo Bot title + Overlay toggle switch (1000107513.jpg)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xE61A172B),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.menu_rounded, color: Colors.white70, size: 21),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.botTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    // Voice toggle
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'نطق الردود',
                      onPressed: () =>
                          setState(() => _voiceReplyEnabled = !_voiceReplyEnabled),
                      icon: Icon(
                        _voiceReplyEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: _voiceReplyEnabled
                            ? NeonPalette.neonCyan
                            : Colors.white54,
                        size: 20,
                      ),
                    ),
                    // Glowing cyan-purple switch for Overlay On/Off
                    GestureDetector(
                      onTap: _busy ? null : () => _toggleRobot(),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 48,
                        height: 26,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: _robotRunning
                              ? const LinearGradient(
                                  colors: [
                                    NeonPalette.neonCyan,
                                    NeonPalette.neonPurple,
                                  ],
                                )
                              : null,
                          color: _robotRunning ? null : const Color(0xFF333046),
                        ),
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 220),
                          alignment: _robotRunning
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 2. Hero Character Stage Card (neon cyan-purple-pink border + pedestal)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      NeonPalette.neonCyan,
                      NeonPalette.neonPurple,
                      NeonPalette.neonPink,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: NeonPalette.neonPurple.withValues(alpha: 0.25),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Container(
                  height: 196,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22.6),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF1A2838),
                        Color(0xFF1B1633),
                        Color(0xFF28193B),
                      ],
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Glowing oval pedestal under character
                      Positioned(
                        bottom: 24,
                        child: Container(
                          width: 176,
                          height: 36,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(90),
                            gradient: LinearGradient(
                              colors: [
                                NeonPalette.neonCyan.withValues(alpha: 0.28),
                                NeonPalette.neonPurple.withValues(alpha: 0.42),
                                NeonPalette.neonPink.withValues(alpha: 0.28),
                              ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                        ),
                      ),
                      // Real Animated GIF Character (all 5 bundled in pubspec.yaml!)
                      Positioned(
                        top: 10,
                        bottom: 34,
                        child: Image.asset(
                          _characterAsset(_cfg.shape),
                          key: ValueKey(_cfg.shape),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.smart_toy_rounded,
                            size: 64,
                            color: NeonPalette.neonPurple,
                          ),
                        ),
                      ),
                      // Active Companion pill badge
                      Positioned(
                        bottom: 10,
                        child: GestureDetector(
                          onTap: _busy ? null : () => _toggleRobot(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xCC2C2346),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Text(
                              _robotRunning
                                  ? 'نشط على الشاشة ✨'
                                  : 'اضغط لتشغيل الشخصية',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 3. Row of 5 rounded-square character thumbnail cards
            SizedBox(
              height: 66,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _shapes.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final item = _shapes[i];
                  final key = item['key']!;
                  final selected = _cfg.shape == key;
                  return GestureDetector(
                    onTap: () => _updateCfg(_cfg.copyWith(shape: key)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 62,
                      height: 62,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F1D2E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? NeonPalette.neonCyan
                              : Colors.white.withValues(alpha: 0.14),
                          width: selected ? 1.8 : 1.0,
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
                      child: ClipOval(
                        child: Container(
                          color: Colors.white.withValues(alpha: 0.08),
                          child: Image.asset(
                            _characterAsset(key),
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.smart_toy_rounded,
                              color: NeonPalette.neonPurple,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),

            // 4. Colors row + Roaming toggle pill
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  ..._bodyColors.map((c) {
                    final sel = _cfg.colorValue == c;
                    return GestureDetector(
                      onTap: () => _updateCfg(_cfg.copyWith(colorValue: c)),
                      child: Container(
                        margin: const EdgeInsetsDirectional.only(end: 9),
                        width: sel ? 26 : 22,
                        height: sel ? 26 : 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(c),
                          border: sel
                              ? Border.all(color: Colors.white, width: 2.2)
                              : null,
                          boxShadow: sel
                              ? [
                                  BoxShadow(
                                    color: Color(c).withValues(alpha: 0.65),
                                    blurRadius: 10,
                                  )
                                ]
                              : null,
                        ),
                      ),
                    );
                  }),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1D2E),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'حركة',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () =>
                              _updateCfg(_cfg.copyWith(roaming: !_cfg.roaming)),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 38,
                            height: 22,
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              gradient: _cfg.roaming
                                  ? const LinearGradient(colors: [
                                      NeonPalette.neonCyan,
                                      NeonPalette.neonPurple,
                                    ])
                                  : null,
                              color:
                                  _cfg.roaming ? null : const Color(0xFF343149),
                            ),
                            child: AnimatedAlign(
                              duration: const Duration(milliseconds: 180),
                              alignment: _cfg.roaming
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                width: 17,
                                height: 17,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 5. Chat messages list
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                itemCount: _messages.length,
                itemBuilder: (_, i) {
                  final msg = _messages[i];
                  return Align(
                    alignment: msg.isUser
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.78,
                      ),
                      decoration: BoxDecoration(
                        color: msg.isUser
                            ? const Color(0xFF37215C)
                            : const Color(0xFF232134),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: msg.isUser
                              ? NeonPalette.neonPurple.withValues(alpha: 0.5)
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        msg.text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // 6. Quick command neon pills row
            SizedBox(
              height: 36,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _quickPills.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final p = _quickPills[i];
                  return GestureDetector(
                    onTap: () => _handleUserText(p['cmd'] as String),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D1A2E),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: (p['color'] as Color).withValues(alpha: 0.65),
                          width: 1.1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(p['icon'] as IconData,
                              size: 14, color: p['color'] as Color),
                          const SizedBox(width: 5),
                          Text(
                            p['label'] as String,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // 7. Bottom rounded input pill bar (clear above floating bottom bar)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 86),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xE81C192D),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _pickAttachment,
                      icon: const Icon(Icons.attach_file_rounded,
                          color: Colors.white60, size: 19),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _inputCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: 'اسأل ${_cfg.name}...',
                          hintStyle: const TextStyle(color: Colors.white38),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onSubmitted: (_) => _sendWithAttachments(),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _startVoice,
                      icon: const Icon(Icons.mic_rounded,
                          color: NeonPalette.neonPurple, size: 20),
                    ),
                    GestureDetector(
                      onTap: _sendWithAttachments,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              NeonPalette.neonPurple,
                              NeonPalette.neonCyan,
                            ],
                          ),
                        ),
                        child: const Icon(Icons.send_rounded,
                            color: Colors.white, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
