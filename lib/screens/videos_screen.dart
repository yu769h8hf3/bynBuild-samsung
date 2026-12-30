import 'dart:io';

import 'package:flutter/material.dart';

import '../services/app_strings.dart';
import '../services/native_bridge.dart';
import 'video_player_screen.dart';

class VideosScreen extends StatefulWidget {
  const VideosScreen({super.key});

  @override
  State<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends State<VideosScreen> {
  List<Map<String, String>> _videos = [];
  bool _loading = false;
  bool _asked = false;
  bool _searchOpen = false;
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final res = await NativeBridge.scanDeviceVideos();
      if (!mounted) return;
      setState(() {
        _videos = res;
        _asked = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر قراءة الفيديوهات: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openPlayer(Map<String, String> v) {
    final path = v['path'] ?? '';
    if (path.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerScreen(
          path: path,
          title: v['title'] ?? 'فيديو',
        ),
      ),
    );
  }

  void _openEditor(Map<String, String> v) {
    final path = v['path'] ?? '';
    if (path.isEmpty) return;
    NativeBridge.openVideoEditor(path, v['title'] ?? 'فيديو');
  }

  String _fmtDur(String raw) {
    final ms = int.tryParse(raw) ?? 0;
    final total = (ms / 1000).floor();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) {
      return '${h.toString()}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _metaLine(Map<String, String> v, bool isHero) {
    final path = v['path'] ?? '';
    String sizeLabel = '';
    String ageLabel = '';
    try {
      final stat = File(path).statSync();
      final mb = stat.size / (1024 * 1024);
      sizeLabel = mb >= 1024
          ? '${(mb / 1024).toStringAsFixed(1)} GB'
          : '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
      final diff = DateTime.now().difference(stat.modified);
      if (diff.inMinutes < 2) {
        ageLabel = 'الآن';
      } else if (diff.inHours < 1) {
        ageLabel = 'منذ ${diff.inMinutes} د';
      } else if (diff.inHours < 24) {
        ageLabel = 'منذ ${diff.inHours} س';
      } else if (diff.inDays == 1) {
        ageLabel = 'أمس';
      } else if (diff.inDays < 7) {
        ageLabel = 'منذ ${diff.inDays} أيام';
      } else {
        ageLabel = '${stat.modified.day}/${stat.modified.month}/${stat.modified.year}';
      }
    } catch (_) {
      sizeLabel = 'MP4';
      ageLabel = 'جهازك';
    }
    if (isHero) {
      return 'تم الإضافة $ageLabel • $sizeLabel';
    }
    return '$sizeLabel • $ageLabel';
  }

  List<Map<String, String>> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _videos;
    return _videos.where((v) {
      final title = (v['title'] ?? '').toLowerCase();
      return title.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: NeonPalette.screenBgGradient,
        ),
        child: Stack(
          children: [
            // Subtle top ambient neon glow matching screenshot
            Positioned(
              top: -70,
              left: -50,
              child: Container(
                width: 240,
                height: 240,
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
              top: 120,
              right: -70,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFA855F7).withValues(alpha: 0.16),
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
                  _buildHeader(),
                  if (_searchOpen) _buildSearchBar(),
                  Expanded(
                    child: !_asked || _videos.isEmpty
                        ? _buildEmptyState()
                        : list.isEmpty
                            ? _buildNoMatches()
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(16, 6, 16, 102),
                                children: [
                                  _buildHeroCard(list.first),
                                  const SizedBox(height: 16),
                                  for (int i = 1; i < list.length; i++) ...[
                                    _buildVideoRowCard(list[i], i),
                                    const SizedBox(height: 11),
                                  ],
                                ],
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

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Videos',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          IconButton(
            tooltip: 'بحث',
            onPressed: () {
              setState(() {
                _searchOpen = !_searchOpen;
                if (!_searchOpen) {
                  _searchCtrl.clear();
                  _query = '';
                }
              });
            },
            icon: Icon(
              _searchOpen ? Icons.close_rounded : Icons.search_rounded,
              color: Colors.white.withValues(alpha: 0.92),
              size: 25,
            ),
          ),
          IconButton(
            tooltip: 'تحديث الفيديوهات',
            onPressed: _loading ? null : _scan,
            icon: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF22D3EE),
                    ),
                  )
                : Icon(
                    Icons.sensors_rounded,
                    color: Colors.white.withValues(alpha: 0.92),
                    size: 25,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xCC19142B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF22D3EE).withValues(alpha: 0.45),
            width: 1.1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: Color(0xFF22D3EE), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'ابحث في الفيديوهات...',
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

  Widget _buildHeroCard(Map<String, String> v) {
    final title = v['title'] ?? 'فيديو';
    final dur = _fmtDur(v['durationMs'] ?? '0');
    final meta = _metaLine(v, true);

    return GestureDetector(
      onTap: () => _openPlayer(v),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF22D3EE),
              Color(0xFFA855F7),
              Color(0xFFEC4899),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFA855F7).withValues(alpha: 0.30),
              blurRadius: 20,
              spreadRadius: 1,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.all(1.8),
        child: Container(
          height: 218,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20.5),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF101935),
                Color(0xFF1C1438),
                Color(0xFF0B0A18),
              ],
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              // Atmospheric neon city backdrop layers
              Positioned.fill(
                child: CustomPaint(painter: _HeroBackdropPainter()),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.14),
                        Colors.black.withValues(alpha: 0.30),
                        const Color(0xFF0A0816).withValues(alpha: 0.92),
                      ],
                      stops: const [0.0, 0.52, 1.0],
                    ),
                  ),
                ),
              ),
              // Top row: Duration pill + Edit Video pill + Play circle
              Positioned(
                top: 14,
                left: 14,
                right: 14,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        dur,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _openEditor(v),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF22D3EE), Color(0xFFA855F7), Color(0xFFEC4899)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFA855F7).withValues(alpha: 0.45),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Text(
                          'Edit Video',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    GestureDetector(
                      onTap: () => _openPlayer(v),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF6366F1), Color(0xFFA855F7)],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFA855F7).withValues(alpha: 0.55),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 25),
                      ),
                    ),
                  ],
                ),
              ),
              // Mid-right secondary pill buttons (Edit & Play)
              Positioned(
                top: 90,
                right: 14,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _miniGlassPill(
                      icon: Icons.content_cut_rounded,
                      label: 'Edit',
                      colors: const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                      onTap: () => _openEditor(v),
                    ),
                    const SizedBox(width: 8),
                    _miniGlassPill(
                      icon: Icons.play_arrow_rounded,
                      label: 'Play',
                      colors: const [Color(0xFF06B6D4), Color(0xFF38BDF8)],
                      onTap: () => _openPlayer(v),
                    ),
                  ],
                ),
              ),
              // Bottom title & metadata overlay
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                          width: 0.7,
                        ),
                      ),
                      child: const Text(
                        'RECENT',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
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

  Widget _miniGlassPill({
    required IconData icon,
    required String label,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [
              colors[0].withValues(alpha: 0.88),
              colors[1].withValues(alpha: 0.78),
            ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.35),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: colors[0].withValues(alpha: 0.35),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoRowCard(Map<String, String> v, int index) {
    final title = v['title'] ?? 'فيديو';
    final dur = _fmtDur(v['durationMs'] ?? '0');
    final meta = _metaLine(v, false);

    const palettes = <List<Color>>[
      [Color(0xFF4C1D95), Color(0xFFDB2777), Color(0xFFF59E0B)],
      [Color(0xFF0F172A), Color(0xFF2563EB), Color(0xFFEC4899)],
      [Color(0xFF1E1B4B), Color(0xFF7C3AED), Color(0xFF22D3EE)],
      [Color(0xFF0C4A6E), Color(0xFF0D9488), Color(0xFF38BDF8)],
    ];
    final grad = palettes[index % palettes.length];

    return GestureDetector(
      onTap: () => _openPlayer(v),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xB818132A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.10),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Thumbnail with duration badge
            Container(
              width: 102,
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: grad,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned(
                    right: -12,
                    top: -12,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                  Center(
                    child: Icon(
                      Icons.movie_filter_rounded,
                      color: Colors.white.withValues(alpha: 0.55),
                      size: 24,
                    ),
                  ),
                  Positioned(
                    right: 5,
                    bottom: 5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        dur,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Title & metadata
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.58),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Glowing Play circle
            _circleActionBtn(
              icon: Icons.play_arrow_rounded,
              colors: const [Color(0xFF6366F1), Color(0xFFA855F7)],
              onTap: () => _openPlayer(v),
            ),
            const SizedBox(width: 7),
            // Glowing Edit/Scissors circle
            _circleActionBtn(
              icon: Icons.content_cut_rounded,
              iconSize: 16,
              colors: const [Color(0xFF8B5CF6), Color(0xFFC026D3)],
              onTap: () => _openEditor(v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleActionBtn({
    required IconData icon,
    required List<Color> colors,
    required VoidCallback onTap,
    double iconSize = 20,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.25),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: colors[1].withValues(alpha: 0.35),
              blurRadius: 8,
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: iconSize),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF22D3EE), Color(0xFFA855F7), Color(0xFFEC4899)],
            ),
          ),
          padding: const EdgeInsets.all(1.5),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            decoration: BoxDecoration(
              color: const Color(0xF0141026),
              borderRadius: BorderRadius.circular(20.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFF22D3EE), Color(0xFFA855F7)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFA855F7).withValues(alpha: 0.45),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.video_library_rounded, color: Colors.white, size: 34),
                ),
                const SizedBox(height: 16),
                Text(
                  _asked ? 'لم يتم العثور على فيديوهات' : 'الفيديوهات والمونتاج',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'اسمح بعرض جميع فيديوهات جهازك للتشغيل المباشر والقصّ والتعديل.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.68),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: _loading ? null : _scan,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF22D3EE), Color(0xFFA855F7), Color(0xFFEC4899)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFA855F7).withValues(alpha: 0.42),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_loading)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        else
                          const Icon(Icons.video_collection_rounded, color: Colors.white, size: 19),
                        const SizedBox(width: 8),
                        Text(
                          _loading ? 'جاري التحميل...' : 'عرض فيديوهات الجهاز',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoMatches() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 96),
        child: Text(
          'لا توجد فيديوهات مطابقة للبحث',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 14),
        ),
      ),
    );
  }
}

