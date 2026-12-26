import 'dart:async';
import 'dart:io';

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
  Timer? _pollTimer;
  bool _isPlaying = false;
  bool _floatingEnabled = false;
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

  Future<void> _syncState() async {
    final s = await NativeBridge.getMusicState();
    if (!mounted) return;
    setState(() {
      _isPlaying = s['isPlaying'] as bool? ?? false;
      _floatingEnabled = s['floatingEnabled'] as bool? ?? false;
      _positionMs = (s['positionMs'] as num?)?.toInt() ?? 0;
      _durationMs = (s['durationMs'] as num?)?.toInt() ?? 0;
      _currentTitle = s['title'] as String? ?? '';
      _currentLyric = s['currentLyric'] as String? ?? '';
    });
  }

  Future<void> _pickSong() async {
    setState(() => _picking = true);
    try {
      final picked = await NativeBridge.pickAudioFile();
      if (picked == null) return;
      final path = picked['path'];
      final title = picked['title'] ?? 'أغنية';
      if (path == null || path.isEmpty) return;

      final song = SongItem(
        id: 'song_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        path: path,
      );
      widget.onSongsChanged([song, ...widget.songs]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تمت إضافة "$title"')),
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
            const SizedBox(height: 12),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأغاني والكلمات'),
        actions: [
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
          // بطاقة التشغيل الحالية + زر إظهار الكلمات بره
          Card(
            color: cs.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: cs.primaryContainer,
                        child: Icon(Icons.music_note_rounded,
                            color: cs.onPrimaryContainer),
                      ),
                      const SizedBox(width: 12),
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
                                  fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            Text(
                              _currentLyric.isEmpty
                                  ? 'الكلمات تظهر هنا وعلى الخلفية الحيّة'
                                  : _currentLyric,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: cs.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Slider(
                    value: sliderVal,
                    min: 0,
                    max: sliderMax,
                    onChanged: _durationMs > 0
                        ? (v) => NativeBridge.seekMusic(v.round())
                        : null,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_fmt(_positionMs),
                          style: const TextStyle(fontSize: 11)),
                      Row(
                        children: [
                          IconButton(
                            onPressed: _currentTitle.isEmpty
                                ? null
                                : () => NativeBridge.togglePlayPause(),
                            icon: Icon(
                              _isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_filled_rounded,
                              size: 38,
                              color: cs.primary,
                            ),
                          ),
                          IconButton(
                            onPressed: _currentTitle.isEmpty
                                ? null
                                : () => NativeBridge.stopMusic(),
                            icon: const Icon(Icons.stop_circle_outlined, size: 28),
                          ),
                        ],
                      ),
                      Text(_fmt(_durationMs),
                          style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _toggleFloating,
                      icon: Icon(_floatingEnabled
                          ? Icons.subtitles_off_rounded
                          : Icons.subtitles_rounded),
                      label: Text(_floatingEnabled
                          ? 'إخفاء كلمات الأغنية من الشاشة'
                          : 'إظهار كلمات الأغنية على الشاشة بره'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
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
