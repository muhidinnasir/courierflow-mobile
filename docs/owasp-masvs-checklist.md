# OWASP MASVS checklist

A self-review against [MASVS v2](https://mas.owasp.org/MASVS/), done on 2026-12-29 for `v1.0.0`. It is not a certification and no third party has tested the app.

**PASS** is implemented, and named in code or covered by a test. **PARTIAL** and **TODO** are open. **N/A** does not apply.

| Control | Status | Evidence, or what is missing |
| --- | --- | --- |
| **STORAGE-1** Sensitive data is stored securely | PASS | Tokens are in Android Keystore-backed storage or the iOS Keychain (`secure_store.dart`). Shipments, which carry recipient names and phone numbers, are in an encrypted SQLite file. A test reads the raw file and finds no plain text. |
| **STORAGE-2** Sensitive data does not leak | PARTIAL | Nothing is logged, tokens are left out of `toString`, and Android backup and device transfer are off. TODO: the app switcher still shows a preview of the open screen. |
| **CRYPTO-1** Current, strong cryptography | PASS | Database encryption comes from SQLite3 Multiple Ciphers with its default cipher, ChaCha20-Poly1305. The app contains no cryptography of its own. |
| **CRYPTO-2** Key management | PARTIAL | A random 256-bit key is made on first use and kept in the platform key store. TODO: it is never rotated. |
| **AUTH-1** Secure authentication and authorization | PASS | Short-lived access tokens, with refresh tokens rotated on every use. Refreshes are single-flight, so the server's reuse detection is not set off by accident (`token_refresher.dart`). Roles are enforced by the server; the app only hides what would be refused. |
| **AUTH-2** Local authentication | N/A | There is no biometric or PIN lock. |
| **AUTH-3** Extra authentication for sensitive operations | TODO | Neither the app nor the API asks for a second factor. |
| **NETWORK-1** Secure traffic | PASS | A release build refuses to start with an API address that is not `https` (`app_config.dart`). |
| **NETWORK-2** Identity pinning | TODO | Certificates are checked against the system's trust store, without pinning. |
| **PLATFORM-1** Secure use of IPC | PASS | Only the launcher activity is exported. The platform channel validates its arguments, and the notification uses an immutable `PendingIntent`. |
| **PLATFORM-2** Secure use of WebViews | N/A | There are none. |
| **PLATFORM-3** Secure user interface | PARTIAL | Passwords are hidden, and the shift notification shows only counts because it can be read on a locked screen. TODO: screenshots of recipient details are allowed. |
| **CODE-1** Up-to-date platform version | PARTIAL | Targets the SDK level that ships with Flutter 3.44, but still runs on Android 7 (API 24). |
| **CODE-2** Enforced updates | TODO | There is no minimum-version check. |
| **CODE-3** No known vulnerable components | PARTIAL | Versions are pinned by the lockfile. TODO: there is no automated vulnerability scan. |
| **CODE-4** Untrusted input is validated | PASS | Forms use the API's limits, tracking numbers are checked before they become part of a URL, and database access is parameterized by Drift. |
| **RESILIENCE-1** Platform integrity | TODO | No root or jailbreak detection. |
| **RESILIENCE-2** Anti-tampering | TODO | No integrity check. |
| **RESILIENCE-3** Anti-static analysis | TODO | Builds are not obfuscated. The source is public. |
| **RESILIENCE-4** Anti-dynamic analysis | TODO | No debugger or hooking detection. |
| **PRIVACY-1** Minimal access to data | PASS | Two permissions: internet, and notifications, which is asked for only when a courier starts a shift. No location, contacts or advertising ID. |
| **PRIVACY-2** No identification of the user | PASS | No analytics and no third-party tracking code. |
| **PRIVACY-3** Transparency | TODO | There is no privacy policy, because the app is not published. |
| **PRIVACY-4** Control over data | PARTIAL | Signing out deletes the user's shipments and queue from the device. TODO: the API has no way to delete an account. |
