import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/native_bridge.dart';

class MusicScreen extends StatefulWidget {
  final List<SongItem> songs;
  final ValueChanged<List<SongItem>> onSongsChanged;

  const MusicScreen({
    super.key,
    required this.songs,
    required this.onSongsChanged,
  });

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  Timer? _pollTimer;
  late final AnimationController _waveCtrl;
  bool _isPlaying = false;
  bool _floatingEnabled = false;
  bool _floatingTransparent = true;
  bool _shuffle = false;
  bool _liked = false;
  int _playerStyle = 0; // 0 = نمط 1 (القوس النيون), 1 = نمط 2 (الدائرة والموجة)
  String _repeatMode = 'off'; // off, one, all
  int _lyricOffsetMs = 0;
  int _lastCompletedSeq = 0;
  int _lastWidgetNavSeq = 0;
  int _positionMs = 0;
  int _durationMs = 0;
  String _currentTitle = '';
  String _currentPath = '';
  String _currentLyric = '';
  String? _coverArtPath;
  String _loadedArtForPath = '';
  bool _picking = false;
  bool _scanning = false;

  static const List<String> _blockedPathHints = [
    '/call',
    '/recordings/call',
    'callrecord',
    'call_record',
    'voice notes',
    'whatsapp audio',
    'telegram audio',
    '/notifications/',
    '/ringtones/',
    '/alarms/',
    'voicerecorder',
    'voice_recorder',
    'sounds/voice',
  ];

