package com.armstrang.xueci

import android.content.Context
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.annotation.RequiresApi

/**
 * v14 · sutra (Josh: "one feel everywhere, never a double buzz, intuitive and magical"): the app's haptic words, played
 * with the phone motor's own primitives (Android 11+ compositions) so they feel like the system, not like a buzzer.
 * The Dart side (`Hx` in haptics.dart) decides when; this only plays one word.
 *
 * Words: tap (a touch lands) · tick (a step: a segment, a lens notch) · open (a page rises: a soft swell that lands)
 * · close (a page sinks: a short fall) · sheet / unsheet · snap (a thing settles where it belongs) · ok (right) · no
 * (wrong) · streak (three right) · seal (a stamp) · win (a test passed: a long swell to a firm click) · lose
 * (a test failed: a low thud that fades) · grab (a long press lifts something).
 */
object Haptics {
    private var vib: Vibrator? = null

    private fun vibrator(ctx: Context): Vibrator? {
        vib?.let { return it }
        val v = if (Build.VERSION.SDK_INT >= 31) {
            (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            ctx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        vib = v
        return v
    }

    /** a step of a composition: primitive, strength 0..1, delay before it in ms */
    private data class P(val id: Int, val s: Float, val delay: Int = 0)

    private fun words(): Map<String, List<P>> {
        if (Build.VERSION.SDK_INT < 30) return emptyMap()
        val low = if (Build.VERSION.SDK_INT >= 31) VibrationEffect.Composition.PRIMITIVE_LOW_TICK else VibrationEffect.Composition.PRIMITIVE_TICK
        val thud = if (Build.VERSION.SDK_INT >= 31) VibrationEffect.Composition.PRIMITIVE_THUD else VibrationEffect.Composition.PRIMITIVE_CLICK
        val spin = if (Build.VERSION.SDK_INT >= 31) VibrationEffect.Composition.PRIMITIVE_SPIN else VibrationEffect.Composition.PRIMITIVE_QUICK_RISE
        val c = VibrationEffect.Composition.PRIMITIVE_CLICK
        val t = VibrationEffect.Composition.PRIMITIVE_TICK
        val qr = VibrationEffect.Composition.PRIMITIVE_QUICK_RISE
        val qf = VibrationEffect.Composition.PRIMITIVE_QUICK_FALL
        val sr = VibrationEffect.Composition.PRIMITIVE_SLOW_RISE
        return mapOf(
            "tap" to listOf(P(t, .32f)),
            "tick" to listOf(P(low, .55f)),
            "open" to listOf(P(qr, .22f), P(low, .45f, 120)),
            "close" to listOf(P(qf, .3f)),
            "sheet" to listOf(P(qr, .18f)),
            "unsheet" to listOf(P(qf, .22f)),
            "snap" to listOf(P(low, .6f)),
            "ok" to listOf(P(c, .55f)),
            "no" to listOf(P(thud, .55f)),
            "streak" to listOf(P(spin, .35f)),
            "seal" to listOf(P(c, .75f)),
            "win" to listOf(P(sr, .45f), P(c, .9f, 40)),
            "lose" to listOf(P(thud, .6f), P(qf, .2f, 60)),
            "grab" to listOf(P(qr, .3f), P(t, .4f, 30)),
        )
    }

    private val table by lazy { words() }

    fun play(ctx: Context, word: String, scale: Float) {
        val v = vibrator(ctx) ?: return
        if (!v.hasVibrator() || scale <= 0f) return
        try {
            val parts = table[word]
            if (Build.VERSION.SDK_INT >= 30 && parts != null &&
                v.areAllPrimitivesSupported(*parts.map { it.id }.distinct().toIntArray())
            ) {
                val comp = VibrationEffect.startComposition()
                for (p in parts) comp.addPrimitive(p.id, (p.s * scale).coerceIn(0f, 1f), p.delay)
                vibrate(v, comp.compose())
                return
            }
            // older motors: the closest predefined effect, still one per word
            if (Build.VERSION.SDK_INT >= 29) {
                val e = when (word) {
                    "tap", "tick", "snap", "sheet", "unsheet", "close" -> VibrationEffect.EFFECT_TICK
                    "no", "lose", "win", "seal" -> VibrationEffect.EFFECT_HEAVY_CLICK
                    else -> VibrationEffect.EFFECT_CLICK
                }
                vibrate(v, VibrationEffect.createPredefined(e))
                return
            }
            val ms = when (word) {
                "win", "lose" -> 40L
                "no", "seal", "open" -> 22L
                else -> 10L
            }
            if (Build.VERSION.SDK_INT >= 26) {
                vibrate(v, VibrationEffect.createOneShot(ms, (255 * scale.coerceIn(.2f, 1f)).toInt()))
            } else {
                @Suppress("DEPRECATION")
                v.vibrate(ms)
            }
        } catch (_: Throwable) {
            // a motor that refuses an effect is not worth a crash
        }
    }

    @RequiresApi(26)
    private fun vibrate(v: Vibrator, e: VibrationEffect) {
        if (Build.VERSION.SDK_INT >= 33) {
            // touch feedback: follows the phone's own "touch vibration" setting
            v.vibrate(e, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
        } else {
            v.vibrate(e)
        }
    }
}
