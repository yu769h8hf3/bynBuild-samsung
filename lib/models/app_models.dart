import 'package:flutter/material.dart';

enum WallpaperCategory { general, anime, online, custom }

class WallpaperItem {
  final String id;
  final String title;
  final WallpaperCategory category;
  final String? localPath;
  final String? remoteUrl;
  final String? presetKey;

  const WallpaperItem({
    required this.id,
    required this.title,
    required this.category,
    this.localPath,
    this.remoteUrl,
    this.presetKey,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.name,
        'localPath': localPath,
        'remoteUrl': remoteUrl,
        'presetKey': presetKey,
      };

  factory WallpaperItem.fromJson(Map<String, dynamic> json) {
    final catName = json['category'] as String? ?? 'custom';
    final category = WallpaperCategory.values.firstWhere(
      (e) => e.name == catName,
      orElse: () => WallpaperCategory.custom,
    );
    return WallpaperItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'خلفية مخصصة',
      category: category,
      localPath: json['localPath'] as String?,
      remoteUrl: json['remoteUrl'] as String?,
      presetKey: json['presetKey'] as String?,
    );
  }

  static const List<WallpaperItem> builtInPresets = [
    WallpaperItem(
      id: 'gen_midnight',
      title: 'ليل AMOLED',
      category: WallpaperCategory.general,
      presetKey: 'gen_midnight',
    ),
    WallpaperItem(
      id: 'gen_nebula',
      title: 'سديم كوني',
      category: WallpaperCategory.general,
      presetKey: 'gen_nebula',
    ),
    WallpaperItem(
      id: 'gen_aurora',
      title: 'شفق قطبي',
      category: WallpaperCategory.general,
      presetKey: 'gen_aurora',
    ),
    WallpaperItem(
      id: 'gen_sunset',
      title: 'غروب دافئ',
      category: WallpaperCategory.general,
      presetKey: 'gen_sunset',
    ),
    WallpaperItem(
      id: 'gen_geometric',
      title: 'هندسة داكنة',
      category: WallpaperCategory.general,
      presetKey: 'gen_geometric',
    ),
    WallpaperItem(
      id: 'gen_ocean',
      title: 'عمق المحيط',
      category: WallpaperCategory.general,
      presetKey: 'gen_ocean',
    ),
    WallpaperItem(
      id: 'anime_sakura',
      title: 'قمر وساكورا',
      category: WallpaperCategory.anime,
      presetKey: 'anime_sakura',
    ),
    WallpaperItem(
      id: 'anime_tokyo',
      title: 'غسق طوكيو',
      category: WallpaperCategory.anime,
      presetKey: 'anime_tokyo',
    ),
    WallpaperItem(
      id: 'anime_fuji',
      title: 'جبل فوجي',
      category: WallpaperCategory.anime,
      presetKey: 'anime_fuji',
    ),
    WallpaperItem(
      id: 'anime_clouds',
      title: 'سماء الأنمي',
      category: WallpaperCategory.anime,
      presetKey: 'anime_clouds',
    ),
    WallpaperItem(
      id: 'anime_aura',
      title: 'هالة ذهبية',
      category: WallpaperCategory.anime,
      presetKey: 'anime_aura',
    ),
    WallpaperItem(
      id: 'anime_eclipse',
      title: 'كسوف قرمزي',
      category: WallpaperCategory.anime,
      presetKey: 'anime_eclipse',
    ),
  ];

