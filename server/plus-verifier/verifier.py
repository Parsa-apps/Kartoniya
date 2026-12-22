"""Kartoniya positive-entitlement verifier. No live endpoints enabled by default."""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import re
import time
import uuid
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Mapping
from urllib.error import HTTPError, URLError
from urllib.parse import quote, urlencode, urlsplit, urlunsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

PACKAGE = "ir.parsaapps.kartoniya"
LIFETIME = "kartoniya_plus_lifetime"
PACKS = frozenset({LIFETIME})
SKUS = PACKS
HOSTS = {"bazaar": "pardakht.cafebazaar.ir", "myket": "developer.myket.ir"}
MYKET_PRODUCTS = "https://developer.myket.ir/api/partners/applications/{package}/purchases/products/{sku}/verify"
MAX_JSON = 65536
MAX_RECEIPTS = 12
TOKEN_RE = re.compile(r"^[A-Za-z0-9._~+/=-]{1,2048}$")
FIELD_RE = re.compile(r"^[A-Za-z][A-Za-z0-9_]{0,63}$")


class BadReceipt(ValueError):
    pass


class UpstreamError(RuntimeError):
    pass


def strict_json(text: str) -> object:
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                raise BadReceipt("duplicate JSON key")
            result[key] = value
        return result

    def constant(_):
        raise BadReceipt("invalid JSON number")

    return json.loads(text, object_pairs_hook=pairs, parse_constant=constant)


def public_key(value: str, *, allow_legacy_myket_rsa1024: bool = False,
               bazaar_legacy_rsa1392_sha256: str = "") -> rsa.RSAPublicKey:
    try:
        result = serialization.load_der_public_key(base64.b64decode(value, validate=True))
    except (ValueError, TypeError) as exc:
        raise ValueError("invalid store RSA public key") from exc
    if not isinstance(result, rsa.RSAPublicKey):
        raise ValueError("store key must be RSA")
    # The Bazaar merchant panel can issue a 1392-bit key. Permit only that
    # exact size, exponent and explicitly configured DER fingerprint, and only
    # via env_store("bazaar"). This never relaxes authenticated API validation.
    pin = bazaar_legacy_rsa1392_sha256.strip().lower()
    if pin and not re.fullmatch(r"[a-f0-9]{64}", pin):
        raise ValueError("invalid pinned Bazaar merchant RSA fingerprint")
    der = result.public_bytes(serialization.Encoding.DER,
                              serialization.PublicFormat.SubjectPublicKeyInfo)
    pinned_bazaar = (result.key_size == 1392 and result.public_numbers().e == 65537
                     and bool(pin)
                     and hmac.compare_digest(hashlib.sha256(der).hexdigest(), pin))
    if result.key_size < 2048 and not (
            allow_legacy_myket_rsa1024 and result.key_size == 1024) and not pinned_bazaar:
        raise ValueError("store RSA key must be >=2048 bits unless explicitly pinned legacy store key")
    return result


@dataclass(frozen=True)
class Receipt:
    sku: str
    token: str
    original_json: str
    signature: str
    kind: str


def parse_receipt(raw: object) -> Receipt:
    if not isinstance(raw, dict) or set(raw) != {
        "productId", "token", "originalJson", "signature", "kind"
    }:
        raise BadReceipt("receipt schema")
    sku, token, data, signature, kind = (
        raw["productId"], raw["token"], raw["originalJson"],
        raw["signature"], raw["kind"],
    )
    if (
        not isinstance(sku, str) or sku not in SKUS
        or kind != "inapp"
        or not isinstance(token, str) or not TOKEN_RE.fullmatch(token)
        or not isinstance(data, str) or not 1 <= len(data) <= 12000
        or not isinstance(signature, str) or not 1 <= len(signature) <= 4096
    ):
        raise BadReceipt("receipt values")
    return Receipt(sku, token, data, signature, kind)


