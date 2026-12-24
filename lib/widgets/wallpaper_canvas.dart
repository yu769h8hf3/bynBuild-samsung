import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_models.dart';

class WallpaperView extends StatelessWidget {
  final WallpaperItem item;
  final BoxFit fit;

  const WallpaperView({
    super.key,
    required this.item,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (item.localPath != null && File(item.localPath!).existsSync()) {
      return Image.file(
        File(item.localPath!),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _errorBox('تعذّر عرض الصورة'),
      );
    }

    if (item.remoteUrl != null) {
      return Image.network(
        item.remoteUrl!,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            color: const Color(0xFF14141E),
            alignment: Alignment.center,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              value: progress.expectedTotalBytes != null
                  ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                  : null,
            ),
          );
        },
        errorBuilder: (_, __, ___) => _errorBox('لا يوجد إنترنت'),
      );
    }

    return CustomPaint(
      painter: ProceduralWallpaperPainter(item.presetKey ?? 'gen_midnight'),
      size: Size.infinite,
    );
  }

  Widget _errorBox(String label) {
    return Container(
      color: const Color(0xFF181824),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, color: Colors.white54, size: 24),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class ProceduralWallpaperPainter extends CustomPainter {
  final String presetKey;

  ProceduralWallpaperPainter(this.presetKey);

  @override
  void paint(Canvas canvas, Size size) {
    switch (presetKey) {
      case 'gen_midnight':
        _paintMidnight(canvas, size);
        break;
      case 'gen_nebula':
        _paintNebula(canvas, size);
        break;
      case 'gen_aurora':
        _paintAurora(canvas, size);
        break;
      case 'gen_sunset':
        _paintSunset(canvas, size);
        break;
      case 'gen_geometric':
        _paintGeometric(canvas, size);
        break;
      case 'gen_ocean':
        _paintOcean(canvas, size);
        break;
      case 'anime_sakura':
        _paintAnimeSakura(canvas, size);
        break;
      case 'anime_tokyo':
        _paintAnimeTokyo(canvas, size);
        break;
      case 'anime_fuji':
        _paintAnimeFuji(canvas, size);
        break;
      case 'anime_clouds':
        _paintAnimeClouds(canvas, size);
        break;
      case 'anime_aura':
        _paintAnimeAura(canvas, size);
        break;
      case 'anime_eclipse':
        _paintAnimeEclipse(canvas, size);
        break;
      default:
        _paintMidnight(canvas, size);
    }
  }

  void _fillGradient(Canvas canvas, Size size, List<Color> colors,
      {Alignment begin = Alignment.topCenter, Alignment end = Alignment.bottomCenter}) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = LinearGradient(begin: begin, end: end, colors: colors)
          .createShader(rect);
    canvas.drawRect(rect, paint);
  }

  void _glowCircle(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  void _drawStars(Canvas canvas, Size size, int count, int seed) {
    final rnd = math.Random(seed);
    final paint = Paint();
    for (int i = 0; i < count; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height * 0.72;
      final r = rnd.nextDouble() * (size.width * 0.0045) + 0.6;
      paint.color = Colors.white.withValues(alpha: 0.25 + rnd.nextDouble() * 0.65);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  void _paintMidnight(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF04050A),
      const Color(0xFF0B1024),
      const Color(0xFF05060C),
    ]);
    _glowCircle(canvas, Offset(size.width * 0.2, size.height * 0.25),
        size.width * 0.65, const Color(0x665B21B6));
    _glowCircle(canvas, Offset(size.width * 0.85, size.height * 0.68),
        size.width * 0.7, const Color(0x552563EB));
    _glowCircle(canvas, Offset(size.width * 0.5, size.height * 0.52),
        size.width * 0.45, const Color(0x3306B6D4));
    _drawStars(canvas, size, 90, 11);
  }

  void _paintNebula(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF100720),
      const Color(0xFF280F4A),
      const Color(0xFF090D24),
    ], begin: Alignment.topLeft, end: Alignment.bottomRight);
    _glowCircle(canvas, Offset(size.width * 0.75, size.height * 0.22),
        size.width * 0.6, const Color(0x88EC4899));
    _glowCircle(canvas, Offset(size.width * 0.25, size.height * 0.52),
        size.width * 0.72, const Color(0x887C3AED));
    _glowCircle(canvas, Offset(size.width * 0.6, size.height * 0.82),
        size.width * 0.55, const Color(0x7738BDF8));
    _drawStars(canvas, size, 140, 29);
  }

  void _paintAurora(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF04101C),
      const Color(0xFF0A2438),
      const Color(0xFF030B14),
    ]);
    final wavePaint = Paint()..style = PaintingStyle.fill;
    final colors = [
      const Color(0x5510B981),
      const Color(0x4434D399),
      const Color(0x4422D3EE),
    ];
    for (int w = 0; w < 3; w++) {
      final path = Path();
      final baseY = size.height * (0.28 + w * 0.14);
      path.moveTo(0, baseY);
      for (double x = 0; x <= size.width; x += size.width / 20) {
        final y = baseY + math.sin(x / size.width * math.pi * 2 + w * 1.4) * (size.height * 0.06);
        path.lineTo(x, y);
      }
      path.lineTo(size.width, baseY + size.height * 0.18);
      path.lineTo(0, baseY + size.height * 0.18);
      path.close();
      wavePaint.color = colors[w];
      canvas.drawPath(path, wavePaint);
    }
    _drawStars(canvas, size, 80, 7);
    final hill = Path()
      ..moveTo(0, size.height * 0.82)
      ..quadraticBezierTo(size.width * 0.3, size.height * 0.72, size.width * 0.6, size.height * 0.84)
      ..quadraticBezierTo(size.width * 0.82, size.height * 0.76, size.width, size.height * 0.8)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF02080E));
  }

  void _paintSunset(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF1E1B4B),
      const Color(0xFF9D174D),
      const Color(0xFFEA580C),
      const Color(0xFFFBBF24),
    ]);
    final sunCenter = Offset(size.width * 0.5, size.height * 0.58);
    _glowCircle(canvas, sunCenter, size.width * 0.52, const Color(0x88FDE68A));
    canvas.drawCircle(
      sunCenter,
      size.width * 0.19,
      Paint()..color = const Color(0xFFFEF3C7),
    );
    _drawMountainLayer(canvas, size, 0.72, 0.09, const Color(0xFF4C1D45));
    _drawMountainLayer(canvas, size, 0.82, 0.06, const Color(0xFF1E0B24));
  }

  void _paintGeometric(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF0F172A),
      const Color(0xFF1E293B),
      const Color(0xFF0B1120),
    ]);
    final paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 6; i++) {
      final path = Path()
        ..moveTo(size.width * (i * 0.2 - 0.1), size.height)
        ..lineTo(size.width * (i * 0.24 + 0.18), size.height * (0.2 + (i % 3) * 0.18))
        ..lineTo(size.width * (i * 0.2 + 0.45), size.height)
        ..close();
      paint.color = (i.isEven ? const Color(0xFF38BDF8) : const Color(0xFF818CF8))
          .withValues(alpha: 0.10 + i * 0.025);
      canvas.drawPath(path, paint);
    }
    _glowCircle(canvas, Offset(size.width * 0.5, size.height * 0.3),
        size.width * 0.5, const Color(0x336366F1));
  }

  void _paintOcean(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF02111D),
      const Color(0xFF064E78),
      const Color(0xFF0284C7),
      const Color(0xFF082F49),
    ]);
    _glowCircle(canvas, Offset(size.width * 0.5, size.height * 0.15),
        size.width * 0.65, const Color(0x557DD3FC));
    final paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 4; i++) {
      final path = Path();
      final y0 = size.height * (0.52 + i * 0.11);
      path.moveTo(0, y0);
      for (double x = 0; x <= size.width; x += size.width / 24) {
        final y = y0 + math.sin(x / size.width * math.pi * 2 + i * 1.1) * (size.height * 0.032);
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
      path.close();
      paint.color = Color.lerp(const Color(0xFF0369A1), const Color(0xFF020F1A), i / 3)!
          .withValues(alpha: 0.72);
      canvas.drawPath(path, paint);
    }
  }

  void _paintAnimeSakura(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF0F1028),
      const Color(0xFF2B1B4E),
      const Color(0xFF7B2C5D),
      const Color(0xFF241132),
    ]);
    _drawStars(canvas, size, 95, 51);
    final moonCenter = Offset(size.width * 0.52, size.height * 0.34);
    _glowCircle(canvas, moonCenter, size.width * 0.48, const Color(0x66F9A8D4));
    canvas.drawCircle(moonCenter, size.width * 0.21,
        Paint()..color = const Color(0xFFFFE4EC));

    // غصن شجرة الساكورا
    final branchPaint = Paint()
      ..color = const Color(0xFF1A0E24)
      ..strokeWidth = size.width * 0.022
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final branch = Path()
      ..moveTo(size.width * 1.05, size.height * 0.22)
      ..quadraticBezierTo(size.width * 0.65, size.height * 0.28, size.width * 0.28, size.height * 0.16);
    canvas.drawPath(branch, branchPaint);

    // بتلات الساكورا المتساقطة
    final rnd = math.Random(99);
    final petalPaint = Paint();
    for (int i = 0; i < 42; i++) {
      final px = rnd.nextDouble() * size.width;
      final py = rnd.nextDouble() * size.height;
      final pr = size.width * (0.011 + rnd.nextDouble() * 0.014);
      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(rnd.nextDouble() * math.pi);
      petalPaint.color = i.isEven
          ? const Color(0xFFFBCFE8).withValues(alpha: 0.78)
          : const Color(0xFFF472B6).withValues(alpha: 0.65);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: pr * 1.9, height: pr), petalPaint);
      canvas.restore();
    }
    _drawMountainLayer(canvas, size, 0.80, 0.08, const Color(0xFF180D26));
  }

  void _paintAnimeTokyo(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF0B0A22),
      const Color(0xFF31104C),
      const Color(0xFFDB2777),
      const Color(0xFF0F172A),
    ]);
    _glowCircle(canvas, Offset(size.width * 0.5, size.height * 0.55),
        size.width * 0.7, const Color(0x66EC4899));
    _glowCircle(canvas, Offset(size.width * 0.2, size.height * 0.72),
        size.width * 0.45, const Color(0x5522D3EE));
    _drawStars(canvas, size, 65, 34);

    // ناطحات سحاب نيون
    final rnd = math.Random(44);
    final buildingPaint = Paint()..color = const Color(0xFF090914);
    final windowPaint = Paint();
    double x = 0;
    while (x < size.width) {
      final w = size.width * (0.09 + rnd.nextDouble() * 0.11);
      final h = size.height * (0.18 + rnd.nextDouble() * 0.28);
      final rect = Rect.fromLTWH(x, size.height - h, w - 2, h);
      canvas.drawRect(rect, buildingPaint);
      for (double wy = size.height - h + 14; wy < size.height - 20; wy += 18) {
        for (double wx = x + 6; wx < x + w - 10; wx += 14) {
          if (rnd.nextDouble() > 0.48) {
            windowPaint.color = rnd.nextBool()
                ? const Color(0xCC22D3EE)
                : const Color(0xCCF472B6);
            canvas.drawRect(Rect.fromLTWH(wx, wy, 6, 8), windowPaint);
          }
        }
      }
      x += w;
    }
  }

  void _paintAnimeFuji(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF1E3A8A),
      const Color(0xFF7C3AED),
      const Color(0xFFFB7185),
      const Color(0xFFFED7AA),
    ]);
    final sunCenter = Offset(size.width * 0.5, size.height * 0.43);
    canvas.drawCircle(sunCenter, size.width * 0.17, Paint()..color = const Color(0xFFDC2626));

    // جبل فوجي
    final fuji = Path()
      ..moveTo(size.width * 0.0, size.height * 0.78)
      ..lineTo(size.width * 0.42, size.height * 0.49)
      ..lineTo(size.width * 0.58, size.height * 0.49)
      ..lineTo(size.width, size.height * 0.78)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fuji, Paint()..color = const Color(0xFF1E1B4B));

    final snowCap = Path()
      ..moveTo(size.width * 0.42, size.height * 0.49)
      ..lineTo(size.width * 0.58, size.height * 0.49)
      ..lineTo(size.width * 0.65, size.height * 0.58)
      ..lineTo(size.width * 0.56, size.height * 0.56)
      ..lineTo(size.width * 0.5, size.height * 0.60)
      ..lineTo(size.width * 0.44, size.height * 0.56)
      ..lineTo(size.width * 0.35, size.height * 0.58)
      ..close();
    canvas.drawPath(snowCap, Paint()..color = const Color(0xFFF8FAFC));

    // بوابة توري يابانية بسيطة
    final torii = Paint()..color = const Color(0xFF991B1B);
    final tx = size.width * 0.5;
    final ty = size.height * 0.80;
    canvas.drawRect(Rect.fromCenter(center: Offset(tx, ty - size.height * 0.055), width: size.width * 0.34, height: size.height * 0.018), torii);
    canvas.drawRect(Rect.fromCenter(center: Offset(tx, ty - size.height * 0.025), width: size.width * 0.28, height: size.height * 0.012), torii);
    canvas.drawRect(Rect.fromLTWH(tx - size.width * 0.11, ty - size.height * 0.045, size.width * 0.024, size.height * 0.16), torii);
    canvas.drawRect(Rect.fromLTWH(tx + size.width * 0.086, ty - size.height * 0.045, size.width * 0.024, size.height * 0.16), torii);
  }

  void _paintAnimeClouds(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF0EA5E9),
      const Color(0xFF38BDF8),
      const Color(0xFFBAE6FD),
      const Color(0xFFFDE68A),
    ]);
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.90);
    final shadowPaint = Paint()..color = const Color(0xFF93C5FD).withValues(alpha: 0.55);
    final clusters = [
      Offset(size.width * 0.22, size.height * 0.62),
      Offset(size.width * 0.55, size.height * 0.56),
      Offset(size.width * 0.85, size.height * 0.65),
      Offset(size.width * 0.35, size.height * 0.72),
      Offset(size.width * 0.72, size.height * 0.75),
    ];
    for (final c in clusters) {
      final r = size.width * 0.14;
      canvas.drawCircle(c.translate(0, r * 0.22), r * 1.05, shadowPaint);
      canvas.drawCircle(c, r, cloudPaint);
      canvas.drawCircle(c.translate(-r * 0.7, r * 0.2), r * 0.7, cloudPaint);
      canvas.drawCircle(c.translate(r * 0.7, r * 0.22), r * 0.75, cloudPaint);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.76, size.width, size.height * 0.24),
      Paint()..color = Colors.white.withValues(alpha: 0.88),
    );
  }

  void _paintAnimeAura(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF0A0812),
      const Color(0xFF1F1707),
      const Color(0xFF09070F),
    ]);
    final center = Offset(size.width * 0.5, size.height * 0.5);
    _glowCircle(canvas, center, size.width * 0.75, const Color(0x88F59E0B));
    _glowCircle(canvas, center, size.width * 0.42, const Color(0xAAFEF08A));
    final rayPaint = Paint()
      ..color = const Color(0x44FDE047)
      ..strokeWidth = size.width * 0.012
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < 16; i++) {
      final angle = i * (math.pi * 2 / 16);
      final p1 = center + Offset(math.cos(angle), math.sin(angle)) * (size.width * 0.12);
      final p2 = center + Offset(math.cos(angle), math.sin(angle)) * (size.width * 0.85);
      canvas.drawLine(p1, p2, rayPaint);
    }
  }

  void _paintAnimeEclipse(Canvas canvas, Size size) {
    _fillGradient(canvas, size, [
      const Color(0xFF050206),
      const Color(0xFF28070E),
      const Color(0xFF090206),
    ]);
    final center = Offset(size.width * 0.5, size.height * 0.42);
    _glowCircle(canvas, center, size.width * 0.55, const Color(0xAAEF4444));
    canvas.drawCircle(center, size.width * 0.22, Paint()..color = const Color(0xFFDC2626));
    canvas.drawCircle(center, size.width * 0.20, Paint()..color = const Color(0xFF070204));
    _drawMountainLayer(canvas, size, 0.78, 0.10, const Color(0xFF0D0407));
    _drawStars(canvas, size, 60, 77);
  }

  void _drawMountainLayer(
      Canvas canvas, Size size, double baseFrac, double peakAmp, Color color) {
    final path = Path()..moveTo(0, size.height * baseFrac);
    path.lineTo(size.width * 0.22, size.height * (baseFrac - peakAmp));
    path.lineTo(size.width * 0.48, size.height * (baseFrac + 0.02));
    path.lineTo(size.width * 0.74, size.height * (baseFrac - peakAmp * 1.15));
    path.lineTo(size.width, size.height * (baseFrac - 0.01));
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant ProceduralWallpaperPainter oldDelegate) {
    return oldDelegate.presetKey != presetKey;
  }
}
