import 'package:flutter/material.dart';

/// Supported app UI languages: Arabic, English, Japanese, Chinese, Korean.
class AppLanguageOption {
  final String code;
  final String nativeName;
  final String flag;

  const AppLanguageOption(this.code, this.nativeName, this.flag);
}

class AppStrings {
  final String code;

  const AppStrings(this.code);

  static const List<AppLanguageOption> supported = [
    AppLanguageOption('ar', 'العربية', '🇪🇬'),
    AppLanguageOption('en', 'English', '🇺🇸'),
    AppLanguageOption('ja', '日本語', '🇯🇵'),
    AppLanguageOption('zh', '中文', '🇨🇳'),
    AppLanguageOption('ko', '한국어', '🇰🇷'),
  ];

  bool get isRtl => code == 'ar';

  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  Locale get locale => Locale(code);

  static AppStrings of(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode ?? 'ar';
    return AppStrings(_normalize(code));
  }

  static String _normalize(String code) {
    switch (code) {
      case 'en':
      case 'ja':
      case 'zh':
      case 'ko':
      case 'ar':
        return code;
      default:
        return 'ar';
    }
  }

  String _pick({
    required String ar,
    required String en,
    required String ja,
    required String zh,
    required String ko,
  }) {
    switch (code) {
      case 'en':
        return en;
      case 'ja':
        return ja;
      case 'zh':
        return zh;
      case 'ko':
        return ko;
      default:
        return ar;
    }
  }

  // App / Navigation
  String get appTitle => _pick(
        ar: 'ستايل هوم',
        en: 'Style Home',
        ja: 'スタイルホーム',
        zh: 'Style Home',
        ko: '스타일 홈',
      );

  // Settings
  String get settingsTitle => _pick(
        ar: 'الإعدادات',
        en: 'Settings',
        ja: '設定',
        zh: '设置',
        ko: '설정',
      );

  String get appLanguageTitle => _pick(
        ar: 'لغة التطبيق',
        en: 'App Language',
        ja: 'アプリの言語',
        zh: '应用语言',
        ko: '앱 언어',
      );

  String get samsungIntegrationTitle => _pick(
        ar: 'تكامل سامسونج (Good Lock / Fine Lock / Theme Park)',
        en: 'Samsung Integration (Good Lock / Fine Lock / Theme Park)',
        ja: 'Samsung 連携 (Good Lock / Fine Lock / Theme Park)',
        zh: '三星联动 (Good Lock / Fine Lock / Theme Park)',
        ko: '삼성 연동 (Good Lock / Fine Lock / Theme Park)',
      );

  String get installedLabel => _pick(
        ar: 'مثبّت',
        en: 'Installed',
        ja: 'インストール済み',
        zh: '已安装',
        ko: '설치됨',
      );

  String get notInstalledLabel => _pick(
        ar: 'غير مثبّت',
        en: 'Not installed',
        ja: '未インストール',
        zh: '未安装',
        ko: '미설치',
      );

  String get openLabel => _pick(
        ar: 'فتح',
        en: 'Open',
        ja: '開く',
        zh: '打开',
        ko: '열기',
      );

  String get installLabel => _pick(
        ar: 'تثبيت',
        en: 'Install',
        ja: 'インストール',
        zh: '安装',
        ko: '설치',
      );

  String get appearanceTitle => _pick(
        ar: 'مظهر التطبيق',
        en: 'Appearance',
        ja: '外観',
        zh: '外观',
        ko: '테마',
      );

  String get themeDark => _pick(
        ar: 'داكن',
        en: 'Dark',
        ja: 'ダーク',
        zh: '深色',
        ko: '다크',
      );

  String get themeLight => _pick(
        ar: 'فاتح',
        en: 'Light',
        ja: 'ライト',
        zh: '浅色',
        ko: '라이트',
      );

  String get themeSystem => _pick(
        ar: 'النظام',
        en: 'System',
        ja: 'システム',
        zh: '系统',
        ko: '시스템',
      );

  String get accentColorTitle => _pick(
        ar: 'اللون الأساسي للواجهة والويدجت',
        en: 'Accent Color',
        ja: 'アクセントカラー',
        zh: '强调色',
        ko: '강조 색상',
      );

  String get aboutAppTitle => _pick(
        ar: 'حول التطبيق',
        en: 'About App',
        ja: 'アプリについて',
        zh: '关于应用',
        ko: '앱 정보',
      );

  String get developerTitle => _pick(
        ar: 'المطوّر / Developer',
        en: 'Developer',
        ja: '開発者',
        zh: '开发者',
        ko: '개발자',
      );

  String get whatsappLabel => _pick(
        ar: 'واتساب: +201557234235',
        en: 'WhatsApp: +201557234235',
        ja: 'WhatsApp: +201557234235',
        zh: 'WhatsApp: +201557234235',
        ko: 'WhatsApp: +201557234235',
      );

  String get refreshTooltip => _pick(
        ar: 'تحديث الحالة',
        en: 'Refresh status',
        ja: '状態を更新',
        zh: '刷新状态',
        ko: '상태 새로고침',
      );

  // Music Home
  String get musicLibraryTitle => _pick(
        ar: 'مكتبة الأغاني',
        en: 'My Library',
        ja: 'マイライブラリ',
        zh: '我的音乐库',
        ko: '내 라이브러리',
      );

  String get nowPlayingHighlight => _pick(
        ar: 'قيد التشغيل • مميّز',
        en: 'NOW PLAYING • HIGHLIGHT',
        ja: '再生中 • ハイライト',
        zh: '正在播放 • 精选',
        ko: '재생 중 • 하이라이트',
      );

