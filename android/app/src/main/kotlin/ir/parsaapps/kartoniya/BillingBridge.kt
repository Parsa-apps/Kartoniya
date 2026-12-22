package ir.parsaapps.kartoniya

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Base64
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.net.URI
import java.security.KeyFactory
import java.security.MessageDigest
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

/** Carries Myket's official IAB response code up to Dart for clear Persian messages. */
internal class StoreBillingException(val responseCode: Int, message: String = "Store billing code $responseCode") :
    Exception(message)

internal interface BillingAdapter {
    fun products(callback: BillingCallback)
    fun inventory(callback: BillingCallback)
    fun purchase(sku: String, callback: BillingCallback)
    fun openStoreAccount()
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {}
    fun reset() {}
    fun dispose() = reset()
}

internal fun rsaPublicKey(base64: String): RSAPublicKey {
    val clean = base64
        .replace("-----BEGIN PUBLIC KEY-----", "")
        .replace("-----END PUBLIC KEY-----", "")
        .replace(Regex("\\s+"), "")
    val decoded = Base64.decode(clean, Base64.DEFAULT)
    val key = KeyFactory.getInstance("RSA").generatePublic(X509EncodedKeySpec(decoded)) as RSAPublicKey
    require(key.modulus.bitLength() >= 1024)
    return key
}

internal fun verifyReceiptSignature(json: String, signature: String, merchantKey: String,
                                    algorithm: String = "SHA1withRSA"): Boolean = try {
    val verifier = Signature.getInstance(algorithm)
    verifier.initVerify(rsaPublicKey(merchantKey))
    verifier.update(json.toByteArray(Charsets.UTF_8))
    verifier.verify(Base64.decode(signature, Base64.DEFAULT))
} catch (_: Exception) { false }

private fun sha256Hex(bytes: ByteArray): String = MessageDigest.getInstance("SHA-256")
    .digest(bytes).joinToString("") { "%02x".format(it.toInt() and 0xff) }

@Suppress("DEPRECATION")
private fun appHasOriginalCertificate(context: Context, expected: String): Boolean = try {
    val pm = context.packageManager
    val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            .signingInfo?.apkContentsSigners
    } else {
        pm.getPackageInfo(context.packageName, PackageManager.GET_SIGNATURES).signatures
    }
    signatures != null && signatures.size == 1 && sha256Hex(signatures[0].toByteArray()) == expected
} catch (_: Exception) { false }

/**
 * Local entitlement cache backed by Myket's cryptographically signed receipts.
 * Nothing unlocks from a mutable boolean: every stored item must carry Myket's
 * RSA signature (SHA1withRSA, the exact scheme in Myket's official Security.java)
 * verified with this app's Public RSA Key from the Myket developer panel, match
 * this package name, have purchaseState == 0 and a valid lifetime SKU.
 */