def verify_original(receipt: Receipt, key: rsa.RSAPublicKey) -> None:
    """Validate store signature over the exact JSON, never reserialize it."""
    try:
        signature = base64.b64decode(receipt.signature, validate=True)
        key.verify(signature, receipt.original_json.encode("utf-8"),
                   padding.PKCS1v15(), hashes.SHA1())
        data = strict_json(receipt.original_json)
        if not isinstance(data, dict):
            raise BadReceipt("signed receipt schema")
        token = data.get("purchaseToken", data.get("token"))
        if (
            data.get("packageName") != PACKAGE
            or data.get("productId") != receipt.sku
            or token != receipt.token
            or type(data.get("purchaseState")) is not int
            or data["purchaseState"] != 0
            or not isinstance(data.get("orderId"), str)
            or not data["orderId"]
        ):
            raise BadReceipt("signed receipt mismatch")
    except (InvalidSignature, ValueError, TypeError, UnicodeError) as exc:
        raise BadReceipt("invalid store receipt") from exc


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request_json(url: str, method: str, headers: Mapping[str, str],
                 body: dict | None) -> dict:
    """Never follow redirects or include credentials or receipt tokens in logs."""
    data = json.dumps(body, separators=(",", ":")).encode() if body is not None else None
    try:
        request = Request(url, data=data, method=method, headers=dict(headers))
        with build_opener(NoRedirect).open(request, timeout=8) as response:
            raw = response.read(MAX_JSON + 1)
        if len(raw) > MAX_JSON:
            raise UpstreamError("oversize store response")
        value = strict_json(raw.decode("utf-8"))
        if not isinstance(value, dict):
            raise UpstreamError("store response schema")
        return value
    except HTTPError as exc:
        if urlsplit(url).hostname == HOSTS["bazaar"] and exc.code == 404:
            try:
                raw = exc.read(MAX_JSON + 1)
                missing = strict_json(raw.decode("utf-8")) if len(raw) <= MAX_JSON else None
                if isinstance(missing, dict) and missing.get("error") == "not_found":
                    return {"_not_found": True}
            except (ValueError, UnicodeError):
                pass
        raise UpstreamError("store verification unavailable") from exc
    except (URLError, TimeoutError, UnicodeError, ValueError) as exc:
        # Unknown upstream outcome must NOT revoke a prior valid offline grant.
        raise UpstreamError("store verification unavailable") from exc


@dataclass(frozen=True)
class Endpoint:
    store: str
    url_template: str
    method: str
    auth: str
    status_field: str
    status_value: int = 0

    def __post_init__(self):
        parsed = urlsplit(self.url_template)
        if (parsed.scheme != "https" or parsed.hostname != HOSTS[self.store]
                or parsed.port is not None or parsed.username or parsed.password
                or parsed.fragment or parsed.query or self.method not in ("GET", "POST")
                or self.auth not in ("myket", "bearer", "query")
                or not FIELD_RE.fullmatch(self.status_field)):
            raise ValueError("invalid endpoint configuration")
        # Limit interpolation to this service's own known identifiers.
        from string import Formatter
        fields = {name for _,name,_,_ in Formatter().parse(self.url_template) if name}
        if not {"package", "sku"}.issubset(fields) or not fields <= {"package", "sku", "token"}:
            raise ValueError("invalid endpoint placeholders")
        if self.method == "GET" and "token" not in fields:
            raise ValueError("GET endpoint requires token placeholder")

    def check(self, receipt: Receipt, access_token: str, now_ms: int,
              request_fn: Callable = request_json) -> tuple[bool, int | None]:
        url = self.url_template.format(package=quote(PACKAGE, safe=""),
                                       sku=quote(receipt.sku, safe=""),
                                       token=quote(receipt.token, safe=""))
        headers = {"Accept": "application/json", "Content-Type": "application/json"}
        if self.auth == "myket":
            headers["X-Access-Token"] = access_token
        elif self.auth == "bearer":
            headers["Authorization"] = "Bearer " + access_token
        else:
            p = urlsplit(url)
            url = urlunsplit((p.scheme,p.netloc,p.path,urlencode({"access_token":access_token}),""))
        data = {"tokenId": receipt.token} if self.method == "POST" else None
        result = request_fn(url, self.method, headers, data)
        status = result.get(self.status_field)
        if type(status) is not int:
            raise UpstreamError("unrecognized store status")
        if status != self.status_value:
            return False, None
        # Bind any identifiers supplied by the authenticated response.
        for field, expected in (
            ("packageName", PACKAGE), ("productId", receipt.sku), ("skuId", receipt.sku),
            ("purchaseToken", receipt.token), ("tokenId", receipt.token),
        ):
            if field in result and result[field] != expected:
                raise UpstreamError("store identity mismatch")
        if receipt.kind != "inapp":
            raise UpstreamError("recurring purchases are not supported")
        if self.store == "myket" and result.get("developerPayload") is not None:
            original = strict_json(receipt.original_json)
            payload = original.get("developerPayload") if isinstance(original, dict) else None
            if not isinstance(payload, str) or result["developerPayload"] != payload:
                raise UpstreamError("store payload mismatch")
        consumed = result.get("consumptionState", 0)
        if type(consumed) is not int or consumed != 0:
            return False, None
        return True, None


