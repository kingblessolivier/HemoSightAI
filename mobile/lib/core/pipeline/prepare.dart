// Dart port of src/hemosight/preprocess.py (prepare) and features.py (colour_features).
// Input everywhere: the cut-out as an RGB crop plus its 0/1 mask (alpha > 0).
import 'dart:math' as math;
import 'dart:typed_data';

import 'image_ops.dart';

const inputH = 128, inputW = 384;

final Int32List _sdiv = Int32List.fromList(List.generate(256, (i) => i == 0 ? 0 : ((255 << 12) / i).round()));

/// S channel of cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV) for one pixel.
int hsvS(int r, int g, int b) {
  final v = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  return ((v - mn) * _sdiv[v] + (1 << 11)) >> 12;
}

/// data.mask: alpha > 0 and not near-white in all channels.
Uint8List cutMask(Rgb img, Uint8List alpha) {
  final p = img.pixels, out = Uint8List(img.length);
  for (var i = 0; i < out.length; i++) {
    if (alpha[i] == 0) continue;
    if (p[i * 3] > 245 && p[i * 3 + 1] > 245 && p[i * 3 + 2] > 245) continue;
    out[i] = 1;
  }
  return out;
}

/// preprocess.eyelid_mask: cut-out pixels minus glare (V > 245 and S < 25).
Uint8List eyelidMask(Rgb img, Uint8List alpha) {
  final p = img.pixels, out = cutMask(img, alpha);
  for (var i = 0; i < out.length; i++) {
    if (out[i] == 0) continue;
    final r = p[i * 3], g = p[i * 3 + 1], b = p[i * 3 + 2];
    if (math.max(r, math.max(g, b)) > 245 && hsvS(r, g, b) < 25) out[i] = 0;
  }
  return out;
}

int _satInt(double v) => v >= 2147483647 ? 2147483647 : (v <= -2147483648 ? -2147483648 : v.round());

class _Rot {
  _Rot(this.m, this.w, this.h);
  final List<double> m; // 2 x 3 forward matrix
  final int w, h;
}

/// cv2.getRotationMatrix2D about the centre, enlarged canvas as in preprocess._rotate.
_Rot _rotation(int w, int h, double angle) {
  final a = angle * math.pi / 180, alpha = math.cos(a), beta = math.sin(a);
  final cx = w / 2, cy = h / 2;
  final m = [alpha, beta, (1 - alpha) * cx - beta * cy, -beta, alpha, beta * cx + (1 - alpha) * cy];
  final c = m[0].abs(), s = m[1].abs();
  final nw = (h * s + w * c).toInt() + 2, nh = (h * c + w * s).toInt() + 2;
  m[2] += nw / 2 - w / 2;
  m[5] += nh / 2 - h / 2;
  return _Rot(m, nw, nh);
}

List<double> _invert(List<double> m) {
  var d = m[0] * m[4] - m[1] * m[3];
  d = d != 0 ? 1 / d : 0;
  final a11 = m[4] * d, a22 = m[0] * d, a12 = -m[1] * d, a21 = -m[3] * d;
  return [a11, a12, -a11 * m[2] - a12 * m[5], a21, a22, -a21 * m[2] - a22 * m[5]];
}

