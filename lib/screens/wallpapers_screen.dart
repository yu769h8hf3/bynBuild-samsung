import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/native_bridge.dart';
import '../services/wallpaper_renderer.dart';
import '../widgets/wallpaper_canvas.dart';
import 'studio_media_view.dart';

class WallpapersScreen extends StatefulWidget {
  final List<WallpaperItem> customWallpapers;
  final VoidCallback onAddFromGallery;
  final ValueChanged<String> onDeleteCustom;
  final ValueChanged<WallpaperItem> onUseInLockStudio;

  const WallpapersScreen({
    super.key,
    required this.customWallpapers,
    required this.onAddFromGallery,
    required this.onDeleteCustom,
    required this.onUseInLockStudio,
  });

  @override
  State<WallpapersScreen> createState() => _WallpapersScreenState();
}

class _WallpapersScreenState extends State<WallpapersScreen> {
  String _filter = 'all';
  int _studioTab = 0;

  List<WallpaperItem> get _filteredItems {
    final all = [
      ...widget.customWallpapers,
      ...WallpaperItem.builtInPresets,
      ...WallpaperItem.onlineWallpapers,
    ];
    switch (_filter) {
      case 'general':
        return all.where((e) => e.category == WallpaperCategory.general).toList();
      case 'anime':
        return all.where((e) => e.category == WallpaperCategory.anime).toList();
      case 'online':
        return all.where((e) => e.category == WallpaperCategory.online).toList();
      case 'custom':
        return all.where((e) => e.category == WallpaperCategory.custom).toList();
      default:
        return all;
    }
  }

  void _openPreview(WallpaperItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _WallpaperPreviewSheet(
        item: item,
        onDelete: item.category == WallpaperCategory.custom
            ? () {
                Navigator.pop(context);
                widget.onDeleteCustom(item.id);
              }
            : null,
        onUseInLockStudio: () {
          Navigator.pop(context);
          widget.onUseInLockStudio(item);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الخلفيات'),
        actions: [
          TextButton.icon(
            onPressed: widget.onAddFromGallery,
            icon: const Icon(Icons.add_photo_alternate_rounded, size: 20),
            label: const Text('إضافة'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.wallpaper_rounded, size: 17),
                  label: Text('الخلفيات', style: TextStyle(fontSize: 12)),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.photo_library_rounded, size: 17),
                  label: Text('صور الجهاز', style: TextStyle(fontSize: 12)),
                ),
                ButtonSegment(
                  value: 2,
                  icon: Icon(Icons.video_library_rounded, size: 17),
                  label: Text('الفيديوهات', style: TextStyle(fontSize: 12)),
                ),
              ],
              selected: {_studioTab},
              onSelectionChanged: (s) => setState(() => _studioTab = s.first),
            ),
          ),
          if (_studioTab == 1)
            const Expanded(child: DevicePhotosView())
          else if (_studioTab == 2)
            const Expanded(child: DeviceVideosView())
          else ...[
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                _chip('all', 'الكل'),
                _chip('general', 'خلفيات عامة'),
                _chip('anime', 'أنيمي'),
                _chip('online', 'أونلاين'),
                _chip('custom', 'مضافاتي (${widget.customWallpapers.length})'),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.collections_outlined,
                            size: 52, color: cs.onSurfaceVariant),
                        const SizedBox(height: 10),
                        const Text('لا توجد خلفيات في هذا القسم بعد'),
                        const SizedBox(height: 12),
                        if (_filter == 'custom')
                          FilledButton.icon(
                            onPressed: widget.onAddFromGallery,
                            icon: const Icon(Icons.add_photo_alternate_rounded),
                            label: const Text('إضافة خلفية من المعرض'),
                          ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.62,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final item = items[i];
                      return _WallpaperTile(
                        item: item,
                        onTap: () => _openPreview(item),
                      );
                    },
                  ),
          ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String key, String label) {
    final selected = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }
}

class _WallpaperTile extends StatelessWidget {
  final WallpaperItem item;
  final VoidCallback onTap;

  const _WallpaperTile({required this.item, required this.onTap});

  String get _badge {
    switch (item.category) {
      case WallpaperCategory.anime:
        return 'أنيمي';
      case WallpaperCategory.online:
        return 'أونلاين';
      case WallpaperCategory.custom:
        return 'مضافة';
      case WallpaperCategory.general:
        return 'عامة';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            WallpaperView(item: item),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _badge,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 24, 12, 10),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WallpaperPreviewSheet extends StatefulWidget {
  final WallpaperItem item;
  final VoidCallback? onDelete;
  final VoidCallback onUseInLockStudio;

  const _WallpaperPreviewSheet({
    required this.item,
    this.onDelete,
    required this.onUseInLockStudio,
  });

  @override
  State<_WallpaperPreviewSheet> createState() => _WallpaperPreviewSheetState();
}

class _WallpaperPreviewSheetState extends State<_WallpaperPreviewSheet> {
  bool _applying = false;

  Future<void> _apply(String target, String label) async {
    setState(() => _applying = true);
    try {
      final path = await WallpaperRenderer.resolveWallpaperToFile(widget.item);
      await NativeBridge.setWallpaper(path: path, target: target);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تعيين الخلفية على: $label')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تعيين الخلفية: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: cs.outlineVariant,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.item.title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                if (widget.onDelete != null)
                  IconButton(
                    tooltip: 'حذف الخلفية',
                    onPressed: _applying ? null : widget.onDelete,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: WallpaperView(item: widget.item),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: _applying
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: CircularProgressIndicator(),
                  )
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () =>
                                  _apply('home', 'الشاشة الرئيسية'),
                              icon: const Icon(Icons.home_rounded, size: 18),
                              label: const Text('الرئيسية'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () => _apply('lock', 'شاشة القفل'),
                              icon: const Icon(Icons.lock_rounded, size: 18),
                              label: const Text('القفل'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _apply('both', 'الشاشة الرئيسية والقفل'),
                              icon: const Icon(Icons.smartphone_rounded,
                                  size: 18),
                              label: const Text('الشاشتين معًا'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: widget.onUseInLockStudio,
                              icon: const Icon(Icons.tune_rounded, size: 18),
                              label: const Text('تخصيص الساعة'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