internal class LocalReceiptStore(
    private val context: Context,
    private val merchantKeyBase64: String,
    store: String = "myket"
) {
    private val prefs = context.getSharedPreferences(
        if (store == "bazaar") "kartoniya_bazaar_verified_receipts_v1"
        else "kartoniya_verified_receipts_v1", Context.MODE_PRIVATE)

    init {
        // Fail fast if key is not a valid RSA public key.
        rsaPublicKey(merchantKeyBase64)
    }

    private fun validateReceipt(raw: Any?, sig: Any?): BillingPayload? {
        if (raw !is String || sig !is String) return null
        if (raw.length !in 1..16_384 || sig.length !in 1..4096) return null
        if (!verifyReceiptSignature(raw, sig, merchantKeyBase64)) return null
        val json = JSONObject(raw)
        val sku = json.optString("productId")
        if (sku !in BillingProducts.all) return null
        if (json.optString("packageName") != context.packageName) return null
        if (json.optInt("purchaseState", -1) != 0) return null
        val token = json.optString("purchaseToken").ifBlank { json.optString("token") }
        if (token.isBlank() || token.length > 4096) return null
        return mapOf(
            "sku" to sku,
            "kind" to BillingProducts.kind(sku),
            "token" to token,
            "originalJson" to raw,
            "signature" to sig
        )
    }

    fun verifyList(payloads: List<BillingPayload>): List<BillingPayload> {
        val out = LinkedHashMap<String, BillingPayload>()
        for (item in payloads) {
            val valid = validateReceipt(item["originalJson"], item["signature"]) ?: continue
            val sku = valid["sku"] as String
            // Product is non-consumable; at most one active entitlement per SKU.
            out[sku] = valid
        }
        return out.values.toList()
    }

    private fun readStored(): List<BillingPayload> {
        val rawText = prefs.getString("receipts", null) ?: return emptyList()
        val array = try { JSONArray(rawText) } catch (_: Exception) { return emptyList() }
        val items = mutableListOf<BillingPayload>()
        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            val valid = validateReceipt(obj.optString("j"), obj.optString("s")) ?: continue
            items.add(valid)
        }
        return items
    }

    private fun writeAll(items: List<BillingPayload>) {
        val array = JSONArray()
        for (item in items) {
            array.put(JSONObject().apply {
                put("j", item["originalJson"] as String)
                put("s", item["signature"] as String)
            })
        }
        require(prefs.edit().putString("receipts", array.toString()).commit())
    }

    /** Successful full getPurchases snapshot is authoritative (handles refunds/online revokes). */
    fun syncFromInventory(verified: List<BillingPayload>) {
        writeAll(verified.take(32))
    }

    /** Fresh verified purchase is added immediately so it survives an instant crash/reboot. */
    fun addPurchased(verified: List<BillingPayload>) {
        if (verified.isEmpty()) return
        val merged = LinkedHashMap<String, BillingPayload>()
        for (item in readStored() + verified) {
            merged[item["sku"] as String] = item
        }
        writeAll(merged.values.toList().take(32))
    }

    fun cached(): BillingPayload {
        val owned = readStored().mapNotNull { it["sku"] as? String }.toSortedSet()
            .intersect(BillingProducts.packs).toList()
        return mapOf(
            "packIds" to owned,
            "purchasableIds" to emptyList<String>(),
            "plusValidForSeconds" to 0
        )
    }
}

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

    // Myket local RSA-verified receipts: enabled when Myket store adapter + live billing
    // + a valid Myket per-app Public RSA Key are compiled into this APK.
    private val bazaarLocalReady = BuildConfig.BILLING_ENABLED &&
        BuildConfig.BILLING_STORE == "bazaar" && BuildConfig.BILLING_BAZAAR_LOCAL_RECEIPTS &&
        !BuildConfig.DEBUG && appHasOriginalCertificate(context, BuildConfig.BILLING_BAZAAR_APP_SIGNER_SHA256) &&
        runCatching {
            val key = rsaPublicKey(BuildConfig.BILLING_MERCHANT_KEY)
            key.modulus.bitLength() == 1392 && key.publicExponent.toInt() == 65537 &&
                sha256Hex(key.encoded) == BuildConfig.BILLING_BAZAAR_MERCHANT_SHA256
        }.getOrDefault(false)

    private val localReceipts: LocalReceiptStore? = if (
        BuildConfig.BILLING_ENABLED &&
        (BuildConfig.BILLING_STORE == "myket" || bazaarLocalReady) &&
        BuildConfig.BILLING_MERCHANT_KEY.isNotBlank()
    ) runCatching {
        LocalReceiptStore(context, BuildConfig.BILLING_MERCHANT_KEY, BuildConfig.BILLING_STORE)
    }.getOrNull() else null

    private val grants: SignedGrantStore? = if(localReceipts == null && !BuildConfig.DEBUG &&
        BuildConfig.BILLING_ENABLED && listOf("bazaar","myket").contains(BuildConfig.BILLING_STORE)) runCatching {
        val uri = URI(BuildConfig.BILLING_VERIFIER_URL)
        require(uri.scheme == "https" && !uri.host.isNullOrBlank() && uri.userInfo == null && uri.fragment == null)
        rsaPublicKey(BuildConfig.BILLING_MERCHANT_KEY)
        SignedGrantStore(context,BuildConfig.BILLING_STORE,BuildConfig.BILLING_GRANT_PUBLIC_KEY)
    }.getOrNull() else null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "configuration") {
            when {
                localReceipts != null -> result.success(mapOf(
                    "enabled" to true,
                    "store" to BuildConfig.BILLING_STORE,
                    "mode" to "local_receipt"
                ))
                grants != null -> runCatching {
                    mapOf("enabled" to true, "store" to BuildConfig.BILLING_STORE,
                        "installationId" to grants!!.installationId, "endpoint" to BuildConfig.BILLING_VERIFIER_URL)
                }.fold({ result.success(it) }, { result.error("unavailable", "Billing unavailable", null) })
                else -> result.success(mapOf("enabled" to false))
            }
            return
        }
        if (disposed || (localReceipts == null && grants == null)) {
            result.error("unavailable", "Billing unavailable", null)
            return
        }
        try {
            when(call.method) {
                "cachedPacks" -> result.success(localReceipts?.cached() ?: grants!!.cached())
                "acceptSignedGrant" -> {
                    val store = grants ?: run { result.error("unavailable", "Server grants not configured", null); return }
                    require(!busy)
                    val token = call.argument<String>("grant") ?: error("Missing grant")
                    val verified = store.accept(token)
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
                    val local = localReceipts
                    runOperation(result, 25_000,
                        mapSuccess = { data ->
                            val list = (data as? List<BillingPayload>) ?: emptyList()
                            if (local != null) {
                                val verified = local.verifyList(list)
                                local.syncFromInventory(verified)
                                verified
                            } else list
                        },
                        action = adapter::inventory)
                }
                "purchase" -> {
                    val sku = call.argument<String>("sku") ?: error("Missing sku")
                    val local = localReceipts
                    if (local != null) {
                        require(sku in BillingProducts.all)
                        if (BuildConfig.BILLING_STORE == "bazaar")
                            require(sku in catalogProducts)
                    } else {
                        require(sku in BillingProducts.all && sku in authorizedProducts && sku in catalogProducts &&
                            authorizationDeadline > SystemClock.elapsedRealtime())
                        authorizedProducts = emptySet()
                    }
                    runOperation(result, 420_000,
                        mapSuccess = { data ->
                            val map = data as? Map<String, Any?> ?: error("Bad purchase payload")
                            if (local != null && map["status"] == "completed") {
                                val receiptMap = map["receipt"] as? BillingPayload ?: error("Missing receipt")
                                val verified = local.verifyList(listOf(receiptMap))
                                require(verified.isNotEmpty())
                                local.addPurchased(verified)
                            }
                            data
                        },
                        action = { cb -> adapter.purchase(sku, cb) })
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
                             captureCatalog: Boolean = false,
                             mapSuccess: (Any?) -> Any? = { it },
                             action: (BillingCallback) -> Unit) {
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
                response.fold({ rawData ->
                    try {
                        if(captureCatalog) {
                            val entries = rawData as? List<BillingPayload> ?: emptyList()
                            catalogProducts = entries.mapNotNull { it["sku"] as? String }.toSet()
                        }
                        result.success(mapSuccess(rawData))
                    } catch (_: Exception) {
                        result.error("unavailable","Billing verification failed",null)
                    }
                }, { err ->
                    val code = if (err is StoreBillingException) "store_${err.responseCode}" else "unavailable"
                    result.error(code,"Billing operation failed",null)
                })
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
