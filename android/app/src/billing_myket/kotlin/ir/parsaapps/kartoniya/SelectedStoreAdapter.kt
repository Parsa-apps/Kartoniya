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
 * Direct, official Myket IAP v3 service protocol. The modern 2.2 SDK's POM
 * introduces an advertising-ID dependency, so this child app uses only the
 * published AIDL interface from myketstore's Apache-licensed repository.
 * No broadcast/web fallback, no ads ID, no telemetry.
 * The installed store certificate must be pinned by the application owner.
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
        val expected=BuildConfig.BILLING_MYKET_SIGNER_SHA256.lowercase().replace(":","")
        require(expected.matches(Regex("^[a-f0-9]{64}$")))
        val pm=activity.packageManager
        val signatures=if(Build.VERSION.SDK_INT >= 28) {
            pm.getPackageInfo(market,PackageManager.GET_SIGNING_CERTIFICATES).signingInfo?.apkContentsSigners
        } else {
            pm.getPackageInfo(market,PackageManager.GET_SIGNATURES).signatures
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
            val existing=service
            if(existing!=null) { action(existing); return }
            resetConnection()
            val conn=object: ServiceConnection {
                override fun onServiceConnected(name:ComponentName, binder:IBinder) {
                    if(connection!==this)return
                    try {
                        require(name.packageName==market)
                        requireTrustedMarket()
                        val bound=IInAppBillingService.Stub.asInterface(binder) ?: error("Service unavailable")
                        service=bound
                        action(bound)
                    }catch(e:Exception){ callback(Result.failure(e)) }
                }
                override fun onServiceDisconnected(name:ComponentName) {
                    service=null
                    callback(Result.failure(IllegalStateException("Myket disconnected")))
                }
                override fun onBindingDied(name:ComponentName) {
                    resetConnection()
                    callback(Result.failure(IllegalStateException("Myket disconnected")))
                }
                override fun onNullBinding(name:ComponentName) {
                    resetConnection()
                    callback(Result.failure(IllegalStateException("Myket unavailable")))
                }
            }
            connection=conn
            val ok=activity.bindService(Intent("$market.InAppBillingService.BIND").setPackage(market),
                conn,Context.BIND_AUTO_CREATE)
            if(!ok) {
                connection=null
                callback(Result.failure(IllegalStateException("Myket unavailable")))
            }
        }catch(e:Exception){ callback(Result.failure(e)) }
    }
    private fun response(bundle: Bundle): Int = (bundle.get("RESPONSE_CODE") as? Number)?.toInt()
        ?: error("Missing response")
    private fun supported(api:IInAppBillingService):List<String> {
        require(api.isBillingSupported(3,activity.packageName,"inapp")==0)
        return listOf("inapp")
    }
    private fun query(callback:BillingCallback, action:(IInAppBillingService)->Any?) =
        withService(callback) { api -> worker.execute { callback(runCatching { action(api) }) } }

    override fun products(callback:BillingCallback) = query(callback){ api ->
        val offers=mutableListOf<BillingPayload>()
        for(kind in supported(api)){
            val ids=BillingProducts.packs
            val request=Bundle().apply{putStringArrayList("ITEM_ID_LIST",ArrayList(ids))}
            val result=api.getSkuDetails(3,activity.packageName,kind,request)
            require(response(result)==0)
            val details=result.getStringArrayList("DETAILS_LIST")?:error("Missing SKU details")
            for(raw in details){
                val json=JSONObject(raw)
                val sku=json.getString("productId")
                if(sku !in ids)continue
                val price=json.getString("price")
                require(json.getString("type")==kind)
                if(price.isNotBlank())offers.add(mapOf("sku" to sku,"kind" to kind,"formattedPrice" to price))
            }
        }
        offers
    }

    private fun receipt(raw:String,signature:String,kind:String): BillingPayload? {
        require(raw.length in 1..16_384 && signature.length in 1..4096)
        val json=JSONObject(raw)
        val sku=json.getString("productId")
        if(sku !in BillingProducts.all)return null
        require(json.getString("packageName")==activity.packageName &&
            json.getInt("purchaseState")==0 && BillingProducts.kind(sku)==kind)
        require(verifyReceiptSignature(raw,signature,BuildConfig.BILLING_MERCHANT_KEY))
        val token=json.optString("purchaseToken").ifBlank { json.getString("token") }
        require(token.isNotBlank()&&token.length<=4096)
        return mapOf("sku" to sku,"kind" to kind,"token" to token,"originalJson" to raw,"signature" to signature)
    }
    override fun inventory(callback:BillingCallback)=query(callback){api ->
        val receipts=mutableListOf<BillingPayload>()
        for(kind in supported(api)){
            val seen=mutableSetOf<String>()
            var continuation:String?=null
            var pages=0
            do{
                require(++pages<=30)
                val result=api.getPurchases(3,activity.packageName,kind,continuation)
                require(response(result)==0)
                val ids=result.getStringArrayList("INAPP_PURCHASE_ITEM_LIST")?:error("Missing owned products")
                val data=result.getStringArrayList("INAPP_PURCHASE_DATA_LIST")?:error("Missing purchase data")
                val signatures=result.getStringArrayList("INAPP_DATA_SIGNATURE_LIST")?:error("Missing signatures")
                require(ids.size==data.size&&data.size==signatures.size)
                for(i in data.indices){
                    if(ids[i] !in BillingProducts.all)continue
                    val parsed=receipt(data[i],signatures[i],kind)?:error("Invalid receipt")
                    require(parsed["sku"]==ids[i])
                    receipts.add(parsed)
                }
                continuation=result.getString("INAPP_CONTINUATION_TOKEN")?.takeIf{it.isNotBlank()}
                require(continuation==null||seen.add(continuation))
            }while(continuation!=null)
        }
        receipts
    }

    @Suppress("DEPRECATION")
    override fun purchase(sku:String,callback:BillingCallback)=withService(callback){api->
        worker.execute{
            try{
                val kind=BillingProducts.kind(sku)
                require(kind in supported(api))
                val nonce=UUID.randomUUID().toString()
                val v2=runCatching { api.getPurchaseConfig(3).getBoolean("INTENT_V2_SUPPORT",false) }.getOrDefault(false)
                val result=if(v2)api.getBuyIntentV2(3,activity.packageName,sku,kind,nonce)
                    else api.getBuyIntent(3,activity.packageName,sku,kind,nonce)
                require(response(result)==0)
                activity.runOnUiThread{
                    try{
                        requireTrustedMarket()
                        require(pendingPurchase==null)
                        val requestCode=nextRequestCode++
                        if(nextRequestCode>=60000) nextRequestCode=4811
                        pendingPurchase=Pending(requestCode,sku,nonce,callback)
                        if(v2){
                            val intent=result.getParcelable<Intent>("BUY_INTENT")?:error("Missing buy intent")
                            require(intent.component?.packageName==null || intent.component?.packageName==market)
                            require(intent.`package`==null||intent.`package`==market)
                            intent.setPackage(market)
                            activity.startActivityForResult(intent,requestCode)
                        }else{
                            val pending=result.getParcelable<PendingIntent>("BUY_INTENT")?:error("Missing buy intent")
                            require(pending.creatorPackage==market)
                            activity.startIntentSenderForResult(pending.intentSender,requestCode,null,0,0,0)
                        }
                    }catch(e:Exception){pendingPurchase=null;callback(Result.failure(e))}
                }
            }catch(e:Exception){callback(Result.failure(e))}
        }
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        val pending=pendingPurchase?:return
        if(requestCode!=pending.request)return
        pendingPurchase=null
        val(_,sku,nonce,callback)=pending
        if(resultCode==Activity.RESULT_CANCELED){
            callback(Result.success(mapOf("status" to "cancelled")));return
        }
        callback(runCatching {
            require(resultCode==Activity.RESULT_OK&&data!=null)
            val extras=data.extras?:error("Missing result")
            require(response(extras)==0)
            val raw=extras.getString("INAPP_PURCHASE_DATA")?:error("Missing receipt")
            val signature=extras.getString("INAPP_DATA_SIGNATURE")?:error("Missing signature")
            val invoice=JSONObject(raw)
            require(invoice.getString("productId")==sku&&invoice.getString("developerPayload")==nonce)
            mapOf("status" to "completed","receipt" to (receipt(raw,signature,BillingProducts.kind(sku))?:error("Invalid SKU")))
        })
    }
    override fun openStoreAccount(){
        requireTrustedMarket()
        activity.startActivity(activity.packageManager.getLaunchIntentForPackage(market)?:error("Myket unavailable"))
    }
    private fun resetConnection(){
        val conn=connection
        connection=null;service=null
        if(conn!=null)runCatching{activity.unbindService(conn)}
    }
    override fun reset(){pendingPurchase=null;resetConnection()}
    override fun dispose(){reset();worker.shutdownNow()}
}
