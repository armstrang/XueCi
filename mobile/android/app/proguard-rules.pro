# Keep Flutter engine & embedding entrypoints (called via JNI from libflutter.so and Dart method channels)
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter's Android embedding references optional Play Core deferred-components classes
# (PlayStoreDeferredComponentManager / FlutterPlayStoreSplitApplication).
# XueCi does not use deferred components; suppress R8 missing-class errors without adding Play Core.
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**

# Keep Android components declared in AndroidManifest.xml (instantiated by the OS via reflection)
-keep class com.armstrang.xueci.MainActivity { *; }
-keep class com.armstrang.xueci.XueciWidget { *; }
-keep class com.armstrang.xueci.XueciWordWidget { *; }
-keep class com.armstrang.xueci.XueciStreakWidget { *; }
-keep class com.armstrang.xueci.ReminderReceiver { *; }

# Keep @JavascriptInterface bridge class & method used by legacy v1.x WebView migration
# (assets/legacy.html -> XcLegacy.done). -keepclasseswithmembers keeps the anonymous object class
# itself under R8 fullMode; Signature/InnerClasses/EnclosingMethod prevent fullMode reflection stripping.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepclasseswithmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# Keep Google Play Billing & Google Play Services Auth client API classes
-keep class com.android.billingclient.api.** { *; }
-keep class com.google.android.gms.auth.** { *; }
-dontwarn com.google.android.gms.**

# Keep sherpa-onnx JNI classes, constructors, fields, and native methods accessed by name from libsherpa-onnx-jni.so
-keep class com.k2fsa.sherpa.onnx.** { *; }
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}

# v2.0.6 force-close fix: Play asset delivery brings in WorkManager, which starts with the app (androidx.startup) and
# makes its Room database by reflection (WorkDatabase_Impl). R8 full mode drops a constructor nothing calls directly,
# and Room 2.5's own keep rule names no constructor, so the app closed on every start. Keep the constructors that
# Room and WorkManager create by name.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class * extends androidx.work.InputMerger { <init>(); }