  static const List<WallpaperItem> onlineWallpapers = [
    WallpaperItem(
      id: 'onl_1015',
      title: 'جبال وبحيرة',
      category: WallpaperCategory.online,
      remoteUrl: 'https://picsum.photos/id/1015/1080/1920',
    ),
    WallpaperItem(
      id: 'onl_1016',
      title: 'وادي الغسق',
      category: WallpaperCategory.online,
      remoteUrl: 'https://picsum.photos/id/1016/1080/1920',
    ),
    WallpaperItem(
      id: 'onl_1018',
      title: 'طبيعة هادئة',
      category: WallpaperCategory.online,
      remoteUrl: 'https://picsum.photos/id/1018/1080/1920',
    ),
    WallpaperItem(
      id: 'onl_1036',
      title: 'قمم ثلجية',
      category: WallpaperCategory.online,
      remoteUrl: 'https://picsum.photos/id/1036/1080/1920',
    ),
    WallpaperItem(
      id: 'onl_1043',
      title: 'غابة ضبابية',
      category: WallpaperCategory.online,
      remoteUrl: 'https://picsum.photos/id/1043/1080/1920',
    ),
    WallpaperItem(
      id: 'onl_1050',
      title: 'ساحل مفتوح',
      category: WallpaperCategory.online,
      remoteUrl: 'https://picsum.photos/id/1050/1080/1920',
    ),
  ];
}

enum LockClockStyle {
  stacked,
  horizontal,
  minimal,
  neon,
  analog,
  glassPill,
  outlined,
  serifClassic,
  boldSplit,
  compactBadge,
}

enum NotificationStyle { icons, compact, detailed, hidden }

enum ShortcutPair { cameraFlash, phoneMessages, none }

class LockScreenConfig {
  final LockClockStyle clockStyle;
  final double clockSize;
  final double clockY; // 0.04 (أعلى الشاشة) إلى 0.72 (أسفل الشاشة)
  final double scrimOpacity; // 0.0 إلى 0.65
  final int clockColorValue;
  final TextAlign clockAlign;
  final bool showDate;
  final bool showSeconds;
  final NotificationStyle notificationStyle;
  final double notificationOpacity;
  final String logoText;
  final String logoIcon;
  final bool showLogo;
  final ShortcutPair shortcuts;
  final String selectedWallpaperId;

  const LockScreenConfig({
    this.clockStyle = LockClockStyle.stacked,
    this.clockSize = 52,
    this.clockY = 0.08,
    this.scrimOpacity = 0.22,
    this.clockColorValue = 0xFFFFFFFF,
    this.clockAlign = TextAlign.center,
    this.showDate = true,
    this.showSeconds = false,
    this.notificationStyle = NotificationStyle.compact,
    this.notificationOpacity = 0.25,
    this.logoText = 'ستايل هوم',
    this.logoIcon = '✦',
    this.showLogo = true,
    this.shortcuts = ShortcutPair.cameraFlash,
    this.selectedWallpaperId = 'anime_sakura',
  });

  LockScreenConfig copyWith({
    LockClockStyle? clockStyle,
    double? clockSize,
    double? clockY,
    double? scrimOpacity,
    int? clockColorValue,
    TextAlign? clockAlign,
    bool? showDate,
    bool? showSeconds,
    NotificationStyle? notificationStyle,
    double? notificationOpacity,
    String? logoText,
    String? logoIcon,
    bool? showLogo,
    ShortcutPair? shortcuts,
    String? selectedWallpaperId,
  }) {
    return LockScreenConfig(
      clockStyle: clockStyle ?? this.clockStyle,
      clockSize: clockSize ?? this.clockSize,
      clockY: clockY ?? this.clockY,
      scrimOpacity: scrimOpacity ?? this.scrimOpacity,
      clockColorValue: clockColorValue ?? this.clockColorValue,
      clockAlign: clockAlign ?? this.clockAlign,
      showDate: showDate ?? this.showDate,
      showSeconds: showSeconds ?? this.showSeconds,
      notificationStyle: notificationStyle ?? this.notificationStyle,
      notificationOpacity: notificationOpacity ?? this.notificationOpacity,
      logoText: logoText ?? this.logoText,
      logoIcon: logoIcon ?? this.logoIcon,
      showLogo: showLogo ?? this.showLogo,
      shortcuts: shortcuts ?? this.shortcuts,
      selectedWallpaperId: selectedWallpaperId ?? this.selectedWallpaperId,
    );
  }

