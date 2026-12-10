package io.github.skywa1ker15.dinomonetize

import com.android.billingclient.api.AcknowledgePurchaseParams
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.ConsumeParams
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.RequestConfiguration
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray
import org.json.JSONObject

/**
 * Bridge between the game and the Google SDKs. Every result comes back as a signal;
 * lists travel as JSON strings. Nothing here decides what the player gets: the game does.
 */
class DinoMonetize(godot: Godot) : GodotPlugin(godot), PurchasesUpdatedListener {

    private var rewarded: RewardedAd? = null
    private var loading = false
    private var earned = false
    private var billing: BillingClient? = null
    private val details = HashMap<String, ProductDetails>()

    override fun getPluginName() = "DinoMonetize"

    override fun getPluginSignals(): Set<SignalInfo> {
        val str = String::class.java
        val int = Int::class.javaObjectType
        val bool = Boolean::class.javaObjectType
        return setOf(
            SignalInfo("consent_done", bool, str),
            SignalInfo("ads_initialized"),
            SignalInfo("rewarded_loaded"),
            SignalInfo("rewarded_failed", str),
            SignalInfo("rewarded_closed", bool),
            SignalInfo("billing_connected"),
            SignalInfo("billing_failed", int),
            SignalInfo("products_loaded", int, str),
            SignalInfo("purchases_loaded", int, str),
            SignalInfo("purchase_updated", int, str),
            SignalInfo("purchase_consumed", int, str),
            SignalInfo("purchase_acknowledged", int, str),
        )
    }

    private fun consent(): ConsentInformation? =
        activity?.let { UserMessagingPlatform.getConsentInformation(it) }

    // ---------------------------------------------------------------- consent (UMP)

    /** Asks Google's consent service what this player must be shown, and shows it if needed. */
    @UsedByGodot
    fun requestConsent() {
        val act = activity ?: return emitSignal("consent_done", false, "no activity")
        act.runOnUiThread {
            val info = UserMessagingPlatform.getConsentInformation(act)
            info.requestConsentInfoUpdate(act, ConsentRequestParameters.Builder().build(), {
                UserMessagingPlatform.loadAndShowConsentFormIfRequired(act) { err ->
                    emitSignal("consent_done", info.canRequestAds(), err?.message ?: "")
                }
            }, { err ->
                // Offline or misconfigured: a choice stored earlier still counts.
                emitSignal("consent_done", info.canRequestAds(), err.message ?: "consent failed")
            })
        }
    }

    @UsedByGodot
    fun canRequestAds(): Boolean = consent()?.canRequestAds() ?: false

    @UsedByGodot
    fun privacyOptionsRequired(): Boolean = consent()?.privacyOptionsRequirementStatus ==
        ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED

    @UsedByGodot
    fun showPrivacyOptions() {
        val act = activity ?: return
        act.runOnUiThread {
            UserMessagingPlatform.showPrivacyOptionsForm(act) { err ->
                emitSignal("consent_done", canRequestAds(), err?.message ?: "")
            }
        }
    }

    // ---------------------------------------------------------------- rewarded ads

