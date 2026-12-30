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
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF00F0FF), Color(0xFF9D4EDD), Color(0xFFFF2E93)],
            ),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            decoration: const BoxDecoration(
              color: Color(0xF50E1122),
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.queue_music_rounded, color: Color(0xFF9D4EDD), size: 22),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'تعديل اسم وكلمات الأغنية',
                          style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.pop(ctx, false),
                        icon: const Icon(Icons.close_rounded, color: Colors.white70),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text('اسم الأغنية', style: TextStyle(color: Color(0xFF67E8F9), fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: titleCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF15182B),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: const Color(0xFF00F0FF).withValues(alpha: 0.45)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('كلمات الأغنية (عادية أو بتوقيت [00:15.00] LRC)', style: TextStyle(color: Color(0xFFA5B4FC), fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: lyricsCtrl,
                    maxLines: 7,
                    style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.45),
                    decoration: InputDecoration(
                      hintText: '[00:15.00] اكتب أو الصق كلمات الأغنية...',
                      hintStyle: const TextStyle(color: Colors.white30),
                      filled: true,
                      fillColor: const Color(0xFF15182B),
                      contentPadding: const EdgeInsets.all(14),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFF9D4EDD), width: 1.4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final extracted = await NativeBridge.extractEmbeddedLyrics(song.path);
                            if (extracted.trim().isNotEmpty) {
                              lyricsCtrl.text = extracted;
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(content: Text('تم استخراج الكلمات المدمجة من الأغنية ✨')),
                                );
                              }
                            } else {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(content: Text('الأغنية دي مفيهاش كلمات مدمجة جوه الملف')),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.auto_fix_high_rounded, color: Color(0xFF00F0FF), size: 17),
                          label: const Text('استخراج المدمجة', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Color(0xFF00F0FF), fontSize: 12, fontWeight: FontWeight.w700)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF00F0FF), width: 1.2),
                            backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.08),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final raw = lyricsCtrl.text.trim();
                            if (raw.isEmpty) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(content: Text('أضف أو استخرج كلمات الأغنية الأول')),
                                );
                              }
                              return;
                            }
                            const langs = ['en', 'fr', 'es', 'ja', 'ko', 'ru', 'tr', 'de', 'it', 'id', 'zh'];
                            final pickedLang = await showDialog<String>(
                              context: ctx,
                              builder: (dCtx) => SimpleDialog(
                                backgroundColor: const Color(0xFF14172B),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  side: BorderSide(color: const Color(0xFF9D4EDD).withValues(alpha: 0.5)),
                                ),
                                title: const Text('اختر لغة الأغنية الأصلية', style: TextStyle(color: Colors.white, fontSize: 15)),
                                children: langs
                                    .map((code) => SimpleDialogOption(
                                          onPressed: () => Navigator.pop(dCtx, code),
                                          child: Text(code.toUpperCase(), style: const TextStyle(color: Colors.white70)),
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
                                    const SnackBar(content: Text('تمت ترجمة الكلمات للعربي مع الحفاظ على التوقيت ✨')),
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
                          icon: const Icon(Icons.translate_rounded, color: Color(0xFFC084FC), size: 17),
                          label: const Text('ترجمة أوفلاين', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Color(0xFFC084FC), fontSize: 12, fontWeight: FontWeight.w700)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFF9D4EDD), width: 1.2),
                            backgroundColor: const Color(0xFF9D4EDD).withValues(alpha: 0.10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx, true),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00F0FF), Color(0xFF9D4EDD), Color(0xFFFF2E93)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF9D4EDD).withValues(alpha: 0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Text(
                        'حفظ الكلمات',
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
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
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stylePill('Style 1', 0),
          _stylePill('Style 2', 1),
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
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: selected
              ? LinearGradient(
                  colors: idx == 0
                      ? [
                          const Color(0xFF9333EA).withValues(alpha: 0.85),
                          const Color(0xFFD946EF).withValues(alpha: 0.75),
                        ]
                      : [
                          const Color(0xFF06B6D4).withValues(alpha: 0.85),
                          const Color(0xFF6366F1).withValues(alpha: 0.80),
                        ],
                )
              : null,
          border: selected
              ? Border.all(
                  color: idx == 0
                      ? const Color(0xFFF0ABFC).withValues(alpha: 0.82)
                      : const Color(0xFF67E8F9).withValues(alpha: 0.85),
                  width: 1.0,
                )
              : null,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: (idx == 0 ? const Color(0xFFA855F7) : const Color(0xFF22D3EE))
                        .withValues(alpha: 0.45),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.58),
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }

  void _openPlayerMenuSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sCtx, setSheet) {
          final offsetSec = _lyricOffsetMs / 1000.0;
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xF51A1432), Color(0xF50B0A18)],
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(color: const Color(0x66A855F7), width: 1.2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Text(
                      'مزامنة الكلمات:',
                      style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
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
                          setSheet(() {});
                          NativeBridge.setLyricOffset(ms);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        '${offsetSec >= 0 ? '+' : ''}${offsetSec.toStringAsFixed(1)}s',
                        textAlign: TextAlign.end,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: NeonPalette.neonPurple,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          _toggleFloating();
                          setSheet(() {});
                        },
                        icon: Icon(_floatingEnabled ? Icons.subtitles_off_rounded : Icons.subtitles_rounded),
                        label: Text(_floatingEnabled ? 'إخفاء الكلمات' : 'إظهار الكلمات بره'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('شفاف', style: TextStyle(fontSize: 12)),
                      selected: _floatingTransparent,
                      onSelected: (v) {
                        setState(() => _floatingTransparent = v);
                        setSheet(() {});
                        NativeBridge.setFloatingTransparent(v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => NativeBridge.openAudioOutput(),
                    icon: const Icon(Icons.speaker_group_rounded, size: 19),
                    label: const Text('مخارج الصوت'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _nextLyricLine() {
    if (_currentPath.isEmpty && _currentTitle.isEmpty) return '';
    SongItem? song;
    for (final item in widget.songs) {
      if (_currentPath.isNotEmpty && item.path == _currentPath) {
        song = item;
        break;
      }
      if (_currentTitle.isNotEmpty && item.title == _currentTitle) {
        song = item;
      }
    }
    if (song == null || song.lyrics.trim().isEmpty) return '';

    final rawLines = song.lyrics
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (rawLines.isEmpty) return '';

    final lrcRegex = RegExp(r'^\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\](.*)$');
    final timed = <MapEntry<int, String>>[];
    for (final line in rawLines) {
      final m = lrcRegex.firstMatch(line);
      if (m != null) {
        final min = int.tryParse(m.group(1) ?? '0') ?? 0;
        final sec = int.tryParse(m.group(2) ?? '0') ?? 0;
        final fracRaw = m.group(3) ?? '0';
        final fracMs = fracRaw.length == 3
            ? (int.tryParse(fracRaw) ?? 0)
            : fracRaw.length == 2
                ? (int.tryParse(fracRaw) ?? 0) * 10
                : (int.tryParse(fracRaw) ?? 0) * 100;
        final text = (m.group(4) ?? '').trim();
        if (text.isNotEmpty) {
          timed.add(MapEntry(min * 60000 + sec * 1000 + fracMs, text));
        }
      }
    }

    if (timed.isNotEmpty) {
      final pos = _positionMs + _lyricOffsetMs;
      int idx = -1;
      for (int i = 0; i < timed.length; i++) {
        if (timed[i].key <= pos) {
          idx = i;
        } else {
          break;
        }
      }
      final nextIdx = idx + 1;
      if (nextIdx >= 0 && nextIdx < timed.length) {
        return timed[nextIdx].value;
      }
      return '';
    }

    final cur = _currentLyric.trim();
    if (cur.isEmpty) return rawLines.length > 1 ? rawLines[1] : '';
    final idx = rawLines.indexWhere((e) => e == cur);
    if (idx >= 0 && idx + 1 < rawLines.length) {
      return rawLines[idx + 1];
    }
    return '';
  }

  /// نمط 1: القوس النيون البنفسجي (Full-bleed مطابق لـ 1000107518.jpg)
  Widget _buildPlayerStyle1(
    double progress,
    double sliderMax,
    double sliderVal,
    IconData repeatIcon,
    bool repeatActive,
  ) {
    final displayTitle = _currentTitle.isEmpty ? 'NEON HORIZONS' : _currentTitle;
    final displayLyric = _currentLyric.isEmpty
        ? 'اضغط تشغيل للاستماع ومزامنة الكلمات...'
        : _currentLyric;

    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Deep obsidian-violet base
          const ColoredBox(color: Color(0xFF0C0818)),

          // Top full-bleed album art or atmospheric cyber backdrop
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: 240,
            child: _coverArtPath != null
                ? Image.file(
                    File(_coverArtPath!),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const _CyberArtFallback(),
                  )
                : const _CyberArtFallback(),
          ),

          // Smooth dark atmospheric fade from artwork to bottom dome
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: 180,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF0B0818).withValues(alpha: 0.42),
                    Colors.transparent,
                    const Color(0xFF0C0818).withValues(alpha: 0.85),
                    const Color(0xFF0C0818),
                  ],
                  stops: const [0.0, 0.28, 0.72, 1.0],
                ),
              ),
            ),
          ),

          // Main vertical layout: Top bar -> Artwork space -> Title & Lyric -> Full-width Arc Dome
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Top Header Bar (Single switcher — zero duplicates!)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      _topCircleIconBtn(
                        icon: Icons.chevron_left_rounded,
                        iconSize: 26,
                        onTap: () => setState(() => _showFullPlayer = false),
                      ),
                      const Spacer(),
                      _buildStyleSwitcher(),
                      const Spacer(),
                      _topCircleIconBtn(
                        icon: Icons.menu_rounded,
                        iconSize: 22,
                        onTap: _openPlayerMenuSheet,
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Song title, subtitle & synced lyrics
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      Text(
                        displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.7,
                          shadows: [
                            Shadow(color: Colors.black87, blurRadius: 14),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _currentPath.isEmpty ? 'STYLE HOME' : 'STYLE HOME AUDIO',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFA78BFA),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        displayLyric,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFF9A8D4),
                          fontSize: 14.5,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w600,
                          shadows: [
                            Shadow(color: Color(0xAAEC4899), blurRadius: 12),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _nextLyricLine(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.48),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // Full-Width Glowing Semicircular Arc Dome Console
                SizedBox(
                  height: 318,
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer purple dome silhouette + glowing rim
                      Positioned(
                        top: 0,
                        left: -46,
                        right: -46,
                        bottom: -36,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(290),
                            ),
                            gradient: RadialGradient(
                              center: const Alignment(0, -0.55),
                              radius: 1.05,
                              colors: [
                                const Color(0xFF7E22CE).withValues(alpha: 0.72),
                                const Color(0xFF3B206D).withValues(alpha: 0.92),
                                const Color(0xFF1D1338),
                              ],
                              stops: const [0.0, 0.55, 1.0],
                            ),
                            border: Border(
                              top: BorderSide(
                                color: const Color(0xFFC084FC).withValues(alpha: 0.85),
                                width: 2.0,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFA855F7).withValues(alpha: 0.38),
                                blurRadius: 34,
                                spreadRadius: 2,
                                offset: const Offset(0, -6),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Interactive Curved Arc Progress Bar
                      Positioned(
                        top: 18,
                        left: 24,
                        right: 24,
                        height: 118,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanUpdate: _durationMs <= 0
                              ? null
                              : (d) {
                                  final box = context.findRenderObject() as RenderBox?;
                                  final w = (box?.size.width ?? 360) - 48;
                                  final p = (d.localPosition.dx / w).clamp(0.0, 1.0);
                                  NativeBridge.seekMusic((p * _durationMs).round());
                                },
                          onTapDown: _durationMs <= 0
                              ? null
                              : (d) {
                                  final box = context.findRenderObject() as RenderBox?;
                                  final w = (box?.size.width ?? 360) - 48;
                                  final p = (d.localPosition.dx / w).clamp(0.0, 1.0);
                                  NativeBridge.seekMusic((p * _durationMs).round());
                                },
                          child: CustomPaint(
                            painter: _ArcProgressPainter(progress: progress),
                          ),
                        ),
                      ),

                      // Rotated timestamps along left & right arc ends
                      Positioned(
                        top: 88,
                        left: 28,
                        child: Transform.rotate(
                          angle: -0.68,
                          child: Text(
                            _fmt(_positionMs),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 88,
                        right: 28,
                        child: Transform.rotate(
                          angle: 0.68,
                          child: Text(
                            _fmt(_durationMs),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                      // Heart favorite button centered below arc peak
                      Positioned(
                        top: 68,
                        child: _domeGlassCircle(
                          size: 48,
                          onTap: () => setState(() => _liked = !_liked),
                          child: Icon(
                            _liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: _liked ? const Color(0xFFFB7185) : Colors.white.withValues(alpha: 0.88),
                            size: 23,
                            shadows: _liked
                                ? [
                                    const Shadow(color: Color(0xAAFB7185), blurRadius: 12),
                                  ]
                                : null,
                          ),
                        ),
                      ),

                      // Shuffle (left) & Repeat (right)
                      Positioned(
                        top: 102,
                        left: 62,
                        child: _domeGlassCircle(
                          size: 46,
                          active: _shuffle,
                          onTap: () => setState(() => _shuffle = !_shuffle),
                          child: const Icon(Icons.shuffle_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                      Positioned(
                        top: 102,
                        right: 62,
                        child: _domeGlassCircle(
                          size: 46,
                          active: repeatActive,
                          onTap: _cycleRepeat,
                          child: Icon(repeatIcon, color: Colors.white, size: 20),
                        ),
                      ),

                      // Bottom Transport: Prev wing pill + Glowing Vortex Play/Pause + Next wing pill
                      Positioned(
                        bottom: 42,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Prev curved wing button
                            GestureDetector(
                              onTap: widget.songs.isEmpty ? null : _playPrev,
                              child: Container(
                                width: 66,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(28),
                                    right: Radius.circular(14),
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    width: 1.0,
                                  ),
                                ),
                                child: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 30),
                              ),
                            ),
                            const SizedBox(width: 14),
                            // Glowing Neon Vortex Ring + White Center Play/Pause
                            GestureDetector(
                              onTap: _currentTitle.isEmpty
                                  ? (widget.songs.isEmpty ? null : () => _play(widget.songs.first))
                                  : () => NativeBridge.togglePlayPause(),
                              child: Container(
                                width: 96,
                                height: 96,
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const SweepGradient(
                                    colors: [
                                      Color(0xFFEC4899),
                                      Color(0xFFA855F7),
                                      Color(0xFF22D3EE),
                                      Color(0xFF6366F1),
                                      Color(0xFFEC4899),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFEC4899).withValues(alpha: 0.50),
                                      blurRadius: 22,
                                      spreadRadius: 1,
                                    ),
                                    BoxShadow(
                                      color: const Color(0xFF22D3EE).withValues(alpha: 0.42),
                                      blurRadius: 24,
                                      offset: const Offset(6, 6),
                                    ),
                                  ],
                                ),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF5F3FF),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: const Color(0xFF4C1D95),
                                    size: 40,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            // Next curved wing button
                            GestureDetector(
                              onTap: widget.songs.isEmpty ? null : _playNext,
                              child: Container(
                                width: 66,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(14),
                                    right: Radius.circular(28),
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    width: 1.0,
                                  ),
                                ),
                                child: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 30),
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
        ],
      ),
    );
  }

  Widget _topCircleIconBtn({
    required IconData icon,
    required double iconSize,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1.0),
        ),
        child: Icon(icon, color: Colors.white, size: iconSize),
      ),
    );
  }

  Widget _domeGlassCircle({
    required double size,
    required Widget child,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active
              ? const Color(0xFFEC4899).withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.13),
          border: Border.all(
            color: active
                ? const Color(0xFFF472B6).withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.22),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 8,
            ),
          ],
        ),
        child: Center(child: child),
      ),
    );
  }

  /// نمط 2: الدائرة المضيئة والموجة الصوتية (Full-bleed مطابق لـ 1000107519.jpg)
  Widget _buildPlayerStyle2(
    double progress,
    double sliderMax,
    double sliderVal,
    IconData repeatIcon,
    bool repeatActive,
  ) {
    final displayTitle = _currentTitle.isEmpty ? 'NEON HORIZONS' : _currentTitle;
    final displayLyric = _currentLyric.isEmpty
        ? 'اضغط تشغيل للاستماع ومزامنة الكلمات...'
        : _currentLyric;
    final nextLyric = _nextLyricLine();

    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Deep obsidian-violet backdrop with soft ambient glows matching screenshot
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF150E2A),
                  Color(0xFF0C0A18),
                  Color(0xFF090E20),
                ],
              ),
            ),
          ),
          Positioned(
            top: 40,
            left: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF9333EA).withValues(alpha: 0.24),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 40,
            right: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF06B6D4).withValues(alpha: 0.20),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Single Top Header Bar (zero duplicate switcher!)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      _topCircleIconBtn(
                        icon: Icons.chevron_left_rounded,
                        iconSize: 26,
                        onTap: () => setState(() => _showFullPlayer = false),
                      ),
                      const Spacer(),
                      _buildStyleSwitcher(),
                      const Spacer(),
                      _topCircleIconBtn(
                        icon: Icons.more_horiz_rounded,
                        iconSize: 22,
                        onTap: _openPlayerMenuSheet,
                      ),
                    ],
                  ),
                ),

                const Spacer(flex: 2),

                // Center Large Circular Album Art + Glowing Neon Progress Ring
                GestureDetector(
                  onPanUpdate: _durationMs <= 0
                      ? null
                      : (d) {
                          const c = Offset(128, 128);
                          final dx = d.localPosition.dx - c.dx;
                          final dy = d.localPosition.dy - c.dy;
                          var angle = atan2(dy, dx) + pi / 2;
                          if (angle < 0) angle += 2 * pi;
                          final p = (angle / (2 * pi)).clamp(0.0, 1.0);
                          NativeBridge.seekMusic((p * _durationMs).round());
                        },
                  child: SizedBox(
                    width: 256,
                    height: 256,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer soft frosted glass ring halo
                        Container(
                          width: 252,
                          height: 252,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.06),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF9333EA).withValues(alpha: 0.28),
                                blurRadius: 34,
                                spreadRadius: 2,
                              ),
                              BoxShadow(
                                color: const Color(0xFF22D3EE).withValues(alpha: 0.18),
                                blurRadius: 28,
                                offset: const Offset(0, -4),
                              ),
                            ],
                          ),
                        ),
                        // Glowing cyan -> purple -> pink progress arc
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _CircleProgressPainter(progress: progress),
                          ),
                        ),
                        // Inner circular album art
                        Container(
                          width: 192,
                          height: 192,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                              width: 1.5,
                            ),
                          ),
                          child: ClipOval(
                            child: _coverArtPath != null
                                ? Image.file(
                                    File(_coverArtPath!),
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                    errorBuilder: (_, __, ___) =>
                                        const _CyberArtFallback(),
                                  )
                                : const _CyberArtFallback(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const Spacer(flex: 2),

                // Full-width Smooth Neon Cyan/Blue/Purple Audio Waveform (bars + sine ribbons)
                SizedBox(
                  height: 82,
                  width: double.infinity,
                  child: AnimatedBuilder(
                    animation: _waveCtrl,
                    builder: (_, __) => CustomPaint(
                      painter: _WaveformPainter(
                        phase: _waveCtrl.value * 2 * pi,
                        isPlaying: _isPlaying,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Frosted Glass Info Card with timestamps, title, subtitle & synced lyrics
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.12),
                          Colors.white.withValues(alpha: 0.06),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _fmt(_positionMs),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              _fmt(_durationMs),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _currentPath.isEmpty ? 'STYLE HOME' : 'STYLE HOME AUDIO',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.52),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          displayLyric,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (nextLyric.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            nextLyric,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.42),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const Spacer(flex: 2),

                // Floating Frosted Glass Transport Dock with central glowing Play/Pause
                Padding(
                  padding: const EdgeInsets.fromLTRB(26, 0, 26, 40),
                  child: SizedBox(
                    height: 82,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          height: 62,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.14),
                                Colors.white.withValues(alpha: 0.08),
                              ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
                              width: 1.1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.30),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                tooltip: 'Shuffle',
                                onPressed: () => setState(() => _shuffle = !_shuffle),
                                icon: Icon(
                                  Icons.shuffle_rounded,
                                  color: _shuffle ? const Color(0xFF22D3EE) : Colors.white.withValues(alpha: 0.85),
                                  size: 22,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Previous',
                                onPressed: widget.songs.isEmpty ? null : _playPrev,
                                icon: const Icon(
                                  Icons.skip_previous_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                              const SizedBox(width: 66),
                              IconButton(
                                tooltip: 'Next',
                                onPressed: widget.songs.isEmpty ? null : _playNext,
                                icon: const Icon(
                                  Icons.skip_next_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Repeat',
                                onPressed: _cycleRepeat,
                                icon: Icon(
                                  repeatIcon,
                                  color: repeatActive ? const Color(0xFF22D3EE) : Colors.white.withValues(alpha: 0.85),
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Center glowing rounded-squircle white Play/Pause button
                        GestureDetector(
                          onTap: _currentTitle.isEmpty
                              ? (widget.songs.isEmpty ? null : () => _play(widget.songs.first))
                              : () => NativeBridge.togglePlayPause(),
                          child: Container(
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.white.withValues(alpha: 0.50),
                                  blurRadius: 20,
                                  spreadRadius: 1,
                                ),
                                BoxShadow(
                                  color: const Color(0xFFA855F7).withValues(alpha: 0.35),
                                  blurRadius: 26,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Icon(
                              _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: const Color(0xFF2E1065),
                              size: 36,
                            ),
                          ),
                        ),
                      ],
                    ),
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

    // FULL-SCREEN NOW PLAYING VIEW (Full-bleed, zero duplicate switcher!)
    if (_showFullPlayer) {
      return Scaffold(
        backgroundColor: const Color(0xFF0C0818),
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            final vx = details.primaryVelocity ?? 0;
            if (vx < -280) {
              _playNext();
            } else if (vx > 280) {
              _playPrev();
            }
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: _playerStyle == 0
                ? KeyedSubtree(
                    key: const ValueKey('style1'),
                    child: _buildPlayerStyle1(
                      progress, sliderMax, sliderVal, repeatIcon, repeatActive,
                    ),
                  )
                : KeyedSubtree(
                    key: const ValueKey('style2'),
                    child: _buildPlayerStyle2(
                      progress, sliderMax, sliderVal, repeatIcon, repeatActive,
                    ),
                  ),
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
                              child: _coverArtPath != null &&
                                      File(_coverArtPath!).existsSync()
                                  ? Image.file(
                                      File(_coverArtPath!),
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
                              : 'كلمات متزامنة (${song.lyrics.split('\n').where((l) => l.trim().isNotEmpty).length})', 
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
                                  child: _coverArtPath != null &&
                                          File(_coverArtPath!).existsSync()
                                      ? Image.file(
                                          File(_coverArtPath!),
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
                                onPressed: () => _playNext(),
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

class _CyberArtFallback extends StatelessWidget {
  const _CyberArtFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF141838),
            Color(0xFF2B1B54),
            Color(0xFF4C1D6E),
            Color(0xFF0C0818),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: 85,
            left: 34,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF22D3EE).withValues(alpha: 0.34),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 110,
            right: 26,
            child: Container(
              width: 165,
              height: 165,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFEC4899).withValues(alpha: 0.32),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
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
    final rect = Rect.fromLTWH(0, 0, size.width, size.height * 2.2);
    const startAngle = pi * 1.13;
    const sweepTotal = pi * 0.74;

    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);

    final activeSweep = sweepTotal * progress.clamp(0.0, 1.0);
    if (activeSweep > 0.001) {
      final glowPaint = Paint()
        ..color = const Color(0xFFEC4899).withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawArc(rect, startAngle, activeSweep, false, glowPaint);

      final activePaint = Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFEC4899), Color(0xFFF9A8D4), Color(0xFFFFFFFF)],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, activeSweep, false, activePaint);
    }

    final angle = startAngle + activeSweep;
    final rx = rect.width / 2;
    final ry = rect.height / 2;
    final cx = rect.center.dx + rx * cos(angle);
    final cy = rect.center.dy + ry * sin(angle);
    canvas.drawCircle(
      Offset(cx, cy),
      11,
      Paint()
        ..color = const Color(0xFFEC4899).withValues(alpha: 0.50)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(Offset(cx, cy), 6.5, Paint()..color = Colors.white);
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
    final radius = (size.width / 2) - 18;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );

    final p = progress.clamp(0.0, 1.0);
    final sweep = 2 * pi * p;
    if (sweep > 0.001) {
      final glowPaint = Paint()
        ..shader = const SweepGradient(
          startAngle: -pi / 2,
          endAngle: 3 * pi / 2,
          colors: [
            Color(0xFF22D3EE),
            Color(0xFF6366F1),
            Color(0xFFEC4899),
            Color(0xFF22D3EE),
          ],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
      canvas.drawArc(rect, -pi / 2, sweep, false, glowPaint);

      final arcPaint = Paint()
        ..shader = const SweepGradient(
          startAngle: -pi / 2,
          endAngle: 3 * pi / 2,
          colors: [
            Color(0xFF22D3EE),
            Color(0xFF818CF8),
            Color(0xFFE879F9),
            Color(0xFF22D3EE),
          ],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, -pi / 2, sweep, false, arcPaint);
    }

    final angle = -pi / 2 + sweep;
    final tx = center.dx + radius * cos(angle);
    final ty = center.dy + radius * sin(angle);
    canvas.drawCircle(
      Offset(tx, ty),
      11,
      Paint()
        ..color = const Color(0xFFE879F9).withValues(alpha: 0.65)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(Offset(tx, ty), 7, Paint()..color = const Color(0xFFD946EF));
    canvas.drawCircle(Offset(tx, ty), 4.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CircleProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _WaveformPainter extends CustomPainter {
  final double phase;
  final bool isPlaying;

  _WaveformPainter({required this.phase, required this.isPlaying});

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    const barCount = 58;
    final step = size.width / barCount;

    // Symmetrical glowing neon vertical equalizer bars
    for (int i = 0; i < barCount; i++) {
      final norm = (i / (barCount - 1)) * 2 - 1; // -1..1
      final envelope = (1.0 - norm * norm * 0.92).clamp(0.08, 1.0);
      final motion = isPlaying
          ? (0.45 + 0.55 * sin(i * 0.42 + phase).abs()) *
              (0.65 + 0.35 * cos(i * 0.23 - phase * 0.7).abs())
          : (0.28 + 0.35 * sin(i * 0.55).abs());
      final halfH = (size.height * 0.44 * envelope * motion).clamp(2.5, size.height * 0.46);
      final x = i * step + step * 0.5;
      final t = i / (barCount - 1);
      final color = Color.lerp(
        const Color(0xFF38BDF8),
        t < 0.5 ? const Color(0xFF22D3EE) : const Color(0xFF818CF8),
        (t - 0.5).abs() * 1.6,
      )!;
      final paint = Paint()
        ..color = color.withValues(alpha: 0.72 * envelope + 0.18)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, midY - halfH), Offset(x, midY + halfH), paint);
    }

    // Dual smooth glowing sine wave ribbons
    final ribbon1 = Path();
    final ribbon2 = Path();
    for (double x = 0; x <= size.width; x += 3) {
      final norm = (x / size.width) * 2 - 1;
      final env = (1.0 - norm * norm).clamp(0.05, 1.0);
      final amp = isPlaying ? size.height * 0.28 : size.height * 0.12;
      final y1 = midY + sin(x * 0.036 + phase) * amp * env;
      final y2 = midY + cos(x * 0.028 - phase * 0.85) * (amp * 0.8) * env;
      if (x == 0) {
        ribbon1.moveTo(x, y1);
        ribbon2.moveTo(x, y2);
      } else {
        ribbon1.lineTo(x, y1);
        ribbon2.lineTo(x, y2);
      }
    }

    canvas.drawPath(
      ribbon1,
      Paint()
        ..color = const Color(0xFF22D3EE).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.drawPath(
      ribbon2,
      Paint()
        ..color = const Color(0xFFA855F7).withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.isPlaying != isPlaying;
}
