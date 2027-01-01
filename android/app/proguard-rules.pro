# Keep FFmpegKit & SmartException classes for R8/ProGuard
-dontwarn com.arthenica.smartexception.**
-keep class com.arthenica.smartexception.** { *; }
-dontwarn com.arthenica.ffmpegkit.**
-keep class com.arthenica.ffmpegkit.** { *; }
