// The on-phone pipeline: crop box -> quality checks -> cut-out -> prepared input + colour numbers.
// Dart port of src/hemosight/segment.py and inference.Predictor.to_cutout; preparation and
// colour numbers are in prepare.dart.
import 'dart:math' as math;
import 'dart:typed_data';

import 'eyelid.dart';
import 'image_ops.dart';
import 'prepare.dart';

export 'prepare.dart' show inputH, inputW;

// segment.py constants (keep in sync)
const minBoxSide = 60;
const darkV = 45;
const brightSaturated = 0.25;
const blurLaplacian = 5.0;
const qualitySide = 400;
const minMaskShare = 0.04;
const minMeanA = 140;
const segMaxSide = 400;
const double? palpebralBand = null; // CP-AnemiC cut-outs are already the palpebral rim
// inference.py
const maxSide = 1600;

/// Problem codes, same names as the Python/Django API.
abstract final class Problem {
  static const boxTooSmall = 'box_too_small';
  static const tooDark = 'too_dark';
  static const tooBright = 'too_bright';
  static const blurry = 'blurry';
  static const noConjunctiva = 'no_conjunctiva';
  static const notRedTissue = 'not_red_tissue';
  static const notAnImage = 'not_an_image';
  static const eyelidNotFound = 'eyelid_not_found';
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

/// Result of the image part of the pipeline (everything except the model).
class PipelineResult {
  PipelineResult.problems(this.problems) : input = null, features = null, maskShare = null;
  PipelineResult.ready(this.input, this.features, this.maskShare) : problems = const [];

  final List<String> problems;

  /// 128 * 384 * 3 RGB bytes (0-255), the model input; null when a retake is needed.
  final Uint8List? input;

  /// The 14 colour numbers (features.NAMES order), used by the fusion step.
  final Float64List? features;
  final double? maskShare;

  bool get ok => problems.isEmpty;
}

/// Box in pixels of [photo] (x, y, width, height).
class Box {
  const Box(this.x, this.y, this.w, this.h);
  final double x, y, w, h;
}

/// Box crop, then at most 1600 px (null when the box is empty).
Rgb? boxedPhoto(Rgb photo, Box? box) {
  var rgb = photo;
  if (box != null) {
    final x0 = math.max(0, box.x.floor()), y0 = math.max(0, box.y.floor());
    final x1 = math.min(photo.width, (box.x + box.w).floor()), y1 = math.min(photo.height, (box.y + box.h).floor());
    if (x1 - x0 <= 0 || y1 - y0 <= 0) return null;
    rgb = crop(photo, x0, y0, x1 - x0, y1 - y0);
  }
  return fitWithin(rgb, maxSide);
}

/// After the photo checks: cut around the found eyelid ([eyelid] mask, size of [rgb]) or, with no
/// finder result, take the reddest region; check again; prepare the model input and colour numbers.
PipelineResult finishPipeline(Rgb rgb, Uint8List? eyelid) {
  Uint8List mask;
  if (eyelid != null) {
    final (x0, y0, x1, y1) = expandBox(eyelid, rgb.width, rgb.height);
    mask = cropMask(eyelid, rgb.width, x0, y0, x1 - x0, y1 - y0);
    rgb = crop(rgb, x0, y0, x1 - x0, y1 - y0);
  } else {
    mask = segmentConjunctiva(rgb);
  }
  final problems = checkQuality(rgb, mask);
  if (problems.isNotEmpty) return PipelineResult.problems(problems);
  return PipelineResult.ready(prepareCutout(rgb, mask), colourFeatures(rgb, mask), share(mask));
}

/// inference.Predictor.to_cutout + prepare with a drawn box and no finder (used by the parity test).
PipelineResult runPipeline(Rgb photo, Box? box) {
  final rgb = boxedPhoto(photo, box);
  if (rgb == null) return PipelineResult.problems([Problem.boxTooSmall]);
  final problems = checkQuality(rgb);
  if (problems.isNotEmpty) return PipelineResult.problems(problems);
  return finishPipeline(rgb, null);
}

/// Model input as float32 [1, 128, 384, 3] values 0-255 (see hemosight.export).
Float32List toModelInput(Uint8List rgb) {
  final out = Float32List(rgb.length);
  for (var i = 0; i < rgb.length; i++) {
    out[i] = rgb[i].toDouble();
  }
  return out;
}
