# serverforge app

The Android app for [serverforge](https://github.com/BadSiliconLabs/serverforge) servers. One sign-in
opens everything on the server: its state, the media catalog, the web apps (already signed in), and
server changes you approve after seeing exactly what they do.

## Signing in: three things, never fewer

1. your **username**
2. your **password**
3. a **keyfile** the server made for this phone (one per device)

The keyfile holds an Ed25519 key. To sign in, the app asks the server for a one-time challenge,
signs it with the keyfile and sends it with the password. A password alone, or a copied keyfile
alone, gets nowhere; a lost phone is cut off on the server with `sf-gateway device revoke`.
After sign-in the app keeps a refresh token for 30 days, which also only works with a fresh
signature from this phone's key. Keys and tokens live in Android's keystore-backed storage and are
excluded from backups. An optional fingerprint/screen lock guards the app itself.

At home the server uses its own certificate authority (Caddy's). The keyfile carries that authority's
fingerprint, so the app trusts exactly that authority and nothing else, also inside the web views.

## On the server

Add the `gateway` module (serverforge 1.10+):

```bash
# config.env
MODULES="...,dns,sso,gateway"
GATEWAY_USERS="admin:admin maria:family"     # family accounts: media and the family apps
GATEWAY_DEVICES="admin:phone maria:tablet"   # a keyfile for each
```

Run serverforge, then show the keyfile as a QR code and scan it in the app (Add server):

```bash
sudo qrencode -t ANSIUTF8 < /etc/serverforge/gateway/keys/admin-phone.sfkey
sudo cat /etc/serverforge/gateway/passwords.env    # the first password; change it: sudo sf-gateway user passwd admin
sudo rm /etc/serverforge/gateway/keys/admin-phone.sfkey   # once it is on the phone
```

More devices later: `sudo sf-gateway device add maria phone`. The API is described in
[`schema/gateway.openapi.json`](https://github.com/BadSiliconLabs/serverforge/blob/main/schema/gateway.openapi.json).

## What is in it

- **Overview** (admins): health, CPU, memory, disk, containers, pending manual steps
- **Media**: search and get titles, "know" titles without downloading, your list, whole franchises
- **Apps**: the server's web apps; behind Authelia they open signed in
- **Server** (admins): every setting; changes become a plan (a dry run on the server), shown in full,
  and run only when you press Apply on that plan
- **Account**: your devices, the activity log (admins), sign out
- Several servers, each with its own keyfile

## Building

```bash
flutter test                  # unit tests (signatures match the server's, pinning, keyfile parsing)
flutter build apk --release
```

`test/live_test.dart` runs against a real server: `SF_LIVE_KEYFILE=... SF_LIVE_PASSWORD_FILE=... flutter test test/live_test.dart`.

## License

GNU AGPL v3 or later, with an attribution term: see [LICENSE](LICENSE) and [NOTICE](NOTICE).
