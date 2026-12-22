package ir.parsaapps.kartoniya

import android.app.Activity
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import com.android.vending.billing.IInAppBillingService
import io.flutter.embedding.android.FlutterActivity
import org.json.JSONObject
import java.security.MessageDigest
import java.util.UUID
import java.util.concurrent.Executors

open class BillingActivityBase : FlutterActivity()

/**
 * Direct Myket IAP v3 service protocol (package ir.mservices.market).
 * Uses only Myket's published AIDL interface from myketstore's Apache-licensed
 * repository — the official 2.2 POM pulls an Advertising-ID dependency which is
 * avoided for this kids' category app. Receipts are verified with SHA1withRSA
 * and the app's Public RSA Key (matching myket-billing-client Security.java).
 */
internal class SelectedStoreAdapter(private val activity: MainActivity): BillingAdapter {
    private val worker = Executors.newSingleThreadExecutor()
    private var service: IInAppBillingService? = null
    private var connection: ServiceConnection? = null
    private data class Pending(val request: Int, val sku: String, val nonce: String, val callback: BillingCallback)
    private var pendingPurchase: Pending? = null
    private val market = "ir.mservices.market"
    private var nextRequestCode = 4811

    @Suppress("DEPRECATION")
    private fun requireTrustedMarket() {
        val expected = BuildConfig.BILLING_MYKET_SIGNER_SHA256.lowercase().replace(":", "").replace(" ", "").trim()
        require(expected.matches(Regex("^[a-f0-9]{64}$")))
        val pm = activity.packageManager
        val signatures = if(Build.VERSION.SDK_INT >= 28) {
            pm.getPackageInfo(market, PackageManager.GET_SIGNING_CERTIFICATES).signingInfo?.apkContentsSigners
        } else {
            pm.getPackageInfo(market, PackageManager.GET_SIGNATURES).signatures
        }
        require(signatures != null && signatures.isNotEmpty() && signatures.all {
            MessageDigest.getInstance("SHA-256").digest(it.toByteArray()).joinToString("") { byte ->
                "%02x".format(byte.toInt() and 0xff)
            } == expected
        })
    }

    private fun withService(callback: BillingCallback, action: (IInAppBillingService)->Unit) {
        try {
            requireTrustedMarket()
            val existing = service
            if(existing != null) { action(existing); return }
            resetConnection()
            val conn = object: ServiceConnection {
                override fun onServiceConnected(name: ComponentName, binder: IBinder) {
                    if(connection !== this) return
                    try {
                        require(name.packageName == market)
                        requireTrustedMarket()
                        val bound = IInAppBillingService.Stub.asInterface(binder) ?: error("Service unavailable")
                        service = bound
                        action(bound)
                    } catch (e: Exception) { callback(Result.failure(e)) }
                }
                override fun onServiceDisconnected(name: ComponentName) {
                    service = null
                }
                override fun onBindingDied(name: ComponentName) {
                    resetConnection()
                }
                override fun onNullBinding(name: ComponentName) {
                    resetConnection()
                }
            }
            connection = conn
            val ok = activity.bindService(Intent("$market.InAppBillingService.BIND").setPackage(market),
                conn, Context.BIND_AUTO_CREATE)
            if(!ok) {
                connection = null
                callback(Result.failure(StoreBillingException(3)))
            }
        } catch(e: Exception) { callback(Result.failure(e)) }
    }

    private fun response(bundle: Bundle?): Int =
        (bundle?.get("RESPONSE_CODE") as? Number)?.toInt() ?: 0

    private fun supported(api: IInAppBillingService): List<String> {
        val code = api.isBillingSupported(3, activity.packageName, "inapp")
        if (code != 0) throw StoreBillingException(code)
        return listOf("inapp")
    }

    private fun query(callback: BillingCallback, action: (IInAppBillingService) -> Any?) =
        withService(callback) { api -> worker.execute { callback(runCatching { action(api) }) } }

    override fun products(callback: BillingCallback) = query(callback) { api ->
        val offers = mutableListOf<BillingPayload>()
        for(kind in supported(api)) {
            val ids = BillingProducts.packs.toList()
            val request = Bundle().apply { putStringArrayList("ITEM_ID_LIST", ArrayList(ids)) }
            val result = api.getSkuDetails(3, activity.packageName, kind, request)
            val code = response(result)
            if (code != 0) throw StoreBillingException(code)
            val details = result.getStringArrayList("DETAILS_LIST") ?: arrayListOf()
            for(raw in details) {
                try {
                    val json = JSONObject(raw)
                    val sku = json.optString("productId")
                    if(sku !in ids) continue
                    val price = json.optString("price")
                    if(json.optString("type", kind) != kind) continue
                    if(price.isNotBlank()) {
                        offers.add(mapOf("sku" to sku, "kind" to kind, "formattedPrice" to price))
                    }
                } catch (_: Exception) {
                    // Skip malformed SKU metadata rather than breaking all offers.
                }
            }
        }
        offers
    }

    private fun receipt(raw: String, signature: String, kind: String): BillingPayload? {
        require(raw.length in 1..16_384 && signature.length in 1..4096)
        val json = JSONObject(raw)
        val sku = json.optString("productId")
        if(sku !in BillingProducts.all) return null
        require(json.optString("packageName") == activity.packageName &&
            json.optInt("purchaseState", -1) == 0 && BillingProducts.kind(sku) == kind)
        require(verifyReceiptSignature(raw, signature, BuildConfig.BILLING_MERCHANT_KEY))
        val token = json.optString("purchaseToken").ifBlank { json.optString("token") }
        require(token.isNotBlank() && token.length <= 4096)
        return mapOf("sku" to sku, "kind" to kind, "token" to token, "originalJson" to raw, "signature" to signature)
    }

