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

  static Future<int> updateWidget({
    required String title,
    required String subtitle,
    required String logo,
    required String style,
    required bool showDate,
    required bool showBattery,
    required String accentHex,
  }) async {
    final count = await _channel.invokeMethod<int>('updateWidget', {
      'title': title,
      'subtitle': subtitle,
      'logo': logo,
      'style': style,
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
}
