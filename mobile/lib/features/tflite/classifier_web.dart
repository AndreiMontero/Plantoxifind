import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Web-compatible Classifier implementation.
/// Bypasses native C++ FFI / tflite_flutter so the app compiles cleanly on Web/PWA.
class Classifier {
  List<String> _labels = [];
  String? loadError;
  bool get isLoaded => _labels.isNotEmpty;

  Future<void> loadModel() async {
    await _loadLabels();
    debugPrint('Web classifier placeholder initialized (native TFLite runs on Android/iOS)');
  }

  Future<void> _loadLabels() async {
    try {
      final labelData = await rootBundle.loadString('assets/model/labels.txt');
      _labels = labelData
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      debugPrint('Web labels loaded: ${_labels.length} labels');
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
    // On web, on-device C++ TFLite FFI is unavailable; native Android/iOS builds run EfficientNet-B0 locally.
    return {
      'label': 'Unknown',
      'confidence': 0.0,
      'top3': <Map<String, dynamic>>[],
    };
  }

  Future<Map<String, dynamic>> predictStream(
    dynamic cameraImage,
    int sensorOrientation,
  ) async {
    return {
      'label': 'Point camera at plant',
      'confidence': 0.0,
      'top3': <Map<String, dynamic>>[],
    };
  }

  void close() {
    // No-op for web
  }
}
