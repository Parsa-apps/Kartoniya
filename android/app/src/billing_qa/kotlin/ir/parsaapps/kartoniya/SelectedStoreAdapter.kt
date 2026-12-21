package ir.parsaapps.kartoniya

import io.flutter.embedding.android.FlutterActivity

open class BillingActivityBase : FlutterActivity()

/** No store SDK, tracking library or purchase flow in QA builds. */
internal class SelectedStoreAdapter(activity: MainActivity): BillingAdapter {
    private fun unavailable(callback: BillingCallback) =
        callback(Result.failure(IllegalStateException("Billing disabled")))
    override fun products(callback: BillingCallback) = unavailable(callback)
    override fun inventory(callback: BillingCallback) = unavailable(callback)
    override fun purchase(sku: String, callback: BillingCallback) = unavailable(callback)
    override fun openStoreAccount() = error("Billing disabled")
}
