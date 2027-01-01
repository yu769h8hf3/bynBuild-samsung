package com.example.home_lock_studio

import android.os.Handler
import android.os.Looper
import java.util.concurrent.atomic.AtomicBoolean

import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.TranslateRemoteModel
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.TranslatorOptions

/**
 * 100% offline-first on-device translator covering all 22 languages in the app.
 * 1. Checks if Google ML Kit models are already downloaded locally and translates on-device
 *    with zero internet access.
 * 2. Falls back immediately to a built-in 22-language local phrasebook/dictionary (never stalls
 *    or fails trying to access the internet).
 */
object OfflineTranslator {

    private val multiLangConcepts: List<Map<String, String>> = listOf(
        mapOf("ar" to "مرحباً", "en" to "hello", "fr" to "bonjour", "es" to "hola", "it" to "ciao", "de" to "hallo", "ru" to "привет", "ja" to "こんにちは", "ko" to "안녕하세요", "zh" to "你好", "id" to "halo", "tr" to "merhaba", "pt" to "olá", "hi" to "नमस्ते", "ur" to "ہیلو", "fa" to "سلام", "nl" to "hallo", "pl" to "cześć", "sv" to "hej", "el" to "γεια", "th" to "สวัสดี", "vi" to "xin chào"),
        mapOf("ar" to "صباح الخير", "en" to "good morning", "fr" to "bonjour", "es" to "buenos días", "it" to "buongiorno", "de" to "guten morgen", "ru" to "доброе утро", "ja" to "おはようございます", "ko" to "좋은 아침", "zh" to "早上好", "id" to "selamat pagi", "tr" to "günaydın", "pt" to "bom dia", "hi" to "सुप्रभात", "ur" to "صبح بخیر", "fa" to "صبح بخیر", "nl" to "goedemorgen", "pl" to "dzień dobry", "sv" to "god morgon", "el" to "καλημέρα", "th" to "อรุณสวัสดิ์", "vi" to "chào buổi sáng"),
        mapOf("ar" to "مساء الخير", "en" to "good evening", "fr" to "bonsoir", "es" to "buenas tardes", "it" to "buonasera", "de" to "guten abend", "ru" to "добрый вечер", "ja" to "こんばんは", "ko" to "좋은 저녁", "zh" to "晚上好", "id" to "selamat malam", "tr" to "iyi akşamlar", "pt" to "boa noite", "hi" to "शुभ संध्या", "ur" to "شام بخیر", "fa" to "عصر بخیر", "nl" to "goedenavond", "pl" to "dobry wieczór", "sv" to "god kväll", "el" to "καλησπέρα", "th" to "สวัสดีตอนเย็น", "vi" to "chào buổi tối"),
        mapOf("ar" to "تصبح على خير", "en" to "good night", "fr" to "bonne nuit", "es" to "buenas noches", "it" to "buonanotte", "de" to "gute nacht", "ru" to "спокойной ночи", "ja" to "おやすみなさい", "ko" to "잘 자요", "zh" to "晚安", "id" to "selamat tidur", "tr" to "iyi geceler", "pt" to "boa noite", "hi" to "शुभ रात्रि", "ur" to "شب بخیر", "fa" to "شب بخیر", "nl" to "welterusten", "pl" to "dobranoc", "sv" to "god natt", "el" to "καληνύχτα", "th" to "ราตรีสวัสดิ์", "vi" to "chúc ngủ ngon"),
        mapOf("ar" to "شكراً", "en" to "thank you", "fr" to "merci", "es" to "gracias", "it" to "grazie", "de" to "danke", "ru" to "спасибо", "ja" to "ありがとう", "ko" to "감사합니다", "zh" to "谢谢", "id" to "terima kasih", "tr" to "teşekkürler", "pt" to "obrigado", "hi" to "धन्यवाद", "ur" to "شکریہ", "fa" to "ممنون", "nl" to "dank je", "pl" to "dziękuję", "sv" to "tack", "el" to "ευχαριστώ", "th" to "ขอบคุณ", "vi" to "cảm ơn"),
        mapOf("ar" to "من فضلك", "en" to "please", "fr" to "s'il vous plaît", "es" to "por favor", "it" to "per favore", "de" to "bitte", "ru" to "пожалуйста", "ja" to "お願いします", "ko" to "부탁합니다", "zh" to "请", "id" to "tolong", "tr" to "lütfen", "pt" to "por favor", "hi" to "कृपया", "ur" to "براہ کرم", "fa" to "لطفاً", "nl" to "alsjeblieft", "pl" to "proszę", "sv" to "snälla", "el" to "παρακαλώ", "th" to "กรุณา", "vi" to "làm ơn"),
        mapOf("ar" to "آسف", "en" to "sorry", "fr" to "désolé", "es" to "lo siento", "it" to "mi dispiace", "de" to "entschuldigung", "ru" to "извините", "ja" to "ごめんなさい", "ko" to "죄송합니다", "zh" to "对不起", "id" to "maaf", "tr" to "özür dilerim", "pt" to "desculpe", "hi" to "माफ़ कीजिए", "ur" to "معاف کیجیے", "fa" to "ببخشید", "nl" to "sorry", "pl" to "przepraszam", "sv" to "förlåt", "el" to "συγγνώμη", "th" to "ขอโทษ", "vi" to "xin lỗi"),
        mapOf("ar" to "نعم", "en" to "yes", "fr" to "oui", "es" to "sí", "it" to "sì", "de" to "ja", "ru" to "да", "ja" to "はい", "ko" to "네", "zh" to "是", "id" to "ya", "tr" to "evet", "pt" to "sim", "hi" to "हाँ", "ur" to "جی ہاں", "fa" to "بله", "nl" to "ja", "pl" to "tak", "sv" to "ja", "el" to "ναι", "th" to "ใช่", "vi" to "vâng"),
        mapOf("ar" to "لا", "en" to "no", "fr" to "non", "es" to "no", "it" to "no", "de" to "nein", "ru" to "нет", "ja" to "いいえ", "ko" to "아니요", "zh" to "不", "id" to "tidak", "tr" to "hayır", "pt" to "não", "hi" to "नहीं", "ur" to "نہیں", "fa" to "نه", "nl" to "nee", "pl" to "nie", "sv" to "nej", "el" to "όχι", "th" to "ไม่", "vi" to "không"),
        mapOf("ar" to "مع السلامة", "en" to "goodbye", "fr" to "au revoir", "es" to "adiós", "it" to "arrivederci", "de" to "auf wiedersehen", "ru" to "до свидания", "ja" to "さようなら", "ko" to "안녕히 가세요", "zh" to "再见", "id" to "selamat tinggal", "tr" to "hoşça kal", "pt" to "adeus", "hi" to "अलविदा", "ur" to "خدا حافظ", "fa" to "خداحافظ", "nl" to "tot ziens", "pl" to "do widzenia", "sv" to "hej då", "el" to "αντίο", "th" to "ลาก่อน", "vi" to "tạm biệt"),
        mapOf("ar" to "كيف حالك", "en" to "how are you", "fr" to "comment allez-vous", "es" to "cómo estás", "it" to "come stai", "de" to "wie geht es dir", "ru" to "как дела", "ja" to "お元気ですか", "ko" to "잘 지내세요", "zh" to "你好吗", "id" to "apa kabar", "tr" to "nasılsın", "pt" to "tudo bem", "hi" to "आप कैसे हैं", "ur" to "آپ کیسے ہیں", "fa" to "حالت چطور است", "nl" to "hoe gaat het", "pl" to "jak się masz", "sv" to "hur mår du", "el" to "τι κάνεις", "th" to "สบายดีไหม", "vi" to "bạn khỏe không"),
        mapOf("ar" to "جيد", "en" to "good", "fr" to "bon", "es" to "bueno", "it" to "buono", "de" to "gut", "ru" to "хорошо", "ja" to "良い", "ko" to "좋아요", "zh" to "好", "id" to "baik", "tr" to "iyi", "pt" to "bom", "hi" to "अच्छा", "ur" to "اچھا", "fa" to "خوب", "nl" to "goed", "pl" to "dobrze", "sv" to "bra", "el" to "καλό", "th" to "ดี", "vi" to "tốt"),
        mapOf("ar" to "ماء", "en" to "water", "fr" to "eau", "es" to "agua", "it" to "acqua", "de" to "wasser", "ru" to "вода", "ja" to "水", "ko" to "물", "zh" to "水", "id" to "air", "tr" to "su", "pt" to "água", "hi" to "पानी", "ur" to "پانی", "fa" to "آب", "nl" to "water", "pl" to "woda", "sv" to "vatten", "el" to "νερό", "th" to "น้ำ", "vi" to "nước"),
        mapOf("ar" to "طعام", "en" to "food", "fr" to "nourriture", "es" to "comida", "it" to "cibo", "de" to "essen", "ru" to "еда", "ja" to "食べ物", "ko" to "음식", "zh" to "食物", "id" to "makanan", "tr" to "yemek", "pt" to "comida", "hi" to "भोजन", "ur" to "کھانا", "fa" to "غذا", "nl" to "eten", "pl" to "jedzenie", "sv" to "mat", "el" to "φαγητό", "th" to "อาหาร", "vi" to "thức ăn"),
        mapOf("ar" to "مساعدة", "en" to "help", "fr" to "aide", "es" to "ayuda", "it" to "aiuto", "de" to "hilfe", "ru" to "помощь", "ja" to "助け", "ko" to "도움", "zh" to "帮助", "id" to "bantuan", "tr" to "yardım", "pt" to "ajuda", "hi" to "मदद", "ur" to "مدد", "fa" to "کمک", "nl" to "hulp", "pl" to "pomoc", "sv" to "hjälp", "el" to "βοήθεια", "th" to "ช่วยด้วย", "vi" to "giúp đỡ"),
        mapOf("ar" to "حب", "en" to "love", "fr" to "amour", "es" to "amor", "it" to "amore", "de" to "liebe", "ru" to "любовь", "ja" to "愛", "ko" to "사랑", "zh" to "爱", "id" to "cinta", "tr" to "aşk", "pt" to "amor", "hi" to "प्यार", "ur" to "محبت", "fa" to "عشق", "nl" to "liefde", "pl" to "miłość", "sv" to "kärlek", "el" to "αγάπη", "th" to "ความรัก", "vi" to "tình yêu"),
        mapOf("ar" to "صديق", "en" to "friend", "fr" to "ami", "es" to "amigo", "it" to "amico", "de" to "freund", "ru" to "друг", "ja" to "友達", "ko" to "친구", "zh" to "朋友", "id" to "teman", "tr" to "arkadaş", "pt" to "amigo", "hi" to "दोस्त", "ur" to "دوست", "fa" to "دوست", "nl" to "vriend", "pl" to "przyjaciel", "sv" to "vän", "el" to "φίλος", "th" to "เพื่อน", "vi" to "bạn"),
        mapOf("ar" to "موسيقى", "en" to "music", "fr" to "musique", "es" to "música", "it" to "musica", "de" to "musik", "ru" to "музыка", "ja" to "音楽", "ko" to "음악", "zh" to "音乐", "id" to "musik", "tr" to "müzik", "pt" to "música", "hi" to "संगीत", "ur" to "موسیقی", "fa" to "موسیقی", "nl" to "muziek", "pl" to "muzyka", "sv" to "musik", "el" to "μουσική", "th" to "เพลง", "vi" to "âm nhạc"),
        mapOf("ar" to "فيديو", "en" to "video", "fr" to "vidéo", "es" to "video", "it" to "video", "de" to "video", "ru" to "видео", "ja" to "動画", "ko" to "비디오", "zh" to "视频", "id" to "video", "tr" to "video", "pt" to "vídeo", "hi" to "वीडियो", "ur" to "ویڈیو", "fa" to "ویدیو", "nl" to "video", "pl" to "wideo", "sv" to "video", "el" to "βίντεο", "th" to "วิดีโอ", "vi" to "video"),
        mapOf("ar" to "منزل", "en" to "home", "fr" to "maison", "es" to "casa", "it" to "casa", "de" to "haus", "ru" to "дом", "ja" to "家", "ko" to "집", "zh" to "家", "id" to "rumah", "tr" to "ev", "pt" to "casa", "hi" to "घर", "ur" to "گھر", "fa" to "خانه", "nl" to "huis", "pl" to "dom", "sv" to "hem", "el" to "σπίτι", "th" to "บ้าน", "vi" to "nhà"),
        mapOf("ar" to "أهلاً", "en" to "welcome", "fr" to "bienvenue", "es" to "bienvenido", "it" to "benvenuto", "de" to "willkommen", "ru" to "добро пожаловать", "ja" to "ようこそ", "ko" to "환영합니다", "zh" to "欢迎", "id" to "selamat datang", "tr" to "hoş geldiniz", "pt" to "bem-vindo", "hi" to "स्वागत है", "ur" to "خوش آمدید", "fa" to "خوش آمدید", "nl" to "welkom", "pl" to "witaj", "sv" to "välkommen", "el" to "καλώς ήρθατε", "th" to "ยินดีต้อนรับ", "vi" to "chào mừng"),
        mapOf("ar" to "اليوم", "en" to "today", "fr" to "aujourd'hui", "es" to "hoy", "it" to "oggi", "de" to "heute", "ru" to "сегодня", "ja" to "今日", "ko" to "오늘", "zh" to "今天", "id" to "hari ini", "tr" to "bugün", "pt" to "hoje", "hi" to "आज", "ur" to "آج", "fa" to "امروز", "nl" to "vandaag", "pl" to "dzisiaj", "sv" to "idag", "el" to "σήμερα", "th" to "วันนี้", "vi" to "hôm nay"),
        mapOf("ar" to "غداً", "en" to "tomorrow", "fr" to "demain", "es" to "mañana", "it" to "domani", "de" to "morgen", "ru" to "завтра", "ja" to "明日", "ko" to "내일", "zh" to "明天", "id" to "besok", "tr" to "yarın", "pt" to "amanhã", "hi" to "कल", "ur" to "کل", "fa" to "فردا", "nl" to "morgen", "pl" to "jutro", "sv" to "imorgon", "el" to "αύριο", "th" to "พรุ่งนี้", "vi" to "ngày mai"),
        mapOf("ar" to "وقت", "en" to "time", "fr" to "temps", "es" to "tiempo", "it" to "tempo", "de" to "zeit", "ru" to "время", "ja" to "時間", "ko" to "시간", "zh" to "时间", "id" to "waktu", "tr" to "zaman", "pt" to "tempo", "hi" to "समय", "ur" to "وقت", "fa" to "زمان", "nl" to "tijd", "pl" to "czas", "sv" to "tid", "el" to "χρόνος", "th" to "เวลา", "vi" to "thời gian"),
        mapOf("ar" to "جميل", "en" to "beautiful", "fr" to "beau", "es" to "hermoso", "it" to "bello", "de" to "schön", "ru" to "красивый", "ja" to "美しい", "ko" to "아름다운", "zh" to "美丽", "id" to "indah", "tr" to "güzel", "pt" to "bonito", "hi" to "सुंदर", "ur" to "خوبصورت", "fa" to "زیبا", "nl" to "mooi", "pl" to "piękny", "sv" to "vacker", "el" to "όμορφος", "th" to "สวย", "vi" to "đẹp"),
        mapOf("ar" to "عمل", "en" to "work", "fr" to "travail", "es" to "trabajo", "it" to "lavoro", "de" to "arbeit", "ru" to "работа", "ja" to "仕事", "ko" to "일", "zh" to "工作", "id" to "kerja", "tr" to "iş", "pt" to "trabalho", "hi" to "काम", "ur" to "کام", "fa" to "کار", "nl" to "werk", "pl" to "praca", "sv" to "arbete", "el" to "δουλειά", "th" to "งาน", "vi" to "công việc"),
        mapOf("ar" to "كتاب", "en" to "book", "fr" to "livre", "es" to "libro", "it" to "libro", "de" to "buch", "ru" to "книга", "ja" to "本", "ko" to "책", "zh" to "书", "id" to "buku", "tr" to "kitap", "pt" to "livro", "hi" to "किताब", "ur" to "کتاب", "fa" to "کتاب", "nl" to "boek", "pl" to "książka", "sv" to "bok", "el" to "βιβλίο", "th" to "หนังสือ", "vi" to "sách"),
        mapOf("ar" to "الإعدادات", "en" to "settings", "fr" to "paramètres", "es" to "ajustes", "it" to "impostazioni", "de" to "einstellungen", "ru" to "настройки", "ja" to "設定", "ko" to "설정", "zh" to "设置", "id" to "pengaturan", "tr" to "ayarlar", "pt" to "configurações", "hi" to "सेटिंग्स", "ur" to "ترتیبات", "fa" to "تنظیمات", "nl" to "instellingen", "pl" to "ustawienia", "sv" to "inställningar", "el" to "ρυθμίσεις", "th" to "การตั้งค่า", "vi" to "cài đặt"),
        mapOf("ar" to "بحث", "en" to "search", "fr" to "rechercher", "es" to "buscar", "it" to "cerca", "de" to "suche", "ru" to "поиск", "ja" to "検索", "ko" to "검색", "zh" to "搜索", "id" to "cari", "tr" to "ara", "pt" to "pesquisar", "hi" to "खोज", "ur" to "تلاش", "fa" to "جستجو", "nl" to "zoeken", "pl" to "szukaj", "sv" to "sök", "el" to "αναζήτηση", "th" to "ค้นหา", "vi" to "tìm kiếm"),
        mapOf("ar" to "ترجمة", "en" to "translate", "fr" to "traduire", "es" to "traducir", "it" to "traduci", "de" to "übersetzen", "ru" to "перевести", "ja" to "翻訳", "ko" to "번역", "zh" to "翻译", "id" to "terjemahkan", "tr" to "çevir", "pt" to "traduzir", "hi" to "अनुवाद", "ur" to "ترجمہ", "fa" to "ترجمه", "nl" to "vertalen", "pl" to "tłumacz", "sv" to "översätt", "el" to "μετάφραση", "th" to "แปล", "vi" to "dịch")
    )

