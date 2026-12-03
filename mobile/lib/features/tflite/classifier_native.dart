import 'dart:io';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

/// Direct, zero-copy frame preprocessor for real-time camera stream.
/// Used on Android (YUV420) only — iOS uses the safer _preprocessFromImg path.
List<List<List<List<double>>>> _preprocessFrame(
  CameraImage image,
  int sensorOrientation,
) {
  final int w = image.width;
  final int h = image.height;
  final int shorter = min(w, h);
  final int cropSize = (shorter * 0.65).round();
  final int cropX = (w - cropSize) ~/ 2;
  final int cropY = (h - cropSize) ~/ 2;
  final int csm1 = cropSize - 1;
  final double step = csm1 / 223.0;

  final Uint8List p0 = image.planes[0].bytes;
  final int p0rs = image.planes[0].bytesPerRow;
  final int p0ps = image.planes[0].bytesPerPixel ?? 1;

  final Uint8List? p1 =
      image.planes.length > 1 ? image.planes[1].bytes : null;
  final int p1rs =
      image.planes.length > 1 ? image.planes[1].bytesPerRow : 0;
  final int p1ps = image.planes.length > 1
      ? (image.planes[1].bytesPerPixel ?? 1)
      : 0;

  final Uint8List? p2 =
      image.planes.length > 2 ? image.planes[2].bytes : null;

  final int wm1 = w - 1;
  final int hm1 = h - 1;

  final output = List<List<List<double>>>.generate(
    224,
    (_) => List<List<double>>.generate(224, (_) => [0.0, 0.0, 0.0]),
  );

  final bool isLandscape = w > h;

  for (int py = 0; py < 224; py++) {
    final double v = py * step;
    final double vInv = csm1 - v;
    final row = output[py];

    for (int px = 0; px < 224; px++) {
      final double u = px * step;
      final double uInv = csm1 - u;

      int sx, sy;
      if (isLandscape && sensorOrientation == 90) {
        sx = cropX + vInv.round();
        sy = cropY + u.round();
      } else if (isLandscape && sensorOrientation == 270) {
        sx = cropX + v.round();
        sy = cropY + uInv.round();
      } else if (isLandscape && sensorOrientation == 180) {
        sx = cropX + uInv.round();
        sy = cropY + vInv.round();
      } else {
        sx = cropX + u.round();
        sy = cropY + v.round();
      }

      if (sx < 0) {
        sx = 0;
      } else if (sx > wm1) {
        sx = wm1;
      }
      if (sy < 0) {
        sy = 0;
      } else if (sy > hm1) {
        sy = hm1;
      }

      final pixel = row[px];

      if (p1 != null && p2 != null) {
        final int yIdx = sy * p0rs + sx * p0ps;
        final int uvIdx = (sy >> 1) * p1rs + (sx >> 1) * p1ps;
        if (yIdx < p0.length && uvIdx < p1.length && uvIdx < p2.length) {
          final int yVal = p0[yIdx];
          final int uVal = p1[uvIdx];
          final int vVal = p2[uvIdx];

          double r = yVal + 1.402 * (vVal - 128);
          double g = yVal - 0.344136 * (uVal - 128) - 0.714136 * (vVal - 128);
          double b = yVal + 1.772 * (uVal - 128);
          pixel[0] = r < 0 ? 0 : (r > 255 ? 255 : r);
          pixel[1] = g < 0 ? 0 : (g > 255 ? 255 : g);
          pixel[2] = b < 0 ? 0 : (b > 255 ? 255 : b);
        }
      }
    }
  }

  return [output];
}

