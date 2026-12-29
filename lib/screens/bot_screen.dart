import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

import '../models/app_models.dart';
import '../services/native_bridge.dart';

class _ChatMsg {
  final String text;
  final bool isUser;
  const _ChatMsg(this.text, this.isUser);
}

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
  bool _showCustomize = false;
  bool _voiceReplyEnabled = true;
  int _tick = 0;
  Timer? _animTimer;

  static const _shapes = <Map<String, String>>[
    {'key': 'robot', 'label': 'روبوت ببجي'},
    {'key': 'anime_chibi', 'label': 'أنمي كيوت'},
    {'key': 'anime_boy', 'label': 'شخصية الولد'},
    {'key': 'anime_girl', 'label': 'شخصية البنت'},
    {'key': 'mecha', 'label': 'آلي مدرّع'},
    {'key': 'cat_bot', 'label': 'قطة روبوت'},
    {'key': 'ghost', 'label': 'شبح لطيف'},
    {'key': 'orb', 'label': 'كرة طاقة'},
  ];

  static const _bodyColors = <int>[
    0xFF7C4DFF,
    0xFF00E5FF,
    0xFF3B82F6,
    0xFF10B981,
    0xFFF59E0B,
    0xFFEC4899,
    0xFFEF4444,
    0xFFE5E7EB,
  ];

  static const _bubbleColors = <int>[
    0xDD141422,
    0xDD1E293B,
    0xDD312E81,
    0xDD0F766E,
    0xDD701A75,
    0xDD7C2D12,
    0xCC000000,
    0xAAFFFFFF,
  ];

  static const _quickCommands = [
    'اطلع على الشاشة',
    'افتح الخلفيات',
    'افتح الويدجتس',
    'البطارية كام؟',
    'الساعة كام؟',
    'شغّل الأغنية',
    'اطلع الكلمات',
  ];

  @override
  void initState() {
    super.initState();
    _cfg = widget.config;
    _messages.add(_ChatMsg(
      'أهلاً بيك! أنا ${_cfg.name}، روبوتك المحلي بدون نت وبدون أي خدمات خارجية ✨\n'
      'قولي أي حاجة أو اضغط 🎤 واتكلم معايا: افتح الخلفيات، شغّل أغنية، اطلع على الشاشة، البطارية كام...',
      false,
    ));
    _checkRunning();
    if ((widget.initialVoiceText ?? '').trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleUserText(widget.initialVoiceText!.trim());
      });
    }
    _animTimer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      if (mounted) setState(() => _tick++);
    });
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
    _animTimer?.cancel();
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
                content: Text('فعّل إذن «الظهور فوق التطبيقات» عشان الروبوت يطلع على الشاشة'),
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
                content: Text('اسمح باستخدام الميكروفون عشان تقدر تتكلم مع الروبوت من الشاشة مباشرة.'),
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
          greeting: greeting ?? 'أهلاً! أنا ${_cfg.name}، اضغط عليا لو احتجت حاجة ✨',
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
          const SnackBar(content: Text('تعذّر تشغيل الميكروفون، اكتب رسالتك مباشرة')),
        );
      }
    }
  }

  Future<void> _pickAttachment() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('اختيار صورة'), onTap: () => Navigator.pop(context, 'image')),
          ListTile(leading: const Icon(Icons.insert_drive_file_outlined), title: const Text('اختيار ملفات'), onTap: () => Navigator.pop(context, 'files')),
        ]),
      ),
    );
    if (choice == null) return;
    try {
      if (choice == 'image') {
        final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88);
        if (image != null && mounted) setState(() => _attachments.add(image.path));
      } else {
        final result = await FilePicker.platform.pickFiles(allowMultiple: true, withData: false);
        if (result != null && mounted) {
          setState(() => _attachments.addAll(result.files.map((f) => f.path).whereType<String>()));
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر إرفاق الملف: $e')));
    }
  }

  void _sendWithAttachments() {
    final names = _attachments.map((p) => p.split('/').last).join('، ');
    final typed = _inputCtrl.text.trim();
    final message = [if (typed.isNotEmpty) typed, if (_attachments.isNotEmpty) 'المرفقات: $names'].join('\n');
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

    if (q.contains('اختفي') || q.contains('اخفي') || q.contains('اقفل الروبوت') || q.contains('انزل')) {
      if (_robotRunning) {
        await NativeBridge.stopRobotOverlay();
        setState(() => _robotRunning = false);
        reply = 'حاضر، نزلت من على الشاشة. لما تحتاجني قولي «اطلع على الشاشة» 👋';
      } else {
        reply = 'أنا أصلاً مستخبي جوه التطبيق هنا 😄';
      }
    } else if (q.contains('اطلع') || q.contains('اظهر') || q.contains('تعالى') || q.contains('على الشاشة')) {
      if (!_robotRunning) {
        await _toggleRobot(greeting: 'جيتلك أهو! أنا ${_cfg.name} ✨');
      }
      reply = _robotRunning
          ? 'طلعتلك على الشاشة وبتمشى! اضغط عليا لو عايز تكلمني أو تسحبني في أي مكان ✨'
          : 'محتاج إذن الظهور فوق التطبيقات عشان أطلع على الشاشة.';
    } else if (q.contains('استوديو') || q.contains('خلفيات') || q.contains('خلفية')) {
      widget.onNavigateTab(0);
      reply = 'فتحتلك قسم الخلفيات والاستوديو! اختار الصورة اللي تعجبك 🎨';
    } else if (q.contains('قفل') || q.contains('ساعة القفل') || q.contains('شاشة القفل')) {
      widget.onNavigateTab(1);
      reply = 'ودّيتك على استوديو شاشة القفل والساعة 🔒';
    } else if (q.contains('كلمات')) {
      final show = !(q.contains('اخفي') || q.contains('اقفل'));
      await NativeBridge.setFloatingLyrics(show);
      reply = show
          ? 'حاضر، طلّعتلك شريط كلمات الأغنية فوق الشاشة ♪'
          : 'تمام، خفيت شريط الكلمات.';
    } else if (q.contains('اغنية') || q.contains('أغنية') || q.contains('اغاني') || q.contains('أغاني') || q.contains('موسيقى') || q.contains('شغل') || q.contains('شغّل')) {
      if (q.contains('وقف') || q.contains('وقّف') || q.contains('اقفل')) {
        await NativeBridge.stopMusic();
        reply = 'وقّفت الأغنية يا بطل ⏹';
      } else if (q.contains('كمل') || q.contains('شغّل الأغنية') || q.contains('شغل الأغنية')) {
        await NativeBridge.togglePlayPause();
        reply = 'تمام، شغّلت/بدّلت حالة الأغنية ♪';
      } else {
        widget.onNavigateTab(2);
        reply = 'فتحتلك قسم الأغاني! اختار أي أغنية وهشغّلهالك فوراً ♪';
      }
    } else if (q.contains('وقف') || q.contains('وقّف')) {
      await NativeBridge.togglePlayPause();
      reply = 'تم إيقاف/تشغيل الموسيقى مؤقتاً ⏸';
    } else if (q.contains('ويدجت') || q.contains('ودجت') || q.contains('ويجت')) {
      widget.onNavigateTab(3);
      reply = 'فتحتلك استوديو الويدجتس (الساعة الشفافة وويدجت الأغاني) 🧩';
    } else if (q.contains('اعدادات') || q.contains('إعدادات') || q.contains('سامسونج') || q.contains('جود لوك')) {
      widget.onNavigateTab(5);
      reply = 'ودّيتك على الإعدادات وأدوات سامسونج ⚙️';
    } else if (q.contains('بطاري') || q.contains('شحن')) {
      final level = await NativeBridge.getBatteryLevel();
      reply = level >= 0
          ? 'بطارية جهازك دلوقتي $level% 🔋'
          : 'مقدرتش أقرأ نسبة البطارية حالياً.';
    } else if (q.contains('ساعة') || q.contains('وقت') || q.contains('كام الساعة')) {
      final now = DateTime.now();
      final hh = now.hour.toString().padLeft(2, '0');
      final mm = now.minute.toString().padLeft(2, '0');
      reply = 'الساعة دلوقتي $hh:$mm ⏰';
    } else if (q.contains('تاريخ') || q.contains('النهارده') || q.contains('يوم')) {
      final now = DateTime.now();
      reply = 'النهارده ${now.day}/${now.month}/${now.year} 📅';
    } else if (q.contains('انمي') || q.contains('أنمي')) {
      _updateCfg(_cfg.copyWith(shape: 'anime_chibi'));
      reply = 'غيّرت شكلي لـ «أنمي كيوت»! إيه رأيك في اللوك الجديد؟ 🌸';
    } else if (q.contains('قطة') || q.contains('قطه')) {
      _updateCfg(_cfg.copyWith(shape: 'cat_bot'));
      reply = 'مياو! بقيت قطة روبوت 🐱🤖';
    } else if (q.contains('ببجي') || q.contains('روبوت') || q.contains('الي') || q.contains('آلي')) {
      _updateCfg(_cfg.copyWith(shape: 'robot'));
      reply = 'رجعت لوضع روبوت ببجي جاهز للمهمة 🤖⚡';
    } else if (q.contains('شبح')) {
      _updateCfg(_cfg.copyWith(shape: 'ghost'));
      reply = 'بوو! بقيت شبح لطيف على الشاشة 👻';
    } else if (q.contains('نكتة') || q.contains('نكته') || q.contains('ضحك')) {
      const jokes = [
        'مرة موبايل راح للدكتور، قاله: عندي شاشة مكسورة! قاله الدكتور: متخافش، دي مجرد «حالة» 😄',
        'ليه البطارية دايماً متعصبة؟ عشان بتفضى بسرعة! 😂',
        'واحد قال لروبوت: انت بتفكر؟ قاله: لأ أنا بشتغل من غير نت وبديهم على قد عقلهم 🤖✨',
      ];
      reply = jokes[_tick % jokes.length];
    } else if (q.contains('ازيك') || q.contains('أزيك') || q.contains('عامل ايه') || q.contains('السلام') || q.contains('اهلا') || q.contains('أهلا') || q.contains('هاي')) {
      reply = 'أهلاً بيك يا غالي! أنا تمام وزي الفل، أؤمرني عايزني أعمل إيه؟ 😊';
    } else if (q.contains('شكرا') || q.contains('شكراً') || q.contains('تسلم') || q.contains('عاش')) {
      reply = 'العفو يا بطل! أنا موجود دايماً معاك في أي وقت 💙';
    } else if (q.contains('بحبك') || q.contains('حلو') || q.contains('جامد')) {
      reply = 'ده من ذوقك يا نجم! وأنا بحب أساعدك دايماً ✨';
    } else if (q.contains('اسمك') || q.contains('مين انت')) {
      reply = 'أنا ${_cfg.name}، بوت ستايل هوم المحلي! بشتغل جوه جهازك بدون نت وبدون أي API خارجي 🤖';
    } else {
      reply = 'فهمتك! جرّب تقولي: «اطلع على الشاشة»، «افتح الخلفيات»، «افتح الويدجتس»، «شغّل أغنية»، «البطارية كام؟»، أو «غير شكلك لأنمي» ✨';
    }

    _addMsg(reply, false);
    if (_voiceReplyEnabled) {
      await NativeBridge.botSpeak(reply);
    }
    if (_robotRunning) {
      await NativeBridge.robotSay(reply);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bubbleColor = Color(_cfg.bubbleBgValue);
    final isLightBubble = bubbleColor.computeLuminance() > 0.6;
    final bubbleTextColor = isLightBubble ? Colors.black87 : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: Text('${_cfg.name} • بوت الشاشة'),
        actions: [
          IconButton(
            tooltip: _voiceReplyEnabled ? 'كتم صوت البوت' : 'تشغيل صوت البوت',
            icon: Icon(_voiceReplyEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            onPressed: () {
              setState(() => _voiceReplyEnabled = !_voiceReplyEnabled);
              if (!_voiceReplyEnabled) NativeBridge.botStopSpeak();
            },
          ),
          IconButton(
            tooltip: 'تخصيص الشكل واللون',
            icon: Icon(_showCustomize ? Icons.close : Icons.palette_outlined),
            onPressed: () => setState(() => _showCustomize = !_showCustomize),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Robot Preview + Toggle
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(_cfg.colorValue).withOpacity(0.25),
                    const Color(0xFF141422),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Color(_cfg.colorValue).withOpacity(0.45)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    height: 82,
                    child: (_cfg.shape == 'anime_boy' || _cfg.shape == 'anime_girl')
                        ? Image.asset(
                            _cfg.shape == 'anime_boy'
                                ? 'assets/characters/anime_boy.gif'
                                : 'assets/characters/anime_girl.gif',
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          )
                        : CustomPaint(
                            painter: _MiniPetPainter(
                              shape: _cfg.shape,
                              color: Color(_cfg.colorValue),
                              tick: _tick,
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: bubbleColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Color(_cfg.colorValue).withOpacity(0.7)),
                          ),
                          child: Text(
                            _robotRunning
                                ? 'موجود على الشاشة وبتمشى!'
                                : 'اضغط الزرار عشان أطلع على الشاشة ✨',
                            style: TextStyle(fontSize: 12, color: bubbleTextColor, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _busy ? null : () => _toggleRobot(),
                                icon: Icon(_robotRunning ? Icons.visibility_off : Icons.directions_run_rounded, size: 18),
                                label: Text(_robotRunning ? 'إخفاء الروبوت' : 'اطلع على الشاشة'),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton.filledTonal(
                              tooltip: 'تخصيص',
                              onPressed: () => setState(() => _showCustomize = !_showCustomize),
                              icon: const Icon(Icons.tune_rounded, size: 18),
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

          // Collapsible Customization Panel
          if (_showCustomize)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('شكل الشخصية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _shapes.map((s) {
                      return ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(s['label']!, style: const TextStyle(fontSize: 12)),
                        selected: _cfg.shape == s['key'],
                        onSelected: (_) => _updateCfg(_cfg.copyWith(shape: s['key'])),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  const Text('لون الروبوت', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: _bodyColors.map((c) {
                      final sel = _cfg.colorValue == c;
                      return GestureDetector(
                        onTap: () => _updateCfg(_cfg.copyWith(colorValue: c)),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(color: sel ? Colors.white : Colors.white24, width: sel ? 2.5 : 1),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  const Text('لون خلفية الرسائل (الفقاعة)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: _bubbleColors.map((c) {
                      final sel = _cfg.bubbleBgValue == c;
                      return GestureDetector(
                        onTap: () => _updateCfg(_cfg.copyWith(bubbleBgValue: c)),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(color: sel ? Color(_cfg.colorValue) : Colors.white30, width: sel ? 2.5 : 1),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('يتحرك ويمشي تلقائي على الشاشة', style: TextStyle(fontSize: 13)),
                    value: _cfg.roaming,
                    onChanged: (v) => _updateCfg(_cfg.copyWith(roaming: v)),
                  ),
                ],
              ),
            ),

          // Quick command chips
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _quickCommands.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final cmd = _quickCommands[i];
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(cmd, style: const TextStyle(fontSize: 12)),
                  onPressed: () => _handleUserText(cmd),
                );
              },
            ),
          ),

          const SizedBox(height: 4),

          // Chat list
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[i];
                return Align(
                  alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: const BoxConstraints(maxWidth: 300),
                    decoration: BoxDecoration(
                      color: m.isUser ? Color(_cfg.colorValue) : bubbleColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      m.text,
                      style: TextStyle(
                        color: m.isUser ? Colors.white : bubbleTextColor,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          if (_attachments.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: _attachments.map((path) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InputChip(
                    avatar: const Icon(Icons.attach_file, size: 16),
                    label: Text(path.split('/').last, overflow: TextOverflow.ellipsis),
                    onDeleted: () => setState(() => _attachments.remove(path)),
                  ),
                )).toList(),
              ),
            ),

          // Input bar with Voice and attachment buttons
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'إرفاق صورة أو ملف',
                    onPressed: _pickAttachment,
                    icon: const Icon(Icons.attach_file_rounded),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'تحدث بصوتك',
                    onPressed: _startVoice,
                    icon: const Icon(Icons.mic_rounded),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _handleUserText,
                      decoration: InputDecoration(
                        hintText: 'قول لـ ${_cfg.name} أي حاجة...',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'إرسال',
                    onPressed: _sendWithAttachments,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPetPainter extends CustomPainter {
  final String shape;
  final Color color;
  final int tick;

  _MiniPetPainter({
    required this.shape,
    required this.color,
    required this.tick,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final bob = sin(tick * 0.25) * 3;
    final blink = (tick % 45) >= 42;
    final paint = Paint()..isAntiAlias = true;

    canvas.save();
    canvas.translate(0, bob);

    switch (shape) {
      case 'anime_chibi':
        paint.color = color;
        canvas.drawCircle(Offset(cx, cy - 8), 24, paint);
        paint.color = const Color(0xFFFFE4D6);
        canvas.drawCircle(Offset(cx, cy - 5), 18, paint);
        paint.color = color;
        canvas.drawArc(Rect.fromCircle(center: Offset(cx, cy - 10), radius: 22), pi, pi, true, paint);
        paint.color = color;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + 20), width: 28, height: 22), const Radius.circular(10)), paint);
        _eyes(canvas, cx, cy - 4, 8, 4, const Color(0xFF231942), blink);
        break;
      case 'cat_bot':
        paint.color = color;
        canvas.drawPath(Path()..moveTo(cx - 20, cy - 12)..lineTo(cx - 16, cy - 32)..lineTo(cx - 4, cy - 18)..close(), paint);
        canvas.drawPath(Path()..moveTo(cx + 20, cy - 12)..lineTo(cx + 16, cy - 32)..lineTo(cx + 4, cy - 18)..close(), paint);
        canvas.drawCircle(Offset(cx, cy - 6), 20, paint);
        paint.color = const Color(0xFF0F172A);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - 5), width: 26, height: 14), const Radius.circular(7)), paint);
        _eyes(canvas, cx, cy - 5, 6, 3, const Color(0xFF34D399), blink);
        break;
      case 'ghost':
        paint.color = color;
        canvas.drawCircle(Offset(cx, cy - 6), 22, paint);
        canvas.drawRect(Rect.fromLTWH(cx - 22, cy - 6, 44, 24), paint);
        _eyes(canvas, cx, cy - 6, 8, 4, Colors.white, blink);
        break;
      case 'orb':
        paint.color = color.withOpacity(0.35);
        canvas.drawCircle(Offset(cx, cy), 30, paint);
        paint.color = color;
        canvas.drawCircle(Offset(cx, cy), 22, paint);
        paint.color = const Color(0xFF090B14);
        canvas.drawCircle(Offset(cx, cy), 14, paint);
        _eyes(canvas, cx, cy, 5, 3, const Color(0xFF00E5FF), blink);
        break;
      case 'mecha':
        paint.color = color;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + 8), width: 52, height: 32), const Radius.circular(8)), paint);
        paint.color = const Color(0xFF111827);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - 16), width: 34, height: 22), const Radius.circular(6)), paint);
        paint.color = blink ? color : const Color(0xFFFACC15);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - 16), width: 24, height: 6), const Radius.circular(3)), paint);
        break;
      default:
        paint.color = color;
        canvas.drawLine(Offset(cx, cy - 26), Offset(cx, cy - 36), paint..strokeWidth = 3);
        canvas.drawCircle(Offset(cx, cy - 37), 4, paint..color = const Color(0xFF00E5FF));
        paint.color = color;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy + 12), width: 38, height: 26), const Radius.circular(9)), paint);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - 14), width: 42, height: 26), const Radius.circular(11)), paint);
        paint.color = const Color(0xFF0B1020);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy - 14), width: 32, height: 15), const Radius.circular(7)), paint);
        _eyes(canvas, cx, cy - 14, 7, 3.5, const Color(0xFF00E5FF), blink);
    }

    canvas.restore();
  }

  void _eyes(Canvas canvas, double cx, double y, double gap, double r, Color c, bool blink) {
    final p = Paint()..color = c..strokeWidth = 2.5;
    if (blink) {
      canvas.drawLine(Offset(cx - gap - r, y), Offset(cx - gap + r, y), p);
      canvas.drawLine(Offset(cx + gap - r, y), Offset(cx + gap + r, y), p);
    } else {
      canvas.drawCircle(Offset(cx - gap, y), r, p);
      canvas.drawCircle(Offset(cx + gap, y), r, p);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPetPainter oldDelegate) => true;
}
