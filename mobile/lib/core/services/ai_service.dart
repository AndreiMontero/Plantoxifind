import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class Plant {
  final String scientificName;
  final String commonName;
  final String family;
  final String description;
  final String dangerLevel;
  final String toxicitySource;
  final String symptoms;
  final String firstAid;
  final List<String> imageReferences;
  final String primaryUses;
  final String edibilityStatus;
  final String medicinalBenefits;

  Plant({
    required this.scientificName,
    required this.commonName,
    required this.family,
    required this.description,
    required this.dangerLevel,
    required this.toxicitySource,
    required this.symptoms,
    required this.firstAid,
    required this.imageReferences,
    required this.primaryUses,
    required this.edibilityStatus,
    this.medicinalBenefits = '',
  });

  factory Plant.fromJson(Map<String, dynamic> json) {
    final sci = json['scientific_name'] ?? '';
    final comm = json['common_name'] ?? '';
    final primary = json['primary_uses'] ?? '';
    final med = json['medicinal_benefits'] ?? json['medicinal_uses'] ?? '';

    return Plant(
      scientificName: sci,
      commonName: comm,
      family: json['family'] ?? '',
      description: json['description'] ?? '',
      dangerLevel: json['toxic_level'] ?? json['danger_level'] ?? 'unknown',
      toxicitySource: json['how_toxic'] ?? json['toxicity_source'] ?? '',
      symptoms: json['symptoms'] ?? '',
      firstAid: json['first_aid'] ?? '',
      imageReferences: List<String>.from(json['image_references'] ?? []),
      primaryUses: primary,
      edibilityStatus: json['edibility_status'] ?? '',
      medicinalBenefits: med,
    );
  }

  Map<String, dynamic> toJson() => {
        'scientific_name': scientificName,
        'common_name': commonName,
        'family': family,
        'description': description,
        'toxic_level': dangerLevel,
        'how_toxic': toxicitySource,
        'symptoms': symptoms,
        'first_aid': firstAid,
        'image_references': imageReferences,
        'primary_uses': primaryUses,
        'edibility_status': edibilityStatus,
        'medicinal_benefits': medicinalBenefits,
      };
}

class AiService {
  static const String _baseUrl = AppConfig.apiBaseUrl;

  static const String _cachePrefix = 'plant_cache_';

  /// Clears all cached plant JSON entries from SharedPreferences.
  Future<void> clearPlantCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_cachePrefix)).toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (e) {
      debugPrint('Error clearing plant cache: $e');
    }
  }

  Future<Plant?> getPlantInfo(String scientificName, {bool forceRefresh = false}) async {
    final cleanName = scientificName.trim();
    if (cleanName.isEmpty ||
        cleanName.toLowerCase() == 'unknown' ||
        cleanName.toLowerCase() == 'analyzing plant...' ||
        cleanName.toLowerCase() == 'point camera at plant') {
      return null;
    }

    final cacheKey = '$_cachePrefix${cleanName.toLowerCase()}';

    try {
      final url = forceRefresh
          ? '$_baseUrl/api/plants/${Uri.encodeComponent(scientificName)}?_t=${DateTime.now().millisecondsSinceEpoch}'
          : '$_baseUrl/api/plants/${Uri.encodeComponent(scientificName)}';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final plant = Plant.fromJson(jsonDecode(response.body));
        // Cache for offline use
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(cacheKey, jsonEncode(plant.toJson()));
        return plant;
      } else if (response.statusCode == 404) {
        return null;
      } else {
        throw Exception('Failed to load plant info');
      }
    } catch (e) {
      debugPrint('Error fetching plant info: $e');
      // Fall back to offline cache
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(cacheKey);
      if (cached != null) {
        return Plant.fromJson(jsonDecode(cached));
      }
      return null;
    }
  }

  Future<List<Plant>> searchPlants(String query) async {
    try {
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/api/plants/search?q=${Uri.encodeComponent(query)}',
        ),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> results = data['results'] ?? [];
        return results.map((json) => Plant.fromJson(json)).toList();
      } else {
        throw Exception('Failed to search plants');
      }
    } catch (e) {
      debugPrint('Error searching plants: $e');
      return [];
    }
  }

  Future<List<Plant>> browsePlants({bool forceRefresh = false}) async {
    try {
      final url = forceRefresh
          ? '$_baseUrl/api/plants/search?_t=${DateTime.now().millisecondsSinceEpoch}'
          : '$_baseUrl/api/plants/search';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> results = data['results'] ?? [];
        return results.map((json) => Plant.fromJson(json)).toList();
      } else {
        throw Exception('Failed to browse plants');
      }
    } catch (e) {
      debugPrint('Error browsing plants: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getLatestModelVersion() async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl/api/model/version'));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to get model version');
      }
    } catch (e) {
      debugPrint('Error getting model version: $e');
      return null;
    }
  }
}
