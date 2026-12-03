import 'dart:io';
import 'package:flutter/material.dart';

Widget buildPlatformImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
  Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
}) {
  final file = File(path);
  if (!file.existsSync()) {
    return errorBuilder != null
        ? errorBuilder(
            // ignore: null_check_always_fails
            null as dynamic,
            'File does not exist',
            null,
          )
        : Container(
            width: width,
            height: height,
            color: Colors.grey.shade200,
            child: const Icon(Icons.broken_image, color: Colors.grey),
          );
  }
  return Image.file(
    file,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: errorBuilder,
  );
}
