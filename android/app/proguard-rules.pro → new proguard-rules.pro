# Flutter
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
 
# Firebase
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
 
# Facebook
-keep class com.facebook.** { *; }
 
# Google Sign-In
-keep class com.google.android.gms.auth.** { *; }
 
# Keep model classes
-keep class com.example.vapeshop.** { *; }
 
# Prevent stripping of methods/fields annotated with Keep
-keep @androidx.annotation.Keep class * { *; }
 