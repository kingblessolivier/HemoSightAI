// Low-level image operations, ported from the OpenCV / Pillow calls used in
// src/hemosight/segment.py and src/hemosight/preprocess.py.
//
// Pure Dart (no Flutter imports) so it runs inside a background isolate and in
// `flutter test`. Every function names the Python call it reproduces; the parity test
// (test/pipeline_parity_test.dart) compares the results with Python outputs.
import 'dart:math' as math;
import 'dart:typed_data';

/// 8-bit RGB image, pixels interleaved row by row (R, G, B, R, G, B, ...).
class Rgb {
  Rgb(this.width, this.height, this.pixels) : assert(pixels.length == width * height * 3);
  final int width;
  final int height;
  final Uint8List pixels;

  int get length => width * height;
}

/// Python's round(): halves go to the even neighbour (used for sizes in preprocess.py).
int pyRound(double x) {
  final f = x.floorToDouble();
  final diff = x - f;
  if (diff > 0.5) return f.toInt() + 1;
  if (diff < 0.5) return f.toInt();
  final fi = f.toInt();
  return fi.isEven ? fi : fi + 1;
}

/// rgb[y0:y0+h, x0:x0+w] (box already clipped to the image).
Rgb crop(Rgb src, int x0, int y0, int w, int h) {
  final out = Uint8List(w * h * 3);
  for (var y = 0; y < h; y++) {
    final s = ((y0 + y) * src.width + x0) * 3;
    out.setRange(y * w * 3, (y + 1) * w * 3, src.pixels, s);
  }
  return Rgb(w, h, out);
}

/// cv2.resize(..., interpolation=cv2.INTER_AREA) for shrinking: each output pixel is the
/// area-weighted mean of the source pixels it covers.
Rgb resizeArea(Rgb src, int nw, int nh) {
  final sx = src.width / nw, sy = src.height / nh;
  final xs = _areaTable(src.width, nw, sx), ys = _areaTable(src.height, nh, sy);
  final tmp = Float64List(nw * src.height * 3);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < nw; x++) {
      final t = xs[x];
      var r = 0.0, g = 0.0, b = 0.0;
      for (var k = 0; k < t.idx.length; k++) {
        final p = (y * src.width + t.idx[k]) * 3, w = t.w[k];
        r += src.pixels[p] * w;
        g += src.pixels[p + 1] * w;
        b += src.pixels[p + 2] * w;
      }
      final o = (y * nw + x) * 3;
      tmp[o] = r;
      tmp[o + 1] = g;
      tmp[o + 2] = b;
    }
  }
  final out = Uint8List(nw * nh * 3);
  for (var y = 0; y < nh; y++) {
    final t = ys[y];
    for (var x = 0; x < nw; x++) {
      for (var c = 0; c < 3; c++) {
        var v = 0.0;
        for (var k = 0; k < t.idx.length; k++) {
          v += tmp[(t.idx[k] * nw + x) * 3 + c] * t.w[k];
        }
        out[(y * nw + x) * 3 + c] = _sat(v);
      }
    }
  }
  return Rgb(nw, nh, out);
}

class _Taps {
  _Taps(this.idx, this.w);
  final List<int> idx;
  final List<double> w;
}

List<_Taps> _areaTable(int n, int m, double scale) {
  final res = <_Taps>[];
  for (var i = 0; i < m; i++) {
    final f0 = i * scale, f1 = math.min((i + 1) * scale, n.toDouble());
    final idx = <int>[], w = <double>[];
    for (var j = f0.floor(); j < f1.ceil(); j++) {
      final cover = math.min(f1, j + 1.0) - math.max(f0, j.toDouble());
      if (cover > 1e-9) {
        idx.add(j);
        w.add(cover / (f1 - f0));
      }
    }
    res.add(_Taps(idx, w));
  }
  return res;
}

int _sat(double v) {
  final r = v.round();
  return r < 0 ? 0 : (r > 255 ? 255 : r);
}

/// Shrink so the long side is at most [maxSide] (cv2.INTER_AREA), as in segment.py.
Rgb fitWithin(Rgb src, int maxSide) {
  final s = maxSide / math.max(src.width, src.height);
  if (s >= 1) return src;
  return resizeArea(src, math.max(1, pyRound(src.width * s)), math.max(1, pyRound(src.height * s)));
}

