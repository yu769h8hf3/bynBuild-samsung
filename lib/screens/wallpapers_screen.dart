import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/app_strings.dart';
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
  bool _searchOpen = false;
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _favorites = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<WallpaperItem> get _filteredItems {
    final all = [
      ...widget.customWallpapers,
      ...WallpaperItem.builtInPresets,
      ...WallpaperItem.onlineWallpapers,
    ];
    List<WallpaperItem> byCat;
    switch (_filter) {
      case 'dark':
        byCat = all.where((e) => e.category == WallpaperCategory.general).toList();
        break;
      case 'anime':
        byCat = all.where((e) => e.category == WallpaperCategory.anime).toList();
        break;
      case 'online':
        byCat = all.where((e) => e.category == WallpaperCategory.online).toList();
        break;
      case 'custom':
        byCat = all.where((e) => e.category == WallpaperCategory.custom).toList();
        break;
      default:
        byCat = all;
    }
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return byCat;
    return byCat.where((e) => e.title.toLowerCase().contains(q)).toList();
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

  void _toggleFavorite(String id) {
    setState(() {
      if (_favorites.contains(id)) {
        _favorites.remove(id);
      } else {
        _favorites.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: NeonPalette.screenBgGradient,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft ambient neon halos matching screenshot
            Positioned(
              top: -60,
              right: -40,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF22D3EE).withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 120,
              left: -80,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFA855F7).withValues(alpha: 0.15),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header: "Wallpapers" + Search & Add neon square icon buttons
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Wallpapers',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        _headerSquareBtn(
                          icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                          tip: 'بحث',
                          onTap: () {
                            setState(() {
                              _searchOpen = !_searchOpen;
                              if (!_searchOpen) {
                                _searchCtrl.clear();
                                _query = '';
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 10),
                        _headerSquareBtn(
                          icon: Icons.add_rounded,
                          tip: 'إضافة خلفية من المعرض',
                          onTap: widget.onAddFromGallery,
                        ),
                      ],
                    ),
                  ),

                  if (_searchOpen) _buildSearchBar(),

                  // Category pills row: All | Dark | Anime | Online | My Photos | Custom
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _pill('all', 'All'),
                        _pill('dark', 'Dark'),
                        _pill('anime', 'Anime'),
                        _pill('online', 'Online'),
                        _pill('photos', 'My Photos'),
                        if (widget.customWallpapers.isNotEmpty)
                          _pill('custom', 'Custom (${widget.customWallpapers.length})'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_filter == 'photos')
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 92),
                        child: DevicePhotosView(),
                      ),
                    )
                  else
                    Expanded(
                      child: items.isEmpty
                          ? _buildEmptyState()
                          : GridView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 102),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.78,
                              ),
                              itemCount: items.length,
                              itemBuilder: (_, i) {
                                final item = items[i];
                                final isFav = _favorites.contains(item.id);
                                return _NeonWallpaperCard(
                                  item: item,
                                  isFavorite: isFav,
                                  onToggleFavorite: () => _toggleFavorite(item.id),
                                  onApply: () => _openPreview(item),
                                );
                              },
                            ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerSquareBtn({
    required IconData icon,
    required String tip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF22D3EE), Color(0xFFA855F7)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFA855F7).withValues(alpha: 0.28),
                blurRadius: 10,
              ),
            ],
          ),
          padding: const EdgeInsets.all(1.3),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1D1833),
              borderRadius: BorderRadius.circular(10.7),
            ),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xCC19142B),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: const Color(0xFF22D3EE).withValues(alpha: 0.45),
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: Color(0xFF22D3EE), size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'ابحث في الخلفيات...',
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_query.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _searchCtrl.clear();
                  setState(() => _query = '');
                },
                child: Icon(Icons.clear_rounded, color: Colors.white.withValues(alpha: 0.7), size: 18),
              ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String key, String label) {
    final active = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: GestureDetector(
        onTap: () => setState(() => _filter = key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: active
                ? const LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFFC026D3)],
                  )
                : null,
            color: active ? null : const Color(0xB81A162D),
            border: Border.all(
              color: active
                  ? const Color(0xFFE879F9).withValues(alpha: 0.9)
                  : Colors.white.withValues(alpha: 0.16),
              width: active ? 1.3 : 1.0,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: const Color(0xFFA855F7).withValues(alpha: 0.45),
                      blurRadius: 12,
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : Colors.white.withValues(alpha: 0.78),
              fontSize: 13.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.collections_outlined, size: 50, color: Colors.white.withValues(alpha: 0.4)),
            const SizedBox(height: 10),
            Text(
              'لا توجد خلفيات في هذا القسم بعد',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14),
            ),
            if (_filter == 'custom') ...[
              const SizedBox(height: 14),
              GestureDetector(
                onTap: widget.onAddFromGallery,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF22D3EE), Color(0xFFA855F7)],
                    ),
                  ),
                  child: const Text(
                    'إضافة خلفية من المعرض',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NeonWallpaperCard extends StatelessWidget {
  final WallpaperItem item;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onApply;

  const _NeonWallpaperCard({
    required this.item,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onApply,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0x9922D3EE),
              Color(0x66A855F7),
              Color(0x99EC4899),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFA855F7).withValues(alpha: 0.14),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(1.3),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: const Color(0xEB1A152C),
            borderRadius: BorderRadius.circular(16.7),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      WallpaperView(item: item),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 44,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                const Color(0xFF1A152C).withValues(alpha: 0.72),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: onToggleFavorite,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: 19,
                          color: isFavorite
                              ? const Color(0xFFEC4899)
                              : Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: onApply,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4.5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xFF282042),
                          border: Border.all(
                            color: const Color(0xFFA855F7).withValues(alpha: 0.65),
                            width: 1.0,
                          ),
                        ),
                        child: const Text(
                          'Apply',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
    return Container(
      height: MediaQuery.of(context).size.height * 0.86,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF51A1432), Color(0xF50B0A18)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: const Color(0x66A855F7),
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.item.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (widget.onDelete != null)
                  IconButton(
                    tooltip: 'حذف الخلفية',
                    onPressed: _applying ? null : widget.onDelete,
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.white70),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 6),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF22D3EE), Color(0xFFA855F7), Color(0xFFEC4899)],
                  ),
                ),
                padding: const EdgeInsets.all(2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: WallpaperView(item: widget.item),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
            child: _applying
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: CircularProgressIndicator(color: Color(0xFF22D3EE)),
                  )
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _apply('home', 'الشاشة الرئيسية'),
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
                              onPressed: () => _apply('both', 'الشاشة الرئيسية والقفل'),
                              icon: const Icon(Icons.smartphone_rounded, size: 18),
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
