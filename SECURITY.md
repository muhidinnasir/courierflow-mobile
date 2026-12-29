# Security

This is a portfolio project and is not run as a service. If you find a vulnerability in the code, please report it through [GitHub's private reporting](https://github.com/muhidinnasir/courierflow-mobile/security/advisories/new) and not in a public issue.

What is and is not in place is listed in the [OWASP MASVS checklist](docs/owasp-masvs-checklist.md).

Known limit: if the server rotates a refresh token and its response is lost, the app can only present the old token. The server treats that as reuse and ends the session. The user has to sign in again; queued changes are kept.
