import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/plant_names.dart';
import '../utils/confidence.dart';

class ScanRecord {
  final String imagePath;
  final String label;
  final double confidence;
  final String? commonName;
  final String? dangerLevel;
  final String timestamp;

  ScanRecord({
    required this.imagePath,
    required this.label,
    required this.confidence,
    this.commonName,
    this.dangerLevel,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'imagePath': imagePath,
    'label': label,
    'confidence': clampConfidence(confidence),
    'commonName': commonName,
    'dangerLevel': dangerLevel,
    'timestamp': timestamp,
  };

  factory ScanRecord.fromJson(Map<String, dynamic> json) => ScanRecord(
    imagePath: json['imagePath'] ?? '',
    label: json['label'] ?? '',
    confidence: clampConfidence(json['confidence'] as num?),
    commonName: json['commonName'],
    dangerLevel: json['dangerLevel'],
    timestamp: json['timestamp'] ?? '',
  );

  String get displayName => (commonName != null && commonName!.isNotEmpty)
      ? commonName!
      : PlantNames.getCommonName(label);
}

class ScanHistoryService {
  static const String _historyKey = 'scan_history';
  static const int _maxHistory = 50;

  static List<ScanRecord>? _cache;

  static Future<List<ScanRecord>> getHistory() async {
    if (_cache != null) return List.unmodifiable(_cache!);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_historyKey) ?? [];
    final validRecords = <ScanRecord>[];

    for (final s in raw) {
      try {
        final rec = ScanRecord.fromJson(jsonDecode(s));

        // Sanitize: Filter out unfinalized / corrupted / placeholder records
        final isInvalid = rec.label.isEmpty ||
            rec.label.toLowerCase() == 'unknown' ||
            rec.label.toLowerCase() == 'analyzing plant...' ||
            rec.label.toLowerCase() == 'scanning...' ||
            rec.confidence <= 0.0;
        if (isInvalid) continue;

        // Stale blob URLs from previous browser sessions are dead on web; blank them
        // so the browser does not attempt to load them and throw ERR_FILE_NOT_FOUND.
        if (kIsWeb && rec.imagePath.startsWith('blob:')) {
          validRecords.add(
            ScanRecord(
              imagePath: '',
              label: rec.label,
              confidence: rec.confidence,
              commonName: rec.commonName,
              dangerLevel: rec.dangerLevel,
              timestamp: rec.timestamp,
            ),
          );
        } else {
          validRecords.add(rec);
        }
      } catch (_) {
        // Ignore unparseable entries
      }
    }

    _cache = validRecords;
    return List.unmodifiable(_cache!);
  }

  static Future<void> addScan(ScanRecord record) async {
    // Invariant guard: Never save placeholder or zero-confidence scans
    final labelLower = record.label.trim().toLowerCase();
    if (labelLower.isEmpty ||
        labelLower == 'unknown' ||
        labelLower == 'analyzing plant...' ||
        labelLower == 'scanning...' ||
        record.confidence <= 0.0) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_historyKey) ?? [];

    final normalizedRecord = ScanRecord(
      imagePath: record.imagePath,
      label: record.label,
      confidence: clampConfidence(record.confidence),
      commonName: record.commonName,
      dangerLevel: record.dangerLevel,
      timestamp: record.timestamp,
    );

    raw.insert(0, jsonEncode(normalizedRecord.toJson()));
    if (raw.length > _maxHistory) {
      raw.removeRange(_maxHistory, raw.length);
    }
    await prefs.setStringList(_historyKey, raw);

    _cache = raw
        .map((s) {
          try {
            return ScanRecord.fromJson(jsonDecode(s));
          } catch (_) {
            return null;
          }
        })
        .whereType<ScanRecord>()
        .where((r) =>
            r.label.isNotEmpty &&
            r.label.toLowerCase() != 'analyzing plant...' &&
            r.confidence > 0.0)
        .toList();
  }

  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
    _cache = [];
  }
}
