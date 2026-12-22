// Runs the heavy image work in a background isolate so the screen stays smooth.
import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../model/eyelid_finder.dart';
import 'image_ops.dart';
import 'pipeline.dart';

/// Upright photo, at most [maxSide] px, ready for the crop box and the pipeline.
class DecodedPhoto {
  DecodedPhoto(this.rgb, this.image);
  final Rgb rgb;
  final ui.Image image; // same pixels, for display; box coordinates match [rgb]
}

/// Decode bytes, apply EXIF rotation, shrink to 1600 px. Throws [FormatException] if the
/// file is not an image.
Future<DecodedPhoto> decodePhoto(Uint8List bytes) async {
  final rgb = await Isolate.run(() {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw const FormatException('not an image');
    var im = img.bakeOrientation(decoded);
    im = im.convert(format: img.Format.uint8, numChannels: 3);
    final full = Rgb(im.width, im.height, Uint8List.fromList(im.getBytes(order: img.ChannelOrder.rgb)));
    return fitWithin(full, maxSide);
  });
  final rgba = Uint8List(rgb.length * 4);
  for (var i = 0; i < rgb.length; i++) {
    rgba[i * 4] = rgb.pixels[i * 3];
    rgba[i * 4 + 1] = rgb.pixels[i * 3 + 1];
    rgba[i * 4 + 2] = rgb.pixels[i * 3 + 2];
    rgba[i * 4 + 3] = 255;
  }
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, rgb.width, rgb.height, ui.PixelFormat.rgba8888, c.complete);
  return DecodedPhoto(rgb, await c.future);
}

/// inference.Predictor.to_cutout: photo checks, eyelid finder (inside the box, if one was drawn;
/// [eyelid] when the confirm screen already found it), cut-out, prepared input.
Future<PipelineResult> analyse(Rgb photo, Box? box, EyelidFinder finder, {Uint8List? eyelid}) async {
  final rgb = await Isolate.run(() => boxedPhoto(photo, box));
  if (rgb == null) return PipelineResult.problems([Problem.boxTooSmall]);
  final problems = await Isolate.run(() => checkQuality(rgb));
  if (problems.isNotEmpty) return PipelineResult.problems(problems);
  var m = box == null ? eyelid : null;
  if (m == null) {
    m = (await finder.find(rgb)).$1;
    if (m == null && box == null) return PipelineResult.problems([Problem.eyelidNotFound]);
  }
  final mask = m;
  return Isolate.run(() => finishPipeline(rgb, mask));
}
