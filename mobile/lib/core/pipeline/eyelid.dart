// Eyelid finder: Dart port of src/hemosight/eyelid.py (pixel work only; the ONNX model runs in
// model/eyelid_finder.dart). Pure Dart so it runs in a background isolate and in tests.
import 'dart:math' as math;
import 'dart:typed_data';

import 'image_ops.dart';

const eyelidSize = 320;
const eyelidMargin = 0.25;
const eyelidMinShare = 0.002;
const eyelidMinConfidence = 0.6;

/// Square model input (eyelidSize^2 * 3 floats, 0-255) and the scale used.
class Letterbox {
  Letterbox(this.input, this.scale);
  final Float32List input;
  final double scale;
}

/// eyelid.letterbox: long side to 320, black padding bottom/right.
Letterbox letterbox(Rgb img) {
  final s = eyelidSize / math.max(img.width, img.height);
  final nw = math.max(1, pyRound(img.width * s)), nh = math.max(1, pyRound(img.height * s));
  final small = s < 1 ? resizeArea(img, nw, nh) : resizeLinear(img, nw, nh);
  final out = Float32List(eyelidSize * eyelidSize * 3);
  for (var y = 0; y < nh; y++) {
    for (var x = 0; x < nw * 3; x++) {
      out[y * eyelidSize * 3 + x] = small.pixels[y * nw * 3 + x].toDouble();
    }
  }
  return Letterbox(out, s);
}

/// Probability map back at the image size: eyelid.unletterbox(sigmoid(logits)).
Float32List unletterbox(Float32List logits, int w, int h, double s) {
  final nw = math.max(1, pyRound(w * s)), nh = math.max(1, pyRound(h * s));
  final p = Float32List(nw * nh);
  for (var y = 0; y < nh; y++) {
    for (var x = 0; x < nw; x++) {
      p[y * nw + x] = 1 / (1 + math.exp(-logits[y * eyelidSize + x]));
    }
  }
  return resizeLinearFloat(p, nw, nh, w, h);
}

/// Largest region with probability > 0.5 (0/1 mask).
Uint8List bestRegion(Float32List prob, int w, int h) {
  final m = Uint8List(prob.length);
  for (var i = 0; i < m.length; i++) {
    m[i] = prob[i] > 0.5 ? 1 : 0;
  }
  return largestComponent(m, w, h);
}

double share(Uint8List m) {
  var n = 0;
  for (final v in m) {
    n += v;
  }
  return n / m.length;
}

/// eyelid.expand_box: box around the mask plus 25% (+8 px) on each side, as (x0, y0, x1, y1).
(int, int, int, int) expandBox(Uint8List m, int w, int h, [double margin = eyelidMargin]) {
  var x0 = w, y0 = h, x1 = -1, y1 = -1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (m[y * w + x] == 0) continue;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
    }
  }
  x1++;
  y1++;
  final my = ((y1 - y0) * margin).toInt() + 8, mx = ((x1 - x0) * margin).toInt() + 8;
  return (math.max(0, x0 - mx), math.max(0, y0 - my), math.min(w, x1 + mx), math.min(h, y1 + my));
}

Uint8List cropMask(Uint8List m, int w, int x0, int y0, int cw, int ch) {
  final out = Uint8List(cw * ch);
  for (var y = 0; y < ch; y++) {
    out.setRange(y * cw, (y + 1) * cw, m, (y0 + y) * w + x0);
  }
  return out;
}

/// Second pass result pasted back into the photo; confidence = mean probability inside it.
(Uint8List, double) pasteBack(Float32List prob, int cw, int ch, int x0, int y0, int w, int h) {
  final inner = bestRegion(prob, cw, ch);
  final m = Uint8List(w * h);
  var sum = 0.0, n = 0;
  for (var y = 0; y < ch; y++) {
    for (var x = 0; x < cw; x++) {
      if (inner[y * cw + x] == 0) continue;
      m[(y0 + y) * w + x0 + x] = 1;
      sum += prob[y * cw + x];
      n++;
    }
  }
  return (m, n == 0 ? 0.0 : sum / n);
}

Future<T> _inline<T>(T Function() f) async => f();

/// The whole of eyelid.find_eyelid with the model given as [run] (letter-boxed input -> logits).
/// [off] runs the pixel steps (Isolate.run in the app).
Future<(Uint8List?, double)> findEyelid(
  Rgb rgb,
  Future<Float32List> Function(Float32List) run, {
  Future<T> Function<T>(T Function()) off = _inline,
}) async {
  final w = rgb.width, h = rgb.height;
  final lb1 = await off(() => letterbox(rgb));
  final l1 = await run(lb1.input);
  final m1 = await off(() => bestRegion(unletterbox(l1, w, h, lb1.scale), w, h));
  if (share(m1) < eyelidMinShare) return (null, 0.0);
  final (x0, y0, x1, y1) = expandBox(m1, w, h);
  final c = await off(() => crop(rgb, x0, y0, x1 - x0, y1 - y0));
  final lb2 = await off(() => letterbox(c));
  final l2 = await run(lb2.input);
  final (m, conf) = await off(() => pasteBack(unletterbox(l2, c.width, c.height, lb2.scale), c.width, c.height, x0, y0, w, h));
  if (share(m) < eyelidMinShare) return (null, 0.0);
  return (conf >= eyelidMinConfidence ? m : null, conf);
}
