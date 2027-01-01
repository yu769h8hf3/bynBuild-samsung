import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_strings.dart';
import '../services/native_bridge.dart';

/// Offline Translator Screen — rebuilt to match 1000107512.jpg exactly.
class TranslatorScreen extends StatefulWidget {
  final String initialText;

  const TranslatorScreen({super.key, this.initialText = ''});

  @override
  State<TranslatorScreen> createState() => _TranslatorScreenState();
}

class _TranslatorScreenState extends State<TranslatorScreen> {
  static const List<Map<String, String>> _langs = [
    {'code': 'ar', 'name': 'العربية', 'locale': 'ar-EG', 'flag': '🇪🇬', 'size': '~45 MB'},
    {'code': 'en', 'name': 'الإنجليزية', 'locale': 'en-US', 'flag': '🇺🇸', 'size': '~35 MB'},
    {'code': 'fr', 'name': 'الفرنسية', 'locale': 'fr-FR', 'flag': '🇫🇷', 'size': '~38 MB'},
    {'code': 'es', 'name': 'الإسبانية', 'locale': 'es-ES', 'flag': '🇪🇸', 'size': '~40 MB'},
    {'code': 'it', 'name': 'الإيطالية', 'locale': 'it-IT', 'flag': '🇮🇹', 'size': '~36 MB'},
    {'code': 'de', 'name': 'الألمانية', 'locale': 'de-DE', 'flag': '🇩🇪', 'size': '~45 MB'},
    {'code': 'ru', 'name': 'الروسية', 'locale': 'ru-RU', 'flag': '🇷🇺', 'size': '~48 MB'},
    {'code': 'ja', 'name': 'اليابانية', 'locale': 'ja-JP', 'flag': '🇯🇵', 'size': '~52 MB'},
    {'code': 'ko', 'name': 'الكورية', 'locale': 'ko-KR', 'flag': '🇰🇷', 'size': '~48 MB'},
    {'code': 'zh', 'name': 'الصينية', 'locale': 'zh-CN', 'flag': '🇨🇳', 'size': '~58 MB'},
    {'code': 'id', 'name': 'الإندونيسية', 'locale': 'id-ID', 'flag': '🇮🇩', 'size': '~35 MB'},
    {'code': 'tr', 'name': 'التركية', 'locale': 'tr-TR', 'flag': '🇹🇷', 'size': '~40 MB'},
    {'code': 'pt', 'name': 'البرتغالية', 'locale': 'pt-BR', 'flag': '🇧🇷', 'size': '~38 MB'},
    {'code': 'hi', 'name': 'الهندية', 'locale': 'hi-IN', 'flag': '🇮🇳', 'size': '~44 MB'},
    {'code': 'ur', 'name': 'الأردية', 'locale': 'ur-PK', 'flag': '🇵🇰', 'size': '~42 MB'},
    {'code': 'fa', 'name': 'الفارسية', 'locale': 'fa-IR', 'flag': '🇮🇷', 'size': '~42 MB'},
    {'code': 'nl', 'name': 'الهولندية', 'locale': 'nl-NL', 'flag': '🇳🇱', 'size': '~36 MB'},
    {'code': 'pl', 'name': 'البولندية', 'locale': 'pl-PL', 'flag': '🇵🇱', 'size': '~40 MB'},
    {'code': 'sv', 'name': 'السويدية', 'locale': 'sv-SE', 'flag': '🇸🇪', 'size': '~35 MB'},
    {'code': 'el', 'name': 'اليونانية', 'locale': 'el-GR', 'flag': '🇬🇷', 'size': '~42 MB'},
    {'code': 'th', 'name': 'التايلاندية', 'locale': 'th-TH', 'flag': '🇹🇭', 'size': '~44 MB'},
    {'code': 'vi', 'name': 'الفيتنامية', 'locale': 'vi-VN', 'flag': '🇻🇳', 'size': '~38 MB'},
  ];

  late final TextEditingController _inputCtrl;
  String _source = 'en';
  String _target = 'ar';
  String _output = '';
  bool _busy = false;
  bool _listening = false;
  bool _autoSpeak = true;
  Set<String> _downloaded = {};
  String? _loadingModel;

