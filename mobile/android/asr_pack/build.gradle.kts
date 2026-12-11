// The offline speech model as a Google Play asset pack (on-demand): the Play bundle carries it apart from the app,
// and Play downloads it the first time a speaking screen opens (AsrPack.kt). Only Play bundles use this module
// (XC_PLAY=1, see settings.gradle.kts and app/build.gradle.kts). Its files come from mobile/tool/fetch_sherpa.py
// into src/main/assets/sherpa/asr/ (gitignored). The APK shared outside Play takes the same folder into the app's
// own assets instead.
plugins {
    id("com.android.asset-pack")
}

assetPack {
    packName.set("asr_pack")
    dynamicDelivery {
        deliveryType.set("on-demand")
    }
}
