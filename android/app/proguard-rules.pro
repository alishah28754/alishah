# K-TEX release build: keep classes that R8 must not remove.
# Without these, Firebase.initializeApp fails in release with
# "FirebaseCrashlytics component is not present" and the app stays on the splash.

# Firebase components are found by reflection (ComponentRegistrar)
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# FlutterFire plugins
-keep class io.flutter.plugins.firebase.** { *; }

# Crashlytics: readable crash reports
-keepattributes SourceFile,LineNumberTable,Signature,*Annotation*
-keep public class * extends java.lang.Exception

# Flutter Play Store deferred components (referenced by the Flutter engine)
-dontwarn com.google.android.play.core.**