@dataclass(frozen=True)
class BazaarEndpoint:
    """Published Pishkhan API: program-specific secret header (2024 method).
    Source: official docs validation, active-subscription and setting-up-new.
    """
    kind: str

    def check(self, receipt: Receipt, access_token: str, now_ms: int,
              request_fn: Callable = request_json) -> tuple[bool, int | None]:
        prefix = "https://pardakht.cafebazaar.ir/devapi/v2/api"
        package = quote(PACKAGE, safe="")
        sku = quote(receipt.sku, safe="")
        token = quote(receipt.token, safe="")
        headers = {"Accept": "application/json", "CAFEBAZAAR-PISHKHAN-API-SECRET": access_token}
        if self.kind != "inapp":
            raise UpstreamError("recurring purchases are not supported")
        url = f"{prefix}/validate/{package}/inapp/{sku}/purchases/{token}/"
        result = request_fn(url, "GET", headers, None)
        if result.get("_not_found") is True:
            return False, None
        if result.get("kind") != "androidpublisher#inappPurchase":
            raise UpstreamError("Bazaar purchase kind mismatch")
        status, consumption = result.get("purchaseState"), result.get("consumptionState")
        if type(status) is not int or type(consumption) is not int:
            raise UpstreamError("Bazaar purchase schema")
        # Bazaar documentation: 1 = not consumed, 0 = consumed.
        if status != 0 or consumption != 1:
            return False, None
        original = strict_json(receipt.original_json)
        payload = original.get("developerPayload") if isinstance(original, dict) else None
        if isinstance(payload, str) and result.get("developerPayload") != payload:
            raise UpstreamError("Bazaar payload mismatch")
        return True, None


@dataclass
class Store:
    key: rsa.RSAPublicKey
    token: str
    endpoints: Mapping[str, Endpoint | BazaarEndpoint]

    @property
    def purchasable(self) -> set[str]:
        return set(PACKS) if "inapp" in self.endpoints else set()

    def verify(self, receipt: Receipt, now_ms: int) -> tuple[bool, int | None]:
        verify_original(receipt, self.key)
        adapter = self.endpoints.get(receipt.kind)
        if not adapter:
            raise UpstreamError("verification route not configured")
        return adapter.check(receipt, self.token, now_ms)


def signed_grant(claims: dict, key: rsa.RSAPrivateKey) -> str:
    raw = json.dumps(claims, separators=(",", ":"), ensure_ascii=True).encode("utf-8")
    signature = key.sign(raw, padding.PKCS1v15(), hashes.SHA256())
    def b64(b): return base64.urlsafe_b64encode(b).decode().rstrip("=")
    return b64(raw) + "." + b64(signature)


class Service:
    def __init__(self, key: rsa.RSAPrivateKey, stores: Mapping[str, Store],
                 clock: Callable[[], int] | None = None):
        if not isinstance(key, rsa.RSAPrivateKey) or key.key_size < 3072:
            raise ValueError("grant signing key must be RSA >=3072 bits")
        self.key, self.stores = key, stores
        self.clock = clock or (lambda: int(time.time() * 1000))

    def issue(self, request: object) -> dict:
        if (not isinstance(request, dict) or set(request) !=
                {"protocolVersion","store","package","installationId","receipts"}
                or type(request["protocolVersion"]) is not int
                or request["protocolVersion"] != 1 or request["package"] != PACKAGE):
            raise BadReceipt("request schema")
        name, installation, receipts = request["store"], request["installationId"], request["receipts"]
        if not isinstance(name, str) or name not in HOSTS:
            raise BadReceipt("store")
        if not isinstance(installation, str):
            raise BadReceipt("installation")
        try:
            if str(uuid.UUID(installation)) != installation:
                raise ValueError("noncanonical UUID")
        except ValueError as exc:
            raise BadReceipt("installation") from exc
        if not isinstance(receipts, list) or len(receipts) > MAX_RECEIPTS:
            raise BadReceipt("receipt count")
        provider = self.stores.get(name)
        if provider is None:
            raise UpstreamError("store not configured")
        seen: dict[str,str] = {}
        packs = set()
        now = self.clock()
        for raw in receipts:
            receipt = parse_receipt(raw)
            previous = seen.get(receipt.token)
            if previous is not None:
                if previous != receipt.sku:
                    raise BadReceipt("token used for multiple products")
                continue
            seen[receipt.token] = receipt.sku
            valid, _ = provider.verify(receipt, now)
            if valid:
                packs.add(receipt.sku)
        issued = self.clock()
        return {"signedGrant": signed_grant({
            "version":1, "package":PACKAGE, "store":name,
            "installationId":installation, "issuedAtMs":issued,
            "freshUntilMs":issued + 600000,
            "plusUntilMs":None,
            "packIds":sorted(packs), "purchasableIds":sorted(provider.purchasable),
        }, self.key)}


