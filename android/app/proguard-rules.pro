# Flutter
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Firebase / Play services (auth, Firestore, Google Sign-In)
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# Hive / Gson-style model keep is Dart-side; keep JNI bits used by plugins
-keep class androidx.lifecycle.** { *; }
-keep class kotlin.Metadata { *; }
