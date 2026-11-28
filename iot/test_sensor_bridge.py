import unittest
from unittest.mock import Mock
from urllib.error import HTTPError
from sensor_bridge import Debouncer, FirebaseClient


class BridgeTests(unittest.TestCase):
    def client(self, request, clock=lambda: 0):
        return FirebaseClient("https://example.firebaseio.com", "test-key", "device@example.test", "dummy", "p1", "s1", request=request, clock=clock)

    def sign_in(self):
        return {"idToken": "id-1", "refreshToken": "refresh-1", "expiresIn": "3600"}

    def refresh(self):
        return {"id_token": "id-2", "refresh_token": "refresh-2", "expires_in": "3600"}

    def test_debounce(self):
        d = Debouncer()
        self.assertEqual([d.update(v) for v in [False, False, False, True, False, True, True, True]],
                         [None, None, False, False, False, False, False, True])

    def test_publish_only_sensor_fields(self):
        req = Mock(side_effect=[self.sign_in(), {}, {}])
        c = self.client(req)
        c.publish(True)
        c.publish(False)
        self.assertEqual(req.call_count, 3)
        url, payload = req.call_args_list[1].args
        self.assertTrue(url.endswith("/parking_areas/p1/slots/s1/sensor.json?auth=id-1"))
        self.assertEqual(payload, {"occupied": True, "updatedAt": {".sv": "timestamp"}})
        self.assertEqual(req.call_args_list[1].kwargs["method"], "PUT")
        self.assertFalse(req.call_args_list[2].args[1]["occupied"])

    def test_refresh_after_expiry(self):
        clock = Mock(return_value=0)
        req = Mock(side_effect=[self.sign_in(), {}, self.refresh(), {}])
        c = self.client(req, clock)
        c.publish(False)
        clock.return_value = 3600
        c.publish(True)
        self.assertTrue(req.call_args_list[2].args[0].startswith("https://securetoken.googleapis.com/"))
        self.assertEqual(req.call_args_list[2].args[1]["refresh_token"], "refresh-1")
        self.assertTrue(req.call_args_list[3].args[0].endswith("auth=id-2"))

    def test_retry_after_unauthorized(self):
        req = Mock(side_effect=[self.sign_in(), HTTPError("", 401, "", {}, None), self.refresh(), {}])
        self.client(req).publish(True)
        self.assertEqual(req.call_count, 4)
        self.assertTrue(req.call_args_list[3].args[0].endswith("auth=id-2"))

    def test_reject_non_https(self):
        with self.assertRaises(ValueError):
            FirebaseClient("http://example.firebaseio.com", "key", "email", "pass", "p", "s")


if __name__ == "__main__":
    unittest.main()
