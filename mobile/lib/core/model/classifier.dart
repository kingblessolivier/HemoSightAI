// Runs the exported ONNX model on the phone (python -m hemosight.export), then the fusion step
// (CNN score + colour numbers + age + sex, logistic regression from fusion.json).
// The graph takes the 128 x 384 RGB letter-box (values 0-255) and returns the anemia
// probability averaged over 4 flips.
import 'dart:convert';
import 'dart:math' as math;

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

  static Future<ModelMeta> load() async => ModelMeta(jsonDecode(await rootBundle.loadString('assets/model/model_meta.json')) as Map<String, dynamic>);
}

/// fusion.json: StandardScaler + LogisticRegression, features = cnn_logit, 14 colour numbers, age_months, male.
class Fusion {
  Fusion(Map<String, dynamic> j)
      : mean = _d(j['mean']),
        scale = _d(j['scale']),
        coef = _d(j['coef']),
        intercept = (j['intercept'] as num).toDouble();
  final List<double> mean, scale, coef;
  final double intercept;
  static List<double> _d(Object? v) => [for (final x in v as List) (x as num).toDouble()];

  double prob(double cnnProb, List<double> colour, int ageMonths, String sex) {
    final p = cnnProb.clamp(1e-4, 1 - 1e-4);
    final z = [math.log(p / (1 - p)), ...colour, ageMonths.toDouble(), sex.toUpperCase().startsWith('M') ? 1.0 : 0.0];
    var s = intercept;
    for (var i = 0; i < z.length; i++) {
      s += (z[i] - mean[i]) / scale[i] * coef[i];
    }
    return 1 / (1 + math.exp(-s));
  }
}

class Classifier {
  OrtSession? _session;
  Fusion? _fusion;

  Future<void> load() async {
    _session ??= await OnnxRuntime().createSessionFromAsset('assets/model/hemosight.onnx');
    _fusion ??= Fusion(jsonDecode(await rootBundle.loadString('assets/model/fusion.json')) as Map<String, dynamic>);
  }

  /// Final probability of anemia: CNN score fused with colour numbers, age and sex.
  Future<double> predictChild(Uint8List rgb, List<double> colour, int ageMonths, String sex) async {
    final p = await predict(rgb);
    return _fusion!.prob(p, colour, ageMonths, sex);
  }

  /// CNN probability for one prepared input (128 * 384 * 3 bytes), before fusion.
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