  @override
  void initState() {
    super.initState();
    _inputCtrl = TextEditingController(text: widget.initialText);
    _inputCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _refreshModels();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Map<String, String> _langObj(String code) {
    return _langs.firstWhere(
      (l) => l['code'] == code,
      orElse: () => {'code': code, 'name': code, 'locale': code, 'flag': '🌐'},
    );
  }

  String _localeFor(String code) => _langObj(code)['locale'] ?? code;
  String _nameFor(String code) => _langObj(code)['name'] ?? code;
  String _flagFor(String code) => _langObj(code)['flag'] ?? '🌐';

  Future<void> _refreshModels() async {
    final list = await NativeBridge.getDownloadedTranslationModels();
    if (mounted) {
      setState(() => _downloaded = list.toSet());
    }
  }

  Future<void> _translate({bool speakAfter = false}) async {
    final txt = _inputCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() => _busy = true);
    try {
      final res = await NativeBridge.translateText(
        text: txt,
        source: _source,
        target: _target,
      );
      if (mounted) setState(() => _output = res);
      if (speakAfter && res.trim().isNotEmpty) {
        await NativeBridge.botSpeak(res, lang: _localeFor(_target));
      }
      _refreshModels();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّرت الترجمة: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _voiceTranslate() async {
    if (_listening) {
      await NativeBridge.stopVoiceInput();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (_busy) return;
    setState(() => _listening = true);
    NativeBridge.setVoicePartialListener((partial) {
      if (mounted && _listening) {
        setState(() {
          _inputCtrl.text = partial;
          _inputCtrl.selection = TextSelection.fromPosition(TextPosition(offset: partial.length));
        });
      }
    });
    try {
      final spoken = await NativeBridge.startVoiceInput(
        lang: _localeFor(_source),
        prompt: 'اتكلم باللغة ${_nameFor(_source)} للترجمة...',
      );
      NativeBridge.setVoicePartialListener(null);
      if (!mounted) return;
      if (spoken != null && spoken.trim().isNotEmpty) {
        _inputCtrl.text = spoken.trim();
        await _translate(speakAfter: _autoSpeak);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تشغيل المايك: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _downloadPack(String code, String name) async {
    if (_loadingModel != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'جاري تحميل "${_nameFor(_loadingModel!)}" حالياً — استنى تخلص الأول'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() => _loadingModel = code);
    try {
      await NativeBridge.downloadTranslationModel(code).timeout(
        const Duration(seconds: 50),
        onTimeout: () => throw Exception(
            'انتهت مهلة التحميل — تأكد من الإنترنت أو Google Play Services وأعد المحاولة'),
      );
      await _refreshModels();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تحميل لغة "$name" — هتشتغل بدون نت!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل تحميل "$name": $e'),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingModel = null);
    }
  }

  Future<void> _deletePack(String code, String name) async {
    if (_loadingModel != null) return;
    setState(() => _loadingModel = code);
    try {
      await NativeBridge.deleteTranslationModel(code);
      await _refreshModels();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حذف حزمة "$name" لتوفير المساحة')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل الحذف: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingModel = null);
    }
  }

  void _swap() {
    setState(() {
      final tmp = _source;
      _source = _target;
      _target = tmp;
      if (_output.isNotEmpty) {
        _inputCtrl.text = _output;
        _output = '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final offlineReady =
        _downloaded.contains(_source) && _downloaded.contains(_target);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header: Translator + Offline Mode dot + Refresh
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.translatorTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: offlineReady
                                    ? const Color(0xFF22C55E)
                                    : NeonPalette.neonCyan,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              offlineReady
                                  ? 'ترجمة محلية كاملة • Offline'
                                  : 'وضع محلي بدون إنترنت • Local Offline',
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final status = await NativeBridge.downloadOfflineVoicePack(
                          _localeFor(_source),
                        );
                        if (!mounted) return;
                        final msg = status == 'triggered'
                            ? 'تم بدء تنزيل حزمة الصوت أوفلاين للغة ${_nameFor(_source)}'
                            : status == 'settings'
                                ? 'تم فتح إعدادات حزم الصوت لتنزيل ${_nameFor(_source)}'
                                : 'تعذّر فتح إعدادات حزم الصوت على هذا الجهاز';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(msg)),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: NeonPalette.neonCyan.withValues(alpha: 0.14),
                          border: Border.all(
                            color: NeonPalette.neonCyan.withValues(alpha: 0.55),
                            width: 1,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.record_voice_over_rounded,
                                color: Color(0xFF67E8F9), size: 15),
                            SizedBox(width: 4),
                            Text(
                              'حزم الصوت',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: s.refreshTooltip,
                    onPressed: _refreshModels,
                    icon: const Icon(Icons.refresh_rounded,
                        color: Colors.white, size: 22),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
                children: [
                  // 1. Language selector capsule bar (1000107512.jpg)
                  Container(
                    padding: const EdgeInsets.all(1.3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: const LinearGradient(
                        colors: [
                          NeonPalette.neonCyan,
                          NeonPalette.neonPurple,
                          NeonPalette.neonPink,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: NeonPalette.neonCyan.withValues(alpha: 0.16),
                          blurRadius: 16,
                          offset: const Offset(-4, 2),
                        ),
                        BoxShadow(
                          color: NeonPalette.neonPink.withValues(alpha: 0.16),
                          blurRadius: 16,
                          offset: const Offset(4, 2),
                        ),
                      ],
                    ),
                    child: Container(
                      height: 54,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28.8),
                        color: const Color(0xEE181726),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _langDropdown(
                              value: _source,
                              onChanged: (v) {
                                if (v != null) setState(() => _source = v);
                              },
                            ),
                          ),
                          GestureDetector(
                            onTap: _swap,
                            child: Container(
                              width: 40,
                              height: 40,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              padding: const EdgeInsets.all(1.3),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    NeonPalette.neonCyan,
                                    NeonPalette.neonPink,
                                  ],
                                ),
                              ),
                              child: Container(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFF1D1B30),
                                ),
                                child: const Icon(
                                  Icons.swap_horiz_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: _langDropdown(
                              value: _target,
                              onChanged: (v) {
                                if (v != null) setState(() => _target = v);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Input Glass Card with cyan-purple glowing border
                  Container(
                    padding: const EdgeInsets.all(1.3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          NeonPalette.neonCyan,
                          NeonPalette.neonPurple,
                        ],
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18.8),
                        color: const Color(0xEE1B192B),
                      ),
                      child: Column(
                        children: [
                          TextField(
                            controller: _inputCtrl,
                            maxLines: 4,
                            maxLength: 2000,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              height: 1.45,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'اكتب أو الصق النص للترجمة...',
                              hintStyle: TextStyle(color: Colors.white38),
                              border: InputBorder.none,
                              counterText: '',
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'تحدث بالمايك',
                                visualDensity: VisualDensity.compact,
                                onPressed:
                                    _listening ? null : _voiceTranslate,
                                icon: Icon(
                                  _listening
                                      ? Icons.mic_rounded
                                      : Icons.mic_none_rounded,
                                  color: _listening
                                      ? NeonPalette.neonCyan
                                      : Colors.white60,
                                  size: 20,
                                ),
                              ),
                              IconButton(
                                tooltip: 'لصق',
                                visualDensity: VisualDensity.compact,
                                onPressed: () async {
                                  final data =
                                      await Clipboard.getData('text/plain');
                                  if (data?.text != null &&
                                      data!.text!.isNotEmpty) {
                                    _inputCtrl.text = data.text!;
                                  }
                                },
                                icon: const Icon(Icons.attach_file_rounded,
                                    color: Colors.white60, size: 19),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'مسح',
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  _inputCtrl.clear();
                                  setState(() => _output = '');
                                },
                                icon: const Icon(Icons.close_rounded,
                                    color: Colors.white60, size: 19),
                              ),
                              Text(
                                '${_inputCtrl.text.length} / 2000',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 3. Action Buttons Row: Translate → | Speak & Translate
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _busy
                              ? null
                              : () => _translate(speakAfter: false),
                          child: Container(
                            height: 46,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF9333EA),
                                  Color(0xFFEC4899),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFEC4899)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_busy)
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                else ...[
                                  const Text(
                                    'ترجمة',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.arrow_forward_rounded,
                                      color: Colors.white, size: 18),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap:
                              (_busy || _listening) ? null : _voiceTranslate,
                          child: Container(
                            height: 46,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              color: const Color(0xEE181A2C),
                              border: Border.all(
                                color: NeonPalette.neonCyan,
                                width: 1.3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: NeonPalette.neonCyan
                                      .withValues(alpha: 0.22),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _listening
                                      ? Icons.hearing_rounded
                                      : Icons.graphic_eq_rounded,
                                  color: const Color(0xFF67E8F9),
                                  size: 19,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _listening ? 'بيسمعك...' : 'اتكلم وترجم',
                                  style: const TextStyle(
                                    color: Color(0xFF7DD3FC),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 4. Translated Text Output Glass Card (purple-pink glowing border)
                  Container(
                    padding: const EdgeInsets.all(1.3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          NeonPalette.neonPurple,
                          NeonPalette.neonPink,
                        ],
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18.8),
                        color: const Color(0xEE1B162B),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الترجمة',
                            style: TextStyle(
                              color: Colors.purpleAccent.shade100,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            _output.isNotEmpty
                                ? _output
                                : 'النتيجة هتظهر هنا...',
                            style: TextStyle(
                              color: _output.isNotEmpty
                                  ? Colors.white
                                  : Colors.white38,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'نسخ',
                                visualDensity: VisualDensity.compact,
                                onPressed: _output.isEmpty
                                    ? null
                                    : () async {
                                        await Clipboard.setData(
                                            ClipboardData(text: _output));
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                                content:
                                                    Text('تم نسخ الترجمة')),
                                          );
                                        }
                                      },
                                icon: const Icon(Icons.copy_rounded,
                                    color: Colors.white70, size: 19),
                              ),
                              IconButton(
                                tooltip: 'نطق الترجمة',
                                visualDensity: VisualDensity.compact,
                                onPressed: _output.isEmpty
                                    ? null
                                    : () => NativeBridge.botSpeak(
                                          _output,
                                          lang: _localeFor(_target),
                                        ),
                                icon: const Icon(Icons.volume_up_rounded,
                                    color: Colors.white70, size: 20),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'نطق تلقائي بعد الكلام',
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    setState(() => _autoSpeak = !_autoSpeak),
                                icon: Icon(
                                  _autoSpeak
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: _autoSpeak
                                      ? NeonPalette.neonCyan
                                      : Colors.white54,
                                  size: 21,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 5. Offline Language Packs (30-60 MB)
                  const Text(
                    'حزم اللغات بدون نت (30-60 MB)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    s.translatorPackHint,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11.5,
                    ),
                  ),
                  if (_loadingModel != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF231D3B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: NeonPalette.neonCyan.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: NeonPalette.neonCyan,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${s.translatorDownloadingPrefix} ${_nameFor(_loadingModel!)} ${s.translatorDownloadingSuffix}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _langs.map((l) {
                      final code = l['code']!;
                      final name = l['name']!;
                      final installed = _downloaded.contains(code);
                      final loading = _loadingModel == code;
                      return GestureDetector(
                        onTap: loading
                            ? null
                            : () => installed
                                ? _deletePack(code, name)
                                : _downloadPack(code, name),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: installed
                                ? const Color(0xFF1B2B28)
                                : const Color(0xFF1E1C2E),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: installed
                                  ? const Color(0xFF22C55E)
                                      .withValues(alpha: 0.55)
                                  : Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                installed ? name : '$name (${l['size'] ?? '30-60 MB'})',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (loading)
                                const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: NeonPalette.neonCyan,
                                  ),
                                )
                              else
                                Icon(
                                  installed
                                      ? Icons.check_circle_rounded
                                      : Icons.download_rounded,
                                  size: 16,
                                  color: installed
                                      ? const Color(0xFF22C55E)
                                      : Colors.white70,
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
          ],
        ),
      ),
    );
  }

  Widget _langDropdown({
    required String value,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        dropdownColor: const Color(0xFF1D1B30),
        icon: const Icon(Icons.keyboard_arrow_down_rounded,
            color: Colors.white60, size: 18),
        items: _langs.map((l) {
          return DropdownMenuItem<String>(
            value: l['code'],
            child: Row(
              children: [
                Text(l['flag'] ?? '🌐', style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    l['name']!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }
}
