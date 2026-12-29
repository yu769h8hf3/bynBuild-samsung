import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_strings.dart';
import '../services/native_bridge.dart';

class TranslatorScreen extends StatefulWidget {
  final String initialText;

  const TranslatorScreen({super.key, this.initialText = ''});

  @override
  State<TranslatorScreen> createState() => _TranslatorScreenState();
}

class _TranslatorScreenState extends State<TranslatorScreen> {
  static const List<Map<String, String>> _langs = [
    {'code': 'ar', 'name': 'العربية', 'locale': 'ar-EG'},
    {'code': 'en', 'name': 'الإنجليزية', 'locale': 'en-US'},
    {'code': 'fr', 'name': 'الفرنسية', 'locale': 'fr-FR'},
    {'code': 'es', 'name': 'الإسبانية', 'locale': 'es-ES'},
    {'code': 'it', 'name': 'الإيطالية', 'locale': 'it-IT'},
    {'code': 'de', 'name': 'الألمانية', 'locale': 'de-DE'},
    {'code': 'ru', 'name': 'الروسية', 'locale': 'ru-RU'},
    {'code': 'ja', 'name': 'اليابانية', 'locale': 'ja-JP'},
    {'code': 'ko', 'name': 'الكورية', 'locale': 'ko-KR'},
    {'code': 'zh', 'name': 'الصينية', 'locale': 'zh-CN'},
    {'code': 'id', 'name': 'الإندونيسية', 'locale': 'id-ID'},
    {'code': 'tr', 'name': 'التركية', 'locale': 'tr-TR'},
    {'code': 'pt', 'name': 'البرتغالية', 'locale': 'pt-BR'},
    {'code': 'hi', 'name': 'الهندية', 'locale': 'hi-IN'},
    {'code': 'ur', 'name': 'الأردية', 'locale': 'ur-PK'},
    {'code': 'fa', 'name': 'الفارسية', 'locale': 'fa-IR'},
    {'code': 'nl', 'name': 'الهولندية', 'locale': 'nl-NL'},
    {'code': 'pl', 'name': 'البولندية', 'locale': 'pl-PL'},
    {'code': 'sv', 'name': 'السويدية', 'locale': 'sv-SE'},
    {'code': 'el', 'name': 'اليونانية', 'locale': 'el-GR'},
    {'code': 'th', 'name': 'التايلاندية', 'locale': 'th-TH'},
    {'code': 'vi', 'name': 'الفيتنامية', 'locale': 'vi-VN'},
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
    _refreshModels();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  String _localeFor(String code) {
    final found = _langs.firstWhere(
      (l) => l['code'] == code,
      orElse: () => {'code': code, 'name': code, 'locale': code},
    );
    return found['locale'] ?? code;
  }

  String _nameFor(String code) {
    final found = _langs.firstWhere(
      (l) => l['code'] == code,
      orElse: () => {'code': code, 'name': code, 'locale': code},
    );
    return found['name'] ?? code;
  }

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
      if (mounted) {
        setState(() => _output = res);
      }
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
    if (_listening || _busy) return;
    setState(() => _listening = true);
    try {
      final spoken = await NativeBridge.startVoiceInput(
        lang: _localeFor(_source),
        prompt: 'اتكلم باللغة ${_nameFor(_source)} للترجمة...',
      );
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
          content: Text('جاري تحميل لغة "${_nameFor(_loadingModel!)}" حالياً — استنى تخلص الأول'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() => _loadingModel = code);
    try {
      await NativeBridge.downloadTranslationModel(code).timeout(
        const Duration(seconds: 50),
        onTimeout: () => throw Exception('انتهت مهلة التحميل — تأكد من اتصال الإنترنت أو خدمات Google Play وجرب تاني'),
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
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(AppStrings.of(context).translatorTitle),
        actions: [
          IconButton(
            tooltip: 'تحديث حزم اللغات',
            onPressed: _refreshModels,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  cs.primary.withValues(alpha: 0.22),
                  cs.tertiary.withValues(alpha: 0.10),
                  cs.surface.withValues(alpha: 0.72),
                ],
              ),
              border: Border.all(color: cs.primary.withValues(alpha: 0.16)),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: cs.surface.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(Icons.translate_rounded, color: cs.primary, size: 28),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ترجم بسهولة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      SizedBox(height: 4),
                      Text('كتابة أو صوت • مع إمكانية العمل دون إنترنت بعد تنزيل حزم اللغات', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            color: cs.surfaceContainerHigh.withValues(alpha: 0.78),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _source,
                      decoration: const InputDecoration(
                        labelText: 'من',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _langs
                          .map((l) => DropdownMenuItem(
                                value: l['code'],
                                child: Text(l['name']!),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _source = v);
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'تبديل اللغتين',
                    onPressed: _swap,
                    icon: const Icon(Icons.swap_horiz_rounded),
                  ),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _target,
                      decoration: const InputDecoration(
                        labelText: 'إلى',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _langs
                          .map((l) => DropdownMenuItem(
                                value: l['code'],
                                child: Text(l['name']!),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _target = v);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _inputCtrl,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: 'اكتب، الصق، أو اضغط المايك واتكلم',
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
              suffixIcon: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'تحدث بالمايك',
                    onPressed: _listening ? null : _voiceTranslate,
                    icon: Icon(
                      _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      color: cs.primary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'لصق',
                    onPressed: () async {
                      final data = await Clipboard.getData('text/plain');
                      if (data?.text != null && data!.text!.isNotEmpty) {
                        _inputCtrl.text = data.text!;
                      }
                    },
                    icon: const Icon(Icons.content_paste_rounded),
                  ),
                  IconButton(
                    tooltip: 'مسح',
                    onPressed: () {
                      _inputCtrl.clear();
                      setState(() => _output = '');
                    },
                    icon: const Icon(Icons.clear_rounded),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _translate(speakAfter: false),
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.translate_rounded),
                  label: Text(_busy ? 'جاري الترجمة...' : 'ترجمة'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: (_busy || _listening) ? null : _voiceTranslate,
                  icon: Icon(_listening
                      ? Icons.hearing_rounded
                      : Icons.mic_rounded),
                  label: Text(_listening ? 'بيسمعك...' : 'اتكلم وترجم'),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('انطق الترجمة تلقائياً بعد الكلام'),
            subtitle: const Text(
              'بعد ما تتكلم بالمايك هيترجم وينطقلك الإجابة بصوت',
              style: TextStyle(fontSize: 12),
            ),
            value: _autoSpeak,
            onChanged: (v) => setState(() => _autoSpeak = v),
          ),
          if (_output.isNotEmpty) ...[
            const SizedBox(height: 10),
            Card(
              color: cs.primaryContainer.withValues(alpha: 0.45),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('الترجمة:',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'نطق الترجمة',
                              onPressed: () => NativeBridge.botSpeak(
                                _output,
                                lang: _localeFor(_target),
                              ),
                              icon: const Icon(Icons.volume_up_rounded),
                            ),
                            IconButton(
                              tooltip: 'نسخ',
                              onPressed: () async {
                                await Clipboard.setData(
                                    ClipboardData(text: _output));
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('تم نسخ الترجمة')),
                                  );
                                }
                              },
                              icon: const Icon(Icons.copy_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SelectableText(
                      _output,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'حزم اللغات بدون نت (Google ML Kit)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.of(context).translatorPackHint,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          if (_loadingModel != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'جاري تحميل ${_nameFor(_loadingModel!)} (30-60 ميجا)... يرجى الانتظار والتأكد من الإنترنت',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _langs.map((l) {
              final code = l['code']!;
              final name = l['name']!;
              final installed = _downloaded.contains(code);
              final loading = _loadingModel == code;
              return ActionChip(
                avatar: loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        installed
                            ? Icons.check_circle_rounded
                            : Icons.download_rounded,
                        size: 18,
                        color: installed ? Colors.green : cs.primary,
                      ),
                label: Text(name),
                onPressed: loading
                    ? null
                    : () => installed
                        ? _deletePack(code, name)
                        : _downloadPack(code, name),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
