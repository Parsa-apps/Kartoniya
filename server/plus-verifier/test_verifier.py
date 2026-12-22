import base64
import io
import json
import tempfile
import unittest
from unittest.mock import patch

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

from verifier import *


class VerifierTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.store_key = rsa.generate_private_key(public_exponent=65537,key_size=2048)
        cls.legacy_store_key = rsa.generate_private_key(public_exponent=65537,key_size=1024)
        cls.grant_key = rsa.generate_private_key(public_exponent=65537,key_size=3072)
        cls.now=1_800_000_000_000
        cls.installation="123e4567-e89b-12d3-a456-426614174000"

    def receipt(self, sku="kartoniya_plus_lifetime", token="token-abc", kind="inapp", signing_key=None, **changes):
        raw={"packageName":PACKAGE,"productId":sku,"purchaseToken":token,"purchaseState":0,"orderId":"fixture-only"}
        raw.update(changes)
        raw=json.dumps(raw,separators=(",",":"))
        sig=(signing_key or self.store_key).sign(raw.encode(),padding.PKCS1v15(),hashes.SHA1())
        return {"productId":sku,"token":token,"originalJson":raw,
                "signature":base64.b64encode(sig).decode(),"kind":kind}

    def request(self, receipts=(), **changes):
        raw={"protocolVersion":1,"store":"myket","package":PACKAGE,
             "installationId":self.installation,"receipts":list(receipts)}
        raw.update(changes)
        return raw

    def service(self):
        e={"inapp":Endpoint("myket",MYKET_PRODUCTS,"POST","myket","purchaseState")}
        store=Store(self.store_key.public_key(),"fixture-token",e)
        return Service(self.grant_key,{"myket":store},clock=lambda:self.now)

    def claims(self, reply):
        payload,sig=reply["signedGrant"].split(".")
        raw=base64.urlsafe_b64decode(payload+"="*((4-len(payload)%4)%4))
        sign=base64.urlsafe_b64decode(sig+"="*((4-len(sig)%4)%4))
        self.grant_key.public_key().verify(sign,raw,padding.PKCS1v15(),hashes.SHA256())
        return json.loads(raw)

    def test_no_purchase_grant_is_signed_but_unlocks_nothing(self):
        claims=self.claims(self.service().issue(self.request()))
        self.assertEqual(claims["packIds"],[])
        self.assertIsNone(claims["plusUntilMs"])
        self.assertEqual(set(claims["purchasableIds"]),PACKS)
        self.assertEqual(claims["freshUntilMs"]-claims["issuedAtMs"],600000)

    def test_pack_requires_valid_signed_receipt_and_authenticated_purchase(self):
        with patch.object(Endpoint,"check",return_value=(True,None)) as check:
            grant=self.claims(self.service().issue(self.request([self.receipt()])))
            self.assertEqual(grant["packIds"],["kartoniya_plus_lifetime"])
            check.assert_called_once()
            signed=self.receipt()
            signed["originalJson"] += " "
            with self.assertRaises(BadReceipt):
                self.service().issue(self.request([signed]))
            self.assertEqual(check.call_count,1)

    def test_reject_signed_wrong_package_or_product(self):
        for r in [self.receipt(packageName="wrong"),self.receipt(productId="other"),
                  self.receipt(purchaseToken="other"),self.receipt(purchaseState=1)]:
            with self.subTest(r=r["originalJson"]):
                with self.assertRaises(BadReceipt):
                    self.service().issue(self.request([r]))

    def test_cancelled_pack_does_not_unlock(self):
        with patch.object(Endpoint,"check",return_value=(False,None)):
            grant=self.claims(self.service().issue(self.request([self.receipt()])))
            self.assertEqual(grant["packIds"],[])

    def test_subscription_and_retired_package_skus_are_not_available(self):
        for sku,kind in [("kartoniya_plus_monthly","subs"),("kartoniya_pack_brain","inapp"),
                         ("kartoniya_plus_lifetime","subs")]:
            with self.subTest(sku=sku,kind=kind):
                with self.assertRaises(BadReceipt):
                    self.service().issue(self.request([self.receipt(sku,kind=kind)]))

    def test_repeated_receipt_is_verified_only_once(self):
        r=self.receipt()
        with patch.object(Endpoint,"check",return_value=(True,None)) as check:
            self.service().issue(self.request([r,r]))
            check.assert_called_once()

    def test_endpoint_checks_authoritative_response_and_rejects_redirect_target(self):
        endpoint=Endpoint("myket",MYKET_PRODUCTS,"POST","myket","purchaseState")
        receipt=parse_receipt(self.receipt())
        def good(url,method,headers,body):
            self.assertEqual(url,"https://developer.myket.ir/api/partners/applications/ir.parsaapps.kartoniya/purchases/products/kartoniya_plus_lifetime/verify")
            self.assertEqual((method,headers["X-Access-Token"],body),("POST","test",{"tokenId":"token-abc"}))
            return {"purchaseState":0}
        self.assertEqual(endpoint.check(receipt,"test",self.now,good),(True,None))
        for bad in [{"purchaseState":"0"},{"purchaseState":False},{"purchaseState":0,"productId":"wrong"}]:
            with self.assertRaises(UpstreamError):
                endpoint.check(receipt,"test",self.now,lambda *_:bad)
        with self.assertRaises(ValueError):
            Endpoint("myket","https://evil.example/{package}/{sku}","POST","myket","purchaseState")

    def test_official_bazaar_inapp_state_is_not_consumed_when_one(self):
        endpoint = BazaarEndpoint("inapp")
        r = parse_receipt(self.receipt(developerPayload="fixture-payload"))
        def response(consumption):
            def get(url, method, headers, body):
                self.assertEqual(url,"https://pardakht.cafebazaar.ir/devapi/v2/api/validate/ir.parsaapps.kartoniya/inapp/kartoniya_plus_lifetime/purchases/token-abc/")
                self.assertEqual(method,"GET")
                self.assertEqual(headers["CAFEBAZAAR-PISHKHAN-API-SECRET"],"fixture")
                self.assertIsNone(body)
                return {"kind":"androidpublisher#inappPurchase","consumptionState":consumption,
                        "purchaseState":0,"developerPayload":"fixture-payload"}
            return get
        self.assertEqual(endpoint.check(r,"fixture",self.now,response(1)),(True,None))
        self.assertEqual(endpoint.check(r,"fixture",self.now,response(0)),(False,None))
        self.assertEqual(endpoint.check(r,"fixture",self.now,lambda *_:{"_not_found": True}),(False,None))

    def test_bazaar_adapter_has_no_recurring_purchase_path(self):
        r=parse_receipt(self.receipt())
        with self.assertRaises(UpstreamError):
            BazaarEndpoint("subs").check(r,"fixture",self.now,lambda *_: {})
 
    def test_live_store_disabled_by_default(self):
        self.assertIsNone(env_store("myket",{}))
        with self.assertRaises(ValueError):
            env_store("bazaar",{"BAZAAR_CONTRACT_CONFIRMED":"true"})

    def test_myket_legacy_key_is_opt_in_not_bazaar_or_grant_signer(self):
        legacy_public=base64.b64encode(self.legacy_store_key.public_key().public_bytes(
            serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo)).decode()
        env={"MYKET_CONTRACT_CONFIRMED":"true","MYKET_ACCESS_TOKEN":"fixture",
             "MYKET_PUBLIC_RSA_BASE64":legacy_public,"MYKET_LIFETIME_ENABLED":"true"}
        with self.assertRaises(ValueError):
            env_store("myket",env)
        env["MYKET_ALLOW_LEGACY_RSA1024"]="true"
        self.assertEqual(env_store("myket",env).key.key_size,1024)
        env.update({"BAZAAR_CONTRACT_CONFIRMED":"true","BAZAAR_ACCESS_TOKEN":"fixture",
                    "BAZAAR_PUBLIC_RSA_BASE64":legacy_public,"BAZAAR_LIFETIME_ENABLED":"true",
                    "BAZAAR_ALLOW_LEGACY_RSA1024":"true"})
        with self.assertRaises(ValueError):
            env_store("bazaar",env)
        with self.assertRaises(ValueError):
            Service(self.legacy_store_key,{})
        with self.assertRaises(ValueError):
            Service(self.store_key,{})

    def test_bazaar_legacy_key_requires_exact_pin_and_never_relaxes_other_stores(self):
        import hashlib
        legacy = rsa.generate_private_key(public_exponent=65537, key_size=1392)
        der = legacy.public_key().public_bytes(
            serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
        public = base64.b64encode(der).decode()
        env = {"BAZAAR_CONTRACT_CONFIRMED":"true","BAZAAR_ACCESS_TOKEN":"fixture",
               "BAZAAR_PUBLIC_RSA_BASE64":public,"BAZAAR_LIFETIME_ENABLED":"true"}
        with self.assertRaises(ValueError):
            env_store("bazaar",env)
        env["BAZAAR_LEGACY_RSA1392_SHA256"]="0"*64
        with self.assertRaises(ValueError):
            env_store("bazaar",env)
        env["BAZAAR_LEGACY_RSA1392_SHA256"]=hashlib.sha256(der).hexdigest()
        self.assertEqual(env_store("bazaar",env).key.key_size,1392)
        env.update({"MYKET_CONTRACT_CONFIRMED":"true","MYKET_ACCESS_TOKEN":"fixture",
                    "MYKET_PUBLIC_RSA_BASE64":public,"MYKET_LIFETIME_ENABLED":"true",
                    "MYKET_ALLOW_LEGACY_RSA1024":"true"})
        with self.assertRaises(ValueError):
            env_store("myket",env)
        with self.assertRaises(ValueError):
            Service(legacy,{})

    def test_myket_legacy_wsgi_requires_authoritative_api_and_matching_payload(self):
        legacy_public=base64.b64encode(self.legacy_store_key.public_key().public_bytes(
            serialization.Encoding.DER,serialization.PublicFormat.SubjectPublicKeyInfo)).decode()
        signed=self.receipt(signing_key=self.legacy_store_key,developerPayload="fixture-nonce")
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/"grant.pem"
            path.write_bytes(self.grant_key.private_bytes(serialization.Encoding.PEM,
                serialization.PrivateFormat.PKCS8,serialization.NoEncryption()))
            app=create_app({"KARTONIYA_GRANT_PRIVATE_KEY_FILE":str(path),
                            "MYKET_CONTRACT_CONFIRMED":"true","MYKET_ACCESS_TOKEN":"fixture",
                            "MYKET_PUBLIC_RSA_BASE64":legacy_public,"MYKET_LIFETIME_ENABLED":"true",
                            "MYKET_ALLOW_LEGACY_RSA1024":"true"})
        original_check=Endpoint.check
        def invoke(receipt, upstream):
            called=[]
            def fake_api(url,method,headers,body):
                called.append((url,method,headers,body))
                self.assertEqual(url,MYKET_PRODUCTS.format(package=PACKAGE,sku="kartoniya_plus_lifetime"))
                self.assertEqual((method,headers["X-Access-Token"],body),("POST","fixture",{"tokenId":"token-abc"}))
                if isinstance(upstream,Exception):
                    raise upstream
                return upstream
            def check(self,receipt,token,now):
                return original_check(self,receipt,token,now,fake_api)
            data=json.dumps(self.request([receipt])).encode()
            statuses=[]
            with patch.object(Endpoint,"check",check):
                response=app({"REQUEST_METHOD":"POST","PATH_INFO":"/v1/verify",
                  "CONTENT_TYPE":"application/json","CONTENT_LENGTH":str(len(data)),
                  "wsgi.input":io.BytesIO(data)},lambda status,headers:statuses.append(status))
            return statuses[0],json.loads(b"".join(response)),called
        status,body,calls=invoke(signed,{"purchaseState":0,"developerPayload":"fixture-nonce"})
        self.assertEqual(status,"200 OK")
        self.assertEqual(self.claims(body)["packIds"],["kartoniya_plus_lifetime"])
        self.assertEqual(len(calls),1)
        status,body,calls=invoke(signed,{"purchaseState":2})
        self.assertEqual((status,self.claims(body)["packIds"],len(calls)),("200 OK",[],1))
        for upstream in [UpstreamError("outage"),{"purchaseState":0,"developerPayload":"unknown"}]:
            status,body,calls=invoke(signed,upstream)
            self.assertEqual((status,len(calls)),("503 Service Unavailable",1))
            self.assertNotIn("signedGrant",body)
        forged={**signed,"originalJson":signed["originalJson"]+" "}
        status,body,calls=invoke(forged,{"purchaseState":0})
        self.assertEqual((status,len(calls)),("400 Bad Request",0))
        self.assertNotIn("signedGrant",body)

    def test_wsgi_returns_no_store_data_and_has_no_cache(self):
        app=create_app(service=self.service())
        data=json.dumps(self.request()).encode()
        statuses=[]
        resp=app({"REQUEST_METHOD":"POST","PATH_INFO":"/v1/verify",
                  "CONTENT_TYPE":"application/json","CONTENT_LENGTH":str(len(data)),
                  "wsgi.input":io.BytesIO(data)}, lambda status, headers:statuses.append((status,headers)))
        self.assertEqual(statuses[0][0],"200 OK")
        self.assertIn(("Cache-Control","no-store"),statuses[0][1])
        self.assertEqual(self.claims(json.loads(b"".join(resp)))["packIds"],[])
        self.assertNotIn(b"fixture-token",b"".join(resp))


if __name__ == "__main__":
    unittest.main()
