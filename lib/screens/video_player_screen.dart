import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

class VideoPlayerScreen extends StatefulWidget {
  final String path;
  final String title;

  const VideoPlayerScreen({super.key, required this.path, required this.title});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _controlsVisible = true;
  bool _initializing = true;
  String? _error;
  Timer? _hideTimer;
  double _speed = 1.0;
  String? _seekHint;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      final c = VideoPlayerController.file(File(widget.path));
      _controller = c;
      await c.initialize();
      await c.setLooping(false);
      await c.play();
      if (!mounted) return;
      setState(() => _initializing = false);
      _scheduleHide();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'تعذّر تشغيل الفيديو. تأكد أن الملف متاح وغير تالف.';
      });
    }
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _showControls() {
    setState(() => _controlsVisible = true);
    _scheduleHide();
  }

  Future<void> _seekBy(int seconds) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final target = c.value.position + Duration(seconds: seconds);
    final max = c.value.duration;
    await c.seekTo(target < Duration.zero ? Duration.zero : (target > max ? max : target));
    setState(() => _seekHint = seconds > 0 ? '+10 ثوانٍ' : '-10 ثوانٍ');
    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _seekHint = null);
    });
    _scheduleHide();
  }

  Future<void> _togglePlay() async {
    final c = _controller;
    if (c == null) return;
    if (c.value.isPlaying) {
      await c.pause();
      setState(() => _controlsVisible = true);
      _hideTimer?.cancel();
    } else {
      await c.play();
      _showControls();
    }
    if (mounted) setState(() {});
  }

  Future<void> _changeSpeed() async {
    final next = _speed == 1.0 ? 1.5 : (_speed == 1.5 ? 2.0 : 1.0);
    setState(() => _speed = next);
    await _controller?.setPlaybackSpeed(next);
    _scheduleHide();
  }

  String _time(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _initializing
            ? const Center(child: CircularProgressIndicator(color: Colors.white))
            : _error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))))
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _showControls,
                    onDoubleTap: () {},
                    onDoubleTapDown: (d) {
                      final width = MediaQuery.of(context).size.width;
                      if (d.localPosition.dx < width * .36) {
                        _seekBy(-10);
                      } else if (d.localPosition.dx > width * .64) {
                        _seekBy(10);
                      } else {
                        _togglePlay();
                      }
                    },
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (ready)
                          Center(child: AspectRatio(aspectRatio: c!.value.aspectRatio, child: VideoPlayer(c))),
                        if (_seekHint != null)
                          Positioned(top: 0, bottom: 0, left: 26, child: Center(child: _hint(_seekHint!))),
                        if (_controlsVisible) ...[
                          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .65), Colors.transparent, Colors.black.withValues(alpha: .72)], stops: const [0, .48, 1])))),
                          Positioned(top: 8, left: 8, right: 8, child: Row(children: [
                            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                            Expanded(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                            TextButton(onPressed: _changeSpeed, child: Text('${_speed}x', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                          ])),
                          Center(child: IconButton.filledTonal(onPressed: _togglePlay, style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white, iconSize: 42, padding: const EdgeInsets.all(14)), icon: Icon(c!.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded))),
                          Positioned(left: 16, right: 16, bottom: 12, child: Column(children: [
                            VideoProgressIndicator(c!, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 10), colors: const VideoProgressColors(playedColor: Color(0xFFFF4DA6), bufferedColor: Colors.white38, backgroundColor: Colors.white24)),
                            Row(children: [Text(_time(c.value.position), style: const TextStyle(color: Colors.white, fontSize: 12)), const Spacer(), const Text('نقرتان: ±10 ثوانٍ', style: TextStyle(color: Colors.white70, fontSize: 11)), const Spacer(), Text(_time(c.value.duration), style: const TextStyle(color: Colors.white, fontSize: 12))]),
                          ])),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _hint(String text) => Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(24)), child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)));
}
