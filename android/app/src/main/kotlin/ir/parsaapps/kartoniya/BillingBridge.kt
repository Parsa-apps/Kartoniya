package ir.parsaapps.kartoniya

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Base64
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.net.URI
import java.security.KeyFactory
import java.security.Signature
import java.security.interfaces.RSAPublicKey
import java.security.spec.X509EncodedKeySpec
import java.util.UUID

internal object BillingProducts {
    val packs = setOf("kartoniya_plus_lifetime")
    val all = packs
    fun kind(sku: String): String = if (sku in packs) "inapp" else error("Unknown product")
}

internal typealias BillingPayload = Map<String, Any?>
internal typealias BillingCallback = (Result<Any?>) -> Unit

internal interface BillingAdapter {
    fun products(callback: BillingCallback)
    fun inventory(callback: BillingCallback)
    fun purchase(sku: String, callback: BillingCallback)
    fun openStoreAccount()
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {}
    fun reset() {}
    fun dispose() = reset()
}

internal fun rsaPublicKey(base64: String): RSAPublicKey =
    KeyFactory.getInstance("RSA").generatePublic(X509EncodedKeySpec(
        Base64.decode(base64, Base64.DEFAULT))) as RSAPublicKey

internal fun verifyReceiptSignature(json: String, signature: String, merchantKey: String,
                                    algorithm: String = "SHA1withRSA"): Boolean = try {
    val verifier = Signature.getInstance(algorithm)
    verifier.initVerify(rsaPublicKey(merchantKey))
    verifier.update(json.toByteArray(Charsets.UTF_8))
    verifier.verify(Base64.decode(signature, Base64.DEFAULT))
} catch (_: Exception) { false }

/**
 * The only local entitlement cache is a signed server snapshot. It is bound to
 * app package, store and this installation. There is no mutable paid boolean.
 * Permanent signed entitlement survives offline use; no recurring purchases.
 */
internal class SignedGrantStore(private val context: Context, private val store: String,
                                publicKey: String) {
    private val key = rsaPublicKey(publicKey).also { require(it.modulus.bitLength() >= 2048) }
    private val preferences = context.getSharedPreferences("kartoniya_signed_grants_v1", Context.MODE_PRIVATE)
    val installationId: String by lazy {
        val old = preferences.getString("installation", null)
        if(old != null && runCatching { UUID.fromString(old) }.isSuccess) old
        else UUID.randomUUID().toString().also {
            require(preferences.edit().putString("installation", it).remove("grant").commit())
        }
    }
    private data class Grant(val issued: Long, val fresh: Long, val plusUntil: Long,
                             val packs: List<String>, val purchasable: List<String>)
    private fun decode(token: String): Grant {
        require(token.length in 20..24576)
        val parts = token.split('.')
        require(parts.size == 2 && parts.all { it.isNotEmpty() && it.matches(Regex("^[A-Za-z0-9_-]+$")) })
        val payload = Base64.decode(parts[0], Base64.NO_PADDING or Base64.NO_WRAP or Base64.URL_SAFE)
        val signature = Base64.decode(parts[1], Base64.NO_PADDING or Base64.NO_WRAP or Base64.URL_SAFE)
        require(payload.size <= 16_384)
        val verifier = Signature.getInstance("SHA256withRSA")
        verifier.initVerify(key)
        verifier.update(payload)
        require(verifier.verify(signature))
        val json = JSONObject(String(payload, Charsets.UTF_8))
        require(json.getInt("version") == 1)
        require(json.getString("package") == context.packageName && json.getString("store") == store)
        require(json.getString("installationId") == installationId)
        val issued = json.getLong("issuedAtMs")
        val fresh = json.getLong("freshUntilMs")
        require(issued > 0 && fresh >= issued && fresh-issued <= 600_000)
        require(issued <= System.currentTimeMillis()+300_000)
        require(json.has("plusUntilMs") && json.isNull("plusUntilMs"))
        val plus = 0L
        fun list(field: String, allowable: Set<String>): List<String> {
            val items = json.getJSONArray(field)
            require(items.length() <= allowable.size)
            return (0 until items.length()).map { items.getString(it) }.also {
                require(it.toSet().size == it.size && it.all(allowable::contains))
            }
        }
        return Grant(issued, fresh, plus, list("packIds", BillingProducts.packs),
            list("purchasableIds", BillingProducts.all))
    }
    fun cached(): BillingPayload {
        val grant = preferences.getString("grant",null)?.let { runCatching { decode(it) }.getOrNull() }
        return mapOf("packIds" to (grant?.packs ?: emptyList<String>()),
            "purchasableIds" to emptyList<String>(), "plusValidForSeconds" to 0)
    }
    fun accept(token: String): BillingPayload {
        val grant = decode(token)
        val now = System.currentTimeMillis()
        require(grant.issued in (now-300_000)..(now+300_000) && grant.fresh > now)
        val existing = preferences.getString("grant",null)?.let { runCatching { decode(it) }.getOrNull() }
        require(existing == null || grant.issued >= existing.issued)
        // Full snapshot wins: if a pack was refunded, the newer signed grant
        // removes it. Persistence failure must not expose a new offline grant.
        require(preferences.edit().putString("grant",token).commit())
        return mapOf("packIds" to grant.packs, "purchasableIds" to grant.purchasable,
            "freshValidForSeconds" to ((grant.fresh-now)/1000L).coerceIn(0,600).toInt(),
            "plusValidForSeconds" to ((minOf(grant.fresh,grant.plusUntil)-now)/1000L)
                .coerceIn(0,600).toInt())
    }
}

