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

    return LayoutBuilder(
      builder: (context, constraints) {
        final topPad =
            (constraints.maxHeight * config.clockY.clamp(0.04, 0.72));

        return ClipRRect(
          borderRadius: BorderRadius.circular(forExport ? 0 : 28),
          child: Stack(
            fit: StackFit.expand,
            children: [
              WallpaperView(item: wallpaper),
              Container(
                color: Colors.black.withValues(alpha: config.scrimOpacity),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                child: Column(
                  crossAxisAlignment: crossAlign,
                  children: [
                    if (!forExport)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'قفل الشاشة',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 9),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(Icons.signal_cellular_alt,
                                  color: Colors.white70, size: 11),
                              SizedBox(width: 3),
                              Icon(Icons.wifi, color: Colors.white70, size: 11),
                              SizedBox(width: 3),
                              Icon(Icons.battery_full,
                                  color: Colors.white70, size: 11),
                            ],
                          ),
                        ],
                      ),
                    SizedBox(height: topPad * 0.65),
                    if (config.showLogo)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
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
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (config.logoText.trim().isNotEmpty) ...[
                              const SizedBox(width: 5),
                              Text(
                                config.logoText,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: align,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _buildClock(clockColor),
                      ),
                    ),
                    if (config.showDate) ...[
                      const SizedBox(height: 4),
                      Text(
                        _arabicDate(now),
                        textAlign: config.clockAlign,
                        style: TextStyle(
                          color: clockColor.withValues(alpha: 0.90),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          shadows: const [
                            Shadow(blurRadius: 8, color: Colors.black54),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _buildNotifications(),
                    const Spacer(),
                    if (config.shortcuts != ShortcutPair.none)
                      _buildShortcuts(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildClock(Color color) {
    final hh = _pad(now.hour);
    final mm = _pad(now.minute);
    final ss = _pad(now.second);
    final sz = config.clockSize;
    final fullTime = config.showSeconds ? '$hh:$mm:$ss' : '$hh:$mm';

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
                  color: color.withValues(alpha: 0.82),
                  fontSize: sz * 0.32,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        );

      case LockClockStyle.horizontal:
        return Text(
          fullTime,
          maxLines: 1,
          style: TextStyle(
            color: color,
            fontSize: sz * 0.72,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            shadows: const [Shadow(blurRadius: 14, color: Colors.black54)],
          ),
        );

      case LockClockStyle.minimal:
        return Text(
          fullTime,
          maxLines: 1,
          style: TextStyle(
            color: color,
            fontSize: sz * 0.72,
            fontWeight: FontWeight.w200,
            letterSpacing: 3.5,
            shadows: const [Shadow(blurRadius: 10, color: Colors.black45)],
          ),
        );

      case LockClockStyle.neon:
        return Text(
          fullTime,
          maxLines: 1,
          style: TextStyle(
            color: Colors.white,
            fontSize: sz * 0.70,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            shadows: [
              Shadow(blurRadius: 18, color: color),
              Shadow(blurRadius: 34, color: color),
              Shadow(blurRadius: 8, color: color),
            ],
          ),
        );

      case LockClockStyle.analog:
        return SizedBox(
          width: sz * 1.65,
          height: sz * 1.65,
          child: CustomPaint(
            painter: _AnalogClockPainter(now: now, color: color),
          ),
        );

      case LockClockStyle.glassPill:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.36),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: color.withValues(alpha: 0.55), width: 1.4),
          ),
          child: Text(
            fullTime,
            maxLines: 1,
            style: TextStyle(
              color: color,
              fontSize: sz * 0.62,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

      case LockClockStyle.outlined:
        return Stack(
          children: [
            Text(
              fullTime,
              maxLines: 1,
              style: TextStyle(
                fontSize: sz * 0.72,
                fontWeight: FontWeight.w900,
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2.2
                  ..color = color,
              ),
            ),
            Text(
              fullTime,
              maxLines: 1,
              style: TextStyle(
                fontSize: sz * 0.72,
                fontWeight: FontWeight.w900,
                color: color.withValues(alpha: 0.12),
              ),
            ),
          ],
        );

      case LockClockStyle.serifClassic:
        return Text(
          fullTime,
          maxLines: 1,
          style: TextStyle(
            color: color,
            fontSize: sz * 0.72,
            fontFamily: 'serif',
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w600,
            shadows: const [Shadow(blurRadius: 14, color: Colors.black54)],
          ),
        );

      case LockClockStyle.boldSplit:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hh,
              style: TextStyle(
                color: color,
                fontSize: sz * 0.85,
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(blurRadius: 12, color: Colors.black45)],
              ),
            ),
            Container(
              width: 3,
              height: sz * 0.68,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Text(
              mm,
              style: TextStyle(
                color: color.withValues(alpha: 0.82),
                fontSize: sz * 0.85,
                fontWeight: FontWeight.w400,
                shadows: const [Shadow(blurRadius: 12, color: Colors.black45)],
              ),
            ),
          ],
        );

      case LockClockStyle.compactBadge:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.75), width: 1.5),
          ),
          child: Text(
            fullTime,
            maxLines: 1,
            style: TextStyle(
              color: Colors.white,
              fontSize: sz * 0.56,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: op),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 13),
            SizedBox(width: 8),
            Icon(Icons.mail_rounded, color: Colors.white, size: 13),
            SizedBox(width: 8),
            Icon(Icons.notifications_rounded, color: Colors.white, size: 13),
          ],
        ),
      );
    }

    if (config.notificationStyle == NotificationStyle.compact) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: op),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: const [
            Icon(Icons.notifications_active_rounded,
                color: Colors.white, size: 14),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'معاينة الإشعارات المدمجة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        _detailCard('الرسائل', 'معاينة شكل الإشعار المفصل', Icons.chat_rounded, op),
        const SizedBox(height: 5),
        _detailCard('البريد', 'هكذا ستظهر بطاقات الإشعارات', Icons.mail_rounded, op),
      ],
    );
  }

  Widget _detailCard(String title, String body, IconData icon, double op) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: op),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold)),
                Text(body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 9)),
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
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Icon(icon, color: Colors.white, size: 16),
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

    final hourAngle =
        ((now.hour % 12 + now.minute / 60) * 30 - 90) * math.pi / 180;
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
