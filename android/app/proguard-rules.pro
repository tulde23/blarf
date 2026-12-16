# MediaPipe's native code calls back into these by name.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.ai.edge.litertlm.**
-dontwarn com.google.auto.value.**
-dontwarn javax.lang.model.**
-dontwarn javax.annotation.**

# MediaPipe's logger finds its caller by class name, and crashes the app at launch if it's renamed.
-keep class com.google.common.flogger.** { *; }

# LiteRT's native code calls back into these by name.
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
