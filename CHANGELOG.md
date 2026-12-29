# Changelog

## 1.0.0 - 2026-12-29

First release, for `courierflow-api` `v1.0.0`.

- Sign in, register and sign out, with tokens in platform secure storage and single-flight refresh.
- Shipment list, registration, details with full history, and status changes by role.
- Offline queue: changes are stored first, replayed in order and never applied twice, also when a response is lost.
- Encrypted local database.
- Public tracking without an account and without personal data.
- Dispatch assistant with streamed answers, sources and live lookups.
- Shift status notification through a Kotlin platform channel on Android.
- Demo mode with an in-memory API.
