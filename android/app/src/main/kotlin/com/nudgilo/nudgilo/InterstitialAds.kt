package com.nudgilo.nudgilo

import android.os.SystemClock
import android.util.Log
import androidx.lifecycle.Lifecycle
import com.google.android.libraries.ads.mobile.sdk.MobileAds
import com.google.android.libraries.ads.mobile.sdk.common.AdLoadCallback
import com.google.android.libraries.ads.mobile.sdk.common.AdRequest
import com.google.android.libraries.ads.mobile.sdk.common.FullScreenContentError
import com.google.android.libraries.ads.mobile.sdk.common.LoadAdError
import com.google.android.libraries.ads.mobile.sdk.initialization.InitializationConfig
import com.google.android.libraries.ads.mobile.sdk.interstitial.InterstitialAd
import com.google.android.libraries.ads.mobile.sdk.interstitial.InterstitialAdEventCallback
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import io.flutter.embedding.android.FlutterActivity
import kotlin.concurrent.thread

/** Keeps one interstitial ready. All state is used on the main thread only. */
class InterstitialAds(private val activity: FlutterActivity) {
    private var adUnitId = TEST_AD_UNIT_ID
    private var prepared = false
    private var starting = false
    private var ready = false
    private var loading = false
    private var ad: InterstitialAd? = null
    private var loadedAt = 0L

    /** Collects consent where it is required, then loads the first ad. */
    fun prepare(testAds: Boolean) {
        if (prepared) return
        prepared = true
        adUnitId = if (testAds) TEST_AD_UNIT_ID else AD_UNIT_ID
        val consent = UserMessagingPlatform.getConsentInformation(activity)
        consent.requestConsentInfoUpdate(
            activity,
            ConsentRequestParameters.Builder().build(),
            {
                UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity) { error ->
                    if (error != null) Log.w(TAG, "Consent form failed: ${error.message}")
                    if (consent.canRequestAds()) start()
                }
            },
            { error ->
                Log.w(TAG, "Consent update failed: ${error.message}")
                if (consent.canRequestAds()) start()
            },
        )
    }

    /** Shows the ad if one is ready and nothing more important is on screen. */
    fun show(): Boolean {
        if (!ready || activity.isFinishing) return false
        // Not over a permission prompt, another app, or a ringing reminder.
        if (activity.lifecycle.currentState != Lifecycle.State.RESUMED) return false
        if (ReminderPlaybackService.isPlaying) return false
        val current = ad
        ad = null
        if (current == null || SystemClock.elapsedRealtime() - loadedAt > MAX_AGE_MS) {
            load()
            return false
        }
        current.adEventCallback = object : InterstitialAdEventCallback {
            override fun onAdDismissedFullScreenContent() = onMain(::load)

            override fun onAdFailedToShowFullScreenContent(
                fullScreenContentError: FullScreenContentError,
            ) {
                Log.w(TAG, "Interstitial did not show: ${fullScreenContentError.message}")
                onMain(::load)
            }
        }
        current.show(activity)
        return true
    }

    private fun start() {
        if (starting) return
        starting = true
        val context = activity.applicationContext
        // Google asks for initialization off the main thread.
        thread(name = "nudgilo-ads-init") {
            runCatching {
                MobileAds.initialize(context, InitializationConfig.Builder(APP_ID).build()) {
                    onMain {
                        ready = true
                        load()
                    }
                }
            }.onFailure { Log.w(TAG, "Ads unavailable", it) }
        }
    }

    private fun load() {
        if (loading || ad != null || activity.isDestroyed) return
        loading = true
        InterstitialAd.load(
            AdRequest.Builder(adUnitId).build(),
            object : AdLoadCallback<InterstitialAd> {
                override fun onAdLoaded(ad: InterstitialAd) = onMain {
                    loading = false
                    loadedAt = SystemClock.elapsedRealtime()
                    this@InterstitialAds.ad = ad
                }

                override fun onAdFailedToLoad(adError: LoadAdError) = onMain {
                    // The next saved reminder tries again.
                    loading = false
                    Log.w(TAG, "Interstitial did not load: ${adError.message}")
                }
            },
        )
    }

    /** The SDK calls back on background threads. */
    private fun onMain(action: () -> Unit) = activity.runOnUiThread(action)

    private companion object {
        const val TAG = "NudgiloAds"
        const val APP_ID = "ca-app-pub-4351068927060345~7273325948"
        const val AD_UNIT_ID = "ca-app-pub-4351068927060345/2768969147"

        // Google's public test unit. Real ads must never be clicked in testing.
        const val TEST_AD_UNIT_ID = "ca-app-pub-3940256099942544/1033173712"

        // Loaded interstitials expire after an hour.
        const val MAX_AGE_MS = 55 * 60 * 1000L
    }
}
