import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late RobotConfig _cfg;
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<_ChatMsg> _messages = [];
  final List<String> _attachments = [];
  final List<Map<String, dynamic>> _chatHistory = [];
  final Map<String, String> _customNames = {};
  bool _robotRunning = false;
  bool _busy = false;
  bool _listeningVoice = false;
  bool _voiceReplyEnabled = true;
  String _geminiApiKey = '';
  String _geminiModel = 'gemini-3.8-flash';
  bool _geminiLoading = false;

  static const _geminiModels = <Map<String, String>>[
    {'id': 'gemini-3.8-flash', 'label': 'Gemini 3.8 Flash'},
    {'id': 'gemini-3.6-flash', 'label': 'Gemini 3.6 Flash'},
    {'id': 'gemini-3.5-flash-lite', 'label': 'Gemini 3.5 Flash-Lite (أسرع)'},
  ];

  static const _shapes = <Map<String, String>>[
    {'key': 'anime_couple', 'label': 'الولد والبنت'},
    {'key': 'anime_boy', 'label': 'الولد'},
    {'key': 'anime_girl', 'label': 'البنت 1'},
    {'key': 'anime_girl_hands', 'label': 'البنت 2'},
    {'key': 'anime_girl_standing', 'label': 'البنت 3'},
  ];

  static const _bodyColors = <int>[
    0xFF00F0FF,
    0xFF9D4EDD,
    0xFFFF2E93,
    0xFF22C55E,
    0xFFF59E0B,
    0xFF3B82F6,
    0xFFFB7185,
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
    _loadBotExtras();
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
    if (_listeningVoice) {
      await NativeBridge.stopVoiceInput();
      if (mounted) setState(() => _listeningVoice = false);
      return;
    }
    setState(() => _listeningVoice = true);
    NativeBridge.setVoicePartialListener((partial) {
      if (mounted && _listeningVoice) {
        setState(() {
          _inputCtrl.text = partial;
          _inputCtrl.selection = TextSelection.fromPosition(TextPosition(offset: partial.length));
        });
      }
    });
    try {
      final spoken = await NativeBridge.startVoiceInput(lang: 'ar-EG');
      if (mounted) setState(() => _listeningVoice = false);
      if (spoken != null && spoken.trim().isNotEmpty) {
        setState(() {
          _inputCtrl.text = spoken.trim();
          _inputCtrl.selection = TextSelection.fromPosition(TextPosition(offset: spoken.trim().length));
        });
      }
    } catch (_) {
      if (mounted) setState(() => _listeningVoice = false);
    } finally {
      NativeBridge.setVoicePartialListener(null);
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
    } else if (_geminiApiKey.trim().isNotEmpty) {
      setState(() => _geminiLoading = true);
      final aiReply = await _askGemini(text);
      if (mounted) setState(() => _geminiLoading = false);
      reply = aiReply ?? _naturalOfflineReply(text);
    } else {
      reply = _naturalOfflineReply(text);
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
      key: _scaffoldKey,
      backgroundColor: Colors.transparent,
      drawer: _buildBotDrawer(context),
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
                    GestureDetector(
                      onTap: () => _scaffoldKey.currentState?.openDrawer(),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.menu_rounded, color: NeonPalette.neonCyan, size: 22),
                      ),
                    ),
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
                    GestureDetector(
                      onTap: _startVoice,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: _listeningVoice
                              ? const LinearGradient(colors: [NeonPalette.neonCyan, NeonPalette.neonPink])
                              : null,
                          color: _listeningVoice ? null : Colors.transparent,
                          boxShadow: _listeningVoice
                              ? [BoxShadow(color: NeonPalette.neonPink.withValues(alpha: 0.5), blurRadius: 12)]
                              : null,
                        ),
                        child: Icon(
                          _listeningVoice ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                          color: _listeningVoice ? Colors.white : NeonPalette.neonPurple,
                          size: 20,
                        ),
                      ),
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

  Future<void> _loadBotExtras() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawHist = prefs.getString('bot_chat_history_v1');
      if (rawHist != null && rawHist.isNotEmpty) {
        final decoded = jsonDecode(rawHist) as List<dynamic>;
        _chatHistory
          ..clear()
          ..addAll(decoded.map((e) => Map<String, dynamic>.from(e as Map)));
      }
      final rawNames = prefs.getString('bot_custom_names_v1');
      if (rawNames != null && rawNames.isNotEmpty) {
        final decoded = Map<String, dynamic>.from(jsonDecode(rawNames) as Map);
        _customNames
          ..clear()
          ..addAll(decoded.map((k, v) => MapEntry(k, v.toString())));
      }
      _geminiApiKey = prefs.getString('bot_gemini_api_key_v1') ?? '';
      final savedModel = prefs.getString('bot_gemini_model_v1');
      if (savedModel != null && _geminiModels.any((m) => m['id'] == savedModel)) {
        _geminiModel = savedModel;
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _persistBotExtras() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bot_chat_history_v1', jsonEncode(_chatHistory.take(12).toList()));
      await prefs.setString('bot_custom_names_v1', jsonEncode(_customNames));
      await prefs.setString('bot_gemini_api_key_v1', _geminiApiKey.trim());
      await prefs.setString('bot_gemini_model_v1', _geminiModel);
    } catch (_) {}
  }

  void _startNewChat() {
    final userMsgs = _messages.where((m) => m.isUser).toList();
    if (userMsgs.isNotEmpty) {
      final title = userMsgs.first.text.length > 28
          ? '${userMsgs.first.text.substring(0, 28)}…'
          : userMsgs.first.text;
      _chatHistory.insert(0, {
        'title': title,
        'time': DateTime.now().toIso8601String(),
        'messages': _messages.map((m) => {'t': m.text, 'u': m.isUser}).toList(),
      });
      if (_chatHistory.length > 12) {
        _chatHistory.removeRange(12, _chatHistory.length);
      }
      _persistBotExtras();
    }
    setState(() {
      _messages
        ..clear()
        ..add(_ChatMsg('محادثة جديدة! أنا ${_cfg.name}، أقدر أساعدك في إيه النهارده؟ ✨', false));
    });
    Navigator.of(context).pop();
  }

  Future<void> _editCharacterNameDialog() async {
    final current = _customNames[_cfg.shape] ?? _cfg.name;
    final ctrl = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141628),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: NeonPalette.neonCyan.withValues(alpha: 0.45)),
        ),
        title: const Text('تعديل اسم الشخصية', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'اكتب اسم الشخصية...',
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: const Color(0xFF0D0F1E),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(backgroundColor: NeonPalette.neonPurple, foregroundColor: Colors.white),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      setState(() {
        _customNames[_cfg.shape] = result;
        _cfg = _cfg.copyWith(name: result);
      });
      widget.onSaveConfig(_cfg);
      _persistBotExtras();
      if (_robotRunning) {
        await NativeBridge.updateRobotConfig(
          shape: _cfg.shape,
          color: _cfg.colorValue,
          bubbleBgColor: _cfg.bubbleBgValue,
          name: _cfg.name,
          roaming: _cfg.roaming,
        );
      }
    }
  }

  Widget _buildBotDrawer(BuildContext context) {
    final activeName = _customNames[_cfg.shape] ?? _cfg.name;
    return Drawer(
      backgroundColor: const Color(0xF20D0F1E),
      width: 295,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drawer header
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: NeonPalette.neonCyan,
                      boxShadow: [BoxShadow(color: NeonPalette.neonCyan, blurRadius: 8)],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Bot Menu', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // + New Chat button
              GestureDetector(
                onTap: _startNewChat,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(colors: [NeonPalette.neonCyan, NeonPalette.neonPurple]),
                    boxShadow: [BoxShadow(color: NeonPalette.neonCyan.withValues(alpha: 0.25), blurRadius: 14)],
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 6),
                      Text('محادثة جديدة • New Chat', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Clear Chat / History button moved directly under New Chat
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _messages
                      ..clear()
                      ..add(_ChatMsg('تم مسح المحادثة! أقدر أساعدك في إيه دلوقتي؟ ✨', false));
                    _chatHistory.clear();
                  });
                  _persistBotExtras();
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.delete_outline_rounded, color: NeonPalette.neonPink, size: 18),
                label: const Text('مسح المحادثة والسجل', style: TextStyle(color: NeonPalette.neonPink, fontWeight: FontWeight.w700, fontSize: 13)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: NeonPalette.neonPink.withValues(alpha: 0.6)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
              ),
              const SizedBox(height: 16),
              // Chat History
              const Row(
                children: [
                  Icon(Icons.history_rounded, color: Colors.white54, size: 16),
                  SizedBox(width: 6),
                  Text('سجل المحادثات • History', style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _chatHistory.isEmpty
                    ? Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: const Text(
                          'لسه مفيش محادثات محفوظة.\nاضغط محادثة جديدة عشان يتحفظ السجل.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _chatHistory.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final item = _chatHistory[idx];
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              final rawList = (item['messages'] as List?) ?? [];
                              setState(() {
                                _messages
                                  ..clear()
                                  ..addAll(rawList.map((e) {
                                    final m = Map<String, dynamic>.from(e as Map);
                                    return _ChatMsg(m['t']?.toString() ?? '', m['u'] == true);
                                  }));
                              });
                              Navigator.of(context).pop();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.chat_bubble_outline_rounded, color: NeonPalette.neonCyan, size: 15),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item['title']?.toString() ?? 'محادثة',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _relativeTime(item['time']?.toString()),
                                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 14),
              // Character Name editable card
              const Row(
                children: [
                  Icon(Icons.edit_rounded, color: Colors.white54, size: 15),
                  SizedBox(width: 6),
                  Text('اسم الشخصية • Character Name', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: _editCharacterNameDialog,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF171A30),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: NeonPalette.neonPurple.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      ClipOval(
                        child: Image.asset(_characterAsset(_cfg.shape), width: 30, height: 30, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(activeName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                      const Icon(Icons.edit_outlined, color: NeonPalette.neonCyan, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // 7 Neon Theme Colors
              const Row(
                children: [
                  Icon(Icons.palette_outlined, color: Colors.white54, size: 15),
                  SizedBox(width: 6),
                  Text('ألوان النيون • Theme Colors', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: _bodyColors.map((colVal) {
                  final selected = _cfg.colorValue == colVal;
                  final c = Color(colVal);
                  return GestureDetector(
                    onTap: () {
                      setState(() => _cfg = _cfg.copyWith(colorValue: colVal));
                      widget.onSaveConfig(_cfg);
                      if (_robotRunning) {
                        NativeBridge.updateRobotConfig(
                          shape: _cfg.shape,
                          color: _cfg.colorValue,
                          bubbleBgColor: _cfg.bubbleBgValue,
                          name: _cfg.name,
                          roaming: _cfg.roaming,
                        );
                      }
                    },
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c,
                        border: selected ? Border.all(color: Colors.white, width: 2.5) : null,
                        boxShadow: [BoxShadow(color: c.withValues(alpha: selected ? 0.65 : 0.25), blurRadius: selected ? 10 : 4)],
                      ),
                      child: selected ? const Icon(Icons.check_rounded, color: Colors.black, size: 16) : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              // Bot Settings button (matches 1000108083.jpg)
              GestureDetector(
                onTap: _showBotSettingsSheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15182B),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: NeonPalette.neonCyan.withValues(alpha: 0.55), width: 1.4),
                    boxShadow: [BoxShadow(color: NeonPalette.neonPurple.withValues(alpha: 0.25), blurRadius: 12)],
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.settings_outlined, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text('Bot Settings', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  _geminiApiKey.trim().isNotEmpty ? 'AI: $_geminiModel' : 'Offline Mode • v5.9.96',
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  String _naturalOfflineReply(String input) {
    final q = input.toLowerCase().trim();
    final idx = DateTime.now().millisecond;
    if (q.contains('السلام عليكم')) {
      final list = [
        'وعليكم السلام ورحمة الله وبركاته يا غالي! عامل إيه؟',
        'وعليكم السلام يا بطل، منورني النهارده ✨',
      ];
      return list[idx % list.length];
    }
    if (q.contains('اهلا') || q.contains('أهلا') || q.contains('أهلاً') || q.contains('ازيك') || q.contains('إزيك') || q.contains('هاي') || q.contains('hello') || q.contains('hi')) {
      final list = [
        'أهلاً بيك يا صاحبي! أنا تمام والحمد لله، أنت عامل إيه؟',
        'يا هلا! منور الدنيا، أقدر أساعدك في إيه النهارده؟ ✨',
        'هاي! أنا ${_cfg.name} ومبسوط إني بكلمك 💙',
      ];
      return list[idx % list.length];
    }
    if (q.contains('عامل ايه') || q.contains('عامل إيه') || q.contains('اخبارك') || q.contains('أخبارك') || q.contains('كيفك')) {
      final list = [
        'الحمد لله زي الفل! أنت أخبارك إيه وطمني عليك؟',
        'كله تمام ورايق على الآخر 😄 محتاج حاجة أساعدك فيها؟',
      ];
      return list[idx % list.length];
    }
    if (q.contains('اسمك') || q.contains('انت مين') || q.contains('أنت مين')) {
      return 'أنا ${_cfg.name}، مساعدك الذكي في Style Home 💙';
    }
    if (q.contains('شكرا') || q.contains('شكرًا') || q.contains('تسلم') || q.contains('حبيبي')) {
      final list = [
        'العفو يا غالي، تحت أمرك دايماً ✨',
        'حبيبي تسلم، أي خدمة أنا موجود!',
      ];
      return list[idx % list.length];
    }
    if (q.contains('بحبك') || q.contains('بتحبني')) {
      return 'وأنا كمان مبسوط جداً إني معاك دايماً 💙✨';
    }
    if (q.contains('تاريخ') || q.contains('النهارده كام') || q.contains('اليوم')) {
      final now = DateTime.now();
      return 'النهارده ${now.day}/${now.month}/${now.year} 📅';
    }
    if (q.contains('نكتة') || q.contains('ضحكني')) {
      final jokes = [
        'واحد بيقول للتاني: بطارية الموبايل بتخلص بسرعة. قاله: شيلها من الشمس عشان بتعرق 😂',
        'مبرمج راح ينام، مراته قالتله هات معاك لبن ولو لقيت بيض هات 6. رجع ومعاه 6 علب لبن عشان لقى بيض 😄',
      ];
      return jokes[idx % jokes.length];
    }
    if (q.contains('باي') || q.contains('سلام') || q.contains('تصبح')) {
      return 'في حفظ الله يا صاحبي، وأنا موجود وقت ما تحب ترجع تكلمني 👋';
    }
    final general = [
      'حلو كلامك! لو عايزني أرد عليك بذكاء في أي موضوع، تقدر تحط مفتاح Gemini API في إعدادات البوت (Bot Settings) من القائمة الجانبية ✨',
      'معاك يا صاحبي! تقدر تكلمني عادي أو تقولي البطارية كام، الساعة كام، أو أفتحلك الأغاني والخلفيات.',
    ];
    return general[idx % general.length];
  }

  Future<String?> _askGemini(String prompt) async {
    final key = _geminiApiKey.trim();
    if (key.isEmpty) return null;
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$_geminiModel:generateContent?key=$key',
      );
      final body = jsonEncode({
        'system_instruction': {
          'parts': [
            {
              'text': 'أنت ${_cfg.name} مساعد ذكي ودود داخل تطبيق Style Home. رد باللهجة المصرية اللطيفة وبإجابات واضحة ومختصرة.',
            }
          ]
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': prompt}
            ]
          }
        ],
      });
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 25));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final candidates = data['candidates'] as List<dynamic>?;
        if (candidates != null && candidates.isNotEmpty) {
          final parts = candidates[0]['content']?['parts'] as List<dynamic>?;
          final out = parts?.map((e) => e['text']?.toString() ?? '').join('').trim();
          if (out != null && out.isNotEmpty) return out;
        }
      }
    } catch (_) {}
    return null;
  }

  String _relativeTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    try {
      final dt = DateTime.parse(iso);
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'الآن';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays == 1) return 'Yesterday';
      return '${diff.inDays}d ago';
    } catch (_) {
      return '';
    }
  }

  void _showBotSettingsSheet() {
    Navigator.of(context).pop();
    final keyCtrl = TextEditingController(text: _geminiApiKey);
    String tempModel = _geminiModel;
    bool obscureKey = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            decoration: BoxDecoration(
              color: const Color(0xF50E1122),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(color: NeonPalette.neonCyan.withValues(alpha: 0.45)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Row(
                    children: [
                      Icon(Icons.settings_rounded, color: NeonPalette.neonCyan, size: 20),
                      SizedBox(width: 8),
                      Text('Bot Settings', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('نطق الردود', style: TextStyle(color: Colors.white)),
                    value: _voiceReplyEnabled,
                    activeColor: NeonPalette.neonCyan,
                    onChanged: (v) {
                      setState(() => _voiceReplyEnabled = v);
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تجول الروبوت على الشاشة', style: TextStyle(color: Colors.white)),
                    value: _cfg.roaming,
                    activeColor: NeonPalette.neonPurple,
                    onChanged: (v) {
                      setState(() => _cfg = _cfg.copyWith(roaming: v));
                      setSheetState(() {});
                      widget.onSaveConfig(_cfg);
                      if (_robotRunning) {
                        NativeBridge.updateRobotConfig(
                          shape: _cfg.shape,
                          color: _cfg.colorValue,
                          bubbleBgColor: _cfg.bubbleBgValue,
                          name: _cfg.name,
                          roaming: _cfg.roaming,
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  const Text('نموذج Gemini الذكي (اختياري بالنت)', style: TextStyle(color: Color(0xFFA5B4FC), fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF171A30),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: NeonPalette.neonPurple.withValues(alpha: 0.45)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        dropdownColor: const Color(0xFF171A30),
                        value: tempModel,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        items: _geminiModels
                            .map((m) => DropdownMenuItem(value: m['id'], child: Text(m['label']!)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => tempModel = v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('مفتاح Gemini API (محفوظ على جهازك فقط • مخفي)', style: TextStyle(color: Color(0xFFA5B4FC), fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: keyCtrl,
                    obscureText: obscureKey,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'AIza... (اختياري)',
                      hintStyle: const TextStyle(color: Colors.white30),
                      filled: true,
                      fillColor: const Color(0xFF171A30),
                      suffixIcon: IconButton(
                        onPressed: () => setSheetState(() => obscureKey = !obscureKey),
                        icon: Icon(obscureKey ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Colors.white54, size: 19),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: NeonPalette.neonCyan.withValues(alpha: 0.35)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _geminiApiKey = keyCtrl.text.trim();
                              _geminiModel = tempModel;
                            });
                            _persistBotExtras();
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: const LinearGradient(colors: [NeonPalette.neonCyan, NeonPalette.neonPurple]),
                            ),
                            child: const Text('حفظ الإعدادات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

}
