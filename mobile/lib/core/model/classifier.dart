// Runs the exported ONNX model on the phone (scripts/export_onnx.py; decision D18).
// The graph takes the 128 x 384 RGB letter-box (values 0-255) and returns the anemia
// probability averaged over 4 flips.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../pipeline/pipeline.dart';

class ModelMeta {
  ModelMeta(this.raw);
  final Map<String, dynamic> raw;

  String get name => raw['model'] as String;
  double get threshold => (raw['threshold'] as num).toDouble();
  bool get standIn => raw['stand_in'] == true;
  String get exported => (raw['exported'] ?? '') as String;
  Map<String, dynamic>? get validation => raw['validation'] as Map<String, dynamic>?;
  String? get trainingData => raw['training_data'] as String?;

  static Future<ModelMeta> load() async =>
      ModelMeta(jsonDecode(await rootBundle.loadString('assets/model/model_meta.json')) as Map<String, dynamic>);
}

class Classifier {
  OrtSession? _session;

  Future<void> load() async {
    _session ??= await OnnxRuntime().createSessionFromAsset('assets/model/hemosight.onnx');
  }

  /// Probability of anemia for one prepared input (128 * 384 * 3 bytes).
  Future<double> predict(Uint8List rgb) async {
    await load();
    final input = await OrtValue.fromList(toModelInput(rgb), [1, inputH, inputW, 3]);
    try {
      final out = await _session!.run({'image': input});
      final prob = out['prob']!;
      final v = (await prob.asFlattenedList()).first as num;
      for (final o in out.values) {
        await o.dispose();
      }
      return v.toDouble();
    } finally {
      await input.dispose();
    }
  }
}