/// cv2.warpAffine with INTER_NEAREST (channels = 1) or INTER_LINEAR (channels = 3),
/// constant 0 border, OpenCV fixed-point coordinates.
Uint8List _warp(Uint8List src, int w, int h, int ch, _Rot r, bool linear) {
  const abBits = 10, abScale = 1 << abBits, interBits = 5, tab = 1 << interBits;
  final im = _invert(r.m);
  final out = Uint8List(r.w * r.h * ch);
  final adelta = Int32List(r.w), bdelta = Int32List(r.w);
  for (var x = 0; x < r.w; x++) {
    adelta[x] = _satInt(im[0] * x * abScale);
    bdelta[x] = _satInt(im[3] * x * abScale);
  }
  final roundDelta = linear ? abScale ~/ tab ~/ 2 : abScale ~/ 2;
  for (var y = 0; y < r.h; y++) {
    final x0 = _satInt((im[1] * y + im[2]) * abScale) + roundDelta;
    final y0 = _satInt((im[4] * y + im[5]) * abScale) + roundDelta;
    for (var x = 0; x < r.w; x++) {
      final o = (y * r.w + x) * ch;
      if (!linear) {
        final sx = (x0 + adelta[x]) >> abBits, sy = (y0 + bdelta[x]) >> abBits;
        if (sx < 0 || sy < 0 || sx >= w || sy >= h) continue;
        for (var c = 0; c < ch; c++) {
          out[o + c] = src[(sy * w + sx) * ch + c];
        }
        continue;
      }
      final xx = (x0 + adelta[x]) >> (abBits - interBits), yy = (y0 + bdelta[x]) >> (abBits - interBits);
      final sx = xx >> interBits, sy = yy >> interBits;
      if (sx < -1 || sy < -1 || sx >= w || sy >= h) continue;
      final w4 = _bilinearTab[(yy & (tab - 1)) * tab + (xx & (tab - 1))];
      for (var c = 0; c < ch; c++) {
        var acc = 0;
        for (var k = 0; k < 4; k++) {
          final px = sx + (k & 1), py = sy + (k >> 1);
          if (px < 0 || py < 0 || px >= w || py >= h) continue;
          acc += src[(py * w + px) * ch + c] * w4[k];
        }
        final v = (acc + (1 << 14)) >> 15;
        out[o + c] = v < 0 ? 0 : (v > 255 ? 255 : v);
      }
    }
  }
  return out;
}

/// OpenCV initInterTab2D for INTER_LINEAR, 8-bit: weights scaled to 32768, rounding fixed
/// so each set of 4 sums to exactly 32768.
final List<Int32List> _bilinearTab = () {
  const n = 32, scale = 32768;
  final t1 = [for (var i = 0; i < n; i++) [1 - i / n, i / n]];
  final res = <Int32List>[];
  for (var fy = 0; fy < n; fy++) {
    for (var fx = 0; fx < n; fx++) {
      final vals = Int32List(4);
      var sum = 0;
      for (var k1 = 0; k1 < 2; k1++) {
        for (var k2 = 0; k2 < 2; k2++) {
          final v = (t1[fy][k1] * t1[fx][k2] * scale).round();
          vals[k1 * 2 + k2] = v;
          sum += v;
        }
      }
      if (sum != scale) {
        final diff = sum - scale;
        var mk = 0, mx = 0;
        if (diff < 0) {
          for (var k = 0; k < 4; k++) {
            if (vals[k] > vals[mk]) mk = k;
          }
          vals[mk] -= diff;
        } else {
          for (var k = 0; k < 4; k++) {
            if (vals[k] < vals[mx]) mx = k;
          }
          vals[mx] -= diff;
        }
      }
      res.add(vals);
    }
  }
  return res;
}();

class _Extent {
  _Extent(this.x0, this.y0, this.x1, this.y1);
  final int x0, y0, x1, y1;
}

_Extent? _extent(Uint8List m, int w, int h) {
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
  return x1 < 0 ? null : _Extent(x0, y0, x1, y1);
}

/// preprocess.align: main axis by PCA; of +angle / -angle keep the wider result.
double _alignAngle(Uint8List m, int w, int h) {
  var n = 0, sx = 0.0, sy = 0.0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (m[y * w + x] == 1) {
        n++;
        sx += x;
        sy += y;
      }
    }
  }
  final mx = sx / n, my = sy / n;
  var cxx = 0.0, cyy = 0.0, cxy = 0.0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (m[y * w + x] == 1) {
        final dx = x - mx, dy = y - my;
        cxx += dx * dx;
        cyy += dy * dy;
        cxy += dx * dy;
      }
    }
  }
  // largest eigenvector of [[cxx, cxy], [cxy, cyy]] (scale does not change direction)
  final tr = cxx + cyy, det = cxx * cyy - cxy * cxy;
  final l = tr / 2 + math.sqrt(math.max(0, tr * tr / 4 - det));
  double vx, vy;
  if (cxy.abs() > 1e-12) {
    vx = l - cyy;
    vy = cxy;
  } else {
    vx = cxx >= cyy ? 1 : 0;
    vy = cxx >= cyy ? 0 : 1;
  }
  // numpy.linalg.eigh sign: x-dominant -> vx < 0, else vy > 0 (decides the 180-degree turn)
  if ((cxx > cyy && vx > 0) || (cxx <= cyy && vy < 0)) {
    vx = -vx;
    vy = -vy;
  }
  final a = math.atan2(vy, vx) * 180 / math.pi;
  double? bestRatio, bestAngle;
  for (final angle in [a, -a]) {
    final r = _rotation(w, h, angle);
    final e = _extent(_warp(m, w, h, 1, r, false), r.w, r.h)!;
    final ratio = (e.x1 - e.x0 + 1) / (e.y1 - e.y0 + 1);
    if (bestRatio == null || ratio > bestRatio) {
      bestRatio = ratio;
      bestAngle = angle;
    }
  }
  return bestAngle!;
}

