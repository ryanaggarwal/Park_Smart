"""Raspberry Pi optical occupancy sensor -> Firebase RTDB (HTTPS)."""
import argparse
import json
import os
import time
from urllib.error import HTTPError, URLError
from urllib.parse import quote, urlencode, urlsplit
from urllib.request import Request, urlopen


def request_json(url, payload, method="POST", form=False):
    body = urlencode(payload).encode() if form else json.dumps(payload).encode()
    headers = {"Content-Type": "application/x-www-form-urlencoded" if form else "application/json"}
    with urlopen(Request(url, data=body, headers=headers, method=method), timeout=10) as response:
        return json.load(response)


class FirebaseClient:
    def __init__(self, database_url, api_key, email, password, parking_id, slot_id,
                 request=request_json, clock=time.monotonic):
        url = urlsplit(database_url)
        if (url.scheme != "https" or not url.hostname or
                not url.hostname.endswith((".firebaseio.com", ".firebasedatabase.app")) or
                url.username or url.password or url.query or url.fragment or
                url.path not in ("", "/")):
            raise ValueError("Use the HTTPS root URL of your Firebase Realtime Database")
        for key in (parking_id, slot_id):
            if not key or any(c in key for c in ".#$[]/"):
                raise ValueError("Invalid Firebase parking or slot ID")
        self.url = f"{database_url.rstrip('/')}/parking_areas/{quote(parking_id, safe='')}/slots/{quote(slot_id, safe='')}/sensor.json"
        self.key, self.email, self.password = api_key, email, password
        self.request, self.clock = request, clock
        self.id_token, self.refresh_token, self.expires_at = None, None, 0

    def token(self, force=False):
        if not force and self.id_token and self.clock() < self.expires_at:
            return self.id_token
        key = urlencode({"key": self.key})
        if self.refresh_token:
            result = self.request(f"https://securetoken.googleapis.com/v1/token?{key}",
                                  {"grant_type": "refresh_token", "refresh_token": self.refresh_token}, form=True)
            self.id_token = result["id_token"]
            self.refresh_token = result["refresh_token"]
            lifetime = int(result["expires_in"])
        else:
            result = self.request(f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?{key}",
                                  {"email": self.email, "password": self.password, "returnSecureToken": True})
            self.id_token = result["idToken"]
            self.refresh_token = result["refreshToken"]
            lifetime = int(result["expiresIn"])
        self.expires_at = self.clock() + max(0, lifetime - 60)
        return self.id_token

    def publish(self, occupied):
        payload = {"occupied": bool(occupied), "updatedAt": {".sv": "timestamp"}}
        for attempt in range(2):
            auth = urlencode({"auth": self.token(force=attempt == 1)})
            try:
                return self.request(f"{self.url}?{auth}", payload, method="PUT")
            except HTTPError as exc:
                if exc.code != 401 or attempt:
                    raise


class Debouncer:
    def __init__(self, samples=3):
        self.samples, self.count, self.candidate, self.stable = samples, 0, None, None

    def update(self, occupied):
        if occupied != self.candidate:
            self.candidate, self.count = occupied, 1
        else:
            self.count += 1
        if self.count >= self.samples:
            self.stable = self.candidate
        return self.stable


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--simulate", action="store_true", help="Generate a sample occupied/free signal")
    parser.add_argument("--publish", action="store_true", help="Actually write to the configured Firebase database")
    parser.add_argument("--pin", type=int, default=17, help="BCM GPIO number")
    parser.add_argument("--active-high", action="store_true", help="Use a sensor whose output is high on detection")
    args = parser.parse_args()
    client = None
    if args.publish:
        client = FirebaseClient(*(os.environ[name] for name in (
            "FIREBASE_DATABASE_URL", "FIREBASE_API_KEY", "DEVICE_EMAIL", "DEVICE_PASSWORD", "PARKING_ID", "SLOT_ID")))
    device = None
    if not args.simulate:
        from gpiozero import DigitalInputDevice
        device = DigitalInputDevice(args.pin, pull_up=None, active_state=args.active_high)
    debouncer = Debouncer()
    last_sent, last_sent_at, retry_at, backoff = None, -float("inf"), 0, 1
    started = time.monotonic()
    try:
        while True:
            now = time.monotonic()
            raw = bool(device.value) if device is not None else int((now - started) / 5) % 2 == 1
            occupied = debouncer.update(raw)
            if occupied is not None and now >= retry_at and (occupied != last_sent or now - last_sent_at >= 30):
                try:
                    if client:
                        client.publish(occupied)
                    print(f"{'Published' if client else 'Dry run'}: occupied={occupied}", flush=True)
                    last_sent, last_sent_at, backoff = occupied, time.monotonic(), 1
                except (HTTPError, URLError, TimeoutError, OSError, ValueError, KeyError) as exc:
                    # Do not log URLs, tokens or passwords.
                    print(f"Publish failed ({type(exc).__name__}); retrying", flush=True)
                    retry_at = time.monotonic() + backoff
                    backoff = min(backoff * 2, 30)
            time.sleep(0.2)
    except KeyboardInterrupt:
        pass
    finally:
        if device is not None:
            device.close()


if __name__ == "__main__":
    run()
