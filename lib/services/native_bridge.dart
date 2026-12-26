import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('com.example.home_lock_studio/native');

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
  }) async {
    final count = await _channel.invokeMethod<int>('updateMusicWidget', {
      'style': style,
      'bgImagePath': bgImagePath,
      'bgDim': bgDim,
    });
    return count ?? 0;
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

  static Future<String?> startVoiceInput() async {
    try {
      return await _channel.invokeMethod<String>('startVoiceInput');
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
}