    private val enToArWords = hashMapOf(
        "hi" to "أهلاً", "hey" to "أهلاً", "bye" to "مع السلامة", "ok" to "حسناً", "okay" to "حسناً",
        "thanks" to "شكراً", "bad" to "سيئ", "great" to "رائع", "awesome" to "ممتاز", "nice" to "لطيف",
        "happy" to "سعيد", "sad" to "حزين", "like" to "أعجبني", "family" to "عائلة", "house" to "بيت",
        "school" to "مدرسة", "day" to "يوم", "night" to "ليل", "morning" to "صباح", "evening" to "مساء",
        "yesterday" to "أمس", "now" to "الآن", "later" to "لاحقاً", "coffee" to "قهوة", "tea" to "شاي",
        "song" to "أغنية", "photo" to "صورة", "image" to "صورة", "camera" to "كاميرا", "phone" to "هاتف",
        "app" to "تطبيق", "open" to "فتح", "close" to "إغلاق", "save" to "حفظ", "delete" to "حذف",
        "copy" to "نسخ", "paste" to "لصق", "share" to "مشاركة", "next" to "التالي", "previous" to "السابق",
        "back" to "رجوع", "play" to "تشغيل", "pause" to "إيقاف مؤقت", "stop" to "إيقاف", "start" to "ابدأ",
        "read" to "قراءة", "write" to "كتابة", "listen" to "استماع", "speak" to "تحدث", "text" to "نص",
        "message" to "رسالة", "chat" to "محادثة", "new" to "جديد", "old" to "قديم", "fast" to "سريع",
        "slow" to "بطيء", "big" to "كبير", "small" to "صغير", "hot" to "حار", "cold" to "بارد",
        "smart" to "ذكي", "easy" to "سهل", "hard" to "صعب", "free" to "مجاني", "offline" to "بدون إنترنت",
        "online" to "متصل", "refresh" to "تحديث", "update" to "تحديث", "screen" to "شاشة", "lock" to "قفل",
        "sound" to "صوت", "volume" to "مستوى الصوت", "brightness" to "السطوع", "download" to "تحميل",
        "error" to "خطأ", "success" to "نجاح", "done" to "تم", "wait" to "انتظر", "go" to "اذهب",
        "come" to "تعال", "want" to "أريد", "need" to "أحتاج", "world" to "العالم", "life" to "الحياة",
        "name" to "اسم", "car" to "سيارة", "city" to "مدينة", "country" to "دولة", "money" to "مال",
        "price" to "سعر", "right" to "يمين", "left" to "يسار", "up" to "أعلى", "down" to "أسفل",
        "light" to "ضوء", "dark" to "داكن", "language" to "لغة", "arabic" to "العربية", "english" to "الإنجليزية",
        "i" to "أنا", "you" to "أنت", "we" to "نحن", "they" to "هم", "he" to "هو", "she" to "هي",
        "and" to "و", "or" to "أو", "but" to "لكن", "with" to "مع", "without" to "بدون",
        "from" to "من", "to" to "إلى", "in" to "في", "on" to "على"
    )

