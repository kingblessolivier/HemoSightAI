import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/pipeline/analyzer.dart';
import '../../core/pipeline/eyelid.dart';
import '../../core/pipeline/pipeline.dart';
import '../../core/theme/tokens.dart';
import 'analysing_screen.dart';
import 'child_form_screen.dart';

enum _Mode { finding, found, manual }

/// The eyelid finder marks the inner eyelid; the worker confirms it or draws a box instead.
/// Pops with a list of problems when the photo must be retaken.
class CropScreen extends StatefulWidget {
  const CropScreen({super.key, required this.draft, required this.photo});
  final ScreeningDraft draft;
  final DecodedPhoto photo;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> with SingleTickerProviderStateMixin {
  late final _scan = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  _Mode _mode = _Mode.finding;
  Uint8List? _mask;
  ui.Image? _overlay;
  Rect? _found; // box around the found eyelid, image pixels
  double _confidence = 0;
  bool _notFound = false;
  Rect? _box; // drawn box, image pixels
  Offset? _start;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _find());
  }

  @override
  void dispose() {
    _scan.dispose();
    _overlay?.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final rgb = widget.photo.rgb;
    final started = DateTime.now();
    (Uint8List?, double) r;
    try {
      r = await context.app.finder.find(rgb);
    } catch (_) {
      r = (null, 0.0);
    }
    final (m, conf) = r;
    ui.Image? overlay;
    Rect? found;
    if (m != null) {
      final w = rgb.width, h = rgb.height;
      final (x0, y0, x1, y1) = expandBox(m, w, h, 0.08);
      found = Rect.fromLTRB(x0.toDouble(), y0.toDouble(), x1.toDouble(), y1.toDouble());
      final rgba = await Isolate.run(() => _overlayPixels(m, w, h));
      final c = Completer<ui.Image>();
      ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
      overlay = await c.future;
    }
    final wait = 900 - DateTime.now().difference(started).inMilliseconds; // let the scan read as a step
    if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
    if (!mounted) {
      overlay?.dispose();
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _mask = m;
      _overlay = overlay;
      _found = found;
      _confidence = conf;
      _notFound = m == null;
      _mode = m == null ? _Mode.manual : _Mode.found;
    });
    _scan.stop();
  }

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

  Rect _onScreen(Rect r, Rect shown) {
    final s = shown.width / widget.photo.image.width;
    return Rect.fromLTRB(shown.left + r.left * s, shown.top + r.top * s, shown.left + r.right * s, shown.top + r.bottom * s);
  }

  Future<void> _check() async {
    final b = _mode == _Mode.manual ? _box : null;
    final problems = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => AnalysingScreen(
          draft: widget.draft,
          photo: widget.photo.rgb,
          box: b == null ? null : Box(b.left, b.top, b.width, b.height),
          eyelid: b == null ? _mask : null,
        ),
      ),
    );
    if (problems != null && mounted) Navigator.pop(context, problems);
  }

  void _setMode(_Mode m) {
    HapticFeedback.selectionClick();
    setState(() {
      _mode = m;
      _box = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final canCheck = _mode == _Mode.found || (_mode == _Mode.manual && _box != null);
    return Scaffold(
      backgroundColor: C.brandNight,
      appBar: AppBar(
        backgroundColor: C.brandNight,
        foregroundColor: Colors.white,
        title: Text(context.t(_mode == _Mode.manual ? 'crop_title' : 'eye_title'), style: const TextStyle(color: Colors.white)),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        actions: [
          if (_mode == _Mode.manual && _box != null)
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
                  final manual = _mode == _Mode.manual;
                  final boxOnScreen = _box == null ? null : _onScreen(_box!, shown);
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: !manual
                        ? null
                        : (d) => setState(() {
                            _start = _toImage(d.localPosition, shown);
                            _box = Rect.fromPoints(_start!, _start!);
                          }),
                    onPanUpdate: !manual ? null : (d) => setState(() => _box = Rect.fromPoints(_start!, _toImage(d.localPosition, shown))),
                    onPanEnd: !manual
                        ? null
                        : (_) {
                            if (_box != null && (_box!.width < 8 || _box!.height < 8)) setState(() => _box = null);
                            HapticFeedback.selectionClick();
                          },
                    child: Stack(
                      children: [
                        Positioned.fromRect(
                          rect: shown,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedOpacity(
                              duration: M.med,
                              opacity: _mode == _Mode.finding ? 0.7 : 1,
                              child: RawImage(image: widget.photo.image, fit: BoxFit.fill),
                            ),
                          ),
                        ),
                        if (_overlay != null)
                          Positioned.fromRect(
                            rect: shown,
                            child: IgnorePointer(
                              child: AnimatedOpacity(
                                duration: M.slow,
                                curve: M.curve,
                                opacity: _mode == _Mode.found ? 1 : 0,
                                child: RawImage(image: _overlay, fit: BoxFit.fill),
                              ),
                            ),
                          ),
                        if (_mode == _Mode.found && _found != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: TweenAnimationBuilder<Rect?>(
                                tween: RectTween(begin: shown.deflate(12), end: _onScreen(_found!, shown)),
                                duration: M.slow,
                                curve: M.emphasized,
                                builder: (_, r, _) => CustomPaint(painter: _Corners(r!, shade: null)),
                              ),
                            ),
                          ),
                        if (_mode == _Mode.finding)
                          Positioned.fromRect(
                            rect: shown,
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: _scan,
                                builder: (_, _) => CustomPaint(painter: _ScanPainter(_scan.value)),
                              ),
                            ),
                          ),
                        if (boxOnScreen != null) Positioned.fill(child: CustomPaint(painter: _Corners(boxOnScreen, shade: shown))),
                        if (manual && _box == null)
                          Center(
                            child: _Hint(icon: Icons.gesture_rounded, text: context.t('crop_hint_empty')),
                          ),
                        if (_mode == _Mode.finding)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: S.xl,
                            child: Center(child: _Hint(text: context.t('eye_finding'), busy: true)),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            AnimatedSize(
              duration: M.med,
              curve: M.curve,
              child: _mode == _Mode.finding
                  ? const SizedBox(height: S.lg)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, 0),
                      child: _StatusCard(
                        key: ValueKey('$_mode$_notFound'),
                        icon: _mode == _Mode.found
                            ? Icons.check_circle_rounded
                            : _notFound
                            ? Icons.search_off_rounded
                            : Icons.crop_free_rounded,
                        color: _mode == _Mode.found ? C.ok : (_notFound ? C.warn : C.brand),
                        title: context.t(_mode == _Mode.found ? 'eye_found' : (_notFound ? 'eye_not_found' : 'crop_title')),
                        sub: context.t(_mode == _Mode.found ? 'eye_found_sub' : (_notFound ? 'eye_not_found_sub' : 'crop_body')),
                        badge: _mode == _Mode.found ? '${(_confidence * 100).round()}% ${context.t('eye_sure')}' : null,
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.lg),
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
                      onPressed: switch (_mode) {
                        _Mode.finding => () => Navigator.pop(context),
                        _Mode.found => () => _setMode(_Mode.manual),
                        _Mode.manual => _mask != null ? () => _setMode(_Mode.found) : () => Navigator.pop(context),
                      },
                      child: Text(
                        context.t(switch (_mode) {
                          _Mode.found => 'eye_draw',
                          _Mode.manual when _mask != null => 'eye_auto',
                          _ => 'new_photo',
                        }),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: S.md),
                  Expanded(
                    flex: 3,
                    child: FilledButton(
                      onPressed: canCheck ? _check : null,
                      style: FilledButton.styleFrom(disabledBackgroundColor: Colors.white12, disabledForegroundColor: Colors.white38),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.auto_awesome_rounded, size: 20),
                          const SizedBox(width: S.sm),
                          Flexible(child: Text(context.t('check_now'), maxLines: 1, overflow: TextOverflow.ellipsis)),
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

/// Found eyelid as an image: soft brand tint inside, white outline.
Uint8List _overlayPixels(Uint8List m, int w, int h) {
  final out = Uint8List(w * h * 4);
  final r = math.max(2, (math.max(w, h) / 400).round());
  bool on(int x, int y) => x >= 0 && y >= 0 && x < w && y < h && m[y * w + x] == 1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (m[y * w + x] == 0) continue;
      final edge = !on(x - r, y) || !on(x + r, y) || !on(x, y - r) || !on(x, y + r);
      final i = (y * w + x) * 4;
      if (edge) {
        out[i] = out[i + 1] = out[i + 2] = out[i + 3] = 255;
      } else {
        out[i] = 0x4F;
        out[i + 1] = 0x6C;
        out[i + 2] = 0xFF;
        out[i + 3] = 90;
      }
    }
  }
  return out;
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, this.icon, this.busy = false});
  final String text;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(color: C.brand, borderRadius: BorderRadius.circular(40), boxShadow: Shadows.hero),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy)
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          else if (icon != null)
            Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({super.key, required this.icon, required this.color, required this.title, required this.sub, this.badge});
  final IconData icon;
  final Color color;
  final String title, sub;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: M.med,
      curve: M.curve,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
      ),
      child: Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: R.cardR,
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: S.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
                          child: Text(badge!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(color: C.onDark2, fontSize: 13.5, height: 1.3)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanPainter extends CustomPainter {
  _ScanPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * (0.5 - 0.5 * math.cos(t * 2 * math.pi));
    final band = Rect.fromLTWH(0, y - 60, size.width, 120);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [C.brandBright.withValues(alpha: 0), C.brandBright.withValues(alpha: 0.35), C.brandBright.withValues(alpha: 0)],
        ).createShader(band),
    );
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _ScanPainter old) => old.t != t;
}

class _Corners extends CustomPainter {
  _Corners(this.box, {this.shade});
  final Rect box;
  final Rect? shade; // dim the photo outside the box (drawn box only)

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(box, const Radius.circular(10));
    if (shade != null) {
      final p = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(shade!)
        ..addRRect(rr);
      canvas.drawPath(p, Paint()..color = Colors.black.withValues(alpha: 0.55));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    final corner = Paint()
      ..color = C.accent
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final l = math.min(18.0, math.min(box.width, box.height) / 3);
    for (final (p, dx, dy) in [(box.topLeft, 1.0, 1.0), (box.topRight, -1.0, 1.0), (box.bottomLeft, 1.0, -1.0), (box.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(p, p + Offset(l * dx, 0), corner);
      canvas.drawLine(p, p + Offset(0, l * dy), corner);
    }
  }

  @override
  bool shouldRepaint(covariant _Corners old) => old.box != box || old.shade != shade;
}