/// Direct, zero-copy frame preprocessor for real-time camera stream on iOS (BGRA8888).
/// Samples directly from raw camera plane bytes with proper sensor orientation rotation.
List<List<List<List<double>>>> _preprocessBgraFrame(
  CameraImage image,
  int sensorOrientation,
) {
  final int w = image.width;
  final int h = image.height;
  final int shorter = min(w, h);
  final int cropSize = (shorter * 0.70).round();
  final int cropX = (w - cropSize) ~/ 2;
  final int cropY = (h - cropSize) ~/ 2;
  final int csm1 = cropSize - 1;
  final double step = csm1 / 223.0;

  final Uint8List bytes = image.planes[0].bytes;
  final int bytesPerRow = image.planes[0].bytesPerRow;

  final int wm1 = w - 1;
  final int hm1 = h - 1;

  final output = List<List<List<double>>>.generate(
    224,
    (_) => List<List<double>>.generate(224, (_) => [0.0, 0.0, 0.0]),
  );

  final bool isLandscape = w > h;

  for (int py = 0; py < 224; py++) {
    final double v = py * step;
    final double vInv = csm1 - v;
    final row = output[py];

    for (int px = 0; px < 224; px++) {
      final double u = px * step;
      final double uInv = csm1 - u;

      int sx, sy;
      if (isLandscape && sensorOrientation == 90) {
        // iOS AVFoundation Landscape-Right buffer rotated 90° clockwise to Portrait upright
        sx = cropX + v.round();
        sy = cropY + uInv.round();
      } else if (isLandscape && sensorOrientation == 270) {
        // Landscape-Left buffer rotated 270° clockwise to Portrait upright
        sx = cropX + vInv.round();
        sy = cropY + u.round();
      } else if (isLandscape && sensorOrientation == 180) {
        sx = cropX + uInv.round();
        sy = cropY + vInv.round();
      } else {
        sx = cropX + u.round();
        sy = cropY + v.round();
      }

      if (sx < 0) {
        sx = 0;
      } else if (sx > wm1) {
        sx = wm1;
      }
      if (sy < 0) {
        sy = 0;
      } else if (sy > hm1) {
        sy = hm1;
      }

      final int bpp = image.planes[0].bytesPerPixel ?? 4;
      final int offset = sy * bytesPerRow + sx * bpp;
      if (offset + 2 < bytes.length) {
        final pixel = row[px];
        pixel[0] = bytes[offset + 2].toDouble(); // R
        pixel[1] = bytes[offset + 1].toDouble(); // G
        pixel[2] = bytes[offset].toDouble();     // B
      }
    }
  }

  return [output];
}

/// Direct, zero-copy frame preprocessor for real-time camera stream on iOS
/// when AVFoundation outputs Bi-Planar NV12 (2 planes: Y luminance + interleaved UV).
List<List<List<List<double>>>> _preprocessNv12Frame(
  CameraImage image,
  int sensorOrientation,
) {
  final int w = image.width;
  final int h = image.height;
  final int shorter = min(w, h);
  final int cropSize = (shorter * 0.70).round();
  final int cropX = (w - cropSize) ~/ 2;
  final int cropY = (h - cropSize) ~/ 2;
  final int csm1 = cropSize - 1;
  final double step = csm1 / 223.0;

  final Uint8List p0 = image.planes[0].bytes; // Y plane
  final int p0rs = image.planes[0].bytesPerRow;

  final Uint8List p1 = image.planes[1].bytes; // UV interleaved plane
  final int p1rs = image.planes[1].bytesPerRow;

  final int wm1 = w - 1;
  final int hm1 = h - 1;

  final output = List<List<List<double>>>.generate(
    224,
    (_) => List<List<double>>.generate(224, (_) => [0.0, 0.0, 0.0]),
  );

  final bool isLandscape = w > h;

  for (int py = 0; py < 224; py++) {
    final double v = py * step;
    final double vInv = csm1 - v;
    final row = output[py];

    for (int px = 0; px < 224; px++) {
      final double u = px * step;
      final double uInv = csm1 - u;

      int sx, sy;
      if (isLandscape && sensorOrientation == 90) {
        // iOS AVFoundation Landscape-Right buffer rotated 90° clockwise to Portrait upright
        sx = cropX + v.round();
        sy = cropY + uInv.round();
      } else if (isLandscape && sensorOrientation == 270) {
        // Landscape-Left buffer rotated 270° clockwise to Portrait upright
        sx = cropX + vInv.round();
        sy = cropY + u.round();
      } else if (isLandscape && sensorOrientation == 180) {
        sx = cropX + uInv.round();
        sy = cropY + vInv.round();
      } else {
        sx = cropX + u.round();
        sy = cropY + v.round();
      }

      if (sx < 0) {
        sx = 0;
      } else if (sx > wm1) {
        sx = wm1;
      }
      if (sy < 0) {
        sy = 0;
      } else if (sy > hm1) {
        sy = hm1;
      }

      final pixel = row[px];
      final int yIdx = sy * p0rs + sx;
      // In NV12, U and V are interleaved at half resolution: (sy / 2), (sx / 2) * 2
      final int uvRow = sy >> 1;
      final int uvCol = (sx >> 1) << 1;
      final int uvIdx = uvRow * p1rs + uvCol;

      if (yIdx < p0.length && uvIdx + 1 < p1.length) {
        final int yVal = p0[yIdx];
        final int uVal = p1[uvIdx];
        final int vVal = p1[uvIdx + 1];

        double r = yVal + 1.402 * (vVal - 128);
        double g = yVal - 0.344136 * (uVal - 128) - 0.714136 * (vVal - 128);
        double b = yVal + 1.772 * (uVal - 128);
        pixel[0] = r < 0 ? 0 : (r > 255 ? 255 : r);
        pixel[1] = g < 0 ? 0 : (g > 255 ? 255 : g);
        pixel[2] = b < 0 ? 0 : (b > 255 ? 255 : b);
      }
    }
  }

  return [output];
}

