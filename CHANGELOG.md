# Changelog

## 0.2.0

- Jellyfin opens signed in (admin accounts; needs serverforge's gateway from 2026-12-25 or later).
- The change review is honest: only files that would really change count, the commands serverforge
  re-runs every time are folded away, and SSH/firewall/RAID warnings show only when the plan touches them.
  Settings that are not in the config yet can be added.
- Overview: labelled tiles, problems first, manual steps on one line, all apps folded; refreshes every 30 s.
- Media: empty states, coloured statuses, shorter confirmations.
- Web apps behind Authelia open signed in; their pages are accepted only with the certificate the pinned
  connection sees; http:// redirects on the server's own hosts go to https://.
- Back goes to the first tab before leaving; a session that ends tells you so; the anvil icon.
- Releases are signed with the project's key (see README). 0.1.0 was signed with a debug key: uninstall it
  before installing 0.2.0.

## 0.1.0

- First version: servers from their keyfile (QR code or file), sign-in with username + password + this
  device's key, overview, media, apps, server settings with plan and approval, account.
