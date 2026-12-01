# Keep Flutter engine & embedding entrypoints
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep Android components declared in AndroidManifest.xml
-keep class com.armstrang.xueci.MainActivity { *; }
-keep class com.armstrang.xueci.XueciWidget { *; }
-keep class com.armstrang.xueci.XueciWordWidget { *; }
-keep class com.armstrang.xueci.ReminderReceiver { *; }

# Keep @JavascriptInterface methods used by legacy v1.x WebView migration
-keepattributes *Annotation*
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# Keep Google Play Billing client classes
-keep class com.android.billingclient.api.** { *; }

# Keep sherpa-onnx JNI bindings and data classes
-keep class com.k2fsa.sherpa.onnx.** { *; }