/// preprocess.prepare: glare removed, aligned, black background, letter-boxed 128 x 384.
Uint8List prepareCutout(Rgb img, Uint8List alpha) {
  final w = img.width, h = img.height;
  var m = eyelidMask(img, alpha);
  var n = 0;
  for (final v in m) {
    n += v;
  }
  if (n < 50) m = cutMask(img, alpha);
  final angle = _alignAngle(m, w, h);
  final r = _rotation(w, h, angle);
  final rgbR = _warp(img.pixels, w, h, 3, r, true);
  final mR = _warp(m, w, h, 1, r, false);
  final e = _extent(mR, r.w, r.h)!;
  final cw = e.x1 - e.x0 + 1, ch = e.y1 - e.y0 + 1;
  final c = Uint8List(cw * ch * 3);
  for (var y = 0; y < ch; y++) {
    for (var x = 0; x < cw; x++) {
      final si = (e.y0 + y) * r.w + e.x0 + x;
      if (mR[si] == 0) continue;
      final o = (y * cw + x) * 3;
      c[o] = rgbR[si * 3];
      c[o + 1] = rgbR[si * 3 + 1];
      c[o + 2] = rgbR[si * 3 + 2];
    }
  }
  final s = math.min(inputH / ch, inputW / cw);
  final nh = math.max(1, pyRound(ch * s)), nw = math.max(1, pyRound(cw * s));
  final small = resizeBilinearPil(Rgb(cw, ch, c), nw, nh);
  final canvas = Uint8List(inputH * inputW * 3);
  final oy = (inputH - nh) ~/ 2, ox = (inputW - nw) ~/ 2;
  for (var y = 0; y < nh; y++) {
    canvas.setRange(((oy + y) * inputW + ox) * 3, ((oy + y) * inputW + ox + nw) * 3, small.pixels, y * nw * 3);
  }
  return canvas;
}

/// np.percentile (linear interpolation) on a sorted list.
double _pct(List<double> s, double q) {
  final pos = q / 100 * (s.length - 1);
  final lo = pos.floor(), hi = pos.ceil();
  return s[lo] + (s[hi] - s[lo]) * (pos - lo);
}

/// features.colour_features: the 14 colour and redness-pattern numbers, same order as NAMES.
Float64List colourFeatures(Rgb img, Uint8List alpha) {
  final p = img.pixels, m = eyelidMask(img, alpha);
  final lab = labImage(img);
  var full = 0;
  for (final a in alpha) {
    if (a > 0) full++;
  }
  final red = <double>[], la = <double>[];
  var rs = 0.0, gs = 0.0, lb = 0.0, ll = 0.0, sat = 0.0;
  for (var i = 0; i < m.length; i++) {
    if (m[i] == 0) continue;
    final r = p[i * 3] + 1.0, g = p[i * 3 + 1] + 1.0, b = p[i * 3 + 2] + 1.0;
    rs += r / (r + g + b);
    gs += g / (r + g + b);
    red.add(math.log(r) - math.log(g));
    ll += lab[i * 3];
    la.add(lab[i * 3 + 1].toDouble());
    lb += lab[i * 3 + 2];
    sat += hsvS(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]);
  }
  final k = red.length;
  final redMean = red.fold(0.0, (a, b) => a + b) / k;
  final sorted = [...red]..sort();
  final p10 = _pct(sorted, 10), p50 = _pct(sorted, 50), p90 = _pct(sorted, 90);
  var vessel = 0;
  for (final v in red) {
    if (v > p50 + 0.15) vessel++;
  }
  final laSorted = [...la]..sort();
  return Float64List.fromList([
    rs / k, gs / k, redMean, p10, p50, p90, p90 - p10, vessel / k,
    la.fold(0.0, (a, b) => a + b) / k, _pct(laSorted, 75), lb / k, ll / k, sat / k, 1 - k / math.max(full, 1),
  ]);
}