    private val arToEnWords: Map<String, String> by lazy {
        val map = LinkedHashMap<String, String>()
        enToArWords.forEach { (en, ar) -> if (!map.containsKey(ar)) map[ar] = en }
        map
    }

    private fun resolveLang(code: String): String {
        return when (code.lowercase().trim()) {
            "ar" -> TranslateLanguage.ARABIC
            "en" -> TranslateLanguage.ENGLISH
            "fr" -> TranslateLanguage.FRENCH
            "es" -> TranslateLanguage.SPANISH
            "it" -> TranslateLanguage.ITALIAN
            "de" -> TranslateLanguage.GERMAN
            "ru" -> TranslateLanguage.RUSSIAN
            "ja" -> TranslateLanguage.JAPANESE
            "ko" -> TranslateLanguage.KOREAN
            "zh" -> TranslateLanguage.CHINESE
            "id" -> TranslateLanguage.INDONESIAN
            "tr" -> TranslateLanguage.TURKISH
            "pt" -> TranslateLanguage.PORTUGUESE
            "hi" -> TranslateLanguage.HINDI
            "ur" -> TranslateLanguage.URDU
            "fa" -> TranslateLanguage.PERSIAN
            "nl" -> TranslateLanguage.DUTCH
            "pl" -> TranslateLanguage.POLISH
            "sv" -> TranslateLanguage.SWEDISH
            "el" -> TranslateLanguage.GREEK
            "th" -> TranslateLanguage.THAI
            "vi" -> TranslateLanguage.VIETNAMESE
            else -> TranslateLanguage.fromLanguageTag(code) ?: TranslateLanguage.ENGLISH
        }
    }

