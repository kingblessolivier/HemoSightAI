// Checks the Dart eyelid finder (pixel steps) against Python: same model inputs, and the same
// mask when given the logits Python's ONNX model produced. Fixtures (Eyes-defy test photos,
// not in git) come from the fixture script; without them the test is skipped.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hemosight/core/pipeline/eyelid.dart';
import 'package:hemosight/core/pipeline/image_ops.dart';

void main() {
  final dir = Directory('test/fixtures/eyelid');
  final index = File('${dir.path}/index.json');

  Float32List f32(String path) => File(path).readAsBytesSync().buffer.asFloat32List();

  test('Dart eyelid finder matches Python', () async {
    final items = (jsonDecode(index.readAsStringSync()) as List).cast<Map<String, dynamic>>();
    for (final it in items) {
      final name = it['name'] as String;
      final w = it['width'] as int, h = it['height'] as int;
      final photo = Rgb(w, h, File('${dir.path}/${name}_photo.bin').readAsBytesSync());
      var pass = 0;
      Future<Float32List> run(Float32List x) async {
        pass++;
        final want = f32('${dir.path}/${name}_in$pass.bin');
        var mad = 0.0;
        for (var i = 0; i < x.length; i++) {
          mad += (x[i] - want[i]).abs();
        }
        expect(mad / x.length, lessThan(1.5), reason: '$name pass $pass input');
        return f32('${dir.path}/${name}_logits$pass.bin');
      }

      final (m, conf) = await findEyelid(photo, run);
      expect(m != null, it['found'], reason: '$name found');
      expect(conf, closeTo((it['confidence'] as num).toDouble(), 0.02), reason: '$name confidence');
      if (m == null) continue;
      final want = File('${dir.path}/${name}_mask.bin').readAsBytesSync();
      var inter = 0, union = 0;
      for (var i = 0; i < m.length; i++) {
        if (m[i] == 1 && want[i] == 1) inter++;
        if (m[i] == 1 || want[i] == 1) union++;
      }
      // ignore: avoid_print
      print('$name passes $pass confidence ${conf.toStringAsFixed(3)} mask IoU ${(inter / union).toStringAsFixed(4)}');
      expect(inter / union, greaterThan(0.97), reason: '$name mask');
    }
  }, skip: index.existsSync() ? false : 'no fixtures (run the eyelid fixture script)');
}
