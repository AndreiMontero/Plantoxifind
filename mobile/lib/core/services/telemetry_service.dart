import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class ScanFeedbackItem {
  final String feedbackId;
  final String deviceId;
  final String predictedSpecies;
  final double confidence;
  final bool isCorrect;
  final String? alternateSpecies;
  final String timestamp;

  ScanFeedbackItem({
    required this.feedbackId,
    required this.deviceId,
    required this.predictedSpecies,
    required this.confidence,
    required this.isCorrect,
    this.alternateSpecies,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'feedback_id': feedbackId,
    'device_id': deviceId,
    'predicted_species': predictedSpecies,
    'confidence': confidence,
    'is_correct': isCorrect,
    if (alternateSpecies != null) 'alternate_species': alternateSpecies,
    'timestamp': timestamp,
  };

  factory ScanFeedbackItem.fromJson(Map<String, dynamic> json) =>
      ScanFeedbackItem(
        feedbackId: json['feedback_id'] ?? '',
        deviceId: json['device_id'] ?? '',
        predictedSpecies: json['predicted_species'] ?? '',
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
        isCorrect: json['is_correct'] ?? true,
        alternateSpecies: json['alternate_species'],
        timestamp: json['timestamp'] ?? '',
      );
}

class TelemetryService {
  static const String _deviceIdKey = 'telemetry_device_id';
  static const String _pendingQueueKey = 'telemetry_pending_feedback_queue';

  static String? _cachedDeviceId;

  /// Retrieves or lazily creates an anonymous, persistent device identifier.
  static Future<String> getDeviceId() async {
    if (_cachedDeviceId != null) return _cachedDeviceId!;
    final prefs = await SharedPreferences.getInstance();
    String? id = prefs.getString(_deviceIdKey);
    if (id == null || id.isEmpty) {
      final random = Random.secure();
      final values = List<int>.generate(16, (i) => random.nextInt(256));
      id = values.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString(_deviceIdKey, id);
    }
    _cachedDeviceId = id;
    return id;
  }

  /// Records a user's validation vote on a plant prediction.
  /// Attempts immediate network submission; buffers locally if offline.
  static Future<bool> recordFeedback({
    required String predictedSpecies,
    required double confidence,
    required bool isCorrect,
    String? alternateSpecies,
  }) async {
    try {
      final deviceId = await getDeviceId();
      final random = Random.secure();
      final feedbackId =
          'fb_${DateTime.now().millisecondsSinceEpoch}_${random.nextInt(9999)}';

      final item = ScanFeedbackItem(
        feedbackId: feedbackId,
        deviceId: deviceId,
        predictedSpecies: predictedSpecies,
        confidence: confidence,
        isCorrect: isCorrect,
        alternateSpecies: alternateSpecies,
        timestamp: DateTime.now().toUtc().toIso8601String(),
      );

      // Attempt immediate dispatch
      final sent = await _sendPayload(item.toJson());
      if (!sent) {
        await _enqueuePending(item);
      } else {
        // Attempt to flush previous pending items if online
        syncPendingFeedback();
      }
      return true;
    } catch (e) {
      debugPrint('Error recording scan telemetry: $e');
      return false;
    }
  }

  /// Sends a single feedback payload to AWS API Gateway.
  static Future<bool> _sendPayload(Map<String, dynamic> payload) async {
    try {
      final url = Uri.parse('${AppConfig.apiBaseUrl}/feedback/scan');
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 4));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('Telemetry send failed (will queue offline): $e');
      return false;
    }
  }

  /// Buffers feedback locally for offline resilience.
  static Future<void> _enqueuePending(ScanFeedbackItem item) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_pendingQueueKey) ?? [];
    raw.add(jsonEncode(item.toJson()));
    if (raw.length > 50) {
      raw.removeRange(0, raw.length - 50);
    }
    await prefs.setStringList(_pendingQueueKey, raw);
  }

  /// Flushes locally queued feedback items once internet connectivity returns.
  static Future<void> syncPendingFeedback() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_pendingQueueKey) ?? [];
      if (raw.isEmpty) return;

      final List<String> remaining = [];
      for (final s in raw) {
        try {
          final payload = jsonDecode(s) as Map<String, dynamic>;
          final success = await _sendPayload(payload);
          if (!success) {
            remaining.add(s);
          }
        } catch (_) {
          // Drop corrupted entry
        }
      }

      await prefs.setStringList(_pendingQueueKey, remaining);
    } catch (e) {
      debugPrint('Error syncing queued feedback: $e');
    }
  }
}
