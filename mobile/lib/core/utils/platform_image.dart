import 'package:flutter/widgets.dart';
import 'platform_image_io.dart'
    if (dart.library.js_interop) 'platform_image_web.dart';

Widget buildLocalImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
  Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
}) {
  return buildPlatformImage(
    path,
    fit: fit,
    width: width,
    height: height,
    errorBuilder: errorBuilder,
  );
}
