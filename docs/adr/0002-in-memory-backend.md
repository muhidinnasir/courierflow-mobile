# ADR 0002: Demo mode and tests share one in-memory API

- **Status:** Accepted
- **Date:** 2026-12-29

## Context

Anyone should be able to run the app without a server. The tests need an API as well. Mocking each repository would serve both, but would leave the riskiest code untested: interceptors, error mapping, retries and streaming.

## Decision

`MockBackend` implements the API's rules in Dart: token rotation with reuse detection, roles, the state machine, idempotent creation and the assistant's event stream. `MockHttpAdapter` connects it to Dio in place of a socket. Everything above the socket is the code that ships.

The adapter can also misbehave on purpose. It can go offline, answer with a server error, or let a request through and lose the response.

## Consequences

- Demo mode shows the real offline queue, not an imitation of it.
- A mock can drift from the API it copies. A separate CI job therefore runs the same client code against the real `courierflow-api` at `v1.0.0`.
- The mock ships inside the app, because demo mode is a build flag. It holds only made-up data.
