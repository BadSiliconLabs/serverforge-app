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

Add the `gateway` module (serverforge 1.10+; People, History, updates and themes need 1.11):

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

- **Overview** (admins): a status card, ring gauges for CPU, memory and disk, the apps (containers) with their
  logs, a restart, and **Update** when the weekly check has downloaded a newer image: the server recreates the
  app on it and puts the old one back by itself if the new one does not come up healthy (serverforge 1.11+)
- **History** (admins): CPU, memory, disk and network over 6 hours, a day, a week or a month
- **Media**: search and get titles, "know" titles without downloading, your list, whole franchises
- **Apps**: the server's web apps (behind Authelia they open signed in), and the **add-ons'** panels
  (Minecraft, Home Assistant ...)
- **Server** (admins): every setting; changes become a plan (a dry run on the server), shown in full, and run
  only when you press Apply on that plan. **Plugins** for Jellyfin, Navidrome, Nextcloud, CrowdSec and
  qBittorrent, and the **Jellyfin theme** (Forge, this app's look; pinned community themes, with where they come
  from and what they load from outside; or Jellyfin's own). An **SSH terminal**. The **files** of the NAS.
- **Account**: **People** (admins: add family or admins, a keyfile shown as a QR code to scan on their phone, a new
  password, revoke a device, remove someone), your devices, alerts (notifications and a home-screen widget), the
  activity log (admins), sign out
- Several servers, each with its own keyfile

## The look

The app, the server's dashboard and Jellyfin's Forge theme share one design: `lib/src/tokens.dart` is
generated from serverforge's [`design/tokens.json`](https://github.com/BadSiliconLabs/serverforge/blob/main/design/tokens.json)
(`tools/tokens.py --dart lib/src/tokens.dart` in serverforge); `lib/src/theme.dart` builds the Material theme
from it. Do not edit `tokens.dart` by hand.

## Installing

Download the APK for your phone from [Releases](https://github.com/BadSiliconLabs/serverforge-app/releases)
(`arm64-v8a` for almost every phone made since 2017). Releases are signed with the project's key; its
certificate's SHA-256 is

    2a:68:e6:5c:03:64:32:2d:d6:8d:c6:56:de:49:44:d5:f0:5e:63:52:a3:75:83:12:b5:51:64:c7:10:97:1f:9e

(`apksigner verify --print-certs serverforge-*.apk` shows it). Updates install over the old version only when
they carry this signature.

## Building

```bash
flutter test                  # unit tests (signatures match the server's, pinning, keyfile parsing)
flutter build apk --release --split-per-abi
```

Without `android/key.properties` (never committed: `storeFile`, `passwordFile`, `keyAlias`) the build is
signed with a debug key. `--dart-define=SF_WEBVIEW_DEBUG=true` lets Chrome on a computer inspect the web views.

`test/live_test.dart` runs against a real server: `SF_LIVE_KEYFILE=... SF_LIVE_PASSWORD_FILE=... flutter test test/live_test.dart`.

## License

GNU AGPL v3 or later, with an attribution term: see [LICENSE](LICENSE) and [NOTICE](NOTICE).
