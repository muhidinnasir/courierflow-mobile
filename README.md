# CourierFlow Mobile

[![CI](https://github.com/muhidinnasir/courierflow-mobile/actions/workflows/ci.yml/badge.svg)](https://github.com/muhidinnasir/courierflow-mobile/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.44-02569B?logo=flutter&logoColor=white)](https://flutter.dev)

An offline-first Flutter app for couriers, customers and dispatchers, built on the [CourierFlow API](https://github.com/muhidinnasir/courierflow-api). A courier can work a whole route without a signal, and each change reaches the server once and in order when the connection returns.

> **Scope note:** This is an independent portfolio project written from scratch. It contains no employer or client code, credentials, or proprietary data. All people and shipments in it are made up.

<p>
  <img src="docs/screenshots/deliveries-light.png" width="24%" alt="A courier's deliveries, each with a rail showing how far the parcel has come">
  <img src="docs/screenshots/offline-light.png" width="24%" alt="A pickup confirmed offline, marked as waiting to be sent">
  <img src="docs/screenshots/assistant-dark.png" width="24%" alt="The dispatch assistant answering with numbered sources, in dark mode">
  <img src="docs/screenshots/tracking-dark.png" width="24%" alt="Public tracking of a parcel, in dark mode">
</p>

<sub>Screenshots of demo mode on an Android emulator.</sub>

## Try it without a server

Install the demo APK from the [latest release](https://github.com/muhidinnasir/courierflow-mobile/releases/latest), or run it yourself:

```bash
fvm install
fvm flutter run --dart-define=USE_MOCK_DATA=true
```

Then try the part that matters most:

1. Sign in as **Courier**.
2. Under **Account**, turn on **Work offline**.
3. Open the Adama delivery and confirm the pickup. It is marked as waiting, and you can carry on with the next step.
4. Turn **Work offline** off again. The changes are sent, in order.

## How it works

```mermaid
flowchart TB
    UI["Screens<br/>Riverpod · go_router"] --> Repo["ShipmentRepository"]
    Repo -->|"1. store the change"| Queue[("pending_operations")]
    Repo -->|"2. ask for a sync"| Engine["SyncEngine<br/>one at a time"]
    Engine -->|"send in order,<br/>then download"| Dio["Dio<br/>request ID · auth"]
    Engine --> Cache[("cached_shipments")]
    Queue --> Overlay["Pending changes laid<br/>over confirmed state"]
    Cache --> Overlay
    Overlay --> UI
    Dio -->|"401"| Refresh["Single-flight<br/>token refresh"]
    Refresh --> Dio
    Dio --> API["courierflow-api v1.0.0"]
    Dio -.->|"demo mode and tests"| Mock["In-memory API"]
    UI --> Channel["Kotlin platform channel<br/>shift notification"]
```

**Changes survive bad networks.** Every change is stored before it is sent. Creating a shipment uses an `Idempotency-Key`. Status changes have no such key in the API, so the app recognises from the shipment's version whether an earlier attempt got through. If the server refuses a change, the user sees why and decides what to do. The reasoning is in [ADR 0001](docs/adr/0001-offline-queue.md).

**Token refresh is single-flight.** The API revokes a whole session when a refresh token is used twice ([its ADR 0002](https://github.com/muhidinnasir/courierflow-api/blob/main/docs/adr/0002-refresh-token-rotation-and-reuse-detection.md)). When several requests fail with 401 together, they share one refresh. A lost connection during a refresh does not sign the user out.

**Demo mode runs the real code.** Only the socket is replaced, by an in-memory API with the same rules. The tests use it too ([ADR 0002](docs/adr/0002-in-memory-backend.md)).

**Personal data is protected on the device.** The local database is encrypted with a key held by the platform key store. The [OWASP MASVS checklist](docs/owasp-masvs-checklist.md) lists what is done and what is not.

**The platform channel stays small.** Kotlin shows a shift notification with counts only, since it can be read on a locked screen. The channel class has no Android dependencies, so plain JUnit tests cover it.

### Where to look

| Path | What it holds |
| --- | --- |
| [`lib/features/shipments/sync/`](lib/features/shipments/sync) | Offline queue, sync engine and overlay |
| [`lib/features/auth/data/token_refresher.dart`](lib/features/auth/data/token_refresher.dart) | Single-flight refresh |
| [`lib/core/network/sse_parser.dart`](lib/core/network/sse_parser.dart) | Server-Sent Events, whatever the chunk size |
| [`lib/core/database/`](lib/core/database) | Drift schema and encryption |
| [`lib/mock/`](lib/mock) | The in-memory API |
| [`android/.../shift/`](android/app/src/main/kotlin/dev/muhidinnasir/courierflow_mobile/shift) | Kotlin side of the platform channel |

## Run it against the API

Start [courierflow-api](https://github.com/muhidinnasir/courierflow-api#quick-start), then:

```bash
fvm flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` is your computer as seen from the Android emulator. Use `http://127.0.0.1:8000` on the iOS simulator. Release builds only accept `https`.

You can register customers and couriers in the app. For one account of each role, including a dispatcher, run [`tool/seed_live_api.py`](tool/seed_live_api.py) in the API's environment. The accounts from the API's own seed script cannot sign in, because `v1.0.0` rejects their `.local` addresses.

## Testing

```bash
./tool/check.sh                                # format, analyze and test
cd android && ./gradlew :app:testDebugUnitTest # Kotlin
```

- **Unit tests** cover the refresh, the queue, the stream parser and the encryption.
- **App tests** drive the whole app through its screens, and check tap targets, labels and contrast in both themes, and that nothing overflows at twice the text size.
- **Live tests** run the same client code against a real API, and lose responses on purpose:

  ```bash
  LIVE_TEST_PASSWORD=... fvm flutter test --run-skipped --tags live test/live
  ```

[CI](.github/workflows/ci.yml) runs all of these, the last against `courierflow-api` `v1.0.0`.

## Known limits

- Changes are only sent while the app is running. There is no background sync.
- The newest 500 shipments are kept on the device.
- Assigning a courier is not in the app. It belongs to the dispatcher's web console.
- The shift notification exists on Android only.
- Android is the tested platform. On iOS the app has only been built and started on a simulator.
- Demo mode starts over at every launch. A real build keeps its data, encrypted.
- The app is not published in a store. The demo APK is signed with a debug key.

## License

[MIT](LICENSE). The bundled fonts, Bricolage Grotesque and Geist, are under the [SIL Open Font License](assets/fonts).

## Author

**Muhidin Nasir**, Senior Mobile Application Engineer.
[Portfolio](https://muhidin-portfolio.vercel.app) · [GitHub](https://github.com/muhidinnasir) · [LinkedIn](https://www.linkedin.com/in/muhidin-nasir-796a72226)