  String get playNow => _pick(
        ar: 'شغّل الآن',
        en: 'Play Now',
        ja: '今すぐ再生',
        zh: '立即播放',
        ko: '지금 재생',
      );

  String get quickPicks => _pick(
        ar: 'اختيارات سريعة',
        en: 'Quick Picks',
        ja: 'クイックピック',
        zh: '快速精选',
        ko: '빠른 선택',
      );

  String get discoverMore => _pick(
        ar: 'اكتشف المزيد',
        en: 'Discover More',
        ja: 'もっと見つける',
        zh: '发现更多',
        ko: '더 둘러보기',
      );

  String get recentlyPlayed => _pick(
        ar: 'قائمة الأغاني',
        en: 'Recently Played',
        ja: '最近の再生',
        zh: '最近播放',
        ko: '최근 재생',
      );

  String get seeAll => _pick(
        ar: 'الكل',
        en: 'See All',
        ja: 'すべて表示',
        zh: '全部',
        ko: '모두 보기',
      );

  String get style1 => _pick(
        ar: 'نمط 1',
        en: 'Style 1',
        ja: 'スタイル 1',
        zh: '样式 1',
        ko: '스타일 1',
      );

  String get style2 => _pick(
        ar: 'نمط 2',
        en: 'Style 2',
        ja: 'スタイル 2',
        zh: '样式 2',
        ko: '스타일 2',
      );

  // Widgets
  String get widgetsTitle => _pick(
        ar: 'ويدجت الأغاني',
        en: 'Music Widget',
        ja: '音楽ウィジェット',
        zh: '音乐小组件',
        ko: '음악 위젯',
      );

  String get addWidgetToHome => _pick(
        ar: 'إضافة الويدجت للشاشة الرئيسية',
        en: 'Add Widget to Home Screen',
        ja: 'ホーム画面に追加',
        zh: '添加到主屏幕',
        ko: '홈 화면에 추가',
      );

  String get updateWidgetNow => _pick(
        ar: 'تحديث الويدجت الآن',
        en: 'Update Widget Now',
        ja: '今すぐ更新',
        zh: '立即更新小组件',
        ko: '위젯 지금 업데이트',
      );

  // Translator
  String get translatorTitle => _pick(
        ar: 'الترجمة بدون نت',
        en: 'Offline Translator',
        ja: 'オフライン翻訳',
        zh: '离线翻译',
        ko: '오프라인 번역',
      );

  String get translatorPackHint => _pick(
        ar: 'حمّل اللغة مرة واحدة (30-60 ميجا) وبعدها بتشتغل 100% بدون نت للأغاني والفيديوهات والنصوص.',
        en: 'Download once (30-60 MB) and translate songs, videos, and text 100% offline.',
        ja: '一度ダウンロード（30-60 MB）すれば、曲・動画・テキストをオフラインで翻訳できます。',
        zh: '下载一次（30-60 MB），即可 100% 离线翻译歌曲、视频和文本。',
        ko: '한 번 다운로드(30-60 MB)하면 노래, 영상, 텍스트를 오프라인으로 번역할 수 있습니다.',
      );

  String get translatorDownloadingPrefix => _pick(
        ar: 'جاري تحميل',
        en: 'Downloading',
        ja: 'ダウンロード中:',
        zh: '正在下载',
        ko: '다운로드 중:',
      );

  String get translatorDownloadingSuffix => _pick(
        ar: '(30-60 ميجا)... يرجى الانتظار والتأكد من الإنترنت',
        en: '(30-60 MB)... please wait and check internet',
        ja: '(30-60 MB)... ネット接続を確認してお待ちください',
        zh: '(30-60 MB)... 请稍候并检查网络连接',
        ko: '(30-60 MB)... 인터넷 연결을 확인하고 잠시 기다려 주세요',
      );

  // Bot
  String get botTitle => _pick(
        ar: 'روبو • بوت الشاشة',
        en: 'Robo • Screen Bot',
        ja: 'ロボ • 画面ボット',
        zh: 'Robo • 桌面机器人',
        ko: '로보 • 화면 봇',
      );
}

/// Shared obsidian-violet neon glass palette matching 1000107467.jpg.
class NeonPalette {
  static const Color bgTop = Color(0xFF0A0816);
  static const Color bgMid = Color(0xFF120C29);
  static const Color bgBottom = Color(0xFF070711);
  static const Color cardFill = Color(0x991A162D);
  static const Color cardFillStrong = Color(0xC91C1732);
  static const Color neonCyan = Color(0xFF22D3EE);
  static const Color neonPurple = Color(0xFFA855F7);
  static const Color neonPink = Color(0xFFEC4899);
  static const Color neonMagenta = Color(0xFFD946EF);
  static const Color textMuted = Color(0xFFA7A3C0);

  static const LinearGradient screenBgGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bgTop, bgMid, bgBottom],
  );

  static const LinearGradient neonBorderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [neonCyan, neonPurple, neonPink],
  );

  static BoxDecoration glassCard({
    double radius = 20,
    Color fill = cardFill,
    Color borderColor = const Color(0x44A855F7),
    bool glow = false,
  }) {
    return BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: 1.05),
      boxShadow: glow
          ? [
              BoxShadow(
                color: neonPurple.withValues(alpha: 0.22),
                blurRadius: 20,
                spreadRadius: 0,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: neonCyan.withValues(alpha: 0.10),
                blurRadius: 14,
                offset: const Offset(-4, -3),
              ),
            ]
          : null,
    );
  }
}
