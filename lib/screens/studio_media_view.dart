import 'dart:io';

import 'package:flutter/material.dart';

import '../services/native_bridge.dart';
import 'video_player_screen.dart';
import 'photo_editor_screen.dart';

class DevicePhotosView extends StatefulWidget {
  const DevicePhotosView({super.key});

  @override
  State<DevicePhotosView> createState() => _DevicePhotosViewState();
}

class _DevicePhotosViewState extends State<DevicePhotosView> {
  List<Map<String, String>> _photos = [];
  bool _loading = false;
  bool _asked = false;

  Future<void> _scan() async {
    setState(() => _loading = true);
    try {
      final res = await NativeBridge.scanDevicePhotos();
      if (mounted) {
        setState(() {
          _photos = res;
          _asked = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر قراءة الصور: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_asked || _photos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.photo_library_rounded, size: 58, color: Colors.white54),
              const SizedBox(height: 12),
              Text(
                _asked ? 'لم يتم العثور على صور على الجهاز' : 'استوديو الصور (زي صور جوجل)',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'اضغط بالأسفل للسماح بعرض جميع صور الجهاز وتعديلها وإضافة فلاتر ونصوص.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loading ? null : _scan,
                icon: _loading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.perm_media_rounded),
                label: Text(_loading ? 'جاري التحميل...' : 'السماح بإضافة جميع صور الجهاز'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Text('عدد الصور: ${_photos.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              TextButton.icon(
                onPressed: _loading ? null : _scan,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('تحديث'),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: _photos.length,
            itemBuilder: (_, i) {
              final p = _photos[i];
              final path = p['path'] ?? '';
              return GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PhotoEditorScreen(
                      imagePath: path,
                      title: p['title'] ?? 'صورة',
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(path), fit: BoxFit.cover, cacheWidth: 320),
                      const Positioned(
                        bottom: 4,
                        right: 4,
                        child: Icon(Icons.edit_rounded, size: 16, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class DeviceVideosView extends StatefulWidget {
  const DeviceVideosView({super.key});

  @override
  State<DeviceVideosView> createState() => _DeviceVideosViewState();
}

class _DeviceVideosViewState extends State<DeviceVideosView> {
  List<Map<String, String>> _videos = [];
  bool _loading = false;
  bool _asked = false;

  Future<void> _scan() async {
    setState(() => _loading = true);
    try {
      final res = await NativeBridge.scanDeviceVideos();
      if (mounted) {
        setState(() {
          _videos = res;
          _asked = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر قراءة الفيديوهات: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtDur(String raw) {
    final ms = int.tryParse(raw) ?? 0;
    final s = (ms / 1000).floor();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (!_asked || _videos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.video_library_rounded, size: 58, color: Colors.white54),
              const SizedBox(height: 12),
              Text(
                _asked ? 'لم يتم العثور على فيديوهات على الجهاز' : 'قائمة الفيديوهات والمونتاج',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'اضغط بالأسفل للسماح بعرض جميع فيديوهات الجهاز، تشغيلها، تغيير سرعتها وقصّها.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loading ? null : _scan,
                icon: _loading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.video_collection_rounded),
                label: Text(_loading ? 'جاري التحميل...' : 'السماح بإضافة جميع فيديوهات الجهاز'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Text('عدد الفيديوهات: ${_videos.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              TextButton.icon(
                onPressed: _loading ? null : _scan,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('تحديث'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _videos.length,
            itemBuilder: (_, i) {
              final v = _videos[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  leading: Container(
                    width: 68,
                    height: 66,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(colors: [Color(0xFF26345D), Color(0xFF9B4D8D)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    ),
                    child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 38),
                  ),
                  title: Text(v['title'] ?? 'فيديو', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text('المدة ${_fmtDur(v['durationMs'] ?? '0')}  •  تشغيل ومشاهدة', style: const TextStyle(fontSize: 11.5)),
                  ),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'المزيد',
                    onSelected: (action) {
                      if (action == 'edit') {
                        NativeBridge.openVideoEditor(v['path'] ?? '', v['title'] ?? 'فيديو');
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.content_cut_rounded), title: Text('قص وتعديل الفيديو'), dense: true)),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => VideoPlayerScreen(
                      path: v['path'] ?? '',
                      title: v['title'] ?? 'فيديو',
                    ),
                  )),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
