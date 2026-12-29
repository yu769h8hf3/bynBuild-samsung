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

class _MusicScreenState extends State<MusicScreen> {
  final Random _rng = Random();
  Timer? _pollTimer;
  bool _isPlaying = false;
  bool _floatingEnabled = false;
  bool _floatingTransparent = true;
  bool _shuffle = false;
  String _repeatMode = 'off'; // off, one, all
  int _lyricOffsetMs = 0;
  int _lastCompletedSeq = 0;
  int _lastWidgetNavSeq = 0;
  int _positionMs = 0;
  int _durationMs = 0;
  String _currentTitle = '';
  String _currentLyric = '';
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _syncState();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      _syncState();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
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
    setState(() {
      _isPlaying = s['isPlaying'] as bool? ?? false;
      _floatingEnabled = s['floatingEnabled'] as bool? ?? false;
      _floatingTransparent = s['floatingTransparent'] as bool? ?? true;
      _lyricOffsetMs = (s['lyricOffsetMs'] as num?)?.toInt() ?? _lyricOffsetMs;
      _repeatMode = s['repeatMode'] as String? ?? _repeatMode;
      _positionMs = (s['positionMs'] as num?)?.toInt() ?? 0;
      _durationMs = (s['durationMs'] as num?)?.toInt() ?? 0;
      _currentTitle = s['title'] as String? ?? '';
      _currentLyric = s['currentLyric'] as String? ?? '';
    });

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

  bool _scanning = false;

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
                        const SnackBar(content: Text('أضف أو استخرج كلمات الأغنية الأول')),
                      );
                    }
                    return;
                  }
                  const langs = ['en', 'fr', 'es', 'ja', 'ko', 'ru', 'tr', 'de', 'it', 'id', 'zh'];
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
        title: titleCtrl.text.trim().isEmpty ? song.title : titleCtrl.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sliderMax = _durationMs > 0 ? _durationMs.toDouble() : 1.0;
    final sliderVal = _positionMs.toDouble().clamp(0.0, sliderMax);
    final repeatIcon = _repeatMode == 'one'
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    final repeatColor = _repeatMode == 'off' ? cs.onSurfaceVariant : cs.primary;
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
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF38204F), Color(0xFF171827), Color(0xFF10121B)],
              ),
              boxShadow: [BoxShadow(color: const Color(0xFFB34DAB).withValues(alpha: .16), blurRadius: 24, offset: const Offset(0, 10))],
              border: Border.all(color: Colors.white.withValues(alpha: .08)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: const LinearGradient(colors: [Color(0xFFFF77B7), Color(0xFF7546B8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 14, offset: const Offset(0, 7))],
                        ),
                        child: const Icon(Icons.album_rounded, color: Colors.white, size: 48),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _currentTitle.isEmpty
                                  ? 'اختر أغنية للتشغيل'
                                  : _currentTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            Text(
                              _currentLyric.isEmpty
                                  ? 'الكلمات تظهر هنا وعلى الخلفية الحيّة'
                                  : _currentLyric,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: const Color(0xFFFFA7D1),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(activeTrackColor: const Color(0xFFFF77B7), thumbColor: Colors.white, inactiveTrackColor: Colors.white24),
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
                          style: const TextStyle(fontSize: 11)),
                      Text(_fmt(_durationMs),
                          style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                  // Playback controls: Shuffle | Prev | Play/Pause | Next | Repeat
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        tooltip: _shuffle ? 'العشوائي: مفعّل' : 'العشوائي: مغلق',
                        onPressed: () {
                          setState(() => _shuffle = !_shuffle);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_shuffle
                                  ? 'التشغيل العشوائي: مفعّل'
                                  : 'التشغيل العشوائي: مغلق'),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: _shuffle ? cs.primary : cs.onSurfaceVariant,
                        ),
                      ),
                      IconButton(
                        tooltip: 'السابق',
                        onPressed: widget.songs.isEmpty ? null : _playPrev,
                        icon: const Icon(Icons.skip_next_rounded, size: 30),
                      ),
                      IconButton(
                        onPressed: _currentTitle.isEmpty
                            ? (widget.songs.isEmpty
                                ? null
                                : () => _play(widget.songs.first))
                            : () => NativeBridge.togglePlayPause(),
                        icon: Icon(
                          _isPlaying
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_filled_rounded,
                          size: 46,
                          color: cs.primary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'التالي',
                        onPressed: widget.songs.isEmpty ? null : _playNext,
                        icon: const Icon(Icons.skip_previous_rounded, size: 30),
                      ),
                      IconButton(
                        tooltip: 'التكرار (مغلق / مرة / دائم)',
                        onPressed: _cycleRepeat,
                        icon: Icon(repeatIcon, color: repeatColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Status pills for Repeat / Shuffle / Audio Output
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      ActionChip(
                        avatar: Icon(repeatIcon, size: 16, color: repeatColor),
                        label: Text(
                          switch (_repeatMode) {
                            'one' => 'تكرار مرة',
                            'all' => 'تكرار دائم',
                            _ => 'تكرار مغلق',
                          },
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: _cycleRepeat,
                      ),
                      ActionChip(
                        avatar: Icon(Icons.shuffle_rounded,
                            size: 16,
                            color: _shuffle ? cs.primary : cs.onSurfaceVariant),
                        label: Text(
                          _shuffle ? 'عشوائي ✓' : 'عشوائي',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () => setState(() => _shuffle = !_shuffle),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.speaker_group_rounded, size: 16),
                        label: const Text('مخارج الصوت',
                            style: TextStyle(fontSize: 11.5)),
                        onPressed: () => NativeBridge.openAudioOutput(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Lyric sync offset slider
                  Row(
                    children: [
                      const Text('مزامنة الكلمات:',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      Expanded(
                        child: Slider(
                          value: offsetSec.clamp(-5.0, 5.0),
                          min: -5.0,
                          max: 5.0,
                          divisions: 20,
                          onChanged: (v) {
                            final ms = (v * 1000).round();
                            setState(() => _lyricOffsetMs = ms);
                            NativeBridge.setLyricOffset(ms);
                          },
                        ),
                      ),
                      Text(
                        '${offsetSec >= 0 ? '+' : ''}${offsetSec.toStringAsFixed(1)}ث',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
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
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: _scanning ? null : _scanAllSongs,
            icon: _scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.folder_copy_rounded),
            label: Text(_scanning
                ? 'جاري قراءة أغاني الجهاز واستخراج الكلمات...'
                : 'السماح بإضافة جميع أغاني الجهاز'),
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

extension on String {
  int get linesCount =>
      split('\n').where((element) => element.trim().isNotEmpty).length;
}