class _HeroBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Diagonal neon streaks evoking a night cyber-city street
    final cyanPaint = Paint()
      ..color = const Color(0xFF22D3EE).withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26);
    final pinkPaint = Paint()
      ..color = const Color(0xFFEC4899).withValues(alpha: 0.24)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);
    final purplePaint = Paint()
      ..color = const Color(0xFF8B5CF6).withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28);

    canvas.drawCircle(Offset(size.width * 0.20, size.height * 0.38), 64, cyanPaint);
    canvas.drawCircle(Offset(size.width * 0.78, size.height * 0.30), 72, pinkPaint);
    canvas.drawCircle(Offset(size.width * 0.50, size.height * 0.60), 68, purplePaint);

    // Subtle vertical light bars mimicking neon signs
    final barPaint = Paint()..style = PaintingStyle.fill;
    final bars = <List<double>>[
      [0.08, 0.14, 0.04, 0.32],
      [0.16, 0.06, 0.06, 0.42],
      [0.27, 0.18, 0.04, 0.28],
      [0.70, 0.10, 0.05, 0.38],
      [0.82, 0.16, 0.06, 0.34],
      [0.91, 0.08, 0.04, 0.30],
    ];
    for (int i = 0; i < bars.length; i++) {
      final b = bars[i];
      barPaint.color = (i.isEven ? const Color(0xFF22D3EE) : const Color(0xFFEC4899))
          .withValues(alpha: 0.10);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width * b[0],
            size.height * b[1],
            size.width * b[2],
            size.height * b[3],
          ),
          const Radius.circular(6),
        ),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
