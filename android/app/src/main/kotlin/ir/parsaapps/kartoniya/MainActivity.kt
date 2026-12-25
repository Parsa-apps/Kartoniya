package ir.parsaapps.kartoniya

import android.content.Intent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: BillingActivityBase() {
    private var billing: BillingBridge? = null
    private var adapter: SelectedStoreAdapter? = null
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        adapter = SelectedStoreAdapter(this)
        billing = BillingBridge(this, adapter!!)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ir.parsaapps.kartoniya/billing_v1")
        channel?.setMethodCallHandler(billing)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        adapter?.onActivityResult(requestCode,resultCode,data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        billing?.dispose()
        channel = null
        billing = null
        adapter = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