// ---- colour ------------------------------------------------------------------------

final Float64List _srgbToLinear = Float64List.fromList(
  List.generate(256, (i) {
    final c = i / 255.0;
    return c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }),
);

double _labF(double t) => t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;

/// a* channel of cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB) (8-bit: 128 = neutral, higher = redder).
Uint8List redness(Rgb img) {
  final out = Uint8List(img.length);
  final p = img.pixels;
  for (var i = 0, j = 0; i < out.length; i++, j += 3) {
    final r = _srgbToLinear[p[j]], g = _srgbToLinear[p[j + 1]], b = _srgbToLinear[p[j + 2]];
    final x = (0.412453 * r + 0.357580 * g + 0.180423 * b) / 0.950456;
    final y = 0.212671 * r + 0.715160 * g + 0.072169 * b;
    out[i] = _sat(500 * (_labF(x) - _labF(y)) + 128);
  }
  return out;
}

/// cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB), 8-bit: L * 255 / 100, a + 128, b + 128, interleaved.
Uint8List labImage(Rgb img) {
  final out = Uint8List(img.length * 3);
  final p = img.pixels;
  for (var j = 0; j < out.length; j += 3) {
    final r = _srgbToLinear[p[j]], g = _srgbToLinear[p[j + 1]], b = _srgbToLinear[p[j + 2]];
    final x = (0.412453 * r + 0.357580 * g + 0.180423 * b) / 0.950456;
    final y = 0.212671 * r + 0.715160 * g + 0.072169 * b;
    final z = (0.019334 * r + 0.119193 * g + 0.950227 * b) / 1.088754;
    final l = y > 0.008856 ? 116 * math.pow(y, 1 / 3).toDouble() - 16 : 903.3 * y;
    out[j] = _sat(l * 255 / 100);
    out[j + 1] = _sat(500 * (_labF(x) - _labF(y)) + 128);
    out[j + 2] = _sat(200 * (_labF(y) - _labF(z)) + 128);
  }
  return out;
}

/// cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY).
Uint8List gray(Rgb img) {
  final out = Uint8List(img.length);
  final p = img.pixels;
  for (var i = 0, j = 0; i < out.length; i++, j += 3) {
    out[i] = _sat(0.299 * p[j] + 0.587 * p[j + 1] + 0.114 * p[j + 2]);
  }
  return out;
}

// ---- filters on single-channel images ---------------------------------------------

int _reflect101(int i, int n) {
  if (n == 1) return 0;
  while (i < 0 || i >= n) {
    i = i < 0 ? -i : 2 * n - 2 - i;
  }
  return i;
}

/// cv2.GaussianBlur(x, (5, 5), 0): OpenCV uses the fixed kernel [1 4 6 4 1] / 16 for this
/// size, with reflect-101 borders and rounding to 8 bits.
Uint8List gaussian5(Uint8List src, int w, int h) {
  const k = [1, 4, 6, 4, 1];
  final tmp = Int32List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var s = 0;
      for (var d = -2; d <= 2; d++) {
        s += k[d + 2] * src[y * w + _reflect101(x + d, w)];
      }
      tmp[y * w + x] = s;
    }
  }
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var s = 0;
      for (var d = -2; d <= 2; d++) {
        s += k[d + 2] * tmp[_reflect101(y + d, h) * w + x];
      }
      out[y * w + x] = (s + 128) >> 8;
    }
  }
  return out;
}

/// Threshold chosen by cv2.threshold(..., cv2.THRESH_OTSU); pixels > t are foreground.
int otsuThreshold(Uint8List src) {
  final hist = List<int>.filled(256, 0);
  for (final v in src) {
    hist[v]++;
  }
  final n = src.length.toDouble();
  var mu = 0.0;
  for (var i = 0; i < 256; i++) {
    mu += i * hist[i] / n;
  }
  const eps = 1.1920929e-07; // FLT_EPSILON
  var q1 = 0.0, mu1 = 0.0, maxSigma = 0.0;
  var best = 0;
  for (var i = 0; i < 256; i++) {
    final pi = hist[i] / n;
    mu1 *= q1;
    q1 += pi;
    final q2 = 1.0 - q1;
    if (math.min(q1, q2) < eps || math.max(q1, q2) > 1.0 - eps) continue;
    mu1 = (mu1 + i * pi) / q1;
    final mu2 = (mu - q1 * mu1) / q2;
    final sigma = q1 * q2 * (mu1 - mu2) * (mu1 - mu2);
    if (sigma > maxSigma) {
      maxSigma = sigma;
      best = i;
    }
  }
  return best;
}

/// cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k)) as row-major 0/1 list.
List<int> ellipseKernel(int k) {
  final out = List<int>.filled(k * k, 0);
  final r = k ~/ 2, c = k ~/ 2;
  final invR2 = r > 0 ? 1.0 / (r * r) : 0.0;
  for (var i = 0; i < k; i++) {
    final dy = i - r;
    if (dy.abs() > r) continue;
    final dx = _cvRound(c * math.sqrt((r * r - dy * dy) * invR2));
    final j1 = math.max(c - dx, 0), j2 = math.min(c + dx + 1, k);
    for (var j = j1; j < j2; j++) {
      out[i * k + j] = 1;
    }
  }
  return out;
}

int _cvRound(double v) => pyRound(v); // cvRound rounds halves to even, like Python

/// Erosion (min) or dilation (max) of a 0/1 mask; pixels outside the image are ignored
/// (OpenCV's default border value for morphology).
Uint8List _morph(Uint8List m, int w, int h, List<int> kernel, int k, bool erode) {
  final out = Uint8List(w * h);
  final r = k ~/ 2;
  final offs = <List<int>>[];
  for (var i = 0; i < k; i++) {
    for (var j = 0; j < k; j++) {
      if (kernel[i * k + j] == 1) offs.add([i - r, j - r]);
    }
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var v = erode ? 1 : 0;
      for (final o in offs) {
        final yy = y + o[0], xx = x + o[1];
        if (yy < 0 || yy >= h || xx < 0 || xx >= w) continue;
        final s = m[yy * w + xx];
        if (erode && s == 0) {
          v = 0;
          break;
        }
        if (!erode && s == 1) {
          v = 1;
          break;
        }
      }
      out[y * w + x] = v;
    }
  }
  return out;
}

/// cv2.morphologyEx(m, cv2.MORPH_OPEN, ellipse(k)).
Uint8List open(Uint8List m, int w, int h, int k) {
  final ker = ellipseKernel(k);
  return _morph(_morph(m, w, h, ker, k, true), w, h, ker, k, false);
}

/// cv2.morphologyEx(m, cv2.MORPH_CLOSE, ellipse(k)).
Uint8List close(Uint8List m, int w, int h, int k) {
  final ker = ellipseKernel(k);
  return _morph(_morph(m, w, h, ker, k, false), w, h, ker, k, true);
}

/// Keep the largest 8-connected region of a 0/1 mask (labels in raster order; ties go to
/// the first label, like np.argmax over cv2.connectedComponentsWithStats).
Uint8List largestComponent(Uint8List m, int w, int h) {
  final labels = Int32List(w * h);
  final areas = <int>[0];
  final stack = <int>[];
  var next = 0;
  for (var start = 0; start < m.length; start++) {
    if (m[start] == 0 || labels[start] != 0) continue;
    next++;
    var area = 0;
    labels[start] = next;
    stack.add(start);
    while (stack.isNotEmpty) {
      final p = stack.removeLast();
      area++;
      final py = p ~/ w, px = p % w;
      for (var dy = -1; dy <= 1; dy++) {
        final yy = py + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = px + dx;
          if (xx < 0 || xx >= w) continue;
          final q = yy * w + xx;
          if (m[q] == 1 && labels[q] == 0) {
            labels[q] = next;
            stack.add(q);
          }
        }
      }
    }
    areas.add(area);
  }
  if (next <= 1) return m;
  var best = 1;
  for (var l = 2; l <= next; l++) {
    if (areas[l] > areas[best]) best = l;
  }
  final out = Uint8List(w * h);
  for (var i = 0; i < out.length; i++) {
    out[i] = labels[i] == best ? 1 : 0;
  }
  return out;
}

/// cv2.resize(mask, (nw, nh), interpolation=cv2.INTER_NEAREST).
Uint8List resizeNearest(Uint8List m, int w, int h, int nw, int nh) {
  final out = Uint8List(nw * nh);
  final fx = w / nw, fy = h / nh;
  for (var y = 0; y < nh; y++) {
    final sy = math.min((y * fy).floor(), h - 1);
    for (var x = 0; x < nw; x++) {
      final sx = math.min((x * fx).floor(), w - 1);
      out[y * nw + x] = m[sy * w + sx];
    }
  }
  return out;
}

