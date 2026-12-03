import 'ai_service.dart';
import '../constants/dataset_catalog.dart';
import '../utils/confidence.dart';

/// Unified classification result produced by the on-device EfficientNet-B0 model.
class ClassificationResult {
  final String label;
  final double confidence;
  final List<Map<String, dynamic>>? top3Results;

  /// Whether the scanned image actually contains a plant.
  /// False when the user scans a face, object, animal, etc.
  final bool isPlant;

  /// Whether the detected plant belongs to our verified dataset/catalog.
  final bool isInDataset;

  /// Null when resolved locally; caller fetches full plant metadata from AiService.
  final Plant? plantInfo;

  const ClassificationResult({
    required this.label,
    required this.confidence,
    this.top3Results,
    this.isPlant = true,
    this.isInDataset = true,
    this.plantInfo,
  });
}

class PlantClassificationService {
  /// Validates on-device EfficientNet-B0 predictions against the verified dataset catalog.
  Future<ClassificationResult> classify({
    required String imagePath,
    required String tfliteLabel,
    required double tfliteConfidence,
    List<Map<String, dynamic>>? tfliteTop3,
  }) async {
    final normalizedTfliteConf = clampConfidence(tfliteConfidence);
    final fallbackLabel = (tfliteLabel == 'Analyzing Plant...' || tfliteLabel.isEmpty)
        ? 'Unknown'
        : tfliteLabel;
    final bool isInDataset = fallbackLabel != 'Unknown' &&
        fallbackLabel != 'NON PLANT' &&
        fallbackLabel != 'NON_PLANT' &&
        normalizedTfliteConf >= 0.20 &&
        DatasetCatalog.containsSpecies(scientificName: fallbackLabel);

    return ClassificationResult(
      label: fallbackLabel,
      confidence: normalizedTfliteConf,
      top3Results: tfliteTop3,
      isPlant: !(fallbackLabel == 'Unknown' && normalizedTfliteConf == 0.0) &&
          fallbackLabel != 'NON PLANT' &&
          fallbackLabel != 'NON_PLANT',
      isInDataset: isInDataset,
      plantInfo: null,
    );
  }
}
