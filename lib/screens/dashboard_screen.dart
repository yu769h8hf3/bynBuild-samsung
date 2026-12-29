import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class DashboardScreen extends StatelessWidget {
  final ValueChanged<int> onNavigate;
  final VoidCallback onOpenSettings;
  final VoidCallback onActivateLock;
  final VoidCallback onLiveWallpaper;
  const DashboardScreen({super.key, required this.onNavigate, required this.onOpenSettings, required this.onActivateLock, required this.onLiveWallpaper});

  static const _bg = Color(0xFF100D20);
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final time = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final date = '${_weekday(now.weekday)}، ${now.day} ${_month(now.month)}';
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(children: [
        Positioned.fill(child: DecoratedBox(decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0.1, -0.5), radius: 1.15, colors: [Color(0xFF34204F), Color(0xFF17142B), _bg])))),
        Positioned(left: -100, top: 250, child: _glow(const Color(0xFF1E72FF), 190)),
        Positioned(right: -100, bottom: 80, child: _glow(const Color(0xFFB52AFF), 210)),
        SafeArea(child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: _glass(
            radius: 28, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              _roundIcon(Icons.settings_rounded, onOpenSettings),
              const Spacer(),
              const Text('استوديو القفل', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(width: 9),
              const Icon(Icons.lock_rounded, color: Color(0xFFC45AFF), size: 27),
              const Spacer(),
              Container(width: 58, height: 58, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFD56BFF), width: 2), boxShadow: [BoxShadow(color: const Color(0xFFB52AFF).withValues(alpha: .35), blurRadius: 14)]), child: ClipOval(child: Image.asset('assets/characters/anime_couple.gif', fit: BoxFit.cover))),
            ]),
          )),
          Expanded(child: SingleChildScrollView(physics: const BouncingScrollPhysics(), padding: const EdgeInsets.fromLTRB(18, 8, 18, 14), child: Column(children: [
            Container(width: double.infinity, constraints: const BoxConstraints(maxWidth: 390), padding: const EdgeInsets.all(7), decoration: BoxDecoration(borderRadius: BorderRadius.circular(40), gradient: const LinearGradient(colors: [Color(0xFF9A69FF), Color(0xFF273E9C), Color(0xFFB65AFF)]), boxShadow: [BoxShadow(color: const Color(0xFF8B4DFF).withValues(alpha: .28), blurRadius: 25, spreadRadius: 2)]), child: ClipRRect(borderRadius: BorderRadius.circular(34), child: Stack(children: [
              AspectRatio(aspectRatio: 9/16, child: Image.asset('assets/characters/anime_couple.gif', fit: BoxFit.cover, alignment: Alignment.topCenter)),
              Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .42), Colors.transparent, Colors.black.withValues(alpha: .12)])))),
              Positioned(top: 22, left: 0, right: 0, child: Column(children: [const Icon(Icons.lock_rounded, color: Colors.white, size: 25), const SizedBox(height: 10), Text(time, style: const TextStyle(color: Colors.white, fontSize: 55, fontWeight: FontWeight.w300, height: 1)), const SizedBox(height: 7), Text(date, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600))])),
              const Positioned(bottom: 14, left: 0, right: 0, child: Text('معاينة شاشة القفل', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black, blurRadius: 8)]))),
            ]))),
            const SizedBox(height: 16),
            Row(children: [Expanded(child: _gradientButton(Icons.image_rounded, 'خلفية حيّة', const [Color(0xFF8E20B7), Color(0xFF5C1A91)], onLiveWallpaper)), const SizedBox(width: 10), Expanded(child: _gradientButton(Icons.lock_rounded, 'تفعيل شاشة القفل', const [Color(0xFF1676D8), Color(0xFF273EAA)], onActivateLock))]),
            const SizedBox(height: 14),
            Row(children: [Expanded(child: _quickTile(Icons.palette_rounded, 'الخلفية', () => onNavigate(1))), const SizedBox(width: 8), Expanded(child: _quickTile(Icons.workspace_premium_rounded, 'الشعار', () => onNavigate(2))), const SizedBox(width: 8), Expanded(child: _quickTile(Icons.notifications_active_rounded, 'الإشعارات', () => onNavigate(2))), const SizedBox(width: 8), Expanded(child: _quickTile(Icons.access_time_filled_rounded, 'الساعة والمكان', () => onNavigate(2)))]),
            const SizedBox(height: 14),
            _glass(radius: 28, padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8), child: Row(children: [Expanded(child: _navShortcut(Icons.smart_toy_rounded, 'البوت', () => onNavigate(5), true)), _divider(), Expanded(child: _navShortcut(Icons.widgets_rounded, 'الويدجت', () => onNavigate(4))), _divider(), Expanded(child: _navShortcut(Icons.music_note_rounded, 'الأغاني', () => onNavigate(3))), _divider(), Expanded(child: _navShortcut(Icons.lock_rounded, 'القفل', () => onNavigate(2), true)), _divider(), Expanded(child: _navShortcut(Icons.photo_library_rounded, 'الخلفيات', () => onNavigate(1)))])),
          ]))),
        ])),
      ]),
    );
  }

  static Widget _glow(Color c, double size) => IgnorePointer(child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: c.withValues(alpha: .26), blurRadius: 90, spreadRadius: 25)])));
  static Widget _glass({required Widget child, required double radius, EdgeInsets padding = EdgeInsets.zero}) => ClipRRect(borderRadius: BorderRadius.circular(radius), child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(padding: padding, decoration: BoxDecoration(color: const Color(0xAA28213F), borderRadius: BorderRadius.circular(radius), border: Border.all(color: Colors.white.withValues(alpha: .17))), child: child)));
  static Widget _roundIcon(IconData icon, VoidCallback onTap) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(40), child: Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF7D68C7).withValues(alpha: .4), border: Border.all(color: Colors.white24)), child: Icon(icon, color: Colors.white, size: 27)));
  static Widget _gradientButton(IconData icon, String label, List<Color> colors, VoidCallback onTap) => Material(color: Colors.transparent, child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(28), child: Ink(decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white24), boxShadow: [BoxShadow(color: colors.first.withValues(alpha: .25), blurRadius: 15)]), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 17), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: Colors.white, size: 22), const SizedBox(width: 7), Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)))]))));
  static Widget _quickTile(IconData icon, String label, VoidCallback onTap) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(22), child: _glass(radius: 22, padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 3), child: Column(children: [Icon(icon, color: const Color(0xFFE9DFFF), size: 25), const SizedBox(height: 8), Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))])));
  static Widget _navShortcut(IconData icon, String label, VoidCallback onTap, [bool glow = false]) => InkWell(onTap: onTap, child: Column(children: [Icon(icon, color: glow ? const Color(0xFFD35CFF) : const Color(0xFFE4D9F5), size: 26), const SizedBox(height: 5), Text(label, style: TextStyle(color: glow ? const Color(0xFFF0C8FF) : Colors.white, fontWeight: FontWeight.w700, fontSize: 11))]));
  static Widget _divider() => Container(width: 1, height: 42, color: Colors.white24);
  static String _weekday(int d) => const ['','الاثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت','الأحد'][d];
  static String _month(int m) => const ['','يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'][m];
}
