# IoT occupancy integration — prototype

This module adds a software bridge for a Raspberry Pi and a digital optical (IR
proximity) sensor. Physical hardware and a live Firebase project have not been
tested with this implementation. Use a dedicated staging Firebase project first.

## Data flow

IR sensor -> Raspberry Pi (GPIO, Python) -> Wi-Fi/internet -> Firebase RTDB
REST API over HTTPS -> existing Flutter onValue listener -> slot grid.

The Pi authenticates as a dedicated Firebase Auth device account. Its Firebase
ID token authenticates database requests; the bridge refreshes that token
automatically. It samples the sensor every 200 ms, requires three consistent
samples, sends changes immediately and reports a heartbeat every 30 seconds.
Failed requests retry with capped exponential backoff.

## Database contract

For each sensor-equipped slot, use an object at
`parking_areas/<parkingId>/slots/<slotId>`:

```json
{
  "available": true,
  "sensor": {
    "occupied": false,
    "updatedAt": 0
  }
}
```

Existing `bookedUntil` ISO-8601 timestamps must be preserved. If the slot
previously stored a boolean, migrate it to an object with the same value in
`available` before attaching the sensor. Never replace a slot with a fresh
example object if it already has a booking. Set the sensor entry initially
to the example shown (timestamp 0 makes it offline until the first report).
Uninstrumented slots may omit the sensor entry.

The device only writes the /sensor child, never the booking fields.
Flutter combines booking status with physical occupancy. A slot with a
current booking or an occupied/stale sensor is not available. A sensor is
stale after 90 seconds. The UI re-evaluates expiry locally every 15 seconds;
expired booking timestamps are retained instead of being overwritten by
clients. The local UI clock is used for these checks.

## Hardware and staging setup

1. Connect a compatible digital IR occupancy sensor to a Raspberry Pi:
   common ground, compatible power as specified by the sensor, and its
   digital OUT to BCM GPIO 17 (physical pin 11). Pi GPIO inputs are 3.3 V
   only; use a suitable level shifter if the sensor output is 5 V. Confirm
   the module's power requirements and active-low/active-high behavior.
   Calibrate placement to detect a vehicle; this is a prototype, not a
   validated outdoor parking sensor.
2. On Raspberry Pi OS, install the GPIO library:
   `sudo apt install python3-gpiozero`. Python 3 is sufficient for simulation.
3. Enable email/password authentication in a staging Firebase project.
   Create a dedicated device account and use its Firebase Auth UID to add
   an admin-managed mapping at `iot_devices/<deviceUid>`:
   `{"parkingId":"p1","slotId":"s1"}`. Use your actual staging IDs.
   Do not use a human account, database secret, or service-account key on the Pi.
4. Review `database.rules.example.json` and test the device-only write
   permissions in the staging project or Rules Emulator. It is an
   illustrative, standalone development ruleset, **not** a drop-in
   replacement for existing production rules. Avoid broad parent write
   permissions that would bypass child-level restrictions. These rules
   require map-shaped slot records and do not solve booking/payment
   authorization or concurrent booking. Do not deploy them to production.
5. Configure these environment variables locally (do not commit passwords):
   FIREBASE_DATABASE_URL, FIREBASE_API_KEY, DEVICE_EMAIL, DEVICE_PASSWORD,
   PARKING_ID, SLOT_ID. Use the HTTPS root database URL and project Web API key.
   Keep the password in a protected local environment/secret store.
6. From the repository root, test locally without hardware or network:

   ```sh
   cd iot
   python3 -m unittest -v
   python3 sensor_bridge.py --simulate
   ```

   A dry run logs free/occupied transitions without changing Firebase.
   Use Ctrl+C to stop. On a physical Pi, run a GPIO-only dry run first:
   `python3 sensor_bridge.py --pin 17` (default active-low).
   Use `--active-high` if required by your sensor.
7. After confirming credentials, staging rules and hardware, explicitly
   enable publishing: `python3 sensor_bridge.py --pin 17 --publish`.
   To test the REST path without hardware, use
   `python3 sensor_bridge.py --simulate --publish` on a staging slot only.
   In Flutter, point the app at the same staging Firebase project, select
   the matching parking area and verify the live slot changes.

## Tests and known limitations

The included Python unit tests mock HTTP and cover debouncing, sensor-only
writes, token refresh, authentication retry and HTTPS enforcement. The
Flutter slot availability tests can be run with
`flutter test test/slot_availability_test.dart` after installing Flutter
dependencies. No live database write or physical hardware validation is
claimed. The existing client-side booking and Razorpay callback still need
server-side atomic reservation and payment verification. The occupancy UI
does not provide a guarantee that a selected slot remains free during payment.

Firebase references:
- https://firebase.google.com/docs/database/rest/auth
- https://firebase.google.com/docs/reference/rest/auth
- https://firebase.google.com/docs/database/rest/save-data