    /**
     * Built-in 22-language local offline lookup (works across ANY pair of the 22 supported languages).
     */
    private fun translateLocally(text: String, src: String, dst: String): String? {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return ""
        val lower = trimmed.lowercase()

        // 1. Direct multi-language phrase/word replacement across all 22 languages
        var working = lower
        var matchedAny = false
        for (concept in multiLangConcepts.sortedByDescending { (it[src] ?: "").length }) {
            val fromVal = concept[src]?.lowercase()?.trim().orEmpty()
            val toVal = concept[dst]?.trim().orEmpty()
            if (fromVal.isNotEmpty() && toVal.isNotEmpty() && working.contains(fromVal)) {
                working = working.replace(fromVal, toVal)
                matchedAny = true
            }
        }
        if (matchedAny) return working.replace(Regex("""\s+"""), " ").trim()

        // 2. Extended EN <-> AR single-word fallback
        if (src == TranslateLanguage.ENGLISH && dst == TranslateLanguage.ARABIC) {
            val tokens = lower.split(Regex("""\s+""")).filter { it.isNotBlank() }
            var hit = false
            val out = tokens.map { tok ->
                val clean = tok.trim(',', '.', '!', '?', ';', ':', '"', '\'', '(', ')')
                val mapped = enToArWords[clean]
                if (mapped != null) { hit = true; mapped } else tok
            }
            if (hit) return out.joinToString(" ").trim()
        }
        if (src == TranslateLanguage.ARABIC && dst == TranslateLanguage.ENGLISH) {
            val tokens = trimmed.split(Regex("""\s+""")).filter { it.isNotBlank() }
            var hit = false
            val out = tokens.map { tok ->
                val clean = tok.trim('،', '.', '!', '؟', ';', ':', '"', '\'', '(', ')')
                val mapped = arToEnWords[clean]
                if (mapped != null) { hit = true; mapped } else tok
            }
            if (hit) return out.joinToString(" ").trim()
        }

        return null
    }

