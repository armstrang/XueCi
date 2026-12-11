// Huhu's own pictures (word pictures, chapter scenes, the cast) as a Google Play asset pack (on-demand): the Play
// bundle carries them apart from the app, and Play downloads them the first time a word card or a lesson wants a
// picture (ArtPack.kt). Only Play bundles use this module (XC_PLAY=1, see settings.gradle.kts and
// app/build.gradle.kts). Its files come from mobile/tool/make_art.py --render into src/main/assets/art/
// (gitignored build output). The APK shared outside Play takes the same folder into the app's own assets instead.
plugins {
    id("com.android.asset-pack")
}

assetPack {
    packName.set("art_pack")
    dynamicDelivery {
        deliveryType.set("on-demand")
    }
}
