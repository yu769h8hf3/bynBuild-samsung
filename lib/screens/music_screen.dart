import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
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
  bool _showFullPlayer = false;
  bool _showSearch = false;
  String _searchQuery = '';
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
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final sliderMax = _durationMs > 0 ? _durationMs.toDouble() : 1.0;
    final sliderVal = _positionMs.toDouble().clamp(0.0, sliderMax);
    final progress = sliderMax > 0 ? (sliderVal / sliderMax).clamp(0.0, 1.0) : 0.0;
    final repeatIcon = _repeatMode == 'one'
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    final repeatActive = _repeatMode != 'off';
    final offsetSec = (_lyricOffsetMs / 1000.0);

    // FULL-SCREEN NOW PLAYING VIEW (نمط 1 | نمط 2)
    if (_showFullPlayer) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            onPressed: () => setState(() => _showFullPlayer = false),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _stylePillBtn(0, s.style1),
              const SizedBox(width: 8),
              _stylePillBtn(1, s.style2),
            ],
          ),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'مخارج الصوت',
              onPressed: () => NativeBridge.openAudioOutput(),
              icon: const Icon(Icons.speaker_group_rounded, size: 20),
            ),
          ],
        ),
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            final vx = details.primaryVelocity ?? 0;
            if (vx < -280) {
              _skipTrack(1);
            } else if (vx > 280) {
              _skipTrack(-1);
            }
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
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
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: NeonPalette.glassCard(radius: 20, glow: true),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Text(
                          'مزامنة الكلمات:',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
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
                            '${offsetSec >= 0 ? '+' : ''}${offsetSec.toStringAsFixed(1)}s',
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
                            style: FilledButton.styleFrom(
                              backgroundColor: NeonPalette.neonPurple,
                              foregroundColor: Colors.white,
                            ),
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
            ],
          ),
        ),
      );
    }

    // MUSIC HOME VIEW matching 1000107467.jpg
    final filteredSongs = _searchQuery.trim().isEmpty
        ? widget.songs
        : widget.songs
            .where((x) => x.title.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    final heroSong = widget.songs.isNotEmpty
        ? widget.songs.firstWhere(
            (x) => x.title == _currentTitle,
            orElse: () => widget.songs.first,
          )
        : null;

    final quickPicks = widget.songs.take(8).toList();
    final discoverSongs = widget.songs.skip(1).take(2).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                heroSong != null ? 166 : 100,
              ),
              children: [
                // Header: My Library + Search + Add + Clean
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.musicLibraryTitle,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    _roundHeaderBtn(
                      icon: _showSearch ? Icons.close_rounded : Icons.search_rounded,
                      onTap: () => setState(() {
                        _showSearch = !_showSearch;
                        if (!_showSearch) _searchQuery = '';
                      }),
                    ),
                    const SizedBox(width: 8),
                    _roundHeaderBtn(
                      icon: Icons.add_rounded,
                      onTap: _picking ? null : _pickSong,
                    ),
                    const SizedBox(width: 8),
                    _roundHeaderBtn(
                      icon: Icons.folder_copy_rounded,
                      onTap: _scanning ? null : _scanAllSongs,
                      glow: true,
                    ),
                  ],
                ),
                if (_showSearch) ...[
                  const SizedBox(height: 12),
                  TextField(
                    autofocus: true,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'ابحث في أغانيك...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: NeonPalette.cardFill,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(
                          color: NeonPalette.neonPurple.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // Hero Highlight Card (exact style of 1000107467.jpg)
                GestureDetector(
                  onTap: () {
                    if (heroSong != null && !_isPlaying) {
                      _play(heroSong);
                    }
                    setState(() => _showFullPlayer = true);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(1.4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: NeonPalette.neonBorderGradient,
                      boxShadow: [
                        BoxShadow(
                          color: NeonPalette.neonPurple.withValues(alpha: 0.28),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22.6),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xE81C1830), Color(0xE8141024)],
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF4ADEDE),
                                  Color(0xFFA855F7),
                                  Color(0xFFEC4899),
                                ],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(17),
                              child: _albumArtPath != null &&
                                      File(_albumArtPath!).existsSync()
                                  ? Image.file(
                                      File(_albumArtPath!),
                                      fit: BoxFit.cover,
                                    )
                                  : const Icon(
                                      Icons.graphic_eq_rounded,
                                      size: 42,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.nowPlayingHighlight,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: NeonPalette.neonCyan.withValues(alpha: 0.9),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  heroSong?.title ?? 'أضف أول أغنية من جهازك',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _currentLyric.isNotEmpty
                                      ? _currentLyric
                                      : '${widget.songs.length} أغنية • Style Home',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: NeonPalette.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 7),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    gradient: const LinearGradient(
                                      colors: [
                                        NeonPalette.neonPurple,
                                        NeonPalette.neonPink,
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: NeonPalette.neonPink
                                            .withValues(alpha: 0.38),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _isPlaying
                                            ? Icons.graphic_eq_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        s.playNow,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Quick Picks Circular Strip
                if (quickPicks.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.quickPicks,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        s.seeAll,
                        style: const TextStyle(
                          fontSize: 12,
                          color: NeonPalette.neonPurple,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 86,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: quickPicks.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) {
                        final song = quickPicks[i];
                        final active = _currentTitle == song.title;
                        final ringColors = [
                          [const Color(0xFF22D3EE), const Color(0xFFA855F7)],
                          [const Color(0xFFEC4899), const Color(0xFF8B5CF6)],
                          [const Color(0xFF38BDF8), const Color(0xFFEC4899)],
                          [const Color(0xFFA855F7), const Color(0xFF22D3EE)],
                        ][i % 4];
                        return GestureDetector(
                          onTap: () {
                            _play(song);
                            setState(() => _showFullPlayer = true);
                          },
                          child: SizedBox(
                            width: 62,
                            child: Column(
                              children: [
                                Container(
                                  width: 58,
                                  height: 58,
                                  padding: const EdgeInsets.all(2.2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(colors: ringColors),
                                    boxShadow: active
                                        ? [
                                            BoxShadow(
                                              color: ringColors.first
                                                  .withValues(alpha: 0.55),
                                              blurRadius: 12,
                                            )
                                          ]
                                        : null,
                                  ),
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFF19152B),
                                    ),
                                    child: Icon(
                                      active && _isPlaying
                                          ? Icons.graphic_eq_rounded
                                          : Icons.music_note_rounded,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                // Discover More 2-column neon cards
                if (discoverSongs.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    s.discoverMore,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: discoverSongs.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final song = entry.value;
                      return Expanded(
                        child: Container(
                          margin: EdgeInsets.only(
                            left: idx == 0 ? 0 : 5,
                            right: idx == 0 ? 5 : 0,
                          ),
                          child: GestureDetector(
                            onTap: () {
                              _play(song);
                              setState(() => _showFullPlayer = true);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: NeonPalette.glassCard(
                                radius: 18,
                                borderColor: idx == 0
                                    ? NeonPalette.neonPurple.withValues(alpha: 0.45)
                                    : NeonPalette.neonCyan.withValues(alpha: 0.45),
                                glow: true,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      gradient: LinearGradient(
                                        colors: idx == 0
                                            ? [NeonPalette.neonPurple, NeonPalette.neonPink]
                                            : [NeonPalette.neonCyan, NeonPalette.neonPurple],
                                      ),
                                    ),
                                    child: const Icon(Icons.music_note_rounded,
                                        color: Colors.white, size: 20),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      song.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.play_circle_fill_rounded,
                                      color: Colors.white70, size: 22),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],

                // Recently Played Header + Clean Recordings pill
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.recentlyPlayed,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (widget.songs.isNotEmpty)
                      TextButton.icon(
                        onPressed: _cleanRecordings,
                        icon: const Icon(Icons.cleaning_services_rounded, size: 15),
                        label: const Text('تنظيف', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                if (filteredSongs.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: NeonPalette.glassCard(radius: 22),
                    child: Column(
                      children: [
                        Icon(Icons.library_music_outlined,
                            size: 46, color: cs.onSurfaceVariant),
                        const SizedBox(height: 10),
                        const Text('مفيش أغاني مضافة لسه'),
                        const SizedBox(height: 12),
                        FilledButton.tonalIcon(
                          onPressed: _scanning ? null : _scanAllSongs,
                          icon: const Icon(Icons.folder_copy_rounded),
                          label: const Text('إضافة أغاني الجهاز'),
                        ),
                      ],
                    ),
                  )
                else
                  ...filteredSongs.map((song) {
                    final active = _currentTitle == song.title;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: NeonPalette.glassCard(
                        radius: 18,
                        borderColor: active
                            ? NeonPalette.neonPink.withValues(alpha: 0.65)
                            : Colors.white.withValues(alpha: 0.12),
                      ),
                      child: ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                        onTap: () {
                          _play(song);
                          setState(() => _showFullPlayer = true);
                        },
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: LinearGradient(
                              colors: active
                                  ? [NeonPalette.neonPink, NeonPalette.neonPurple]
                                  : [const Color(0xFF282042), const Color(0xFF1A162D)],
                            ),
                          ),
                          child: Icon(
                            active && _isPlaying
                                ? Icons.graphic_eq_rounded
                                : Icons.music_note_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: Text(
                          song.lyrics.trim().isEmpty
                              ? 'بدون كلمات'
                              : 'كلمات متزامنة (${song.lyrics.linesCount})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: NeonPalette.textMuted,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'تعديل الكلمات',
                              icon: const Icon(Icons.edit_note_rounded, size: 20),
                              onPressed: () => _editLyrics(song),
                            ),
                            GestureDetector(
                              onTap: () {
                                if (active && _isPlaying) {
                                  NativeBridge.togglePlayPause();
                                } else {
                                  _play(song);
                                }
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      NeonPalette.neonPurple,
                                      NeonPalette.neonPink,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: NeonPalette.neonPurple
                                          .withValues(alpha: 0.4),
                                      blurRadius: 10,
                                    )
                                  ],
                                ),
                                child: Icon(
                                  active && _isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),

            // Floating Mini Player above the icon-only bottom capsule bar
            if (heroSong != null)
              Positioned(
                left: 14,
                right: 14,
                bottom: 84,
                child: GestureDetector(
                  onTap: () => setState(() => _showFullPlayer = true),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: const Color(0xEB1A162D),
                      border: Border.all(
                        color: NeonPalette.neonPurple.withValues(alpha: 0.48),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: NeonPalette.neonPurple.withValues(alpha: 0.25),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 6, 6),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(11),
                                  gradient: const LinearGradient(
                                    colors: [
                                      NeonPalette.neonCyan,
                                      NeonPalette.neonPurple,
                                      NeonPalette.neonPink,
                                    ],
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: _albumArtPath != null &&
                                          File(_albumArtPath!).existsSync()
                                      ? Image.file(
                                          File(_albumArtPath!),
                                          fit: BoxFit.cover,
                                        )
                                      : const Icon(Icons.music_note_rounded,
                                          color: Colors.white, size: 20),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _currentTitle.isNotEmpty
                                          ? _currentTitle
                                          : heroSong.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      _currentLyric.isNotEmpty
                                          ? _currentLyric
                                          : 'اضغط لفتح المشغّل الكامل',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: NeonPalette.textMuted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  if (_currentTitle.isEmpty) {
                                    _play(heroSong);
                                  } else {
                                    NativeBridge.togglePlayPause();
                                  }
                                },
                                icon: Icon(
                                  _isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              IconButton(
                                onPressed: () => _skipTrack(1),
                                icon: const Icon(Icons.skip_next_rounded,
                                    color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(20)),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            backgroundColor: Colors.white.withValues(alpha: 0.14),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              NeonPalette.neonPink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _roundHeaderBtn({
    required IconData icon,
    required VoidCallback? onTap,
    bool glow = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: glow
              ? const LinearGradient(
                  colors: [NeonPalette.neonPurple, NeonPalette.neonCyan],
                )
              : null,
          color: glow ? null : Colors.white.withValues(alpha: 0.10),
          border: Border.all(
            color: glow
                ? Colors.white.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.18),
          ),
        ),
        child: Icon(icon, color: Colors.white, size: 19),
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