    @UsedByGodot
    fun initAds() {
        val act = activity ?: return
        MobileAds.setRequestConfiguration(
            RequestConfiguration.Builder()
                .setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G)
                .build()
        )
        Thread { MobileAds.initialize(act) { emitSignal("ads_initialized") } }.start()
    }

    @UsedByGodot
    fun isRewardedReady(): Boolean = rewarded != null

    @UsedByGodot
    fun loadRewarded(unitId: String) {
        val act = activity ?: return emitSignal("rewarded_failed", "no activity")
        if (loading || rewarded != null) return
        loading = true
        act.runOnUiThread {
            RewardedAd.load(act, unitId, AdRequest.Builder().build(), object : RewardedAdLoadCallback() {
                override fun onAdLoaded(ad: RewardedAd) {
                    loading = false
                    rewarded = ad
                    emitSignal("rewarded_loaded")
                }

                override fun onAdFailedToLoad(err: LoadAdError) {
                    loading = false
                    rewarded = null
                    emitSignal("rewarded_failed", err.message)
                }
            })
        }
    }

    /** Shows the loaded ad. Always ends with rewarded_closed(earned). */
    @UsedByGodot
    fun showRewarded() {
        val act = activity
        val ad = rewarded
        if (act == null || ad == null) return emitSignal("rewarded_closed", false)
        rewarded = null
        earned = false
        act.runOnUiThread {
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() = emitSignal("rewarded_closed", earned)
                override fun onAdFailedToShowFullScreenContent(err: AdError) =
                    emitSignal("rewarded_closed", false)
            }
            ad.show(act) { earned = true }
        }
    }

    // ---------------------------------------------------------------- Play Billing

    @UsedByGodot
    fun billingConnect() {
        val act = activity ?: return emitSignal("billing_failed", -1)
        val client = billing ?: BillingClient.newBuilder(act.applicationContext)
            .setListener(this)
            .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
            .enableAutoServiceReconnection()
            .build().also { billing = it }
        if (client.isReady) return emitSignal("billing_connected")
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode == BillingClient.BillingResponseCode.OK) emitSignal("billing_connected")
                else emitSignal("billing_failed", result.responseCode)
            }

            override fun onBillingServiceDisconnected() {}
        })
    }

    @UsedByGodot
    fun queryProducts(ids: Array<String>) {
        val client = billing ?: return emitSignal("products_loaded", -1, "[]")
        val products = ids.map {
            QueryProductDetailsParams.Product.newBuilder()
                .setProductId(it).setProductType(BillingClient.ProductType.INAPP).build()
        }
        val params = QueryProductDetailsParams.newBuilder().setProductList(products).build()
        client.queryProductDetailsAsync(params) { result, found ->
            val out = JSONArray()
            for (d in found.productDetailsList) {
                details[d.productId] = d
                out.put(
                    JSONObject().put("id", d.productId).put("title", d.name)
                        .put("price", d.oneTimePurchaseOfferDetails?.formattedPrice ?: "")
                )
            }
            emitSignal("products_loaded", result.responseCode, out.toString())
        }
    }

    @UsedByGodot
    fun queryPurchases() {
        val client = billing ?: return emitSignal("purchases_loaded", -1, "[]")
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        client.queryPurchasesAsync(params) { result, list ->
            emitSignal("purchases_loaded", result.responseCode, toJson(list))
        }
    }

    /** Opens Google's purchase sheet. The outcome arrives as purchase_updated. */
    @UsedByGodot
    fun purchase(id: String) {
        val act = activity
        val client = billing
        val d = details[id]
        if (act == null || client == null || d == null) return emitSignal("purchase_updated", -1, "[]")
        val item = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d).build()
        val flow = BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(item)).build()
        act.runOnUiThread {
            val result = client.launchBillingFlow(act, flow)
            if (result.responseCode != BillingClient.BillingResponseCode.OK)
                emitSignal("purchase_updated", result.responseCode, "[]")
        }
    }

    @UsedByGodot
    fun consume(token: String) {
        val client = billing ?: return emitSignal("purchase_consumed", -1, token)
        client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build()) { result, t ->
            emitSignal("purchase_consumed", result.responseCode, t)
        }
    }

    @UsedByGodot
    fun acknowledge(token: String) {
        val client = billing ?: return emitSignal("purchase_acknowledged", -1, token)
        client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build()) { result ->
            emitSignal("purchase_acknowledged", result.responseCode, token)
        }
    }

    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        emitSignal("purchase_updated", result.responseCode, toJson(purchases ?: emptyList()))
    }

    private fun toJson(list: List<Purchase>): String {
        val out = JSONArray()
        for (p in list) {
            out.put(
                JSONObject().put("ids", JSONArray(p.products)).put("token", p.purchaseToken)
                    .put("purchased", p.purchaseState == Purchase.PurchaseState.PURCHASED)
                    .put("acknowledged", p.isAcknowledged)
            )
        }
        return out.toString()
    }
}
