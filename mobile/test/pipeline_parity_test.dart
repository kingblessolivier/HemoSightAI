// Checks the Dart port of the image pipeline against the Python reference.
//
// Fixtures: CP-AnemiC test cut-outs pasted on a plain background, made by the fixture
// script (not in git: they contain dataset images). Without them the test is skipped.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hemosight/core/pipeline/image_ops.dart';
import 'package:hemosight/core/model/classifier.dart';
import 'package:hemosight/core/pipeline/pipeline.dart';

void main() {
  final dir = Directory('test/fixtures');
  final index = File('${dir.path}/index.json');

  test('ellipse kernels match OpenCV', () {
    expect(ellipseKernel(5), [
      0, 0, 1, 0, 0, //
      1, 1, 1, 1, 1,
      1, 1, 1, 1, 1,
      1, 1, 1, 1, 1,
      0, 0, 1, 0, 0,
    ]);
  });

  test('python-style rounding', () {
    expect(pyRound(2.5), 2);
    expect(pyRound(3.5), 4);
    expect(pyRound(2.6), 3);
  });

  test('Dart pipeline matches Python', () {
    final fusion = Fusion(jsonDecode(File('assets/model/fusion.json').readAsStringSync()) as Map<String, dynamic>);
    final items = (jsonDecode(index.readAsStringSync()) as List).cast<Map<String, dynamic>>();
    for (final it in items) {
      final name = it['name'] as String;
      final photo = Rgb(it['width'] as int, it['height'] as int, File('${dir.path}/${name}_photo.bin').readAsBytesSync());
      final b = (it['box'] as List).cast<num>();
      final res = runPipeline(photo, Box(b[0].toDouble(), b[1].toDouble(), b[2].toDouble(), b[3].toDouble()));
      expect(res.problems, (it['problems'] as List).cast<String>(), reason: '$name problems');
      if (!res.ok) continue;
      expect(res.maskShare!, closeTo(it['mask_share'] as double, 0.01), reason: '$name mask share');
      // cut-out mask agreement (Python mask saved by the fixture script)
      final x0 = b[0].floor().clamp(0, photo.width), y0 = b[1].floor().clamp(0, photo.height);
      final x1 = (b[0] + b[2]).floor().clamp(0, photo.width), y1 = (b[1] + b[3]).floor().clamp(0, photo.height);
      final m = segmentConjunctiva(crop(photo, x0, y0, x1 - x0, y1 - y0));
      final pm = File('${dir.path}/${name}_mask.bin').readAsBytesSync();
      var inter = 0, uni = 0;
      for (var i = 0; i < pm.length; i++) {
        if (pm[i] == 1 && m[i] == 1) inter++;
        if (pm[i] == 1 || m[i] == 1) uni++;
      }
      final iou = inter / uni;
      final want = File('${dir.path}/${name}_input.bin').readAsBytesSync();
      final got = res.input!;
      File('${dir.path}/${name}_dart_input.bin').writeAsBytesSync(got); // scored by the ONNX model in Python
      var diff = 0;
      var big = 0;
      for (var i = 0; i < want.length; i++) {
        final d = (want[i] - got[i]).abs();
        diff += d;
        if (d > 8) big++;
      }
      final mad = diff / want.length;
      // ignore: avoid_print
      print('$name: mask IoU dart vs python ${iou.toStringAsFixed(4)}, model input mean |diff| ${mad.toStringAsFixed(3)} (0-255), pixels off by > 8: ${(100 * big / want.length).toStringAsFixed(2)}%');
      expect(iou, greaterThan(0.97), reason: '$name cut-out differs');
      expect(mad, lessThan(8.0), reason: '$name model input differs');
      final pf = (it['features'] as List).cast<num>();
      var fmax = 0.0;
      for (var i = 0; i < pf.length; i++) {
        fmax = (res.features![i] - pf[i]).abs() > fmax ? (res.features![i] - pf[i]).abs() : fmax;
      }
      final fused = fusion.prob((it['cnn_prob'] as num).toDouble(), res.features!, it['age_months'] as int, it['sex'] as String);
      final wantProb = (it['final_prob'] as num).toDouble();
      // ignore: avoid_print
      print('$name: colour numbers max |diff| ${fmax.toStringAsFixed(4)}, fused prob dart ${fused.toStringAsFixed(4)} vs python ${wantProb.toStringAsFixed(4)}');
      expect(fused, closeTo(wantProb, 0.01), reason: '$name fusion differs');
    }
  }, skip: index.existsSync() ? false : 'fixtures missing: run scripts/make_mobile_fixtures.py');

  test('dark photo asks for a retake', () {
    final px = Uint8List(200 * 120 * 3)..fillRange(0, 200 * 120 * 3, 20);
    final res = runPipeline(Rgb(200, 120, px), null);
    expect(res.problems, contains(Problem.tooDark));
  });
}