internal class BillingBridge(private val context: Context, private val adapter: BillingAdapter):
    MethodChannel.MethodCallHandler {
    private val handler = Handler(Looper.getMainLooper())
    private var operation = 0
    private var busy = false
    private var disposed = false
    private var authorizedProducts: Set<String> = emptySet()
    private var authorizationDeadline = 0L
    private var catalogProducts: Set<String> = emptySet()
    private var timeout: Runnable? = null
    private val grants: SignedGrantStore? = if(!BuildConfig.DEBUG && BuildConfig.BILLING_ENABLED &&
        listOf("bazaar","myket").contains(BuildConfig.BILLING_STORE)) runCatching {
        val uri = URI(BuildConfig.BILLING_VERIFIER_URL)
        require(uri.scheme == "https" && !uri.host.isNullOrBlank() && uri.userInfo == null && uri.fragment == null)
        rsaPublicKey(BuildConfig.BILLING_MERCHANT_KEY)
        SignedGrantStore(context,BuildConfig.BILLING_STORE,BuildConfig.BILLING_GRANT_PUBLIC_KEY)
    }.getOrNull() else null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "configuration") {
            val enabled = grants != null
            if (!enabled) result.success(mapOf("enabled" to false))
            else runCatching {
                mapOf("enabled" to true, "store" to BuildConfig.BILLING_STORE,
                    "installationId" to grants!!.installationId, "endpoint" to BuildConfig.BILLING_VERIFIER_URL)
            }.fold({ result.success(it) }, { result.error("unavailable", "Billing unavailable", null) })
            return
        }
        if (grants == null || disposed) {
            result.error("unavailable", "Billing unavailable", null)
            return
        }
        try {
            when(call.method) {
                "cachedPacks" -> result.success(grants.cached())
                "acceptSignedGrant" -> {
                    require(!busy)
                    val token = call.argument<String>("grant") ?: error("Missing grant")
                    val verified = grants.accept(token)
                    @Suppress("UNCHECKED_CAST")
                    authorizedProducts = (verified["purchasableIds"] as List<String>).toSet()
                    authorizationDeadline=SystemClock.elapsedRealtime()+((verified["freshValidForSeconds"] as Int)*1000L)
                    result.success(verified)
                }
                "products" -> {
                    catalogProducts = emptySet()
                    runOperation(result, 25_000, captureCatalog = true, action = adapter::products)
                }
                "inventory" -> {
                    authorizedProducts = emptySet()
                    runOperation(result, 25_000, action = adapter::inventory)
                }
                "purchase" -> {
                    val sku = call.argument<String>("sku") ?: error("Missing sku")
                    require(sku in BillingProducts.all && sku in authorizedProducts && sku in catalogProducts &&
                        authorizationDeadline > SystemClock.elapsedRealtime())
                    // Require a fresh verified inventory before any repeat purchase.
                    authorizedProducts = emptySet()
                    runOperation(result, 300_000) { cb -> adapter.purchase(sku, cb) }
                }
                "openStoreAccount" -> {
                    adapter.openStoreAccount()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.error("unavailable", "Billing unavailable", null)
        }
    }

    private fun runOperation(result: MethodChannel.Result, timeoutMs: Long,
                             captureCatalog: Boolean = false, action: (BillingCallback) -> Unit) {
        if (busy) {
            result.error("busy","Billing already in progress",null)
            return
        }
        busy = true
        val current = ++operation
        fun finish(response: Result<Any?>) {
            handler.post {
                if (disposed || current != operation || !busy) return@post
                busy = false
                timeout?.let(handler::removeCallbacks)
                timeout = null
                response.fold({ data ->
                    if(captureCatalog) {
                        @Suppress("UNCHECKED_CAST")
                        val entries = data as? List<BillingPayload> ?: emptyList()
                        catalogProducts = entries.mapNotNull { it["sku"] as? String }.toSet()
                    }
                    result.success(data)
                }, { result.error("unavailable","Billing operation failed",null) })
            }
        }
        timeout = Runnable {
            if (disposed || current != operation || !busy) return@Runnable
            operation++
            busy = false
            authorizedProducts = emptySet()
            adapter.reset()
            result.error("timeout","Billing operation timed out",null)
        }.also { handler.postDelayed(it, timeoutMs) }
        try { action(::finish) } catch (e: Exception) { finish(Result.failure(e)) }
    }

    fun dispose() {
        disposed = true
        operation++
        timeout?.let(handler::removeCallbacks)
        adapter.dispose()
    }
}
