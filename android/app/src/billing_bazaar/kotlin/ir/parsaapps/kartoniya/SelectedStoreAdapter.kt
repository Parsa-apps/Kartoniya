package ir.parsaapps.kartoniya

import io.flutter.embedding.android.FlutterFragmentActivity
import ir.cafebazaar.poolakey.Payment
import ir.cafebazaar.poolakey.Connection
import ir.cafebazaar.poolakey.ConnectionState
import ir.cafebazaar.poolakey.callback.PurchaseCallback
import ir.cafebazaar.poolakey.config.PaymentConfiguration
import ir.cafebazaar.poolakey.config.SecurityCheck
import ir.cafebazaar.poolakey.entity.PurchaseInfo
import ir.cafebazaar.poolakey.entity.PurchaseState
import ir.cafebazaar.poolakey.request.PurchaseRequest
import java.util.UUID

open class BillingActivityBase : FlutterFragmentActivity()

/** Official Poolakey 2.3.0: verified SKU prices, single in-app
 * queries, and purchase activity result callbacks. Never consume a pack. */
internal class SelectedStoreAdapter(private val activity: MainActivity): BillingAdapter {
    private var payment: Payment? = null
    private var connection: Connection? = null

    private fun connected(callback: BillingCallback, action: (Payment) -> Unit) {
        val old=payment
        if(old != null && connection?.getState() == ConnectionState.Connected) {
            runCatching { action(old) }.onFailure { callback(Result.failure(it)) }
            return
        }
        reset()
        val current = Payment(activity,PaymentConfiguration(SecurityCheck.Enable(BuildConfig.BILLING_MERCHANT_KEY)))
        payment=current
        connection=current.connect {
            connectionSucceed {
                if(payment === current) runCatching { action(current) }.onFailure { callback(Result.failure(it)) }
            }
            connectionFailed { callback(Result.failure(it)) }
            disconnected { callback(Result.failure(IllegalStateException("Disconnected"))) }
        }
    }
    override fun products(callback: BillingCallback) = connected(callback) { p ->
        p.getInAppSkuDetails(BillingProducts.packs.toList()) {
            getSkuDetailsSucceed { packs ->
                callback(Result.success(packs.mapNotNull { item ->
                    if(item.sku !in BillingProducts.all || item.price.isBlank()) null
                    else mapOf("sku" to item.sku, "formattedPrice" to item.price, "kind" to "inapp")
                }))
            }
            getSkuDetailsFailed { callback(Result.failure(it)) }
        }
    }

    private fun receipt(p: PurchaseInfo, kind: String): BillingPayload? {
        if(p.productId !in BillingProducts.all) return null
        require(p.packageName == activity.packageName && BillingProducts.kind(p.productId) == kind
            && p.purchaseState == PurchaseState.PURCHASED && p.purchaseToken.isNotBlank()
            && p.originalJson.isNotBlank() && p.dataSignature.isNotBlank())
        return mapOf("sku" to p.productId,"kind" to kind,"token" to p.purchaseToken,
            "originalJson" to p.originalJson,"signature" to p.dataSignature)
    }
    override fun inventory(callback: BillingCallback) = connected(callback) { p ->
        p.getPurchasedProducts {
            querySucceed { packs ->
                callback(runCatching { packs.mapNotNull { receipt(it,"inapp") } })
            }
            queryFailed { callback(Result.failure(it)) }
        }
    }
    override fun purchase(sku: String, callback: BillingCallback) = connected(callback) { p ->
        val kind=BillingProducts.kind(sku)
        val nonce=UUID.randomUUID().toString()
        val request=PurchaseRequest(productId=sku,payload=nonce)
        val listener: PurchaseCallback.() -> Unit = {
            purchaseSucceed { info ->
                callback(runCatching {
                    require(info.productId == sku && info.payload == nonce)
                    mapOf("status" to "completed","receipt" to (receipt(info,kind) ?: error("Unknown SKU")))
                })
            }
            purchaseCanceled { callback(Result.success(mapOf("status" to "cancelled"))) }
            purchaseFailed { callback(Result.failure(it)) }
            failedToBeginFlow { callback(Result.failure(it)) }
        }
        p.purchaseProduct(activity.activityResultRegistry,request,listener)
    }
    override fun openStoreAccount() {
        val intent=activity.packageManager.getLaunchIntentForPackage("com.farsitel.bazaar")
            ?: error("Bazaar unavailable")
        activity.startActivity(intent)
    }
    override fun reset() {
        val old=connection
        payment=null
        connection=null
        runCatching { old?.disconnect() }
    }
}
