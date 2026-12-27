import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

import '../services/native_bridge.dart';

class PhotoEditorScreen extends StatefulWidget {
  final String imagePath;
  final String title;

  const PhotoEditorScreen({
    super.key,
    required this.imagePath,
    required this.title,
  });

  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  final GlobalKey _repaintKey = GlobalKey();
  final TextEditingController _captionCtrl = TextEditingController();

  double _brightness = 0.0; // -0.5 to 0.5
  double _contrast = 1.0; // 0.5 to 1.8
  double _saturation = 1.0; // 0.0 to 2.0
  int _quarterTurns = 0;
  String _filter = 'original';
  String _caption = '';
  Color _captionColor = Colors.white;
  bool _saving = false;

  static const _filters = <Map<String, String>>[
    {'key': 'original', 'label': 'أصلي'},
    {'key': 'bw', 'label': 'أبيض وأسود'},
    {'key': 'warm', 'label': 'دافئ'},
    {'key': 'cool', 'label': 'بارد'},
    {'key': 'sepia', 'label': 'سيبيا'},
    {'key': 'vivid', 'label': 'حيوي'},
    {'key': 'cinema', 'label': 'سينمائي'},
  ];

  static const _textColors = [
    Colors.white,
    Colors.black,
    Color(0xFFFACC15),
    Color(0xFF00E5FF),
    Color(0xFFF43F5E),
    Color(0xFF34D399),
  ];

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  List<double> _buildMatrix() {
    double b = _brightness * 255;
    double c = _contrast;
    double s = _saturation;

    if (_filter == 'bw') {
      s = 0.0;
    } else if (_filter == 'vivid') {
      s = (s * 1.45).clamp(0.0, 2.5);
      c = (c * 1.12).clamp(0.5, 2.0);
    } else if (_filter == 'cinema') {
      s = (s * 0.85).clamp(0.0, 2.0);
      c = (c * 1.25).clamp(0.5, 2.0);
      b -= 12;
    }

    final t = (1.0 - c) / 2.0 * 255.0 + b;
    final sr = (1.0 - s) * 0.2126;
    final sg = (1.0 - s) * 0.7152;
    final sb = (1.0 - s) * 0.0722;

    double rAdd = 0, gAdd = 0, bAdd = 0;
    if (_filter == 'warm') {
      rAdd = 22;
      gAdd = 8;
      bAdd = -16;
    } else if (_filter == 'cool') {
      rAdd = -14;
      gAdd = 4;
      bAdd = 24;
    } else if (_filter == 'sepia') {
      return [
        0.393 * c, 0.769 * c, 0.189 * c, 0, t,
        0.349 * c, 0.686 * c, 0.168 * c, 0, t,
        0.272 * c, 0.534 * c, 0.131 * c, 0, t,
        0, 0, 0, 1, 0,
      ];
    }

    return [
      (sr + s) * c, sg * c, sb * c, 0, t + rAdd,
      sr * c, (sg + s) * c, sb * c, 0, t + gAdd,
      sr * c, sg * c, (sb + s) * c, 0, t + bAdd,
      0, 0, 0, 1, 0,
    ];
  }

  Future<File?> _renderEditedFile() async {
    final boundary = _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final img = await boundary.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/edited_photos');
    if (!folder.existsSync()) folder.createSync(recursive: true);
    final file = File('${folder.path}/edit_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(data.buffer.asUint8List());
    return file;
  }

  Future<void> _save({bool setWallpaper = false}) async {
    setState(() => _saving = true);
    try {
      final file = await _renderEditedFile();
      if (file == null) return;
      if (setWallpaper) {
        await NativeBridge.setWallpaper(path: file.path, target: 'both');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حفظ الصورة وتعيينها كخلفية ✨')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تم حفظ الصورة المعدّلة: ${file.uri.pathSegments.last}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر الحفظ: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('محرر الصور'),
        actions: [
          IconButton(
            tooltip: 'تدوير 90°',
            onPressed: () => setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
            icon: const Icon(Icons.rotate_right_rounded),
          ),
          IconButton(
            tooltip: 'تعيين كخلفية',
            onPressed: _saving ? null : () => _save(setWallpaper: true),
            icon: const Icon(Icons.wallpaper_rounded),
          ),
          IconButton(
            tooltip: 'حفظ',
            onPressed: _saving ? null : () => _save(setWallpaper: false),
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: RepaintBoundary(
                  key: _repaintKey,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      RotatedBox(
                        quarterTurns: _quarterTurns,
                        child: ColorFiltered(
                          colorFilter: ColorFilter.matrix(_buildMatrix()),
                          child: Image.file(
                            File(widget.imagePath),
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      if (_caption.trim().isNotEmpty)
                        Positioned(
                          bottom: 24,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black38,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              _caption,
                              style: TextStyle(
                                color: _captionColor,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: const [Shadow(color: Colors.black87, blurRadius: 6)],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _filters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, i) {
                        final f = _filters[i];
                        return ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(f['label']!, style: const TextStyle(fontSize: 12)),
                          selected: _filter == f['key'],
                          onSelected: (_) => setState(() => _filter = f['key']!),
                        );
                      },
                    ),
                  ),
                  _sliderRow('إضاءة', _brightness, -0.4, 0.4, (v) => setState(() => _brightness = v)),
                  _sliderRow('تباين', _contrast, 0.6, 1.8, (v) => setState(() => _contrast = v)),
                  _sliderRow('ألوان', _saturation, 0.0, 2.0, (v) => setState(() => _saturation = v)),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _captionCtrl,
                          onChanged: (v) => setState(() => _caption = v),
                          decoration: const InputDecoration(
                            hintText: 'اكتب نص فوق الصورة...',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        children: _textColors.map((c) {
                          final sel = _captionColor == c;
                          return GestureDetector(
                            onTap: () => setState(() => _captionColor = c),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(color: sel ? Colors.deepPurpleAccent : Colors.white30, width: sel ? 2.5 : 1),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sliderRow(String label, double val, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 48, child: Text(label, style: const TextStyle(fontSize: 12))),
        Expanded(
          child: Slider(
            value: val,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
