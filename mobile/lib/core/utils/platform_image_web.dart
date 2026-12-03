import 'dart:convert';
import 'package:flutter/material.dart';

Widget _buildPlaceholder(double? width, double? height) {
  return Container(
    width: width,
    height: height,
    color: const Color(0xFFEAEFEA),
    child: Center(
      child: Icon(
        Icons.local_florist_outlined,
        size: 40,
        color: const Color(0xFF2E6F40).withValues(alpha: 0.35),
      ),
    ),
  );
}

Widget buildPlatformImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
  Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
}) {
  if (path.isEmpty) {
    return errorBuilder != null
        ? errorBuilder(
            null as dynamic,
            'Empty image path',
            null,
          )
        : _buildPlaceholder(width, height);
  }

  // Directly decode in-memory base64 data URLs without network requests
  if (path.startsWith('data:image')) {
    try {
      final commaIdx = path.indexOf(',');
      final base64Data = commaIdx != -1 ? path.substring(commaIdx + 1) : path;
      final bytes = base64Decode(base64Data);
      return Image.memory(
        bytes,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: errorBuilder ??
            (context, error, stackTrace) => _buildPlaceholder(width, height),
      );
    } catch (_) {
      return _buildPlaceholder(width, height);
    }
  }

  return Image.network(
    path,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: errorBuilder ??
        (context, error, stackTrace) => _buildPlaceholder(width, height),
  );
}
