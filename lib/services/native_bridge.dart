import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('com.example.home_lock_studio/native');

  static void setVoiceTranscriptHandler(Future<void> Function(String text)? handler) {
    if (handler == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'voiceTranscript') {
        final text = call.arguments?.toString() ?? '';
        if (text.trim().isNotEmpty) await handler(text.trim());
      }
    });
  }

  static Future<bool> setWallpaper({
    required String path,
    required String target,
  }) async {
    final result = await _channel.invokeMethod<bool>('setWallpaper', {
      'path': path,
      'target': target,
    });
    return result ?? false;
  }

  static Future<bool> applyLiveWallpaper({
    required String bgPath,
    required String clockStyle,
    required double clockSize,
    required double clockY,
    required double scrimOpacity,
    required int clockColor,
    required bool showDate,
    required bool showSeconds,
    required bool showLogo,
    required String logoIcon,
    required String logoText,
    String notificationStyle = 'compact',
  }) async {
    final result = await _channel.invokeMethod<bool>('applyLiveWallpaper', {
      'bgPath': bgPath,
      'clockStyle': clockStyle,
      'clockSize': clockSize,
      'clockY': clockY,
      'scrimOpacity': scrimOpacity,
      'clockColor': clockColor,
      'showDate': showDate,
      'showSeconds': showSeconds,
      'showLogo': showLogo,
      'logoIcon': logoIcon,
      'logoText': logoText,
      'notificationStyle': notificationStyle,
    });
    return result ?? false;
  }

  static Future<bool> requestRobotMicPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestRobotMicPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasOverlayPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasOverlayPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestOverlayPermission() async {
    await _channel.invokeMethod<void>('requestOverlayPermission');
  }

  static Future<bool> startLockOverlay({
    required String bgPath,
    required String clockStyle,
    required double clockSize,
    required double clockY,
    required double scrimOpacity,
    required int clockColor,
    required bool showDate,
    required bool showSeconds,
    required bool showLogo,
    required String logoIcon,
    required String logoText,
    required String notificationStyle,
    bool preview = false,
  }) async {
    final result = await _channel.invokeMethod<bool>('startLockOverlay', {
      'bgPath': bgPath,
      'clockStyle': clockStyle,
      'clockSize': clockSize,
      'clockY': clockY,
      'scrimOpacity': scrimOpacity,
      'clockColor': clockColor,
      'showDate': showDate,
      'showSeconds': showSeconds,
      'showLogo': showLogo,
      'logoIcon': logoIcon,
      'logoText': logoText,
      'notificationStyle': notificationStyle,
      'preview': preview,
    });
    return result ?? false;
  }

  static Future<void> stopLockOverlay() async {
    await _channel.invokeMethod<void>('stopLockOverlay');
  }

  static Future<bool> isLockOverlayRunning() async {
    try {
      return await _channel.invokeMethod<bool>('isLockOverlayRunning') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, String>?> pickAudioFile() async {
    final res = await _channel.invokeMapMethod<String, String>('pickAudioFile');
    return res;
  }

  static Future<bool> playSong({
    required String path,
    required String title,
    required String lyrics,
  }) async {
    return await _channel.invokeMethod<bool>('playSong', {
          'path': path,
          'title': title,
          'lyrics': lyrics,
        }) ??
        false;
  }

  static Future<void> togglePlayPause() async {
    await _channel.invokeMethod<void>('togglePlayPause');
  }

  static Future<void> seekMusic(int ms) async {
    await _channel.invokeMethod<void>('seekMusic', {'ms': ms});
  }

  static Future<void> stopMusic() async {
    await _channel.invokeMethod<void>('stopMusic');
  }

  static Future<void> setFloatingLyrics(bool enabled) async {
    await _channel.invokeMethod<void>('setFloatingLyrics', {
      'enabled': enabled,
    });
  }

  static Future<Map<String, dynamic>> getMusicState() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getMusicState');
      return res ?? {};
    } catch (_) {
      return {};
    }
  }

  static Future<int> updateWidget({
    required String title,
    required String subtitle,
    required String logo,
    required String style,
    String clockLayout = 'samsungTransparent',
    String musicWidgetStyle = 'transparent',
    String? bgImagePath,
    double bgDim = 0.30,
    required bool showDate,
    required bool showBattery,
    required String accentHex,
  }) async {
    final count = await _channel.invokeMethod<int>('updateWidget', {
      'title': title,
      'subtitle': subtitle,
      'logo': logo,
      'style': style,
      'clockLayout': clockLayout,
      'musicWidgetStyle': musicWidgetStyle,
      'bgImagePath': bgImagePath,
      'bgDim': bgDim,
      'showDate': showDate,
      'showBattery': showBattery,
      'accentHex': accentHex,
    });
    return count ?? 0;
  }

  static Future<bool> requestPinWidget() async {
    final ok = await _channel.invokeMethod<bool>('requestPinWidget');
    return ok ?? false;
  }

  static Future<int> updateMusicWidget({
    required String style,
    String? bgImagePath,
    double bgDim = 0.35,
    int color1 = 0xFF7C4DFF,
    int color2 = 0xFFEC4899,
    bool rainbow = false,
    double bgOpacity = 0.90,
  }) async {
    final count = await _channel.invokeMethod<int>('updateMusicWidget', {
      'style': style,
      'bgImagePath': bgImagePath,
      'bgDim': bgDim,
      'color1': color1,
      'color2': color2,
      'rainbow': rainbow,
      'bgOpacity': bgOpacity,
    });
    return count ?? 0;
  }

  static Future<void> syncMusicQueue(List<Map<String, String>> songs) async {
    try {
      await _channel.invokeMethod<void>('syncMusicQueue', {
        'songs': songs,
      });
    } catch (_) {}
  }

  static Future<bool> requestPinMusicWidget() async {
    final ok = await _channel.invokeMethod<bool>('requestPinMusicWidget');
    return ok ?? false;
  }

  static Future<int> getBatteryLevel() async {
    try {
      final level = await _channel.invokeMethod<int>('getBatteryLevel');
      return level ?? -1;
    } catch (_) {
      return -1;
    }
  }

  static Future<Map<String, bool>> getInstalledSamsungApps() async {
    try {
      final res =
          await _channel.invokeMapMethod<String, bool>('getInstalledSamsungApps');
      return res ?? {};
    } catch (_) {
      return {};
    }
  }

  static Future<String> launchApp({
    required String packageName,
    String? fallbackUrl,
  }) async {
    final res = await _channel.invokeMethod<String>('launchApp', {
      'packageName': packageName,
      'fallbackUrl': fallbackUrl,
    });
    return res ?? 'missing';
  }

  static Future<void> openWallpaperPicker() async {
    await _channel.invokeMethod<void>('openWallpaperPicker');
  }

  static Future<void> openDisplaySettings() async {
    await _channel.invokeMethod<void>('openDisplaySettings');
  }

  static Future<bool> startRobotOverlay({
    required String shape,
    required String name,
    required int color,
    required int bubbleBgColor,
    required bool roaming,
    String? greeting,
  }) async {
    return await _channel.invokeMethod<bool>('startRobotOverlay', {
          'shape': shape,
          'name': name,
          'color': color,
          'bubbleBgColor': bubbleBgColor,
          'roaming': roaming,
          'greeting': greeting,
        }) ??
        false;
  }

  static Future<void> updateRobotConfig({
    required String shape,
    required String name,
    required int color,
    required int bubbleBgColor,
    required bool roaming,
  }) async {
    await _channel.invokeMethod<void>('updateRobotConfig', {
      'shape': shape,
      'name': name,
      'color': color,
      'bubbleBgColor': bubbleBgColor,
      'roaming': roaming,
    });
  }

  static Future<void> robotSay(String text) async {
    await _channel.invokeMethod<void>('robotSay', {'text': text});
  }

  static Future<void> stopRobotOverlay() async {
    await _channel.invokeMethod<void>('stopRobotOverlay');
  }

  static Future<bool> isRobotOverlayRunning() async {
    try {
      return await _channel.invokeMethod<bool>('isRobotOverlayRunning') ?? false;
    } catch (_) {
      return false;
    }
  }

  static void Function(String partial)? _voicePartialCb;
  static bool _voiceHandlerInstalled = false;

  static void setVoicePartialListener(void Function(String partial)? cb) {
    _voicePartialCb = cb;
    if (!_voiceHandlerInstalled) {
      _voiceHandlerInstalled = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onVoicePartial') {
          final text = call.arguments?.toString() ?? '';
          if (text.isNotEmpty) _voicePartialCb?.call(text);
        }
        return null;
      });
    }
  }

  static Future<double> clearAppCache() async {
    try {
      final mb = await _channel.invokeMethod<double>('clearAppCache');
      return mb ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  static Future<void> stopVoiceInput() async {
    try {
      await _channel.invokeMethod('stopVoiceInput');
    } catch (_) {}
  }

  static Future<String> downloadOfflineVoicePack(String lang) async {
    try {
      final res = await _channel.invokeMethod<String>('downloadOfflineVoicePack', {
        'lang': lang,
      });
      return res ?? 'unavailable';
    } catch (_) {
      return 'unavailable';
    }
  }

  static Future<String?> startVoiceInput({String? lang, String? prompt}) async {
    try {
      return await _channel.invokeMethod<String>('startVoiceInput', {
        if (lang != null) 'lang': lang,
        if (prompt != null) 'prompt': prompt,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<int> updateMemoriesWidget({
    required String title,
    required String style,
    required int intervalMinutes,
    required List<String> paths,
  }) async {
    final count = await _channel.invokeMethod<int>('updateMemoriesWidget', {
      'title': title,
      'style': style,
      'intervalMinutes': intervalMinutes,
      'paths': paths,
    });
    return count ?? 0;
  }

  static Future<bool> requestPinMemoriesWidget() async {
    final ok = await _channel.invokeMethod<bool>('requestPinMemoriesWidget');
    return ok ?? false;
  }

  static Future<void> setLyricOffset(int offsetMs) async {
    await _channel.invokeMethod<void>('setLyricOffset', {'offsetMs': offsetMs});
  }

  static Future<void> setFloatingTransparent(bool transparent) async {
    await _channel.invokeMethod<void>('setFloatingTransparent', {'transparent': transparent});
  }

  static Future<void> setRepeatMode(String mode) async {
    await _channel.invokeMethod<void>('setRepeatMode', {'mode': mode});
  }

  static Future<void> openAudioOutput() async {
    try {
      await _channel.invokeMethod<void>('openAudioOutput');
    } catch (_) {}
  }

  static Future<void> botSpeak(String text, {String? lang}) async {
    try {
      await _channel.invokeMethod<void>('botSpeak', {
        'text': text,
        if (lang != null) 'lang': lang,
      });
    } catch (_) {}
  }

  static Future<void> botStopSpeak() async {
    try {
      await _channel.invokeMethod<void>('botStopSpeak');
    } catch (_) {}
  }

  static Future<String?> extractAlbumArt(String path) async {
    try {
      return await _channel.invokeMethod<String>('extractAlbumArt', {'path': path});
    } catch (_) {
      return null;
    }
  }

  static Future<String> extractEmbeddedLyrics(String path) async {
    try {
      return await _channel.invokeMethod<String>('extractEmbeddedLyrics', {'path': path}) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<List<Map<String, String>>> scanDeviceSongs() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('scanDeviceSongs');
    if (raw == null) return [];
    final out = <Map<String, String>>[];
    for (final item in raw) {
      if (item is Map) {
        out.add({
          'title': item['title']?.toString() ?? 'أغنية',
          'path': item['path']?.toString() ?? '',
          'lyrics': item['lyrics']?.toString() ?? '',
        });
      }
    }
    return out;
  }


  static Future<List<Map<String, String>>> scanDeviceVideos() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('scanDeviceVideos');
    if (raw == null) return [];
    final out = <Map<String, String>>[];
    for (final item in raw) {
      if (item is Map) {
        out.add({
          'title': item['title']?.toString() ?? 'فيديو',
          'path': item['path']?.toString() ?? '',
          'durationMs': item['durationMs']?.toString() ?? '0',
        });
      }
    }
    return out;
  }

  static Future<void> openVideoEditor(String path, String title) async {
    await _channel.invokeMethod<void>('openVideoEditor', {
      'path': path,
      'title': title,
    });
  }

  static Future<String> translateText({
    required String text,
    required String source,
    required String target,
  }) async {
    return await _channel.invokeMethod<String>('translateText', {
          'text': text,
          'source': source,
          'target': target,
        }) ??
        '';
  }

  static Future<List<String>> translateLines({
    required List<String> lines,
    required String source,
    required String target,
  }) async {
    final raw = await _channel.invokeMethod<List<dynamic>>('translateLines', {
      'lines': lines,
      'source': source,
      'target': target,
    });
    return raw?.map((e) => e.toString()).toList() ?? [];
  }

  static Future<bool> downloadTranslationModel(String lang) async {
    return await _channel.invokeMethod<bool>('downloadTranslationModel', {
          'lang': lang,
        }) ??
        false;
  }

  static Future<bool> deleteTranslationModel(String lang) async {
    return await _channel.invokeMethod<bool>('deleteTranslationModel', {
          'lang': lang,
        }) ??
        false;
  }

  static Future<List<String>> getDownloadedTranslationModels() async {
    try {
      final raw = await _channel
          .invokeMethod<List<dynamic>>('getDownloadedTranslationModels');
      return raw?.map((e) => e.toString()).toList() ?? [];
    } catch (_) {
      return [];
    }
  }
}