    private fun checkModelsDownloaded(
        src: String,
        dst: String,
        onResult: (Boolean) -> Unit
    ) {
        val manager = RemoteModelManager.getInstance()
        manager.getDownloadedModels(TranslateRemoteModel::class.java)
            .addOnSuccessListener { models ->
                val langs = models.map { it.language }.toSet()
                onResult(langs.contains(src) && langs.contains(dst))
            }
            .addOnFailureListener {
                onResult(false)
            }
    }

    fun translate(
        text: String,
        sourceCode: String,
        targetCode: String,
        onSuccess: (String) -> Unit,
        onError: (String) -> Unit
    ) {
        if (text.isBlank()) {
            onSuccess("")
            return
        }
        val src = resolveLang(sourceCode)
        val dst = resolveLang(targetCode)
        if (src == dst) {
            onSuccess(text)
            return
        }

        checkModelsDownloaded(src, dst) { readyLocally ->
            if (readyLocally) {
                val options = TranslatorOptions.Builder()
                    .setSourceLanguage(src)
                    .setTargetLanguage(dst)
                    .build()
                val translator = Translation.getClient(options)
                translator.translate(text)
                    .addOnSuccessListener { translated ->
                        translator.close()
                        onSuccess(translated)
                    }
                    .addOnFailureListener {
                        translator.close()
                        val local = translateLocally(text, src, dst)
                        if (local != null) {
                            onSuccess(local)
                        } else {
                            onError("تعذّرت الترجمة المحلية لهذا النص.")
                        }
                    }
            } else {
                val local = translateLocally(text, src, dst)
                if (local != null) {
                    onSuccess(local)
                } else {
                    onError("القاموس المحلي شغال أوفلاين لكل الـ 22 لغة للكلمات والجمل الشائعة. لتغطية كل الجمل نزّل حزمة اللغة مرة واحدة.")
                }
            }
        }
    }

