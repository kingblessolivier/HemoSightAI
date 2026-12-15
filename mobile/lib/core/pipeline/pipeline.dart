// The on-phone pipeline: crop box -> quality checks -> cut-out -> 128 x 384 model input.
// Dart port of src/hemosight/segment.py, preprocess.py and the steps of
// inference.Predictor.predict_bytes (decisions D5, D14, D16, D17).
import 'dart:math' as math;
import 'dart:typed_data';

import 'image_ops.dart';

// segment.py constants (keep in sync; docs/04_api.md, "Quality checks")
const minBoxSide = 60;
const darkV = 45;
const brightSaturated = 0.25;
const blurLaplacian = 5.0;
const qualitySide = 400;
const minMaskShare = 0.04;
const minMeanA = 140;
const segMaxSide = 400;
const palpebralBand = 0.5;
// inference.py / preprocess.py
const maxSide = 1600;
const inputH = 128, inputW = 384;

/// Problem codes, same names as the Python/Django API.
abstract final class Problem {
  static const boxTooSmall = 'box_too_small';
  static const tooDark = 'too_dark';
  static const tooBright = 'too_bright';
  static const blurry = 'blurry';
  static const noConjunctiva = 'no_conjunctiva';
  static const notRedTissue = 'not_red_tissue';
  static const notAnImage = 'not_an_image';
}

/// segment.check_quality
List<String> checkQuality(Rgb crop, [Uint8List? mask]) {
  final problems = <String>[];
  final h = crop.height, w = crop.width;
  if (math.min(h, w) < minBoxSide) problems.add(Problem.boxTooSmall);
  final p = crop.pixels;
  var vSum = 0, bright = 0;
  for (var j = 0; j < p.length; j += 3) {
    final r = p[j], g = p[j + 1], b = p[j + 2];
    vSum += math.max(r, math.max(g, b));
    if (r >= 250 && g >= 250 && b >= 250) bright++;
  }
  if (vSum / crop.length < darkV) problems.add(Problem.tooDark);
  if (bright / crop.length > brightSaturated) problems.add(Problem.tooBright);
  var g = gray(crop);
  var gw = w, gh = h;
  final f = qualitySide / math.max(h, w);
  if (f < 1) {
    gw = math.max(1, pyRound(w * f));
    gh = math.max(1, pyRound(h * f));
    g = resizeAreaGray(g, w, h, gw, gh);
  }
  if (laplacianVariance(g, gw, gh) < blurLaplacian) problems.add(Problem.blurry);
  if (mask != null) {
    var n = 0, aSum = 0;
    final a = redness(crop);
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] == 1) {
        n++;
        aSum += a[i];
      }
    }
    if (n / mask.length < minMaskShare) {
      problems.add(Problem.noConjunctiva);
    } else if (aSum / n < minMeanA) {
      problems.add(Problem.notRedTissue);
    }
  }
  return problems;
}

/// segment.palpebral_band: keep, per column, the lowest [frac] of the span between the
/// top and bottom mask pixel (the lid margin is at the bottom of an upright photo).
Uint8List palpebralBandMask(Uint8List m, int w, int h, double frac) {
  final out = Uint8List(w * h);
  for (var x = 0; x < w; x++) {
    var top = -1, bottom = -1;
    for (var y = 0; y < h; y++) {
      if (m[y * w + x] == 1) {
        if (top < 0) top = y;
        bottom = y;
      }
    }
    if (top < 0) continue;
    final cut = bottom - frac * (bottom - top);
    for (var y = 0; y < h; y++) {
      if (y >= cut && m[y * w + x] == 1) out[y * w + x] = 1;
    }
  }
  return out;
}

/// segment._segment: redness, 5 x 5 Gaussian, Otsu, open 5, largest region, close 9.
Uint8List _segment(Rgb img) {
  final a = gaussian5(redness(img), img.width, img.height);
  final t = otsuThreshold(a);
  var m = Uint8List(a.length);
  for (var i = 0; i < a.length; i++) {
    m[i] = a[i] > t ? 1 : 0;
  }
  m = open(m, img.width, img.height, 5);
  m = largestComponent(m, img.width, img.height);
  return close(m, img.width, img.height, 9);
}

