import base64
import io
import json
import unittest
from unittest.mock import patch

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

from verifier import *


class VerifierTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.store_key = rsa.generate_private_key(public_exponent=65537,key_size=2048)
        cls.grant_key = rsa.generate_private_key(public_exponent=65537,key_size=3072)
        cls.now=1_800_000_000_000
        cls.installation="123e4567-e89b-12d3-a456-426614174000"

    def receipt(self, sku="kartoniya_plus_lifetime", token="token-abc", kind="inapp", **changes):
        raw={"packageName":PACKAGE,"productId":sku,"purchaseToken":token,"purchaseState":0,"orderId":"fixture-only"}
        raw.update(changes)
        raw=json.dumps(raw,separators=(",",":"))
        sig=self.store_key.sign(raw.encode(),padding.PKCS1v15(),hashes.SHA1())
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
