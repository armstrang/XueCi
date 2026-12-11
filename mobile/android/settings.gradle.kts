pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

include(":app")

// Play bundles only (XC_PLAY=1): the offline speech model and the pictures ride in their own on-demand asset packs
// (asr_pack/, art_pack/). Every other build leaves the modules out, and the APK keeps both inside
// (app/build.gradle.kts).
if (providers.environmentVariable("XC_PLAY").orNull == "1") {
    include(":asr_pack")
    // the pictures only when mobile/tool/make_art.py --render made them (a build without them still works: hanzi)
    if (file("art_pack/src/main/assets/art/index.txt").exists()) include(":art_pack")
}

// v2.1: the chapter dialogue voices ride in their own on-demand pack (voice_pack/), only when CI fetched the clips
// (the release asset voice-pack-v1.zip); without them the app speaks the dialogues with the phone's TTS.
if (providers.environmentVariable("XC_PLAY").orNull == "1" && file("voice_pack/src/main/assets/voice/index.json").exists()) {
    include(":voice_pack")
}