def env_store(name: str, env: Mapping[str,str]) -> Store | None:
    prefix = name.upper()
    if env.get(prefix + "_CONTRACT_CONFIRMED") != "true":
        return None
    token = env.get(prefix + "_ACCESS_TOKEN", "")
    key = env.get(prefix + "_PUBLIC_RSA_BASE64", "")
    if not token or not key:
        raise ValueError(f"{prefix} store credentials missing")
    if env.get(prefix + "_LIFETIME_ENABLED") != "true":
        return None
    if name == "bazaar":
        endpoint = BazaarEndpoint("inapp")
    else:
        endpoint = Endpoint(
            store=name, url_template=MYKET_PRODUCTS,
            method="POST", auth="myket", status_field="purchaseState",
        )
    # Legacy key is issued by the Myket merchant panel. Only the exact
    # 1024-bit format is accepted when explicitly enabled for Myket; the
    # signed receipt must STILL pass authenticated store API verification.
    legacy_myket = (name == "myket" and
                    env.get("MYKET_ALLOW_LEGACY_RSA1024") == "true")
    bazaar_pin = (env.get("BAZAAR_LEGACY_RSA1392_SHA256", "")
                  if name == "bazaar" else "")
    return Store(public_key(key, allow_legacy_myket_rsa1024=legacy_myket,
                            bazaar_legacy_rsa1392_sha256=bazaar_pin),
                 token, {"inapp": endpoint})



def create_app(env: Mapping[str,str] | None = None, service: Service | None = None):
    """WSGI entry point: use gunicorn and HTTPS reverse proxy, never dev server."""
    env = os.environ if env is None else env
    if service is None:
        path = env.get("KARTONIYA_GRANT_PRIVATE_KEY_FILE","")
        if not path:
            raise ValueError("grant signing key missing")
        key = serialization.load_pem_private_key(Path(path).read_bytes(), password=None)
        stores = {name: store for name in HOSTS if (store := env_store(name, env))}
        service = Service(key, stores)

    def app(environ, start_response):
        def reply(status, value):
            body = json.dumps(value,separators=(",",":")).encode()
            start_response(status,[("Content-Type","application/json"),
                                   ("Content-Length",str(len(body))),
                                   ("Cache-Control","no-store"),
                                   ("X-Content-Type-Options","nosniff")])
            return [body]
        if environ.get("REQUEST_METHOD") == "GET" and environ.get("PATH_INFO")=="/health":
            return reply("200 OK",{"ok":True})
        if environ.get("REQUEST_METHOD")!="POST" or environ.get("PATH_INFO")!="/v1/verify":
            return reply("404 Not Found",{"error":"not_found"})
        if environ.get("CONTENT_TYPE","").split(";")[0].strip().lower()!="application/json":
            return reply("415 Unsupported Media Type",{"error":"content_type"})
        try:
            size=int(environ.get("CONTENT_LENGTH",""))
            if not 1<=size<=MAX_JSON:
                return reply("413 Payload Too Large",{"error":"size"})
            raw=environ["wsgi.input"].read(size)
            if len(raw)!=size:
                raise BadReceipt("body")
            data=strict_json(raw.decode("utf-8"))
            return reply("200 OK",service.issue(data))
        except (BadReceipt,ValueError,UnicodeError,TypeError):
            return reply("400 Bad Request",{"error":"invalid_request_or_receipt"})
        except UpstreamError:
            return reply("503 Service Unavailable",{"error":"verification_unavailable"})
    return app
