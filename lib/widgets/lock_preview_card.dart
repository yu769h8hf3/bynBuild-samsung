import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import 'wallpaper_canvas.dart';

class LockPreviewCard extends StatelessWidget {
  final WallpaperItem wallpaper;
  final LockScreenConfig config;
  final DateTime now;
  final bool forExport;

  const LockPreviewCard({
    super.key,
    required this.wallpaper,
    required this.config,
    required this.now,
    this.forExport = false,
  });

  String _pad(int v) => v.toString().padLeft(2, '0');

  String _arabicDate(DateTime dt) {
    const days = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${days[dt.weekday - 1]}، ${dt.day} ${months[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final clockColor = Color(config.clockColorValue);
    final align = config.clockAlign == TextAlign.right
        ? Alignment.centerRight
        : config.clockAlign == TextAlign.left
            ? Alignment.centerLeft
            : Alignment.center;
    final crossAlign = config.clockAlign == TextAlign.right
        ? CrossAxisAlignment.end
        : config.clockAlign == TextAlign.left
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center;

    return ClipRRect(
      borderRadius: BorderRadius.circular(forExport ? 0 : 28),
      child: Stack(
        fit: StackFit.expand,
        children: [
          WallpaperView(item: wallpaper),
          // طبقة تباين خفيفة لضمان وضوح الساعة
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.28),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.35),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                crossAxisAlignment: crossAlign,
                children: [
                  if (!forExport) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'قفل الشاشة',
                          style: TextStyle(color: Colors.white70, fontSize: 10),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.signal_cellular_alt,
                                color: Colors.white70, size: 12),
                            SizedBox(width: 4),
                            Icon(Icons.wifi, color: Colors.white70, size: 12),
                            SizedBox(width: 4),
                            Icon(Icons.battery_full,
                                color: Colors.white70, size: 12),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ] else
                    const SizedBox(height: 44),
                  if (config.showLogo)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.30),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            config.logoIcon,
                            style: TextStyle(
                              color: clockColor,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (config.logoText.trim().isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              config.logoText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: align,
                    child: _buildClock(clockColor),
                  ),
                  if (config.showDate) ...[
                    const SizedBox(height: 6),
                    Text(
                      _arabicDate(now),
                      textAlign: config.clockAlign,
                      style: TextStyle(
                        color: clockColor.withValues(alpha: 0.90),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        shadows: const [
                          Shadow(blurRadius: 8, color: Colors.black54),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _buildNotifications(),
                  const Spacer(),
                  if (config.shortcuts != ShortcutPair.none) _buildShortcuts(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClock(Color color) {
    final hh = _pad(now.hour);
    final mm = _pad(now.minute);
    final ss = _pad(now.second);
    final sz = config.clockSize;

    switch (config.clockStyle) {
      case LockClockStyle.stacked:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hh,
              style: TextStyle(
                color: color,
                fontSize: sz,
                height: 0.88,
                fontWeight: FontWeight.w800,
                shadows: const [Shadow(blurRadius: 16, color: Colors.black45)],
              ),
            ),
            Text(
              mm,
              style: TextStyle(
                color: color.withValues(alpha: 0.92),
                fontSize: sz,
                height: 0.92,
                fontWeight: FontWeight.w800,
                shadows: const [Shadow(blurRadius: 16, color: Colors.black45)],
              ),
            ),
            if (config.showSeconds)
              Text(
                ':$ss',
                style: TextStyle(
                  color: color.withValues(alpha: 0.8),
                  fontSize: sz * 0.34,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        );

      case LockClockStyle.horizontal:
        return Text(
          config.showSeconds ? '$hh:$mm:$ss' : '$hh:$mm',
          style: TextStyle(
            color: color,
            fontSize: sz * 0.78,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
            shadows: const [Shadow(blurRadius: 14, color: Colors.black54)],
          ),
        );

      case LockClockStyle.minimal:
        return Text(
          config.showSeconds ? '$hh:$mm:$ss' : '$hh:$mm',
          style: TextStyle(
            color: color,
            fontSize: sz * 0.76,
            fontWeight: FontWeight.w200,
            letterSpacing: 4,
            shadows: const [Shadow(blurRadius: 10, color: Colors.black45)],
          ),
        );

      case LockClockStyle.neon:
        return Text(
          config.showSeconds ? '$hh:$mm:$ss' : '$hh:$mm',
          style: TextStyle(
            color: Colors.white,
            fontSize: sz * 0.76,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            shadows: [
              Shadow(blurRadius: 18, color: color),
              Shadow(blurRadius: 34, color: color),
              Shadow(blurRadius: 8, color: color),
            ],
          ),
        );

      case LockClockStyle.analog:
        return SizedBox(
          width: sz * 1.9,
          height: sz * 1.9,
          child: CustomPaint(
            painter: _AnalogClockPainter(now: now, color: color),
          ),
        );
    }
  }

  Widget _buildNotifications() {
    if (config.notificationStyle == NotificationStyle.hidden) {
      return const SizedBox.shrink();
    }
    final op = config.notificationOpacity.clamp(0.08, 0.85);

    if (config.notificationStyle == NotificationStyle.icons) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: op),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 15),
            SizedBox(width: 10),
            Icon(Icons.mail_rounded, color: Colors.white, size: 15),
            SizedBox(width: 10),
            Icon(Icons.notifications_rounded, color: Colors.white, size: 15),
          ],
        ),
      );
    }

    if (config.notificationStyle == NotificationStyle.compact) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: op),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: const [
            Icon(Icons.notifications_active_rounded,
                color: Colors.white, size: 16),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'لديك 3 إشعارات جديدة (معاينة النمط)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white, fontSize: 11),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        _detailCard('الرسائل', 'معاينة شكل الإشعار المفصل', Icons.chat_rounded, op),
        const SizedBox(height: 6),
        _detailCard('البريد', 'هكذا ستظهر بطاقات الإشعارات', Icons.mail_rounded, op),
      ],
    );
  }