/// segment.segment_conjunctiva (0/1 mask the size of [crop]).
Uint8List segmentConjunctiva(Rgb crop, {double? band = palpebralBand}) {
  final small = fitWithin(crop, segMaxSide);
  var m = _segment(small);
  if (!identical(small, crop)) {
    m = resizeNearest(m, small.width, small.height, crop.width, crop.height);
  }
  if (band == null) return m;
  // largest piece of the band only (segment.largest_component, D17)
  return largestComponent(palpebralBandMask(m, crop.width, crop.height, band), crop.width, crop.height);
}

/// preprocess.prepare_conjunctiva on a cut-out (crop + mask): crop to the conjunctiva,
/// black outside it, long side horizontal, letter-box into 128 x 384 with Pillow's
/// bilinear filter. Returns 128 * 384 * 3 RGB bytes.
Uint8List prepareConjunctiva(Rgb crop, Uint8List mask) {
  // conjunctiva_mask: alpha > 0 and not near-white (> 245 in R, G and B)
  final w = crop.width, h = crop.height, p = crop.pixels;
  var x0 = w, y0 = h, x1 = -1, y1 = -1;
  final cm = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (mask[i] == 0) continue;
      if (p[i * 3] > 245 && p[i * 3 + 1] > 245 && p[i * 3 + 2] > 245) continue;
      cm[i] = 1;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
    }
  }
  if (x1 < 0) throw StateError('no conjunctiva pixels found');
  var cw = x1 - x0 + 1, ch = y1 - y0 + 1;
  var c = Uint8List(cw * ch * 3);
  for (var y = 0; y < ch; y++) {
    for (var x = 0; x < cw; x++) {
      final si = (y0 + y) * w + (x0 + x);
      if (cm[si] == 0) continue;
      final o = (y * cw + x) * 3;
      c[o] = p[si * 3];
      c[o + 1] = p[si * 3 + 1];
      c[o + 2] = p[si * 3 + 2];
    }
  }
  if (ch > cw) {
    // np.rot90 (90 degrees counter-clockwise): out[i][j] = in[j][W - 1 - i]
    final r = Uint8List(cw * ch * 3);
    final nw = ch, nh = cw;
    for (var i = 0; i < nh; i++) {
      for (var j = 0; j < nw; j++) {
        final s = (j * cw + (cw - 1 - i)) * 3, o = (i * nw + j) * 3;
        r[o] = c[s];
        r[o + 1] = c[s + 1];
        r[o + 2] = c[s + 2];
      }
    }
    c = r;
    cw = nw;
    ch = nh;
  }
  final scale = math.min(inputH / ch, inputW / cw);
  final nh = math.max(1, pyRound(ch * scale)), nw = math.max(1, pyRound(cw * scale));
  final small = resizeBilinearPil(Rgb(cw, ch, c), nw, nh);
  final canvas = Uint8List(inputH * inputW * 3);
  final oy = (inputH - nh) ~/ 2, ox = (inputW - nw) ~/ 2;
  for (var y = 0; y < nh; y++) {
    canvas.setRange(((oy + y) * inputW + ox) * 3, ((oy + y) * inputW + ox + nw) * 3, small.pixels, y * nw * 3);
  }
  return canvas;
}