class Classifier {
  static final Classifier _instance = Classifier._internal();
  factory Classifier() => _instance;
  Classifier._internal();

  Interpreter? _interpreter;
  List<String> _labels = [];
  bool _isModelLoading = false;
  String? loadError;
  int _iosStreamErrors = 0;

  bool get isLoaded => _interpreter != null && _labels.isNotEmpty;
  bool get isLoading => _isModelLoading;

  static List<double> _softmax(List<double> logits) {
    final maxLogit = logits.reduce((a, b) => a > b ? a : b);
    final exps = logits.map((l) => exp(l - maxLogit)).toList();
    final sum = exps.reduce((a, b) => a + b);
    return exps.map((e) => e / sum).toList();
  }

  static List<double> _toProbs(List<double> output) {
    final allInRange = output.every((v) => v >= 0.0 && v <= 1.0);
    final sum = output.reduce((a, b) => a + b);
    if (allInRange && (sum - 1.0).abs() < 0.1 && sum > 0.0) {
      return output.map((p) => p / sum).toList();
    }
    return _softmax(output);
  }

  // Labels that are not botanical species — never surface as plant IDs
  static const Set<String> _junkLabels = {
    'NON PLANT',
    'NON_PLANT',
    'manual_images',
  };

  Map<String, dynamic> _extractTopResults(List<double> probabilities) {
    final indexed = probabilities.asMap().entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (indexed.isEmpty) {
      return {
        'label': 'Unknown',
        'confidence': 0.0,
        'top3': <Map<String, dynamic>>[],
      };
    }

    final topEntry = indexed.first;
    final topLabel = _labels[topEntry.key];

    if (_junkLabels.contains(topLabel) || topEntry.value < 0.20) {
      final double clampedConf = topEntry.value.clamp(0.0, 1.0);
      return {
        'label': 'NON PLANT',
        'confidence': clampedConf,
        'top3': <Map<String, dynamic>>[
          {'label': 'NON PLANT', 'confidence': clampedConf}
        ],
      };
    }

    final topCandidates = indexed
        .where((e) => e.value >= 0.001 && !_junkLabels.contains(_labels[e.key]))
        .take(3)
        .toList();

    if (topCandidates.isEmpty) {
      return {
        'label': 'Unknown',
        'confidence': 0.0,
        'top3': <Map<String, dynamic>>[],
      };
    }

    final top3 = topCandidates.map((e) {
      return {
        'label': _labels[e.key],
        'confidence': e.value.clamp(0.0, 1.0),
      };
    }).toList();

    return {
      'label': top3.first['label'],
      'confidence': top3.first['confidence'] as double,
      'top3': top3,
    };
  }

  Future<void> loadModel() async {
    if (_interpreter != null) return;
    if (_isModelLoading) return;
    _isModelLoading = true;
    loadError = null;

    try {
      final options = InterpreterOptions()..threads = 2;

      // On iOS / native devices, loading via an explicit file path on disk
      // enables OS-level mmap with correct 64-bit page alignment.
      try {
        final docDir = await getApplicationSupportDirectory();
        final modelFile = File('${docDir.path}/plant_classifier.tflite');
        final data = await rootBundle.load('assets/model/plant_classifier.tflite');
        final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        if (!await modelFile.exists() || await modelFile.length() != bytes.lengthInBytes) {
          await modelFile.writeAsBytes(bytes, flush: true);
        }
        _interpreter = Interpreter.fromFile(modelFile, options: options);
        debugPrint('TFLite model loaded from file successfully');
      } catch (fileErr) {
        debugPrint('fromFile failed ($fileErr), falling back to fromAsset');
        _interpreter = await Interpreter.fromAsset(
          'assets/model/plant_classifier.tflite',
          options: options,
        );
        debugPrint('TFLite model loaded from asset successfully');
      }
      await _loadLabels();
    } catch (e) {
      loadError = e.toString();
      debugPrint('Failed to load TFLite model or labels: $e');
    } finally {
      _isModelLoading = false;
    }
  }

  Future<void> _loadLabels() async {
    try {
      final labelData = await rootBundle.loadString('assets/model/labels.txt');
      _labels = labelData
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      debugPrint('Labels loaded: ${_labels.length} labels');
    } catch (e) {
      debugPrint('Failed to load labels: $e');
      _labels = [
        'Non-Toxic (Safe)',
        'Toxic (Oleander)',
        'Toxic (Dieffenbachia)',
        'Toxic (Castor Bean)',
      ];
    }
  }