  Map<String, dynamic> toJson() => {
        'clockStyle': clockStyle.name,
        'clockSize': clockSize,
        'clockY': clockY,
        'scrimOpacity': scrimOpacity,
        'clockColorValue': clockColorValue,
        'clockAlign': clockAlign.name,
        'showDate': showDate,
        'showSeconds': showSeconds,
        'notificationStyle': notificationStyle.name,
        'notificationOpacity': notificationOpacity,
        'logoText': logoText,
        'logoIcon': logoIcon,
        'showLogo': showLogo,
        'shortcuts': shortcuts.name,
        'selectedWallpaperId': selectedWallpaperId,
      };

  factory LockScreenConfig.fromJson(Map<String, dynamic> json) {
    return LockScreenConfig(
      clockStyle: LockClockStyle.values.firstWhere(
        (e) => e.name == json['clockStyle'],
        orElse: () => LockClockStyle.stacked,
      ),
      clockSize: (json['clockSize'] as num?)?.toDouble() ?? 52,
      clockY: (json['clockY'] as num?)?.toDouble() ?? 0.08,
      scrimOpacity: (json['scrimOpacity'] as num?)?.toDouble() ?? 0.22,
      clockColorValue: (json['clockColorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
      clockAlign: TextAlign.values.firstWhere(
        (e) => e.name == json['clockAlign'],
        orElse: () => TextAlign.center,
      ),
      showDate: json['showDate'] as bool? ?? true,
      showSeconds: json['showSeconds'] as bool? ?? false,
      notificationStyle: NotificationStyle.values.firstWhere(
        (e) => e.name == json['notificationStyle'],
        orElse: () => NotificationStyle.compact,
      ),
      notificationOpacity:
          (json['notificationOpacity'] as num?)?.toDouble() ?? 0.25,
      logoText: json['logoText'] as String? ?? 'ستايل هوم',
      logoIcon: json['logoIcon'] as String? ?? '✦',
      showLogo: json['showLogo'] as bool? ?? true,
      shortcuts: ShortcutPair.values.firstWhere(
        (e) => e.name == json['shortcuts'],
        orElse: () => ShortcutPair.cameraFlash,
      ),
      selectedWallpaperId:
          json['selectedWallpaperId'] as String? ?? 'anime_sakura',
    );
  }
}

class WidgetConfig {
  final String title;
  final String subtitle;
  final String logo;
  final String style;
  final String clockLayout;
  final String widgetAccentHex;
  final String musicWidgetStyle;
  final String? bgImagePath;
  final double bgDim;
  final String? musicBgImagePath;
  final double musicBgDim;
  final int musicColor1;
  final int musicColor2;
  final bool musicRainbow;
  final double musicBgOpacity;
  final bool showDate;
  final bool showBattery;

  const WidgetConfig({
    this.title = 'ستايل هوم',
    this.subtitle = 'تخصيصك اليومي',
    this.logo = '✦',
    this.style = 'transparent',
    this.clockLayout = 'samsungTransparent',
    this.widgetAccentHex = '#7C4DFF',
    this.musicWidgetStyle = 'transparent',
    this.bgImagePath,
    this.bgDim = 0.30,
    this.musicBgImagePath,
    this.musicBgDim = 0.35,
    this.musicColor1 = 0xFF7C4DFF,
    this.musicColor2 = 0xFFEC4899,
    this.musicRainbow = false,
    this.musicBgOpacity = 0.90,
    this.showDate = true,
    this.showBattery = true,
  });

  WidgetConfig copyWith({
    String? title,
    String? subtitle,
    String? logo,
    String? style,
    String? clockLayout,
    String? widgetAccentHex,
    String? musicWidgetStyle,
    String? bgImagePath,
    bool clearBgImage = false,
    double? bgDim,
    String? musicBgImagePath,
    bool clearMusicBgImage = false,
    double? musicBgDim,
    int? musicColor1,
    int? musicColor2,
    bool? musicRainbow,
    double? musicBgOpacity,
    bool? showDate,
    bool? showBattery,
  }) {
    return WidgetConfig(
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      logo: logo ?? this.logo,
      style: style ?? this.style,
      clockLayout: clockLayout ?? this.clockLayout,
      widgetAccentHex: widgetAccentHex ?? this.widgetAccentHex,
      musicWidgetStyle: musicWidgetStyle ?? this.musicWidgetStyle,
      bgImagePath: clearBgImage ? null : (bgImagePath ?? this.bgImagePath),
      bgDim: bgDim ?? this.bgDim,
      musicBgImagePath: clearMusicBgImage
          ? null
          : (musicBgImagePath ?? this.musicBgImagePath),
      musicBgDim: musicBgDim ?? this.musicBgDim,
      musicColor1: musicColor1 ?? this.musicColor1,
      musicColor2: musicColor2 ?? this.musicColor2,
      musicRainbow: musicRainbow ?? this.musicRainbow,
      musicBgOpacity: musicBgOpacity ?? this.musicBgOpacity,
      showDate: showDate ?? this.showDate,
      showBattery: showBattery ?? this.showBattery,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'subtitle': subtitle,
        'logo': logo,
        'style': style,
        'clockLayout': clockLayout,
        'widgetAccentHex': widgetAccentHex,
        'musicWidgetStyle': musicWidgetStyle,
        'bgImagePath': bgImagePath,
        'bgDim': bgDim,
        'musicBgImagePath': musicBgImagePath,
        'musicBgDim': musicBgDim,
        'musicColor1': musicColor1,
        'musicColor2': musicColor2,
        'musicRainbow': musicRainbow,
        'musicBgOpacity': musicBgOpacity,
        'showDate': showDate,
        'showBattery': showBattery,
      };

  factory WidgetConfig.fromJson(Map<String, dynamic> json) {
    return WidgetConfig(
      title: json['title'] as String? ?? 'ستايل هوم',
      subtitle: json['subtitle'] as String? ?? 'تخصيصك اليومي',
      logo: json['logo'] as String? ?? '✦',
      style: json['style'] as String? ?? 'transparent',
      clockLayout: json['clockLayout'] as String? ?? 'samsungTransparent',
      widgetAccentHex: json['widgetAccentHex'] as String? ?? '#7C4DFF',
      musicWidgetStyle: json['musicWidgetStyle'] as String? ?? 'transparent',
      bgImagePath: json['bgImagePath'] as String?,
      bgDim: (json['bgDim'] as num?)?.toDouble() ?? 0.30,
      musicBgImagePath: json['musicBgImagePath'] as String?,
      musicBgDim: (json['musicBgDim'] as num?)?.toDouble() ?? 0.35,
      musicColor1: (json['musicColor1'] as num?)?.toInt() ?? 0xFF7C4DFF,
      musicColor2: (json['musicColor2'] as num?)?.toInt() ?? 0xFFEC4899,
      musicRainbow: json['musicRainbow'] as bool? ?? false,
      musicBgOpacity: (json['musicBgOpacity'] as num?)?.toDouble() ?? 0.90,
      showDate: json['showDate'] as bool? ?? true,
      showBattery: json['showBattery'] as bool? ?? true,
    );
  }
}

class HomeSettings {
  final String themeMode;
  final int accentColorValue;
  final String gridPreset;
  final String appLocale; // ar, en, ja, zh, ko
  final int navBarStyle; // 0 = Style 1, 1 = Style 2, 2 = Style 3

  const HomeSettings({
    this.themeMode = 'dark',
    this.accentColorValue = 0xFFA855F7,
    this.gridPreset = '4x6',
    this.appLocale = 'ar',
    this.navBarStyle = 0,
  });

  HomeSettings copyWith({
    String? themeMode,
    int? accentColorValue,
    String? gridPreset,
    String? appLocale,
    int? navBarStyle,
  }) {
    return HomeSettings(
      themeMode: themeMode ?? this.themeMode,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      gridPreset: gridPreset ?? this.gridPreset,
      appLocale: appLocale ?? this.appLocale,
      navBarStyle: navBarStyle ?? this.navBarStyle,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode,
        'accentColorValue': accentColorValue,
        'gridPreset': gridPreset,
        'appLocale': appLocale,
        'navBarStyle': navBarStyle,
      };

  factory HomeSettings.fromJson(Map<String, dynamic> json) {
    return HomeSettings(
      themeMode: json['themeMode'] as String? ?? 'dark',
      accentColorValue: (json['accentColorValue'] as num?)?.toInt() ?? 0xFFA855F7,
      gridPreset: json['gridPreset'] as String? ?? '4x6',
      appLocale: json['appLocale'] as String? ?? 'ar',
      navBarStyle: (json['navBarStyle'] as num?)?.toInt().clamp(0, 2) ?? 0,
    );
  }
}


class SongItem {
  final String id;
  final String title;
  final String path;
  final String lyrics;

  const SongItem({
    required this.id,
    required this.title,
    required this.path,
    this.lyrics = '',
  });

  SongItem copyWith({String? title, String? lyrics}) {
    return SongItem(
      id: id,
      title: title ?? this.title,
      path: path,
      lyrics: lyrics ?? this.lyrics,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'path': path,
        'lyrics': lyrics,
      };

  factory SongItem.fromJson(Map<String, dynamic> json) {
    return SongItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'أغنية',
      path: json['path'] as String? ?? '',
      lyrics: json['lyrics'] as String? ?? '',
    );
  }
}


class RobotConfig {
  final String name;
  final String shape; // robot, anime_chibi, mecha, cat_bot, ghost, orb
  final int colorValue;
  final int bubbleBgValue;
  final bool roaming;

  const RobotConfig({
    this.name = 'روبو',
    this.shape = 'anime_couple',
    this.colorValue = 0xFF7C4DFF,
    this.bubbleBgValue = 0xDD141422,
    this.roaming = true,
  });

  RobotConfig copyWith({
    String? name,
    String? shape,
    int? colorValue,
    int? bubbleBgValue,
    bool? roaming,
  }) {
    return RobotConfig(
      name: name ?? this.name,
      shape: shape ?? this.shape,
      colorValue: colorValue ?? this.colorValue,
      bubbleBgValue: bubbleBgValue ?? this.bubbleBgValue,
      roaming: roaming ?? this.roaming,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'shape': shape,
        'colorValue': colorValue,
        'bubbleBgValue': bubbleBgValue,
        'roaming': roaming,
      };

  factory RobotConfig.fromJson(Map<String, dynamic> json) {
    return RobotConfig(
      name: json['name'] as String? ?? 'روبو',
      shape: json['shape'] as String? ?? 'robot',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF7C4DFF,
      bubbleBgValue: (json['bubbleBgValue'] as num?)?.toInt() ?? 0xDD141422,
      roaming: json['roaming'] as bool? ?? true,
    );
  }
}


class MemoriesConfig {
  final String title;
  final String style; // transparent, clear_glass, glass, dark
  final int intervalMinutes; // 0 = manual, 5, 15, 30, 60, 1440
  final List<String> imagePaths;

  const MemoriesConfig({
    this.title = 'ذكرياتي',
    this.style = 'transparent',
    this.intervalMinutes = 30,
    this.imagePaths = const [],
  });

  MemoriesConfig copyWith({
    String? title,
    String? style,
    int? intervalMinutes,
    List<String>? imagePaths,
  }) {
    return MemoriesConfig(
      title: title ?? this.title,
      style: style ?? this.style,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      imagePaths: imagePaths ?? this.imagePaths,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'style': style,
        'intervalMinutes': intervalMinutes,
        'imagePaths': imagePaths,
      };

  factory MemoriesConfig.fromJson(Map<String, dynamic> json) {
    final rawList = json['imagePaths'] as List<dynamic>? ?? [];
    return MemoriesConfig(
      title: json['title'] as String? ?? 'ذكرياتي',
      style: json['style'] as String? ?? 'transparent',
      intervalMinutes: (json['intervalMinutes'] as num?)?.toInt() ?? 30,
      imagePaths: rawList.map((e) => e.toString()).toList(),
    );
  }
}
