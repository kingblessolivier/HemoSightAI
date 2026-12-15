import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/pipeline/analyzer.dart';
import '../../core/pipeline/pipeline.dart';
import '../../core/theme/tokens.dart';
import 'analysing_screen.dart';
import 'child_form_screen.dart';

/// The worker drags a box around the pink inner eyelid (decision D5).
/// Pops with a list of problems when the photo must be retaken.
class CropScreen extends StatefulWidget {
  const CropScreen({super.key, required this.draft, required this.photo});
  final ScreeningDraft draft;
  final DecodedPhoto photo;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  Rect? _box; // in image pixels
  Offset? _start;

  Rect _fit(Size area) {
    final iw = widget.photo.image.width.toDouble(), ih = widget.photo.image.height.toDouble();
    final s = math.min(area.width / iw, area.height / ih);
    final w = iw * s, h = ih * s;
    return Rect.fromLTWH((area.width - w) / 2, (area.height - h) / 2, w, h);
  }

  Offset _toImage(Offset p, Rect shown) {
    final s = widget.photo.image.width / shown.width;
    return Offset(
      ((p.dx - shown.left) * s).clamp(0, widget.photo.image.width.toDouble()),
      ((p.dy - shown.top) * s).clamp(0, widget.photo.image.height.toDouble()),
    );
  }

  Future<void> _check() async {
    final b = _box!;
    final problems = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => AnalysingScreen(draft: widget.draft, photo: widget.photo.rgb, box: Box(b.left, b.top, b.width, b.height)),
      ),
    );
    if (problems != null && mounted) Navigator.pop(context, problems);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.brandNight,
      appBar: AppBar(
        backgroundColor: C.brandNight,
        foregroundColor: Colors.white,
        title: Text(context.t('crop_title'), style: const TextStyle(color: Colors.white)),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        actions: [
          if (_box != null)
            TextButton(
              onPressed: () => setState(() => _box = null),
              child: Text(context.t('crop_redo'), style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final shown = _fit(c.biggest);
                  final scale = shown.width / widget.photo.image.width;
                  final boxOnScreen = _box == null
                      ? null
                      : Rect.fromLTRB(
                          shown.left + _box!.left * scale,
                          shown.top + _box!.top * scale,
                          shown.left + _box!.right * scale,
                          shown.top + _box!.bottom * scale,
                        );
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (d) => setState(() {
                      _start = _toImage(d.localPosition, shown);
                      _box = Rect.fromPoints(_start!, _start!);
                    }),
                    onPanUpdate: (d) => setState(() => _box = Rect.fromPoints(_start!, _toImage(d.localPosition, shown))),
                    onPanEnd: (_) {
                      if (_box != null && (_box!.width < 8 || _box!.height < 8)) setState(() => _box = null);
                      HapticFeedback.selectionClick();
                    },
                    child: Stack(
                      children: [
                        Positioned.fromRect(
                          rect: shown,
                          child: RawImage(image: widget.photo.image, fit: BoxFit.fill),
                        ),
                        if (boxOnScreen != null) Positioned.fill(child: CustomPaint(painter: _BoxPainter(boxOnScreen, shown))),
                        if (_box == null)
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(gradient: C.heroGradient, borderRadius: BorderRadius.circular(40), boxShadow: Shadows.hero),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.gesture_rounded, color: Colors.white, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.t('crop_hint_empty'),
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(S.xl, S.lg, S.xl, S.lg),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: S.sm),
                        side: const BorderSide(color: Colors.white24, width: 1.5),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text(context.t('new_photo'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: S.md),
                  Expanded(
                    flex: 3,
                    child: FilledButton(
                      onPressed: _box == null ? null : _check,
                      style: FilledButton.styleFrom(disabledBackgroundColor: Colors.white12, disabledForegroundColor: Colors.white38),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.auto_awesome_rounded, size: 20),
                          const SizedBox(width: S.sm),
                          Text(context.t('check_now')),
                        ],
                      ),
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
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.box, this.image);
  final Rect box, image;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(image)
      ..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(10)));
    canvas.drawPath(shade, Paint()..color = Colors.black.withValues(alpha: 0.55));
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(10)),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    final corner = Paint()
      ..color = C.accent
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const l = 18.0;
    for (final (p, dx, dy) in [(box.topLeft, 1.0, 1.0), (box.topRight, -1.0, 1.0), (box.bottomLeft, 1.0, -1.0), (box.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(p, p + Offset(l * dx, 0), corner);
      canvas.drawLine(p, p + Offset(0, l * dy), corner);
    }
  }

  @override
  bool shouldRepaint(covariant _BoxPainter old) => old.box != box || old.image != image;
}
