double clampConfidence(num? value) {
  if (value == null) return 0.0;

  final confidence = value.toDouble();
  if (confidence.isNaN || confidence.isInfinite) return 0.0;

  return confidence.clamp(0.0, 1.0).toDouble();
}


String formatConfidencePercent(num? value, {int fractionDigits = 1}) {
  return '${(clampConfidence(value) * 100).toStringAsFixed(fractionDigits)}%';
}
