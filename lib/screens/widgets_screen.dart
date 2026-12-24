import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/native_bridge.dart';

class WidgetsScreen extends StatefulWidget {
  final WidgetConfig config;
  final int accentColorValue;
  final ValueChanged<WidgetConfig> onSaveConfig;

  const WidgetsScreen({
    super.key,
    required this.config,
    required this.accentColorValue,
    required this.onSaveConfig,
  });

  @override
  State<WidgetsScreen> createState() => _WidgetsScreenState();
}

class _WidgetsScreenState extends State<WidgetsScreen> {
  late WidgetConfig _cfg;
  late TextEditingController _titleCtrl;
  late TextEditingController _subCtrl;
  int _battery = -1;
  DateTime _now = DateTime.now();
  Timer? _timer;
  bool _busy = false;

  static const _logos = ['✦', '★', '☾', '⚡', '♥', '♛', '✿', '◈'];

  @override
  void initState() {
    super.initState();
    _cfg = widget.config;
    _titleCtrl = TextEditingController(text: _cfg.title);
    _subCtrl = TextEditingController(text: _cfg.subtitle);
    _loadBattery();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  Future<void> _loadBattery() async {
    final level = await NativeBridge.getBatteryLevel();
    if (mounted) setState(() => _battery = level);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _titleCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  String _colorHex(int val) {
    final rgb = val & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _update(WidgetConfig next) {
    setState(() => _cfg = next);
    widget.onSaveConfig(next);
  }

  Future<void> _pushToNative({bool pin = false}) async {
    setState(() => _busy = true);
    try {
      final count = await NativeBridge.updateWidget(
        title: _cfg.title,
        subtitle: _cfg.subtitle,
        logo: _cfg.logo,
        style: _cfg.style,
        showDate: _cfg.showDate,
        showBattery: _cfg.showBattery,
        accentHex: _colorHex(widget.accentColorValue),
      );
      if (pin) {
        final ok = await NativeBridge.requestPinWidget();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ok
                  ? 'تم إرسال طلب إضافة الويدجت إلى الشاشة الرئيسية'
                  : 'اضغط مطوّلًا على الشاشة الرئيسية ثم اختر الويدجتس > ستايل هوم'),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(count > 0
                  ? 'تم تحديث $count ويدجت على الشاشة الرئيسية'
                  : 'تم حفظ الإعدادات. أضف الويدجت من زر الإضافة أدناه'),
            ),
          );
        }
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

  String _pad(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final accent = Color(widget.accentColorValue);
    final isLight = _cfg.style == 'light';
    final fg = isLight ? const Color(0xFF18181B) : Colors.white;
    final subFg = isLight ? const Color(0xFF52525B) : Colors.white70;

    BoxDecoration previewBg;
    switch (_cfg.style) {
      case 'light':
        previewBg = BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF8F9FC), Color(0xFFE5E9F4)],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.black12),
        );
        break;
      case 'glass':
        previewBg = BoxDecoration(
          color: const Color(0x88181B2A),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white38),
        );
        break;
      case 'accent':
        previewBg = BoxDecoration(
          gradient: LinearGradient(
            colors: [accent, const Color(0xFF2563EB)],
          ),
          borderRadius: BorderRadius.circular(26),
        );
        break;
      default:
        previewBg = BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF191926), Color(0xFF0E0E14)],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white24),
        );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('استوديو الويدجتس')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF251A4A), Color(0xFF0F274A)],
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: previewBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _cfg.logo,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _cfg.style == 'accent' ? Colors.white : accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _cfg.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: fg,
                              fontWeight: FontWeight.bold,
                              fontSize: 15),
                        ),
                      ),
                      if (_cfg.showBattery)
                        Text(
                          _battery >= 0 ? '$_battery%' : '--%',
                          style: TextStyle(
                            color: _cfg.style == 'accent' ? Colors.white : accent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_pad(_now.hour)}:${_pad(_now.minute)}',
                    style: TextStyle(
                      color: fg,
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                    ),
                  ),
                  if (_cfg.showDate)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${_now.day}/${_now.month}/${_now.year}',
                        style: TextStyle(color: subFg, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    _cfg.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subFg, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text('نمط الويدجت',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              _styleChip('dark', 'داكن أنيق'),
              _styleChip('light', 'فاتح'),
              _styleChip('glass', 'زجاجي'),
              _styleChip('accent', 'ملوّن'),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'العنوان / الاسم',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => _update(_cfg.copyWith(title: v)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subCtrl,
            decoration: const InputDecoration(
              labelText: 'النص الفرعي',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => _update(_cfg.copyWith(subtitle: v)),
          ),
          const SizedBox(height: 14),
          const Text('شعار الويدجت',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _logos.map((l) {
              return ChoiceChip(
                label: Text(l, style: const TextStyle(fontSize: 16)),
                selected: _cfg.logo == l,
                onSelected: (_) => _update(_cfg.copyWith(logo: l)),
              );
            }).toList(),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('إظهار التاريخ'),
            value: _cfg.showDate,
            onChanged: (v) => _update(_cfg.copyWith(showDate: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('إظهار نسبة البطارية الحقيقية'),
            value: _cfg.showBattery,
            onChanged: (v) => _update(_cfg.copyWith(showBattery: v)),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : () => _pushToNative(pin: true),
            icon: const Icon(Icons.add_box_rounded),
            label: const Text('إضافة الويدجت للشاشة الرئيسية'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pushToNative(pin: false),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('تحديث الويدجت المثبّت الآن'),
          ),
        ],
      ),
    );
  }

  Widget _styleChip(String key, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _cfg.style == key,
      onSelected: (_) => _update(_cfg.copyWith(style: key)),
    );
  }
}