  static const List<String> _blockedNameHints = [
    'تسجيل المكالمة',
    'مكالمة',
    'تسجيل صوتي',
    'call recording',
    'call_',
    'aud-',
    'ptt-',
    'whatsapp',
    'voice_note',
    'voice note',
    'recording_',
  ];

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pushQueueToNative();
    _syncState();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      _syncState();
    });
  }

  @override
  void didUpdateWidget(covariant MusicScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.songs != widget.songs) {
      _pushQueueToNative();
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _waveCtrl.dispose();
    super.dispose();
  }

  Future<void> _pushQueueToNative() async {
    final list = widget.songs
        .map((s) => {
              'title': s.title,
              'path': s.path,
              'lyrics': s.lyrics,
            })
        .toList();
    await NativeBridge.syncMusicQueue(list);
  }

  bool _isRecordingOrVoiceNote(SongItem song) {
    final lp = song.path.toLowerCase();
    final lt = song.title.toLowerCase();
    return _blockedPathHints.any(lp.contains) ||
        _blockedNameHints.any(lt.contains) ||
        _blockedNameHints.any(lp.contains);
  }

  Future<void> _cleanRecordings() async {
    final kept = <SongItem>[];
    int removed = 0;
    for (final s in widget.songs) {
      if (_isRecordingOrVoiceNote(s)) {
        removed++;
      } else {
        kept.add(s);
      }
    }
    if (removed > 0) {
      widget.onSongsChanged(kept);
      await _pushQueueToNative();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            removed == 0
                ? 'القائمة نظيفة تماماً — مفيش تسجيلات مكالمات أو فويسات!'
                : 'تم تنظيف $removed تسجيل مكالمة / فويس من القائمة ✨',
          ),
        ),
      );
    }
  }

  int _currentIndex() {
    if (_currentTitle.isEmpty || widget.songs.isEmpty) return -1;
    return widget.songs.indexWhere((s) => s.title == _currentTitle);
  }

  Future<void> _syncState() async {
    final s = await NativeBridge.getMusicState();
    if (!mounted) return;
    final completedSeq = (s['completedSeq'] as num?)?.toInt() ?? 0;
    final widgetNavSeq = (s['widgetNavSeq'] as num?)?.toInt() ?? 0;
    final widgetNavDir = (s['widgetNavDir'] as num?)?.toInt() ?? 0;
    final playing = s['isPlaying'] as bool? ?? false;

    if (playing && !_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    } else if (!playing && _waveCtrl.isAnimating) {
      _waveCtrl.stop();
    }

    setState(() {
      _isPlaying = playing;
      _floatingEnabled = s['floatingEnabled'] as bool? ?? false;
      _floatingTransparent = s['floatingTransparent'] as bool? ?? true;
      _lyricOffsetMs = (s['lyricOffsetMs'] as num?)?.toInt() ?? _lyricOffsetMs;
      _repeatMode = s['repeatMode'] as String? ?? _repeatMode;
      _shuffle = s['shuffle'] as bool? ?? _shuffle;
      _positionMs = (s['positionMs'] as num?)?.toInt() ?? 0;
      _durationMs = (s['durationMs'] as num?)?.toInt() ?? 0;
      _currentTitle = s['title'] as String? ?? '';
      _currentPath = s['currentPath'] as String? ?? '';
      _currentLyric = s['currentLyric'] as String? ?? '';
    });

    if (_currentPath.isNotEmpty && _currentPath != _loadedArtForPath) {
      final pathToLoad = _currentPath;
      _loadedArtForPath = pathToLoad;
      NativeBridge.extractAlbumArt(pathToLoad).then((artPath) {
        if (!mounted || _loadedArtForPath != pathToLoad) return;
        setState(() {
          _coverArtPath =
              (artPath != null && artPath.isNotEmpty && File(artPath).existsSync())
                  ? artPath
                  : null;
        });
      });
    } else if (_currentPath.isEmpty && _coverArtPath != null) {
      _loadedArtForPath = '';
      setState(() => _coverArtPath = null);
    }

    if (widgetNavSeq > _lastWidgetNavSeq) {
      _lastWidgetNavSeq = widgetNavSeq;
      if (widget.songs.isNotEmpty) {
        if (widgetNavDir < 0) {
          _playPrev();
        } else if (widgetNavDir > 0) {
          _playNext();
        }
      }
    }

    if (completedSeq > _lastCompletedSeq) {
      _lastCompletedSeq = completedSeq;
      if (_repeatMode == 'all' && widget.songs.isNotEmpty) {
        _playNext();
      } else if (_repeatMode == 'off' && widget.songs.length > 1) {
        final idx = _currentIndex();
        if (_shuffle || (idx >= 0 && idx < widget.songs.length - 1)) {
          _playNext();
        }
      }
    }
  }

  Future<void> _scanAllSongs() async {
    setState(() => _scanning = true);
    try {
      final scanned = await NativeBridge.scanDeviceSongs();
      final existingPaths = widget.songs.map((e) => e.path).toSet();
      final added = <SongItem>[];
      int withLyrics = 0;
      for (final m in scanned) {
        final p = m['path'] ?? '';
        if (p.isEmpty || existingPaths.contains(p)) continue;
        existingPaths.add(p);
        final lyr = m['lyrics'] ?? '';
        if (lyr.trim().isNotEmpty) withLyrics++;
        added.add(SongItem(
          id: 'song_${DateTime.now().microsecondsSinceEpoch}_${added.length}',
          title: m['title'] ?? 'أغنية',
          path: p,
          lyrics: lyr,
        ));
      }
      if (added.isNotEmpty) {
        widget.onSongsChanged([...added, ...widget.songs]);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              added.isEmpty
                  ? 'كل أغاني الجهاز (${scanned.length}) مضافة بالفعل!'
                  : 'تمت إضافة ${added.length} أغنية جديدة ($withLyrics منها بكلمات مدمجة تلقائياً ✨)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر إضافة أغاني الجهاز: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _pickSong() async {
    setState(() => _picking = true);
    try {
      final picked = await NativeBridge.pickAudioFile();
      if (picked == null) return;
      final path = picked['path'];
      final title = picked['title'] ?? 'أغنية';
      final embeddedLyrics = picked['lyrics'] ?? '';
      if (path == null || path.isEmpty) return;

      final song = SongItem(
        id: 'song_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        path: path,
        lyrics: embeddedLyrics,
      );
      widget.onSongsChanged([song, ...widget.songs]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              embeddedLyrics.trim().isNotEmpty
                  ? 'تمت إضافة "$title" واستخراج كلماتها المدمجة تلقائياً ✨'
                  : 'تمت إضافة "$title" (لا تحتوي على كلمات مدمجة)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر إضافة الأغنية: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _play(SongItem song) async {
    try {
      await _pushQueueToNative();
      await NativeBridge.playSong(
        path: song.path,
        title: song.title,
        lyrics: song.lyrics,
      );
      await _syncState();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تشغيل الأغنية: $e')),
        );
      }
    }
  }

  Future<void> _playNext() async {
    if (widget.songs.isEmpty) return;
    if (widget.songs.length == 1) {
      await _play(widget.songs.first);
      return;
    }
    final cur = _currentIndex();
    int next;
    if (_shuffle) {
      do {
        next = _rng.nextInt(widget.songs.length);
      } while (next == cur);
    } else {
      next = (cur + 1) % widget.songs.length;
    }
    await _play(widget.songs[next]);
  }

  Future<void> _playPrev() async {
    if (widget.songs.isEmpty) return;
    if (_positionMs > 4000) {
      await NativeBridge.seekMusic(0);
      return;
    }
    final cur = _currentIndex();
    final prev = cur <= 0 ? widget.songs.length - 1 : cur - 1;
    await _play(widget.songs[prev]);
  }

  Future<void> _cycleRepeat() async {
    final next = switch (_repeatMode) {
      'off' => 'one',
      'one' => 'all',
      _ => 'off',
    };
    setState(() => _repeatMode = next);
    await NativeBridge.setRepeatMode(next);
    if (mounted) {
      final label = switch (next) {
        'one' => 'التكرار: مرة واحدة (إعادة الأغنية الحالية)',
        'all' => 'التكرار: دائم (إعادة القائمة كلها)',
        _ => 'التكرار: مغلق',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(label), duration: const Duration(seconds: 1)),
      );
    }
  }

  Future<void> _toggleFloating() async {
    final next = !_floatingEnabled;
    if (next) {
      final hasPerm = await NativeBridge.hasOverlayPermission();
      if (!hasPerm) {
        await NativeBridge.requestOverlayPermission();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'فعّل إذن "الظهور فوق التطبيقات الأخرى" ثم اضغط الزر مرة ثانية')),
          );
        }
        return;
      }
    }
    await NativeBridge.setFloatingTransparent(_floatingTransparent);
    await NativeBridge.setFloatingLyrics(next);
    if (mounted) {
      setState(() => _floatingEnabled = next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(next
              ? 'تم إظهار كلمات الأغنية على الشاشة (يمكنك سحبها لأعلى/أسفل)'
              : 'تم إخفاء كلمات الأغنية العائمة'),
        ),
      );
    }
  }

  Future<void> _editLyrics(SongItem song) async {
    final titleCtrl = TextEditingController(text: song.title);
    final lyricsCtrl = TextEditingController(text: song.lyrics);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('تعديل اسم وكلمات الأغنية',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم الأغنية',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: lyricsCtrl,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'كلمات الأغنية (عادية أو بتوقيت [00:15.00] LRC)',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final extracted =
                      await NativeBridge.extractEmbeddedLyrics(song.path);
                  if (extracted.trim().isNotEmpty) {
                    lyricsCtrl.text = extracted;
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                            content:
                                Text('تم استخراج الكلمات المدمجة من الأغنية ✨')),
                      );
                    }
                  } else {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                            content:
                                Text('الأغنية دي مفيهاش كلمات مدمجة جوه الملف')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.auto_fix_high_rounded),
                label: const Text('استخراج الكلمات المدمجة من الملف'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final raw = lyricsCtrl.text.trim();
                  if (raw.isEmpty) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                            content: Text('أضف أو استخرج كلمات الأغنية الأول')),
                      );
                    }
                    return;
                  }
                  const langs = [
                    'en',
                    'fr',
                    'es',
                    'ja',
                    'ko',
                    'ru',
                    'tr',
                    'de',
                    'it',
                    'id',
                    'zh'
                  ];
                  final pickedLang = await showDialog<String>(
                    context: ctx,
                    builder: (dCtx) => SimpleDialog(
                      title: const Text('اختر لغة الأغنية الأصلية'),
                      children: langs
                          .map((code) => SimpleDialogOption(
                                onPressed: () => Navigator.pop(dCtx, code),
                                child: Text(code.toUpperCase()),
                              ))
                          .toList(),
                    ),
                  );
                  if (pickedLang == null) return;
                  try {
                    final lines = raw.split('\n');
                    final tr = await NativeBridge.translateLines(
                      lines: lines,
                      source: pickedLang,
                      target: 'ar',
                    );
                    if (tr.isNotEmpty) {
                      lyricsCtrl.text = tr.join('\n');
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'تمت ترجمة الكلمات للعربي مع الحفاظ على التوقيت ✨')),
                        );
                      }
                    }
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('تعذّرت الترجمة: $e')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.translate_rounded),
                label: const Text('ترجمة الكلمات للعربي (بدون نت)'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حفظ الكلمات'),
              ),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final updated = song.copyWith(
        title: titleCtrl.text.trim().isEmpty
            ? song.title
            : titleCtrl.text.trim(),
        lyrics: lyricsCtrl.text,
      );
      final list =
          widget.songs.map((e) => e.id == song.id ? updated : e).toList();
      widget.onSongsChanged(list);
      if (_currentTitle == song.title && _isPlaying) {
        await _play(updated);
      }
    }
    titleCtrl.dispose();
    lyricsCtrl.dispose();
  }

  Future<void> _deleteSong(SongItem song) async {
    try {
      final f = File(song.path);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
    widget.onSongsChanged(widget.songs.where((e) => e.id != song.id).toList());
  }

  String _fmt(int ms) {
    final s = (ms / 1000).floor().clamp(0, 35999);
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final r = (s % 60).toString().padLeft(2, '0');
    return '$m:$r';
  }

  Widget _buildStyleSwitcher() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stylePill('نمط 1', 0),
          _stylePill('نمط 2', 1),
        ],
      ),
    );
  }

  Widget _stylePill(String label, int idx) {
    final selected = _playerStyle == idx;
    return GestureDetector(
      onTap: () => setState(() => _playerStyle = idx),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFFB64BFF), Color(0xFFFF4DA6)],
                )
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white70,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  /// نمط 1: القوس النيون البنفسجي (مستوحى من 1000107281.png / 14485a30.png)
  Widget _buildPlayerStyle1(
    double progress,
    double sliderMax,
    double sliderVal,
    IconData repeatIcon,
    bool repeatActive,
  ) {
    final displayTitle =
        _currentTitle.isEmpty ? 'اختر أغنية للتشغيل' : _currentTitle;
    final displayLyric = _currentLyric.isEmpty
        ? 'الكلمات المتزامنة بتظهر هنا وعلى الخلفية الحيّة'
        : _currentLyric;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F2B6B), Color(0xFF3E2278), Color(0xFF5D2FA6)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFB64BFF).withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: [
            if (_coverArtPath != null) ...[
              Positioned.fill(
                bottom: 180,
                child: Image.file(
                  File(_coverArtPath!),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              Positioned.fill(
                bottom: 180,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFF1F2B6B).withValues(alpha: 0.45),
                        const Color(0xFF3E2278).withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            Column(
              children: [
                // Top bar with Style Switcher (replaces top Clip/Bell pill)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Row(
                    children: [
                      const Text(
                        'قيد التشغيل',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                        ),
                      ),
                      const Spacer(),
                      _buildStyleSwitcher(),
                    ],
                  ),
                ),
                // Title & live synced lyric over album art
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 14),
                  child: Column(
                    children: [
                      Text(
                        displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          shadows: [Shadow(color: Colors.black87, blurRadius: 10)],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        displayLyric,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFFB2E6),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                        ),
                      ),
                    ],
                  ),
                ),
                // Half-circle neon console with curved arc progress bar
            SizedBox(
              height: 220,
              width: double.infinity,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Purple glowing dome backdrop
                  Positioned(
                    bottom: -45,
                    left: -24,
                    right: -24,
                    height: 245,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.rectangle,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(220),
                        ),
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.35),
                          radius: 0.9,
                          colors: [
                            const Color(0xFF9C4DFF).withValues(alpha: 0.92),
                            const Color(0xFF4D2B9A).withValues(alpha: 0.95),
                          ],
                        ),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Curved Arc Progress Painter
                  Positioned(
                    top: 10,
                    left: 24,
                    right: 24,
                    height: 110,
                    child: CustomPaint(
                      painter: _ArcProgressPainter(progress: progress),
                    ),
                  ),
                  // Heart toggle button under the arc
                  Positioned(
                    top: 44,
                    child: IconButton(
                      onPressed: () => setState(() => _liked = !_liked),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                      ),
                      icon: Icon(
                        _liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: _liked ? const Color(0xFFFF4DA6) : Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  // Shuffle (left) & Repeat (right)
                  Positioned(
                    top: 84,
                    left: 26,
                    child: IconButton(
                      tooltip: _shuffle ? 'العشوائي: مفعّل' : 'العشوائي: مغلق',
                      style: IconButton.styleFrom(
                        backgroundColor: _shuffle
                            ? const Color(0xFFFF4DA6).withValues(alpha: 0.45)
                            : Colors.white.withValues(alpha: 0.14),
                      ),
                      onPressed: () => setState(() => _shuffle = !_shuffle),
                      icon: const Icon(Icons.shuffle_rounded,
                          color: Colors.white, size: 19),
                    ),
                  ),
                  Positioned(
                    top: 84,
                    right: 26,
                    child: IconButton(
                      tooltip: 'التكرار',
                      style: IconButton.styleFrom(
                        backgroundColor: repeatActive
                            ? const Color(0xFFFF4DA6).withValues(alpha: 0.45)
                            : Colors.white.withValues(alpha: 0.14),
                      ),
                      onPressed: _cycleRepeat,
                      icon: Icon(repeatIcon, color: Colors.white, size: 19),
                    ),
                  ),
                  // Frosted Prev / Next pill + glowing vortex Play/Pause button
                  Positioned(
                    bottom: 24,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(28),
                            ),
                          ),
                          child: IconButton(
                            tooltip: 'السابق',
                            onPressed:
                                widget.songs.isEmpty ? null : _playPrev,
                            icon: const Icon(Icons.skip_next_rounded,
                                color: Colors.white, size: 28),
                          ),
                        ),
                        const SizedBox(width: 2),
                        GestureDetector(
                          onTap: _currentTitle.isEmpty
                              ? (widget.songs.isEmpty
                                  ? null
                                  : () => _play(widget.songs.first))
                              : () => NativeBridge.togglePlayPause(),
                          child: Container(
                            width: 82,
                            height: 82,
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const SweepGradient(
                                colors: [
                                  Color(0xFFFF4DA6),
                                  Color(0xFF9C4DFF),
                                  Color(0xFF00E5FF),
                                  Color(0xFFFF4DA6),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFF4DA6)
                                      .withValues(alpha: 0.55),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Container(
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: const Color(0xFF1A1038),
                                size: 36,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Container(
                          width: 56,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(28),
                            ),
                          ),
                          child: IconButton(
                            tooltip: 'التالي',
                            onPressed:
                                widget.songs.isEmpty ? null : _playNext,
                            icon: const Icon(Icons.skip_previous_rounded,
                                color: Colors.white, size: 28),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Invisible-friendly seek bar & time row
            Container(
              color: const Color(0xFF4D2B9A),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      value: sliderVal,
                      min: 0,
                      max: sliderMax,
                      onChanged: _durationMs > 0
                          ? (v) => NativeBridge.seekMusic(v.round())
                          : null,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_fmt(_positionMs),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11)),
                      Text(_fmt(_durationMs),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// نمط 2: الدائرة المضيئة والموجة الصوتية (مستوحى من 1000107282.png — بدون الشريط السفلي المكرر)
  Widget _buildPlayerStyle2(
    double progress,
    double sliderMax,
    double sliderVal,
    IconData repeatIcon,
    bool repeatActive,
  ) {
    final displayTitle =
        _currentTitle.isEmpty ? 'اختر أغنية للتشغيل' : _currentTitle;
    final displayLyric = _currentLyric.isEmpty
        ? 'الكلمات تظهر هنا لايف'
        : _currentLyric;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A0E33), Color(0xFF0E132B), Color(0xFF1E103B)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        children: [
          // Top header with Style Switcher (replaces "Clip" pill in reference)
          Row(
            children: [
              const Text(
                'قيد التشغيل',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              _buildStyleSwitcher(),
            ],
          ),
          const SizedBox(height: 16),
          // Glowing circular album badge + circular progress ring
          SizedBox(
            width: 170,
            height: 170,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(170, 170),
                  painter: _CircleProgressPainter(progress: progress),
                ),
                Container(
                  width: 126,
                  height: 126,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF8E24AA), Color(0xFFFF4081), Color(0xFF2979FF)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF4081).withValues(alpha: 0.45),
                        blurRadius: 22,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: _coverArtPath != null
                      ? ClipOval(
                          child: Image.file(
                            File(_coverArtPath!),
                            fit: BoxFit.cover,
                            width: 126,
                            height: 126,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.music_note_rounded,
                              color: Colors.white,
                              size: 56,
                            ),
                          ),
                        )
                      : const Icon(
                          Icons.music_note_rounded,
                          color: Colors.white,
                          size: 56,
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Lightweight CustomPaint reactive waveform
          SizedBox(
            height: 44,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _waveCtrl,
              builder: (_, __) => CustomPaint(
                painter: _WaveformPainter(
                  phase: _waveCtrl.value * 2 * pi,
                  active: _isPlaying,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Glass pill showing title, time & live lyric
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Column(
              children: [
                Text(
                  displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  displayLyric,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF7EE8FA),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              activeTrackColor: const Color(0xFF00E5FF),
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: sliderVal,
              min: 0,
              max: sliderMax,
              onChanged: _durationMs > 0
                  ? (v) => NativeBridge.seekMusic(v.round())
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_fmt(_positionMs),
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
                Text(_fmt(_durationMs),
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Sleek bottom transport row (NO redundant app nav bar)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: _shuffle ? 'العشوائي: مفعّل' : 'العشوائي: مغلق',
                  onPressed: () => setState(() => _shuffle = !_shuffle),
                  icon: Icon(
                    Icons.shuffle_rounded,
                    color: _shuffle ? const Color(0xFF00E5FF) : Colors.white70,
                  ),
                ),
                IconButton(
                  tooltip: 'السابق',
                  onPressed: widget.songs.isEmpty ? null : _playPrev,
                  icon: const Icon(Icons.skip_next_rounded,
                      color: Colors.white, size: 28),
                ),
                GestureDetector(
                  onTap: _currentTitle.isEmpty
                      ? (widget.songs.isEmpty
                          ? null
                          : () => _play(widget.songs.first))
                      : () => NativeBridge.togglePlayPause(),
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.3),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: Icon(
                      _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: const Color(0xFF140D28),
                      size: 34,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'التالي',
                  onPressed: widget.songs.isEmpty ? null : _playNext,
                  icon: const Icon(Icons.skip_previous_rounded,
                      color: Colors.white, size: 28),
                ),
                IconButton(
                  tooltip: 'التكرار',
                  onPressed: _cycleRepeat,
                  icon: Icon(
                    repeatIcon,
                    color:
                        repeatActive ? const Color(0xFF00E5FF) : Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sliderMax = _durationMs > 0 ? _durationMs.toDouble() : 1.0;
    final sliderVal = _positionMs.toDouble().clamp(0.0, sliderMax);
    final progress = sliderMax > 0 ? (sliderVal / sliderMax).clamp(0.0, 1.0) : 0.0;
    final repeatIcon = _repeatMode == 'one'
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    final repeatActive = _repeatMode != 'off';
    final offsetSec = (_lyricOffsetMs / 1000.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأغاني والكلمات'),
        actions: [
          IconButton(
            tooltip: 'مخارج الصوت (سماعة / بلوتوث)',
            onPressed: () => NativeBridge.openAudioOutput(),
            icon: const Icon(Icons.speaker_group_rounded),
          ),
          TextButton.icon(
            onPressed: _picking ? null : _pickSong,
            icon: _picking
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.audio_file_rounded, size: 20),
            label: const Text('إضافة'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: _playerStyle == 0
                ? KeyedSubtree(
                    key: const ValueKey('style1'),
                    child: _buildPlayerStyle1(
                        progress, sliderMax, sliderVal, repeatIcon, repeatActive),
                  )
                : KeyedSubtree(
                    key: const ValueKey('style2'),
                    child: _buildPlayerStyle2(
                        progress, sliderMax, sliderVal, repeatIcon, repeatActive),
                  ),
          ),
          const SizedBox(height: 12),
          // Lyric sync slider (-15s .. +15s) & floating lyrics controls
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Text(
                      'مزامنة الكلمات:',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                    Expanded(
                      child: Slider(
                        value: offsetSec.clamp(-15.0, 15.0),
                        min: -15.0,
                        max: 15.0,
                        divisions: 60,
                        onChanged: (v) {
                          final ms = (v * 1000).round();
                          setState(() => _lyricOffsetMs = ms);
                          NativeBridge.setLyricOffset(ms);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        '${offsetSec >= 0 ? '+' : ''}${offsetSec.toStringAsFixed(1)}ث',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _toggleFloating,
                        icon: Icon(_floatingEnabled
                            ? Icons.subtitles_off_rounded
                            : Icons.subtitles_rounded),
                        label: Text(_floatingEnabled
                            ? 'إخفاء الكلمات'
                            : 'إظهار الكلمات بره'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('شفاف', style: TextStyle(fontSize: 12)),
                      selected: _floatingTransparent,
                      onSelected: (v) {
                        setState(() => _floatingTransparent = v);
                        NativeBridge.setFloatingTransparent(v);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Scan all songs + 1-tap clean call recordings button
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.tonalIcon(
                  onPressed: _scanning ? null : _scanAllSongs,
                  icon: _scanning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.folder_copy_rounded, size: 19),
                  label: Text(
                    _scanning ? 'جاري الفحص...' : 'إضافة أغاني الجهاز',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: widget.songs.isEmpty ? null : _cleanRecordings,
                  icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                  label: const Text(
                    'تنظيف التسجيلات',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (widget.songs.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Icon(Icons.library_music_outlined,
                      size: 46, color: cs.onSurfaceVariant),
                  const SizedBox(height: 10),
                  const Text('مفيش أغاني مضافة لسه'),
                  const SizedBox(height: 6),
                  const Text(
                    'اضغط إضافة لاختيار أغنية MP3 من جهازك وتكتب أو تلصق كلماتها.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: _picking ? null : _pickSong,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('إضافة أول أغنية'),
                  ),
                ],
              ),
            )
          else
            ...widget.songs.map((song) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: IconButton(
                    icon: Icon(
                      _currentTitle == song.title && _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: cs.primary,
                    ),
                    onPressed: () {
                      if (_currentTitle == song.title && _isPlaying) {
                        NativeBridge.togglePlayPause();
                      } else {
                        _play(song);
                      }
                    },
                  ),
                  title: Text(song.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    song.lyrics.trim().isEmpty
                        ? 'بدون كلمات — اضغط القلم لإضافتها'
                        : 'تحتوي على كلمات (${song.lyrics.linesCount} سطر)',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'تعديل الكلمات',
                        icon: const Icon(Icons.edit_note_rounded),
                        onPressed: () => _editLyrics(song),
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => _deleteSong(song),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ArcProgressPainter extends CustomPainter {
  final double progress;
  _ArcProgressPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height * 2);
    const startAngle = pi * 1.12;
    const sweepTotal = pi * 0.76;

    final trackPaint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);

    final activeSweep = sweepTotal * progress.clamp(0.0, 1.0);
    final activePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFF4DA6), Color(0xFFFFFFFF)],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    if (activeSweep > 0.001) {
      canvas.drawArc(rect, startAngle, activeSweep, false, activePaint);
    }

    final angle = startAngle + activeSweep;
    final rx = rect.width / 2;
    final ry = rect.height / 2;
    final cx = rect.center.dx + rx * cos(angle);
    final cy = rect.center.dy + ry * sin(angle);
    canvas.drawCircle(
      Offset(cx, cy),
      8,
      Paint()..color = const Color(0xFFFF4DA6).withValues(alpha: 0.45),
    );
    canvas.drawCircle(Offset(cx, cy), 5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ArcProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _CircleProgressPainter extends CustomPainter {
  final double progress;
  _CircleProgressPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white12
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    final sweep = 2 * pi * progress.clamp(0.0, 1.0);
    if (sweep > 0.001) {
      canvas.drawArc(
        rect,
        -pi / 2,
        sweep,
        false,
        Paint()
          ..shader = const SweepGradient(
            colors: [Color(0xFFFF4081), Color(0xFF7C4DFF), Color(0xFF00E5FF)],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircleProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _WaveformPainter extends CustomPainter {
  final double phase;
  final bool active;
  _WaveformPainter({required this.phase, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    const barCount = 34;
    final barW = (size.width / (barCount * 1.65)).clamp(2.5, 5.0);
    final gap = (size.width - barCount * barW) / (barCount - 1);
    final midY = size.height / 2;

    for (int i = 0; i < barCount; i++) {
      final norm = i / (barCount - 1);
      final env = sin(norm * pi);
      final amp = active
          ? (0.28 + 0.72 * ((sin(phase + i * 0.55) + 1) / 2)) * env
          : (0.14 + 0.25 * ((sin(i * 0.85) + 1) / 2)) * env;
      final h = (amp * size.height).clamp(4.0, size.height);
      final x = i * (barW + gap);
      final color = Color.lerp(
        const Color(0xFF7C4DFF),
        const Color(0xFF00E5FF),
        norm,
      )!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x + barW / 2, midY), width: barW, height: h),
          const Radius.circular(4),
        ),
        Paint()..color = color.withValues(alpha: active ? 0.92 : 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.active != active;
}

extension on String {
  int get linesCount =>
      split('\n').where((e) => e.trim().isNotEmpty).length;
}
