import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/app_models.dart';
import '../widgets/wallpaper_canvas.dart';

class WallpaperRenderer {
  static Future<String> savePresetToPng(String presetKey,
      {int width = 1080, int height = 1920}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final painter = ProceduralWallpaperPainter(presetKey);
    painter.paint(canvas, Size(width.toDouble(), height.toDouble()));
    final picture = recorder.endRecording();
    final img = await picture.toImage(width, height);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('تعذّر توليد صورة الخلفية');
    }
    return _writeTempBytes(byteData.buffer.asUint8List(), 'preset_$presetKey.png');
  }

  static Future<String> downloadOnlineImage(String url, String id) async {
    final uri = Uri.parse(url);
    final response = await http.get(uri).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw Exception('تعذّر تحميل الصورة من الإنترنت (${response.statusCode})');
    }
    return _writeTempBytes(response.bodyBytes, 'online_$id.jpg');
  }

  static Future<String> resolveWallpaperToFile(WallpaperItem item) async {
    if (item.localPath != null && File(item.localPath!).existsSync()) {
      return item.localPath!;
    }
    if (item.presetKey != null) {
      return savePresetToPng(item.presetKey!);
    }
    if (item.remoteUrl != null) {
      return downloadOnlineImage(item.remoteUrl!, item.id);
    }
    throw Exception('لا يوجد مصدر صالح لهذه الخلفية');
  }

  static Future<String> captureBoundaryToPng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
    String fileName = 'lock_studio_export.png',
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw Exception('تعذّر تجهيز معاينة شاشة القفل للحفظ');
    }
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('تعذّر تحويل التصميم إلى صورة');
    }
    return _writeTempBytes(byteData.buffer.asUint8List(), fileName);
  }

  static Future<String> _writeTempBytes(Uint8List bytes, String fileName) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