  Widget _detailCard(String title, String body, IconData icon, double op) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: op),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
                Text(body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcuts() {
    final leftIcon = config.shortcuts == ShortcutPair.cameraFlash
        ? Icons.flashlight_on_rounded
        : Icons.phone_rounded;
    final rightIcon = config.shortcuts == ShortcutPair.cameraFlash
        ? Icons.camera_alt_rounded
        : Icons.message_rounded;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _circleShortcut(leftIcon),
        _circleShortcut(rightIcon),
      ],
    );
  }

  Widget _circleShortcut(IconData icon) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    );
  }
}

class _AnalogClockPainter extends CustomPainter {
  final DateTime now;
  final Color color;

  _AnalogClockPainter({required this.now, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    final tickPaint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 2;
    for (int i = 0; i < 12; i++) {
      final a = (i * 30 - 90) * math.pi / 180;
      final p1 = center + Offset(math.cos(a), math.sin(a)) * (radius * 0.82);
      final p2 = center + Offset(math.cos(a), math.sin(a)) * (radius * 0.94);
      canvas.drawLine(p1, p2, tickPaint);
    }

    final hourAngle = ((now.hour % 12 + now.minute / 60) * 30 - 90) * math.pi / 180;
    final minAngle = ((now.minute + now.second / 60) * 6 - 90) * math.pi / 180;

    canvas.drawLine(
      center,
      center + Offset(math.cos(hourAngle), math.sin(hourAngle)) * (radius * 0.48),
      Paint()
        ..color = color
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      center,
      center + Offset(math.cos(minAngle), math.sin(minAngle)) * (radius * 0.7),
      Paint()
        ..color = color.withValues(alpha: 0.9)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _AnalogClockPainter oldDelegate) {
    return oldDelegate.now.minute != now.minute ||
        oldDelegate.now.second != now.second ||
        oldDelegate.color != color;
  }
}