    fun translateLines(
        lines: List<String>,
        sourceCode: String,
        targetCode: String,
        onSuccess: (List<String>) -> Unit,
        onError: (String) -> Unit
    ) {
        if (lines.isEmpty()) {
            onSuccess(emptyList())
            return
        }
        val src = resolveLang(sourceCode)
        val dst = resolveLang(targetCode)
        if (src == dst) {
            onSuccess(lines)
            return
        }

        val lrcRegex = Regex("""^(\s*(?:\[\d{1,2}:\d{2}(?:[.:]\d{1,3})?\])+)(.*)$""")

        checkModelsDownloaded(src, dst) { readyLocally ->
            if (readyLocally) {
                val options = TranslatorOptions.Builder()
                    .setSourceLanguage(src)
                    .setTargetLanguage(dst)
                    .build()
                val translator = Translation.getClient(options)
                val results = MutableList(lines.size) { "" }
                fun next(idx: Int) {
                    if (idx >= lines.size) {
                        translator.close()
                        onSuccess(results)
                        return
                    }
                    val raw = lines[idx]
                    val match = lrcRegex.matchEntire(raw)
                    val prefix = match?.groupValues?.get(1) ?: ""
                    val body = (match?.groupValues?.get(2) ?: raw).trim()
                    if (body.isEmpty()) {
                        results[idx] = raw
                        next(idx + 1)
                        return
                    }
                    translator.translate(body)
                        .addOnSuccessListener { tr ->
                            results[idx] = if (prefix.isNotEmpty()) "$prefix $tr" else tr
                            next(idx + 1)
                        }
                        .addOnFailureListener {
                            val local = translateLocally(body, src, dst) ?: body
                            results[idx] = if (prefix.isNotEmpty()) "$prefix $local" else local
                            next(idx + 1)
                        }
                }
                next(0)
            } else {
                val results = lines.map { raw ->
                    val match = lrcRegex.matchEntire(raw)
                    val prefix = match?.groupValues?.get(1) ?: ""
                    val body = (match?.groupValues?.get(2) ?: raw).trim()
                    if (body.isEmpty()) {
                        raw
                    } else {
                        val local = translateLocally(body, src, dst) ?: body
                        if (prefix.isNotEmpty()) "$prefix $local" else local
                    }
                }
                onSuccess(results)
            }
        }
    }

