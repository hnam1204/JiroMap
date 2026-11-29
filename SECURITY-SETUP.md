# Jiro Map Security Setup

## Required runtime secret

Set the same high-entropy value in the Node server and Cloudflare Worker:

```powershell
$env:JIROMAP_ACCESS_TOKEN = '<random-secret>'
wrangler secret put JIROMAP_ACCESS_TOKEN
```

The mobile release must receive the token at build time. Never commit it:

```powershell
flutter build apk --release --dart-define=JIROMAP_ACCESS_TOKEN=$env:JIROMAP_ACCESS_TOKEN
flutter build ios --release --dart-define=JIROMAP_ACCESS_TOKEN=$env:JIROMAP_ACCESS_TOKEN
```

GitHub Actions requires this secret:

- `JIROMAP_ACCESS_TOKEN`

Android CI intentionally uses the Flutter debug signing key for test/sideload artifacts. No keystore file or Android signing secret is required.

## Important limitation

The shared access token protects the deployment boundary but is not per-user identity. A production release still needs a real account/session service that issues short-lived user tokens and authorizes friend relationships server-side. Rotate the shared token if an APK is distributed publicly.

## Admin dashboard

Open the dashboard, enter the admin token in the password field, then click `Làm mới`. The token is sent only in the `Authorization` header and is not stored in browser storage.
