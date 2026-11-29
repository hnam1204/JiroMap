# Jiro Map Security Setup

## Required runtime secret

Set the same high-entropy value in the Node server and Cloudflare Worker. This
secret signs per-device session credentials; it is never shipped in the app:

```powershell
$env:JIROMAP_SESSION_SECRET = '<random-high-entropy-secret>'
wrangler secret put JIROMAP_SESSION_SECRET
```

The mobile app obtains a short-lived identity session from `POST /api/session`
and stores the returned token in the platform secure storage. No access token
or server secret is passed through `--dart-define`.

Android CI intentionally uses the Flutter debug signing key for test/sideload artifacts. No keystore file or Android signing secret is required.

## Session and authorization boundary

The session proves device identity for realtime delivery. It does not replace
account authentication or server-side friend authorization. Before enabling
cross-account sharing, add an account service and enforce relationship checks
on the server; do not trust a client-supplied `targetId` as authorization.

For local socket tests only, set `JIROMAP_ALLOW_INSECURE_LOCAL=true`. Never set
that flag in a deployed environment.

## Admin dashboard

The admin dashboard's `/api/telemetry` endpoint remains protected by a separate
admin credential (`JIROMAP_ACCESS_TOKEN`). Enter it in the password field; it
is sent only in the `Authorization` header and is not stored in browser storage.
