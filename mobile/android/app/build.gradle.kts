import java.io.File

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signing keys never enter this public repo. CI writes each key from a repository secret into a temporary file and
// passes its path and passwords as environment variables:
// - sideload key (the APK on GitHub, release and alpha builds): XC_SIGN_KEYSTORE + XC_SIGN_STORE_PASSWORD,
//   XC_SIGN_KEY_ALIAS, XC_SIGN_KEY_PASSWORD, from the secrets XC_SIGN_* (made by the "Make sideload key" workflow).
//   Android only accepts an update signed with the same key, so this key never changes once set.
// - Google Play upload key (the app bundle, XC_PLAY=1): XC_UPLOAD_KEYSTORE + XC_UPLOAD_*, from the secrets XC_UPLOAD_*.
// Without them (forks, local builds) the app is signed with the machine's own debug key: fine for trying it, never
// for sharing. The old public key keystore/xueci.jks was retired in Dec 2026 (it stays in the git history).
val upStore: String? = System.getenv("XC_UPLOAD_KEYSTORE")
val hasUpload = upStore != null && File(upStore).exists()
val signStore: String? = System.getenv("XC_SIGN_KEYSTORE")
val hasSign = signStore != null && File(signStore).exists()

val xcAbis: List<String> = (project.findProperty("XC_ABIS") as? String ?: System.getenv("XC_ABIS"))
    ?.split(",")
    ?.map { it.trim() }
    ?.filter { it.isNotEmpty() }
    .orEmpty()

android {
    namespace = "com.armstrang.xueci"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.armstrang.xueci"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk {
            abiFilters += if (xcAbis.isNotEmpty()) xcAbis else listOf("arm64-v8a", "armeabi-v7a")
        }
    }

    signingConfigs {
        if (hasSign) {
            create("sideload") {
                storeFile = File(signStore!!)
                storePassword = System.getenv("XC_SIGN_STORE_PASSWORD")
                keyAlias = System.getenv("XC_SIGN_KEY_ALIAS")
                keyPassword = System.getenv("XC_SIGN_KEY_PASSWORD")
            }
        }
        if (hasUpload) {
            create("upload") {
                storeFile = File(upStore!!)
                storePassword = System.getenv("XC_UPLOAD_STORE_PASSWORD")
                keyAlias = System.getenv("XC_UPLOAD_KEY_ALIAS")
                keyPassword = System.getenv("XC_UPLOAD_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            signingConfig = signingConfigs.getByName(
                when {
                    System.getenv("XC_PLAY") == "1" && hasUpload -> "upload"
                    hasSign -> "sideload"
                    else -> "debug"
                },
            )
        }
        debug {
            if (hasSign) signingConfig = signingConfigs.getByName("sideload")
        }
    }

    // The offline speech model (mobile/tool/fetch_sherpa.py puts it in asr_pack/src/main/assets/sherpa/asr/) and the
    // pictures (mobile/tool/make_art.py --render puts them in art_pack/src/main/assets/art/).
    if (System.getenv("XC_PLAY") == "1") {
        // Google Play: on-demand asset packs, downloaded the first time a speaking screen opens (AsrPack.kt) or a
        // picture is wanted (ArtPack.kt)
        assetPacks.add(":asr_pack")
        if (file("../art_pack/src/main/assets/art/index.txt").exists()) assetPacks.add(":art_pack")
    } else {
        // the APK shared outside Play: one file that works offline, the model and the pictures in its own assets
        sourceSets.getByName("main").assets.srcDir("../asr_pack/src/main/assets")
        sourceSets.getByName("main").assets.srcDir("../art_pack/src/main/assets")
    }

    // v2.1: the chapter dialogue voices (CI unpacks voice-pack-v1.zip into voice_pack/src/main/assets/voice/ when the
    // release asset exists). Play: their own on-demand pack; the APK: inside its own assets, like the speech model.
    val voiceClips = file("../voice_pack/src/main/assets/voice/index.json").exists()
    if (System.getenv("XC_PLAY") == "1") {
        if (voiceClips) assetPacks.add(":voice_pack")
    } else {
        sourceSets.getByName("main").assets.srcDir("../voice_pack/src/main/assets")
    }
    // MediaPlayer opens a clip in the APK's assets by file descriptor: it must be stored uncompressed
    androidResources {
        noCompress += "webm"
    }

    packaging {
        jniLibs {
            // Flutter's Gradle plugin injects its default ABIs (armeabi-v7a, arm64-v8a, x86_64) into
            // ndk.abiFilters, which caused sherpa-onnx.aar to bundle unused ABI slices (~60 MB in APK).
            // Exclude every ABI outside our target list explicitly, plus the C/C++ API wrappers that
            // Kotlin JNI (libsherpa-onnx-jni.so -> libonnxruntime.so) never loads (~5.3 MB per ABI).
            val targetAbis = (if (xcAbis.isNotEmpty()) xcAbis else listOf("arm64-v8a", "armeabi-v7a")).toSet()
            for (abi in listOf("armeabi-v7a", "arm64-v8a", "x86", "x86_64")) {
                if (abi !in targetAbis) {
                    excludes += "lib/$abi/**"
                }
            }
            excludes += "**/libsherpa-onnx-c-api.so"
            excludes += "**/libsherpa-onnx-cxx-api.so"
            // v2.0.7: the APK shared outside Play keeps its native libraries compressed (download about 30 MB
            // smaller; Android unpacks them once at install). Play delivers its own compressed split, so the bundle
            // keeps the default (stored, loaded straight from the APK).
            if (System.getenv("XC_PLAY") != "1") useLegacyPackaging = true
        }
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.16.0")
    implementation("androidx.webkit:webkit:1.12.1")
    implementation("androidx.core:core-splashscreen:1.0.1")
    implementation("com.android.billingclient:billing:8.0.0")
    implementation("com.google.android.gms:play-services-auth:21.3.0")
    implementation("com.google.android.play:asset-delivery:2.3.0")
    // Google Play in-app review (a one-time ask after the first 好 seal; Play decides whether it shows)
    implementation("com.google.android.play:review:2.0.2")
    // Fetched during CI (or locally via `python3 mobile/tool/fetch_sherpa.py`).
    val sherpaAar = file("libs/sherpa-onnx.aar")
    if (sherpaAar.exists()) {
        implementation(files(sherpaAar))
    }
}

flutter {
    source = "../.."
}