/// Image.resize((nw, nh), Image.BILINEAR) from Pillow: triangle filter whose support
/// widens when shrinking (anti-aliased), horizontal pass then vertical pass.
Rgb resizeBilinearPil(Rgb src, int nw, int nh) {
  List<_Coeffs> coeffs(int inSize, int outSize) {
    final scale = inSize / outSize;
    final filterScale = math.max(scale, 1.0);
    final support = 1.0 * filterScale;
    final res = <_Coeffs>[];
    for (var i = 0; i < outSize; i++) {
      final center = (i + 0.5) * scale;
      final xmin = math.max((center - support + 0.5).floor(), 0);
      final xmax = math.min((center + support + 0.5).floor(), inSize);
      final ws = <double>[];
      var total = 0.0;
      for (var x = xmin; x < xmax; x++) {
        final t = ((x - center + 0.5) / filterScale).abs();
        final w = t < 1 ? 1 - t : 0.0;
        ws.add(w);
        total += w;
      }
      res.add(_Coeffs(xmin, [for (final w in ws) total == 0 ? 0.0 : w / total]));
    }
    return res;
  }

  var cur = src;
  if (nw != src.width) {
    final cs = coeffs(src.width, nw);
    final out = Uint8List(nw * cur.height * 3);
    for (var y = 0; y < cur.height; y++) {
      for (var x = 0; x < nw; x++) {
        final c = cs[x];
        for (var ch = 0; ch < 3; ch++) {
          var v = 0.0;
          for (var k = 0; k < c.w.length; k++) {
            v += cur.pixels[(y * cur.width + c.start + k) * 3 + ch] * c.w[k];
          }
          out[(y * nw + x) * 3 + ch] = _clip(v);
        }
      }
    }
    cur = Rgb(nw, cur.height, out);
  }
  if (nh != cur.height) {
    final cs = coeffs(cur.height, nh);
    final out = Uint8List(cur.width * nh * 3);
    for (var y = 0; y < nh; y++) {
      final c = cs[y];
      for (var x = 0; x < cur.width; x++) {
        for (var ch = 0; ch < 3; ch++) {
          var v = 0.0;
          for (var k = 0; k < c.w.length; k++) {
            v += cur.pixels[((c.start + k) * cur.width + x) * 3 + ch] * c.w[k];
          }
          out[(y * cur.width + x) * 3 + ch] = _clip(v);
        }
      }
    }
    cur = Rgb(cur.width, nh, out);
  }
  return cur;
}

class _Coeffs {
  _Coeffs(this.start, this.w);
  final int start;
  final List<double> w;
}

int _clip(double v) {
  final r = (v + 0.5).floor();
  return r < 0 ? 0 : (r > 255 ? 255 : r);
}

/// Result of the image part of the pipeline (everything except the model).
class PipelineResult {
  PipelineResult.problems(this.problems)
      : input = null,
        maskShare = null;
  PipelineResult.ready(this.input, this.maskShare) : problems = const [];

  final List<String> problems;

  /// 128 * 384 * 3 RGB bytes (0-255), the model input; null when a retake is needed.
  final Uint8List? input;
  final double? maskShare;

  bool get ok => problems.isEmpty;
}

/// Box in pixels of [photo] (x, y, width, height).
class Box {
  const Box(this.x, this.y, this.w, this.h);
  final double x, y, w, h;
}

/// inference.Predictor.predict_bytes after decoding: crop the box, shrink to at most
/// 1600 px, quality checks, cut-out, quality checks again, letter-box.
PipelineResult runPipeline(Rgb photo, Box? box) {
  var rgb = photo;
  if (box != null) {
    final x0 = math.max(0, box.x.floor()), y0 = math.max(0, box.y.floor());
    final x1 = math.min(photo.width, (box.x + box.w).floor()), y1 = math.min(photo.height, (box.y + box.h).floor());
    if (x1 - x0 <= 0 || y1 - y0 <= 0) return PipelineResult.problems([Problem.boxTooSmall]);
    rgb = crop(photo, x0, y0, x1 - x0, y1 - y0);
  }
  rgb = fitWithin(rgb, maxSide);
  var problems = checkQuality(rgb);
  if (problems.isNotEmpty) return PipelineResult.problems(problems);
  final mask = segmentConjunctiva(rgb);
  problems = checkQuality(rgb, mask);
  if (problems.isNotEmpty) return PipelineResult.problems(problems);
  var n = 0;
  for (final v in mask) {
    n += v;
  }
  return PipelineResult.ready(prepareConjunctiva(rgb, mask), n / mask.length);
}

/// Model input as float32 [1, 128, 384, 3] values 0-255 (see scripts/export_onnx.py).
Float32List toModelInput(Uint8List rgb) {
  final out = Float32List(rgb.length);
  for (var i = 0; i < rgb.length; i++) {
    out[i] = rgb[i].toDouble();
  }
  return out;
}