    override fun inventory(callback: BillingCallback) = query(callback) { api ->
        val bySku = LinkedHashMap<String, BillingPayload>()
        for(kind in supported(api)) {
            val seen = mutableSetOf<String>()
            var continuation: String? = null
            var pages = 0
            do {
                require(++pages <= 30)
                val result = api.getPurchases(3, activity.packageName, kind, continuation)
                val code = response(result)
                if (code != 0) throw StoreBillingException(code)
                val data = result.getStringArrayList("INAPP_PURCHASE_DATA_LIST") ?: arrayListOf()
                val signatures = result.getStringArrayList("INAPP_DATA_SIGNATURE_LIST") ?: arrayListOf()
                val limit = minOf(data.size, signatures.size)
                for(i in 0 until limit) {
                    // Like Myket's official client, grant only receipts whose RSA
                    // signature verifies; skip unrelated or malformed entries.
                    val parsed = runCatching { receipt(data[i], signatures[i], kind) }.getOrNull() ?: continue
                    bySku[parsed["sku"] as String] = parsed
                }
                continuation = result.getString("INAPP_CONTINUATION_TOKEN")?.takeIf { it.isNotBlank() }
                require(continuation == null || seen.add(continuation))
            } while(continuation != null)
        }
        bySku.values.toList()
    }

    override fun purchase(sku: String, callback: BillingCallback) = withService(callback) { api ->
        worker.execute {
            try {
                require(sku in BillingProducts.all)
                val kind = BillingProducts.kind(sku)
                require(kind in supported(api))
                val nonce = UUID.randomUUID().toString()
                val v2 = runCatching { api.getPurchaseConfig(3).getBoolean("INTENT_V2_SUPPORT", false) }.getOrDefault(false)
                val result = if(v2) api.getBuyIntentV2(3, activity.packageName, sku, kind, nonce)
                    else api.getBuyIntent(3, activity.packageName, sku, kind, nonce)
                val buyCode = response(result)
                if (buyCode == 1) {
                    callback(Result.success(mapOf("status" to "cancelled")))
                    return@execute
                }
                if (buyCode == 7) {
                    // ITEM_ALREADY_OWNED: Dart will sync from Myket inventory and unlock.
                    callback(Result.success(mapOf("status" to "alreadyOwned")))
                    return@execute
                }
                if (buyCode != 0) throw StoreBillingException(buyCode)
                activity.runOnUiThread {
                    try {
                        requireTrustedMarket()
                        require(pendingPurchase == null)
                        val requestCode = nextRequestCode++
                        if(nextRequestCode >= 60000) nextRequestCode = 4811
                        val rawBuy = result.get("BUY_INTENT")
                        if (rawBuy !is PendingIntent && rawBuy !is Intent) error("Missing buy intent")
                        pendingPurchase = Pending(requestCode, sku, nonce, callback)
                        if (rawBuy is PendingIntent) {
                            require(rawBuy.creatorPackage == market)
                            activity.startIntentSenderForResult(rawBuy.intentSender, requestCode, null, 0, 0, 0)
                        } else if (rawBuy is Intent) {
                            // Mirrors Myket's official ProxyBillingActivity Intent flow:
                            // pinned to the Myket app package only (no arbitrary apps).
                            rawBuy.setPackage(market)
                            rawBuy.putExtra("SDK_VERSION", 6)
                            activity.startActivityForResult(rawBuy, requestCode)
                        }
                    } catch(e: Exception) {
                        pendingPurchase = null
                        callback(Result.failure(e))
                    }
                }
            } catch(e: Exception) { callback(Result.failure(e)) }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        val pending = pendingPurchase ?: return
        if(requestCode != pending.request) return
        pendingPurchase = null
        val (_, sku, nonce, callback) = pending
        val responseCode = (data?.extras?.get("RESPONSE_CODE") as? Number)?.toInt() ?: 0
        if (resultCode == Activity.RESULT_CANCELED || responseCode == 1) {
            callback(Result.success(mapOf("status" to "cancelled")))
            return
        }
        callback(runCatching {
            require(resultCode == Activity.RESULT_OK)
            val extras = data?.extras ?: error("Missing result")
            if (responseCode != 0) throw StoreBillingException(responseCode)
            val raw = extras.getString("INAPP_PURCHASE_DATA") ?: error("Missing receipt")
            val signature = extras.getString("INAPP_DATA_SIGNATURE") ?: error("Missing signature")
            val invoice = JSONObject(raw)
            require(invoice.getString("productId") == sku && invoice.optString("developerPayload") == nonce)
            mapOf(
                "status" to "completed",
                "receipt" to (receipt(raw, signature, BillingProducts.kind(sku)) ?: error("Invalid SKU"))
            )
        })
    }

    override fun openStoreAccount() {
        requireTrustedMarket()
        activity.startActivity(activity.packageManager.getLaunchIntentForPackage(market) ?: error("Myket unavailable"))
    }

    private fun resetConnection() {
        val conn = connection
        connection = null
        service = null
        if(conn != null) runCatching { activity.unbindService(conn) }
    }

    override fun reset() { pendingPurchase = null; resetConnection() }
    override fun dispose() { reset(); worker.shutdownNow() }
}
