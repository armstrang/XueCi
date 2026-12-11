// The chapter dialogue voices (v2.1, Kokoro v1.1-zh clips made by mobile/tool/make_voice.py) as a Google Play asset
// pack (on-demand): the Play bundle carries them apart from the app, and Play downloads them quietly the first time a
// dialogue screen opens on an unmetered network (VoicePack.kt). Only Play bundles use this module (XC_PLAY=1 and the
// clips present, see settings.gradle.kts and app/build.gradle.kts). Its files are not in git: CI unpacks the release
// asset voice-pack-v1.zip into src/main/assets/voice/ (gitignored) when it exists. The APK shared outside Play takes
// the same folder into the app's own assets instead.
plugins {
    id("com.android.asset-pack")
}

assetPack {
    packName.set("voice_pack")
    dynamicDelivery {
        deliveryType.set("on-demand")
    }
}