  Future<Map<String, dynamic>> predict(String imagePath) async {
    if (_interpreter == null) {
      return {'label': 'Error (Model not loaded)', 'confidence': 0.0};
    }

    try {
      final imageData = await File(imagePath).readAsBytes();
      final image = await compute(img.decodeImage, imageData);
      if (image == null) {
        return {'label': 'Error (Invalid Image)', 'confidence': 0.0};
      }

      final orientedImage = img.bakeOrientation(image);
      final resizedImage = img.copyResizeCropSquare(orientedImage, size: 224);

      final input = List.generate(
        1,
        (i) => List.generate(
          224,
          (y) => List.generate(224, (x) {
            final pixel = resizedImage.getPixel(x, y);
            return [pixel.r.toDouble(), pixel.g.toDouble(), pixel.b.toDouble()];
          }),
        ),
      );

      final output = List.filled(
        1 * _labels.length,
        0.0,
      ).reshape([1, _labels.length]);

      try {
        _interpreter!.run(input, output);
      } catch (e) {
        debugPrint('Error during interpreter.run: $e');
        return {'label': 'Error (Inference Failed)', 'confidence': 0.0};
      }

      final result = output[0] as List<double>;
      final probabilities = _toProbs(result);
      return _extractTopResults(probabilities);
    } catch (e) {
      debugPrint('Inference error: $e');
    }

    return {'label': 'Unknown', 'confidence': 0.0, 'top3': <Map<String, dynamic>>[]};
  }

  /// Real-time stream inference from CameraImage frames.
  ///
  /// On iOS, the direct raw-pixel FFI path causes silent crashes due to
  /// dart:ffi memory marshalling differences on Darwin. Instead, we convert
  /// the BGRA8888 CameraImage → img.Image → resize → tensor, which is the
  /// same proven pipeline as predict() (manual capture) that already works.
  ///
  /// On Android, we keep the fast direct YUV420 → tensor preprocessing.
  Future<Map<String, dynamic>> predictStream(
    dynamic cameraImage,
    int sensorOrientation,
  ) async {
    final interp = _interpreter;
    if (interp == null) {
      final msg = loadError != null ? '[INIT_ERR] $loadError' : '[ERR] Interpreter null';
      debugPrint('predictStream: $msg');
      return {'label': msg, 'confidence': 0.0, 'error': true};
    }

    String stage = '1_PREP';
    try {
      final camImg = cameraImage as CameraImage;
      List<List<List<List<double>>>> input;

      if (Platform.isIOS) {
        if (camImg.planes.length >= 2) {
          // iOS Bi-Planar NV12 (Y luminance + interleaved UV chrominance)
          stage = '1_PREPROCESS_IOS_NV12';
          input = _preprocessNv12Frame(camImg, sensorOrientation);
        } else {
          // iOS Single-Planar BGRA8888
          stage = '1_PREPROCESS_IOS_BGRA';
          input = _preprocessBgraFrame(camImg, sensorOrientation);
        }
      } else {
        // Android path: fast direct YUV420 → tensor
        stage = '1_PREPROCESS_YUV';
        input = _preprocessFrame(camImg, sensorOrientation);
      }

      stage = '3_INFERENCE_RUN';
      final output = List.filled(
        1 * _labels.length,
        0.0,
      ).reshape([1, _labels.length]);

      try {
        interp.run(input, output);
      } catch (e) {
        return {'label': '[ERR] Run failed: $e', 'confidence': 0.0, 'error': true};
      }

      stage = '4_POSTPROCESS';
      // Reset error counter on success
      _iosStreamErrors = 0;

      final result = output[0] as List<double>;
      final probabilities = _toProbs(result);
      return _extractTopResults(probabilities);
    } catch (e, st) {
      _iosStreamErrors++;
      final errorMsg = '[$stage] ${e.toString().replaceAll('\n', ' ')}';
      // Log first 5 errors, then every 50th to avoid spam
      if (_iosStreamErrors <= 5 || _iosStreamErrors % 50 == 0) {
        debugPrint('Stream inference error #$_iosStreamErrors: $errorMsg');
        debugPrint('Stack: ${st.toString().split('\n').take(3).join('\n')}');
      }
      return {'label': errorMsg, 'confidence': 0.0, 'error': true};
    }
  }

  void close() {
    // Keep interpreter resident in memory across normal navigation to avoid
    // JNI memory segmentation faults and reload delays.
  }

  void forceClose() {
    _interpreter?.close();
    _interpreter = null;
  }
}

