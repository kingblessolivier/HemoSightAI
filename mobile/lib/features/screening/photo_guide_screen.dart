import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app_state.dart';
import '../../core/pipeline/analyzer.dart';
import '../../core/pipeline/pipeline.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/common.dart';
import 'child_form_screen.dart';
import 'crop_screen.dart';

class PhotoGuideScreen extends StatefulWidget {
  const PhotoGuideScreen({super.key, required this.draft, this.problems = const []});
  final ScreeningDraft draft;
  final List<String> problems; // from the last attempt, if it needs a retake

  @override
  State<PhotoGuideScreen> createState() => _PhotoGuideScreenState();
}

class _PhotoGuideScreenState extends State<PhotoGuideScreen> {
  bool _busy = false;
  late List<String> _problems = widget.problems;

  Future<void> _pick(ImageSource source) async {
    final app = context.app;
    app.suppressLock = true;
    XFile? file;
    try {
      file = await ImagePicker().pickImage(source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 95, requestFullMetadata: false);
    } finally {
      app.suppressLock = false;
    }
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    final bytes = await file.readAsBytes();
    // The photo is only kept in memory: delete the picker's temporary copy at once.
    try {
      await File(file.path).delete();
    } catch (_) {}
    DecodedPhoto? photo;
    try {
      photo = await decodePhoto(bytes);
    } on FormatException {
      photo = null;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (photo == null) {
      setState(() => _problems = [Problem.notAnImage]);
      return;
    }
    final problems = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => CropScreen(draft: widget.draft, photo: photo!),
      ),
    );
    if (problems != null && mounted) setState(() => _problems = problems);
  }

  @override
  Widget build(BuildContext context) {
    final attempt = widget.draft.retakes + 1;
    return Stack(
      children: [
        BrandPage(
          title: context.t('guide_title'),
          actions: [
            if (attempt > 1)
              Padding(
                padding: const EdgeInsets.only(right: S.md),
                child: Chip(
                  avatar: const Icon(Icons.refresh_rounded, size: 18, color: Colors.white),
                  label: Text(context.t('retake_count', args: {'n': attempt})),
                  labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                ),
              ),
          ],
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: _busy ? null : () => _pick(ImageSource.camera),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.photo_camera_outlined, size: 22),
                    const SizedBox(width: S.sm),
                    Text(context.t(_problems.isEmpty ? 'take_photo' : 'retake_btn')),
                  ],
                ),
              ),
              const SizedBox(height: S.xs),
              TextButton.icon(
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 22),
                label: Text(context.t('choose_gallery')),
              ),
            ],
          ),
          children: [
            if (_problems.isNotEmpty) ...[Reveal(child: _RetakeBanner(problems: _problems)), const SizedBox(height: S.lg)],
            Reveal(index: 1, child: _EyeIllustration()),
            const SizedBox(height: S.lg),
            Reveal(
              index: 2,
              child: Panel(
                padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.sm),
                child: Column(
                  children: [
                    _Tip(n: 1, icon: Icons.wb_sunny_outlined, title: context.t('tip_light')),
                    const Divider(indent: 60),
                    _Tip(n: 2, icon: Icons.touch_app_outlined, title: context.t('tip_pull')),
                    const Divider(indent: 60),
                    _Tip(n: 3, icon: Icons.center_focus_strong_outlined, title: context.t('tip_fill')),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_busy)
          Positioned.fill(
            child: Container(
              color: C.brandNight.withValues(alpha: 0.75),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                    const SizedBox(height: S.lg),
                    Text(
                      context.t('reading_photo'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RetakeBanner extends StatelessWidget {
  const _RetakeBanner({required this.problems});
  final List<String> problems;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(S.lg),
      decoration: BoxDecoration(
        color: C.warnBg,
        borderRadius: R.cardR,
        border: Border.all(color: C.warn.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.refresh_rounded, color: C.warn),
          const SizedBox(width: S.md),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('retake_title'), style: tt.titleSmall?.copyWith(color: C.warn)),
                  const SizedBox(height: S.xs),
                  for (final p in problems) Text('• ${context.t('p_$p')}', style: tt.bodyMedium?.copyWith(color: C.ink)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.n, required this.icon, required this.title});
  final int n;
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: S.md),
      child: Row(
        children: [
          IconBadge(icon),
          const SizedBox(width: S.lg),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          Text(
            '$n',
            style: const TextStyle(color: C.line, fontSize: 26, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Simple drawing of an eye with the lower lid pulled down and the pink rim highlighted.
class _EyeIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 190,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.surface, borderRadius: R.cardR, border: Border.all(color: C.line)),
      child: CustomPaint(painter: _EyePainter(), child: const SizedBox.expand()),
    );
  }
}

class _EyePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.36);
    final w = size.width * 0.5, h = size.height * 0.3;
    final eye = Path()
      ..moveTo(c.dx - w / 2, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - h, c.dx + w / 2, c.dy)
      ..quadraticBezierTo(c.dx, c.dy + h * 0.9, c.dx - w / 2, c.dy);
    canvas.drawPath(eye, Paint()..color = const Color(0xFFF8F4F0));
    canvas.drawCircle(c, h * 0.42, Paint()..color = const Color(0xFF6B4A2B));
    canvas.drawCircle(c, h * 0.2, Paint()..color = const Color(0xFF1B1B1B));
    canvas.drawCircle(c.translate(-h * 0.1, -h * 0.12), h * 0.07, Paint()..color = Colors.white);
    // pulled-down lower lid: pink conjunctiva crescent
    final rim = Path()
      ..moveTo(c.dx - w / 2 + 6, c.dy + 4)
      ..quadraticBezierTo(c.dx, c.dy + h * 0.95, c.dx + w / 2 - 6, c.dy + 4)
      ..quadraticBezierTo(c.dx, c.dy + h * 1.45, c.dx - w / 2 + 6, c.dy + 4);
    canvas.drawPath(rim, Paint()..color = const Color(0xFFE8788A));
    canvas.drawPath(
      eye,
      Paint()
        ..color = C.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    // finger
    final f = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, c.dy + h * 1.75), width: 46, height: 30), const Radius.circular(15));
    canvas.drawRRect(f, Paint()..color = const Color(0xFFC89A7A));
    // dashed box around the rim
    final box = Rect.fromLTRB(c.dx - w / 2 - 4, c.dy + h * 0.25, c.dx + w / 2 + 4, c.dy + h * 1.35);
    final p = Paint()
      ..color = C.brand
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    const dash = 8.0;
    void dashed(Offset a, Offset b) {
      final len = (b - a).distance;
      final dir = (b - a) / len;
      for (var d = 0.0; d < len; d += dash * 2) {
        canvas.drawLine(a + dir * d, a + dir * (d + dash).clamp(0, len), p);
      }
    }

    dashed(box.topLeft, box.topRight);
    dashed(box.topRight, box.bottomRight);
    dashed(box.bottomRight, box.bottomLeft);
    dashed(box.bottomLeft, box.topLeft);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
