// Conditional export: uses classifier_web.dart on Web (JS/WASM) and classifier_native.dart on Mobile/Desktop
export 'classifier_native.dart'
    if (dart.library.js_interop) 'classifier_web.dart';
