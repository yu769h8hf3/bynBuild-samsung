import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

class VideoPlayerScreen extends StatefulWidget {
  final String path;
  final String title;
  final List<Map<String, String>>? playlist;
  final int initialIndex;

  const VideoPlayerScreen({
    super.key,
    required this.path,
    required this.title,
    this.playlist,
    this.initialIndex = 0,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  static const Color _neonCyan = Color(0xFF00F0FF);
  static const Color _neonPurple = Color(0xFF9D4EDD);
  static const Color _neonPink = Color(0xFFFF2E93);
  static const List<double> _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  VideoPlayerController? _controller;
  bool _controlsVisible = true;
  bool _initializing = true;
  bool _locked = false;
  bool _isDraggingSeek = false;
  double _dragSeekValue = 0;
  String? _error;
  Timer? _hideTimer;
  Timer? _hudTimer;
  double _speed = 1.0;
  String? _seekHint;
  double _brightness = 0.75; // Visual dimming overlay (0.15..1.0)
  double _volume = 0.80; // Player volume (0.0..1.0)
  bool _showBrightnessHud = false;
  bool _showVolumeHud = false;
  bool _isMuted = false;
  bool _coverFit = false;
  int _currentIndex = 0;
  late String _currentPath;
  late String _currentTitle;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _currentPath = widget.path;
    _currentTitle = widget.title;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _initPlayer(_currentPath);
  }

  Future<void> _initPlayer(String path) async {
    setState(() {
      _initializing = true;
      _error = null;
    });
    final old = _controller;
    _controller = null;
    if (old != null) {
      old.removeListener(_onTick);
      await old.dispose();
    }
    try {
      final c = VideoPlayerController.file(File(path));
      _controller = c;
      await c.initialize();
      await c.setLooping(false);
      await c.setVolume(_isMuted ? 0 : _volume);
      await c.setPlaybackSpeed(_speed);
      c.addListener(_onTick);
      await c.play();
      if (!mounted) return;
      setState(() => _initializing = false);
      _scheduleHide();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'تعذّر تشغيل الفيديو. تأكد أن الملف متاح وغير تالف.';
      });
    }
  }

  void _onTick() {
    if (!mounted || _isDraggingSeek) return;
    setState(() {});
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_controller?.value.isPlaying ?? false) && !_isDraggingSeek) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _showControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  void _revealHud({bool brightness = false, bool volume = false}) {
    _hudTimer?.cancel();
    setState(() {
      _showBrightnessHud = brightness;
      _showVolumeHud = volume;
    });
    _hudTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) {
        setState(() {
          _showBrightnessHud = false;
          _showVolumeHud = false;
        });
      }
    });
  }

  Future<void> _seekBy(int seconds) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final target = c.value.position + Duration(seconds: seconds);
    final max = c.value.duration;
    await c.seekTo(target < Duration.zero ? Duration.zero : (target > max ? max : target));
    setState(() => _seekHint = seconds > 0 ? '+$secondsث' : '$secondsث');
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _seekHint = null);
    });
    _scheduleHide();
  }

  Future<void> _togglePlay() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      await c.pause();
      setState(() => _controlsVisible = true);
      _hideTimer?.cancel();
    } else {
      await c.play();
      _scheduleHide();
    }
    if (mounted) setState(() {});
  }

  Future<void> _changeSpeed() async {
    final idx = _speeds.indexOf(_speed);
    final next = _speeds[(idx + 1) % _speeds.length];
    setState(() => _speed = next);
    await _controller?.setPlaybackSpeed(next);
    _scheduleHide();
  }

  Future<void> _playNeighbor(int delta) async {
    final list = widget.playlist;
    if (list == null || list.length <= 1) {
      await _seekBy(delta > 0 ? 10 : -10);
      return;
    }
    final nextIdx = (_currentIndex + delta + list.length) % list.length;
    final item = list[nextIdx];
    final nextPath = item['path'] ?? '';
    if (nextPath.isEmpty) return;
    _currentIndex = nextIdx;
    _currentPath = nextPath;
    _currentTitle = item['title'] ?? 'فيديو';
    await _initPlayer(nextPath);
  }

  String _time(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  String _speedLabel(double s) {
    return s == s.roundToDouble() ? '${s.toInt()}.0x' : '${s}x';
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _hudTimer?.cancel();
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;
    final durationMs = ready ? c!.value.duration.inMilliseconds.toDouble().clamp(1.0, double.infinity) : 1.0;
    final positionMs = ready
        ? (_isDraggingSeek ? _dragSeekValue : c!.value.position.inMilliseconds.toDouble()).clamp(0.0, durationMs)
        : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFF06070D),
      body: SafeArea(
        child: _initializing
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _neonCyan.withValues(alpha: 0.45)),
                      ),
                      child: const CircularProgressIndicator(color: _neonCyan, strokeWidth: 2.6),
                    ),
                    const SizedBox(height: 12),
                    const Text('جاري تشغيل الفيديو...', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline_rounded, color: _neonPink, size: 42),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded, color: _neonCyan),
                            label: const Text('رجوع', style: TextStyle(color: Colors.white)),
                            style: OutlinedButton.styleFrom(side: BorderSide(color: _neonCyan.withValues(alpha: 0.6))),
                          ),
                        ],
                      ),
                    ),
                  )
                : Stack(
                    alignment: Alignment.center,
                    children: [
                      // Video surface + Gestures
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (_locked) {
                              setState(() => _controlsVisible = !_controlsVisible);
                              return;
                            }
                            _showControls();
                          },
                          onDoubleTap: () {},
                          onDoubleTapDown: (d) {
                            if (_locked) return;
                            final w = MediaQuery.of(context).size.width;
                            if (d.localPosition.dx < w * .36) {
                              _seekBy(-10);
                            } else if (d.localPosition.dx > w * .64) {
                              _seekBy(10);
                            } else {
                              _togglePlay();
                            }
                          },
                          onVerticalDragUpdate: (d) {
                            if (_locked) return;
                            final w = MediaQuery.of(context).size.width;
                            final delta = -d.delta.dy / 220.0;
                            if (d.localPosition.dx < w * 0.5) {
                              setState(() => _brightness = (_brightness + delta).clamp(0.18, 1.0));
                              _revealHud(brightness: true);
                            } else {
                              final nextVol = (_volume + delta).clamp(0.0, 1.0);
                              setState(() {
                                _volume = nextVol;
                                _isMuted = nextVol == 0;
                              });
                              _controller?.setVolume(nextVol);
                              _revealHud(volume: true);
                            }
                          },
                          child: Center(
                            child: ready
                                ? (_coverFit
                                    ? SizedBox.expand(
                                        child: FittedBox(
                                          fit: BoxFit.cover,
                                          child: SizedBox(
                                            width: c!.value.size.width > 0 ? c.value.size.width : 16,
                                            height: c.value.size.height > 0 ? c.value.size.height : 9,
                                            child: VideoPlayer(c),
                                          ),
                                        ),
                                      )
                                    : AspectRatio(aspectRatio: c!.value.aspectRatio, child: VideoPlayer(c)))
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),

                      // Visual brightness overlay
                      IgnorePointer(
                        child: Container(
                          color: Colors.black.withValues(alpha: (1.0 - _brightness).clamp(0.0, 0.78)),
                        ),
                      ),

                      // Seek hint badge
                      if (_seekHint != null)
                        IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xCC0D0F1E),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: _neonCyan.withValues(alpha: 0.7)),
                            ),
                            child: Text(
                              _seekHint!,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                            ),
                          ),
                        ),

                      // Left vertical Brightness HUD
                      if (_showBrightnessHud || (_controlsVisible && !_locked))
                        Positioned(
                          left: 14,
                          child: _verticalHud(
                            icon: Icons.wb_sunny_rounded,
                            value: _brightness,
                            label: '${(_brightness * 100).round()}%',
                            accent: _neonCyan,
                          ),
                        ),

                      // Right vertical Volume HUD
                      if (_showVolumeHud || (_controlsVisible && !_locked))
                        Positioned(
                          right: 14,
                          child: _verticalHud(
                            icon: _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                            value: _isMuted ? 0 : _volume,
                            label: '${((_isMuted ? 0 : _volume) * 100).round()}%',
                            accent: _neonPink,
                          ),
                        ),

                      // Lock-only floating unlock pill
                      if (_locked && _controlsVisible)
                        Positioned(
                          bottom: 28,
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _locked = false);
                              _scheduleHide();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xE6101324),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: _neonCyan, width: 1.4),
                                boxShadow: [BoxShadow(color: _neonCyan.withValues(alpha: 0.3), blurRadius: 16)],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_open_rounded, color: _neonCyan, size: 18),
                                  SizedBox(width: 8),
                                  Text('فك قفل الشاشة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Top Frosted Neon Bar
                      if (_controlsVisible && !_locked)
                        Positioned(
                          top: 12,
                          left: 14,
                          right: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xCC111424),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 16)],
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                                ),
                                Expanded(
                                  child: Text(
                                    _currentTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: _changeSpeed,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      color: _neonCyan.withValues(alpha: 0.12),
                                      border: Border.all(color: _neonCyan.withValues(alpha: 0.75)),
                                    ),
                                    child: Text(
                                      _speedLabel(_speed),
                                      style: const TextStyle(color: _neonCyan, fontWeight: FontWeight.w800, fontSize: 12),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    setState(() {
                                      _isMuted = !_isMuted;
                                    });
                                    _controller?.setVolume(_isMuted ? 0 : _volume);
                                    _scheduleHide();
                                  },
                                  icon: Icon(
                                    _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                                    color: _isMuted ? _neonPink : Colors.white70,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Bottom Floating Neon Control Dock
                      if (_controlsVisible && !_locked && ready)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 16,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                            decoration: BoxDecoration(
                              color: const Color(0xD9101324),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                              boxShadow: [
                                BoxShadow(color: _neonPurple.withValues(alpha: 0.22), blurRadius: 24, offset: const Offset(0, 6)),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Timestamps + Neon gradient seek bar
                                Row(
                                  children: [
                                    Text(
                                      _time(Duration(milliseconds: positionMs.round())),
                                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 4.5,
                                          activeTrackColor: _neonCyan,
                                          inactiveTrackColor: Colors.white12,
                                          thumbColor: Colors.white,
                                          overlayColor: _neonPurple.withValues(alpha: 0.25),
                                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                        ),
                                        child: Slider(
                                          min: 0,
                                          max: durationMs,
                                          value: positionMs,
                                          onChangeStart: (v) {
                                            _hideTimer?.cancel();
                                            setState(() {
                                              _isDraggingSeek = true;
                                              _dragSeekValue = v;
                                            });
                                          },
                                          onChanged: (v) => setState(() => _dragSeekValue = v),
                                          onChangeEnd: (v) async {
                                            await c!.seekTo(Duration(milliseconds: v.round()));
                                            if (mounted) {
                                              setState(() => _isDraggingSeek = false);
                                              _scheduleHide();
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _time(c!.value.duration),
                                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                // Transport row (forced LTR so Left = Previous, Right = Next)
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Row(
                                    children: [
                                      // LOCK button
                                      GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _locked = true;
                                            _controlsVisible = true;
                                          });
                                          _hideTimer?.cancel();
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(18),
                                            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.lock_outline_rounded, color: Colors.white70, size: 15),
                                              SizedBox(width: 4),
                                              Text('LOCK', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'رجوع 10 ثوانٍ',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _seekBy(-10),
                                        icon: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 25),
                                      ),
                                      // Left side control: Previous video (enlarged, same neon design)
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _playNeighbor(-1),
                                          customBorder: const CircleBorder(),
                                          child: Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.white.withValues(alpha: 0.10),
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.2),
                                            ),
                                            child: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 36),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // Glowing vortex play/pause button
                                      GestureDetector(
                                        onTap: _togglePlay,
                                        child: Container(
                                          width: 56,
                                          height: 56,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: const LinearGradient(colors: [_neonCyan, _neonPurple, _neonPink]),
                                            boxShadow: [
                                              BoxShadow(color: _neonCyan.withValues(alpha: 0.35), blurRadius: 16),
                                            ],
                                          ),
                                          child: Container(
                                            margin: const EdgeInsets.all(2.2),
                                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF101326)),
                                            child: Icon(
                                              c.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                              color: Colors.white,
                                              size: 32,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // Right side control: Next video (enlarged, same neon design)
                                      Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () => _playNeighbor(1),
                                          customBorder: const CircleBorder(),
                                          child: Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.white.withValues(alpha: 0.10),
                                              border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.2),
                                            ),
                                            child: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 36),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'تقديم 10 ثوانٍ',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _seekBy(10),
                                        icon: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 25),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'ملء الشاشة',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () {
                                          setState(() => _coverFit = !_coverFit);
                                          _scheduleHide();
                                        },
                                        icon: Icon(
                                          _coverFit ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                                          color: _coverFit ? _neonCyan : Colors.white70,
                                          size: 24,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }

  Widget _verticalHud({
    required IconData icon,
    required double value,
    required String label,
    required Color accent,
  }) {
    return Container(
      width: 40,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xBF101324),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 17),
          const SizedBox(height: 8),
          Container(
            width: 4,
            height: 76,
            decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(4)),
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: value.clamp(0.02, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.6), blurRadius: 8)],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