    fun getDownloadedModels(
        onSuccess: (List<String>) -> Unit,
        onError: (String) -> Unit
    ) {
        val manager = RemoteModelManager.getInstance()
        manager.getDownloadedModels(TranslateRemoteModel::class.java)
            .addOnSuccessListener { models ->
                onSuccess(models.map { it.language }.sorted())
            }
            .addOnFailureListener { e ->
                onError(e.localizedMessage ?: "تعذّر جلب اللغات المحملة")
            }
    }

    fun downloadModel(
        langCode: String,
        onSuccess: () -> Unit,
        onError: (String) -> Unit
    ) {
        val manager = RemoteModelManager.getInstance()
        val model = TranslateRemoteModel.Builder(resolveLang(langCode)).build()
        val conditions = DownloadConditions.Builder().build()
        val finished = AtomicBoolean(false)
        val mainHandler = Handler(Looper.getMainLooper())
        val timeoutRunnable = Runnable {
            if (finished.compareAndSet(false, true)) {
                onError("انتهت مهلة تحميل حزمة اللغة ($langCode) — تأكد من الإنترنت أو تحديث Google Play Services وأعد المحاولة")
            }
        }
        mainHandler.postDelayed(timeoutRunnable, 45_000L)
        manager.download(model, conditions)
            .addOnSuccessListener {
                mainHandler.removeCallbacks(timeoutRunnable)
                if (finished.compareAndSet(false, true)) {
                    onSuccess()
                }
            }
            .addOnFailureListener { e ->
                mainHandler.removeCallbacks(timeoutRunnable)
                if (finished.compareAndSet(false, true)) {
                    onError(e.localizedMessage ?: "تعذّر تحميل حزمة اللغة ($langCode)")
                }
            }
    }

    fun deleteModel(
        langCode: String,
        onSuccess: () -> Unit,
        onError: (String) -> Unit
    ) {
        val manager = RemoteModelManager.getInstance()
        val model = TranslateRemoteModel.Builder(resolveLang(langCode)).build()
        manager.deleteDownloadedModel(model)
            .addOnSuccessListener { onSuccess() }
            .addOnFailureListener { e -> onError(e.localizedMessage ?: "تعذّر حذف اللغة") }
    }
}
