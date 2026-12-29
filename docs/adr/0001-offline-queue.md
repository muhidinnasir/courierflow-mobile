# ADR 0001: Offline changes are a queue laid over the server's state

- **Status:** Accepted
- **Date:** 2026-12-29

## Context

Couriers work where there is no signal. They have to record a pickup or a delivery at once, and it has to reach the server exactly once, in order. The API gives clients two different guarantees:

- Creating a shipment accepts an `Idempotency-Key`, so a repeated request is safe.
- Changing a status has no such key. Repeating it returns `409 INVALID_TRANSITION`, which looks the same as a real conflict.

## Decision

1. **Every change is stored first and sent second**, online or not. There is one code path, and it is always tested.
2. **Two tables that never mix.** `cached_shipments` holds only what the server confirmed. `pending_operations` holds what this device wants. The screen shows the second laid over the first, computed by one pure function (`pending_overlay.dart`).
3. **One sync at a time**, always sending before downloading. A download can never overwrite a change that is on its way.
4. **Lost answers are detected by version.** Each change stores the shipment version it was made against. Every accepted change adds one event and one version, so when an attempt may have reached the server, the app reads the shipment and looks for its own change among the events after that version. It sends again only if it is not there.
5. **A refused change stops only its own shipment.** The user sees the reason and decides to discard it or send it again. Nothing is dropped silently.

## Consequences

- Discarding a refused change needs no rollback code. The overlay simply no longer includes it.
- A shipment made offline gets a local ID. When the server answers, later changes move to the real ID and open screens keep working.
- The version rule depends on the API adding exactly one event per version. The live contract test checks that against the real server.
- Two people changing the same shipment offline is settled by the server's state machine: the first to arrive wins, the other is refused and explained. There is no merging.
- Changes are only sent while the app is running. There is no background job yet.