/// Variance of cv2.Laplacian(gray, cv2.CV_64F) (3 x 3 kernel 0 1 0 / 1 -4 1 / 0 1 0,
/// reflect-101 borders).
double laplacianVariance(Uint8List g, int w, int h) {
  var sum = 0.0, sq = 0.0;
  for (var y = 0; y < h; y++) {
    final yu = _reflect101(y - 1, h), yd = _reflect101(y + 1, h);
    for (var x = 0; x < w; x++) {
      final xl = _reflect101(x - 1, w), xr = _reflect101(x + 1, w);
      final v = (g[yu * w + x] + g[yd * w + x] + g[y * w + xl] + g[y * w + xr] - 4 * g[y * w + x]).toDouble();
      sum += v;
      sq += v * v;
    }
  }
  final n = (w * h).toDouble();
  final mean = sum / n;
  return sq / n - mean * mean;
}

/// Shrink a single-channel image with area averaging (for the blur check at 400 px).
Uint8List resizeAreaGray(Uint8List g, int w, int h, int nw, int nh) {
  final rgb = Uint8List(w * h * 3);
  for (var i = 0; i < g.length; i++) {
    rgb[i * 3] = g[i];
    rgb[i * 3 + 1] = g[i];
    rgb[i * 3 + 2] = g[i];
  }
  final small = resizeArea(Rgb(w, h, rgb), nw, nh);
  final out = Uint8List(nw * nh);
  for (var i = 0; i < out.length; i++) {
    out[i] = small.pixels[i * 3];
  }
  return out;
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

/// cv2 INTER_LINEAR source taps for one axis: (index0, index1, weight1).
List<(int, int, double)> _linearTaps(int n, int m) {
  final scale = n / m;
  return [
    for (var d = 0; d < m; d++)
      () {
        var f = (d + 0.5) * scale - 0.5;
        var s = f.floor();
        f -= s;
        if (s < 0) {
          s = 0;
          f = 0;
        }
        if (s >= n - 1) {
          s = n - 1;
          f = 0;
        }
        return (s, math.min(s + 1, n - 1), f);
      }(),
  ];
}

/// cv2.resize(float32 map, (nw, nh), interpolation=cv2.INTER_LINEAR).
Float32List resizeLinearFloat(Float32List src, int w, int h, int nw, int nh) {
  final tx = _linearTaps(w, nw), ty = _linearTaps(h, nh);
  final out = Float32List(nw * nh);
  for (var y = 0; y < nh; y++) {
    final (y0, y1, fy) = ty[y];
    for (var x = 0; x < nw; x++) {
      final (x0, x1, fx) = tx[x];
      final top = src[y0 * w + x0] * (1 - fx) + src[y0 * w + x1] * fx;
      final bot = src[y1 * w + x0] * (1 - fx) + src[y1 * w + x1] * fx;
      out[y * nw + x] = top * (1 - fy) + bot * fy;
    }
  }
  return out;
}

/// cv2.resize(rgb, (nw, nh), interpolation=cv2.INTER_LINEAR) (float weights; OpenCV's
/// fixed-point rounding can differ by 1).
Rgb resizeLinear(Rgb src, int nw, int nh) {
  final tx = _linearTaps(src.width, nw), ty = _linearTaps(src.height, nh);
  final out = Uint8List(nw * nh * 3), p = src.pixels, w = src.width;
  for (var y = 0; y < nh; y++) {
    final (y0, y1, fy) = ty[y];
    for (var x = 0; x < nw; x++) {
      final (x0, x1, fx) = tx[x];
      for (var c = 0; c < 3; c++) {
        final top = p[(y0 * w + x0) * 3 + c] * (1 - fx) + p[(y0 * w + x1) * 3 + c] * fx;
        final bot = p[(y1 * w + x0) * 3 + c] * (1 - fx) + p[(y1 * w + x1) * 3 + c] * fx;
        out[(y * nw + x) * 3 + c] = (top * (1 - fy) + bot * fy).round().clamp(0, 255);
      }
    }
  }
  return Rgb(nw, nh, out);
}
