// Runs models/eyelid.onnx (notebooks/07) on the phone: letter-boxed 320 x 320 RGB (0-255) -> eyelid logits.
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../pipeline/eyelid.dart';
import '../pipeline/image_ops.dart';

class EyelidFinder {
  OrtSession? _session;

  Future<void> load() async => _session ??= await OnnxRuntime().createSessionFromAsset('assets/model/eyelid.onnx');

  Future<Float32List> _run(Float32List x) async {
    await load();
    final input = await OrtValue.fromList(x, [1, eyelidSize, eyelidSize, 3]);
    try {
      final out = await _session!.run({'image': input});
      final v = Float32List.fromList([for (final e in await out['logits']!.asFlattenedList()) (e as num).toDouble()]);
      for (final o in out.values) {
        await o.dispose();
      }
      return v;
    } finally {
      await input.dispose();
    }
  }

  /// Eyelid mask (0/1, size of [rgb]) or null when not found, and the model's confidence.
  Future<(Uint8List?, double)> find(Rgb rgb) => findEyelid(rgb, _run, off: Isolate.run);
}
