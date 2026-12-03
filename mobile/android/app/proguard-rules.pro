# TensorFlow Lite ProGuard rules
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**

# Add specific rules for the reported missing class if needed, but the wildcard above covers it.
-keep class org.tensorflow.lite.gpu.** { *; }
-dontwarn org.tensorflow.lite.gpu.**
