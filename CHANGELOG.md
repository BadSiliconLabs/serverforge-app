# Changelog

## 0.10.0

- People (Account, admins): add family or admins, a keyfile as a QR code to scan on their phone (and their
  password, shown once), a keyfile for another device, a new password, revoke a device, remove someone.
- History (Overview): CPU, memory, disk and network over 6 hours, a day, a week or a month.
- Update an app (its page) when the weekly check has downloaded a newer image: the server does it in the
  background, the app follows it; if the new one does not come up healthy the server puts the old one back,
  and the app shows why (the new container's last lines).
- Jellyfin theme (Server > Plugins): Forge (this app's look), pinned community themes (where each comes from,
  its SHA-256, what it loads from outside), or Jellyfin's own.
- The theme comes from serverforge's design tokens (tokens.dart), shared with the dashboard and Jellyfin's
  Forge: a deeper ember in the light theme so text on it reads well; rings amber from 75%, red from 90%.
- Backups (Server): the last one, where they go, the size and snapshots, the next run; while they stay on the
  server itself, why a copy elsewhere matters and what it would cost for their size.
- Backups: *Set up a copy elsewhere*, a short wizard for Backblaze B2, S3 storage or a friend's server over
  SFTP (this server's own key to add there, their fingerprint to confirm); then the usual plan to approve.
- Overview: History as a row like the apps row.
- Overview: the GPU (when the server has one set up) and how busy it is now, with the video engine and its temperature.
- Needs serverforge 1.11 (People, History, updates, themes, backups).
- About showed version 0.5.0 since that release: it shows the real version again.

## 0.9.0

- Alerts on this phone (Account): a notification when something on the server needs you, checked every
  15 minutes in the background with a read-only token that can only read the status and the alerts, and a
  home-screen widget with the server at a glance.
- Files (Server): the NAS shares, read-only: browse them, save a file on the phone.
- Add-ons from Git (Apps > Add-ons > Add from Git): every file and the commit shown before anything is
  installed; then its settings and "Turn it on", reviewed like any change.
- Add-on settings run only that add-on when applied (not the whole server).
- Add-on lists can offer downloads (Minecraft: a world backup to the phone); per-player game mode;
  automatic backups, restarts and join messages in Minecraft's settings.
- The rest of the new look: search results, the title sheet (the film series as posters), the container
  log (errors and warnings coloured), the plugins.
- Needs serverforge's gateway after 1.9.0.

## 0.8.0

- Apps has an Add-ons section: the add-ons the server runs, as tiles next to the web apps, and all of
  them behind the last tile.
- Add-on panels have tabs: the status and buttons; lists with what can be done to each item (a menu,
  or a switch); a live console with a command line; and the add-on's settings, reviewed and applied
  like any change to the server's config.
- Minecraft, complete: who is online (make operator, kick, ban), the whitelist, operators and bans;
  game rules as switches; time and weather; the world's backups (back up, restore, delete) and a new
  world; the console; and every setting (type, version, mods or plugins, difficulty, PvP, memory...).

## 0.7.0

- Server > Terminal: SSH into the server from anywhere the app works (admins). The app is a real SSH
  client: it makes this phone's own key and adds it with your password (accepted only through the app,
  removed when the phone is revoked), checks the server's host key, and asks for a 2FA code when SSH
  wants one. A row of the keys a phone keyboard lacks: Esc, Tab, Ctrl, the arrows, ^C.
- Server > Add-ons: extra services with their own controls, e.g. a Minecraft server: its status, the
  buttons that fit it (start, stop, message the players, console commands, back up the world...) and
  its log. Each panel comes from the server, so new controls appear without updating the app.
- Needs serverforge's gateway after 1.9.0.

## 0.6.0

- A new look: warm charcoal (or warm paper in light mode), an ember accent from the anvil, and Space
  Grotesk headings. The servers list and sign-in screen carry the anvil.
- Overview: a status card that says at a glance whether all is well, gauges for CPU, memory and disk,
  and the apps with glowing status dots, broken ones first.
- My list is a poster grid with each title's status on its poster; long-press a poster for its actions.
- Apps are coloured tiles in two groups, "Watch, listen, read" and "Run the server".
- Account and Server: a profile header, grouped cards, and clearer actions.
- Overview: tap a container for its last log lines (newest at the bottom, times shortened) and a restart
  (admins; needs serverforge's gateway after 1.9.0).

## 0.5.0

- My list: tap a title for its details, what to do with it, and the rest of its film series (get the missing ones).
- Account > Change password (your other devices are signed out).
- Audiobookshelf opens signed in too.
- Navidrome (Music) opens signed in: the server's account for admins, their own for family accounts.
- Jellyseerr opens signed in, with the same Jellyfin account (needs serverforge's gateway after 1.9.0).

## 0.4.0

- Import a list (My list > the list icon): an IMDb or Letterboxd export, a Trakt export, or pasted titles,
  as wanted or just recorded; shows what was added and what was not (with the candidates).
- My list: "Upcoming", the titles on your list that are not out yet, soonest first, with their dates
  ("out 15 Dec 2027"; "out in 5 days"). "Not found yet" (was "Not out yet") for titles nothing turned up for.
- Share a title from any app (IMDb, a browser, a message: "Share > Get with serverforge"): it is looked up
  (the title from the shared text or a TMDB link, the year named first) and got, or kept as known, with one
  tap. It waits until you are signed in.
- Family accounts open Jellyfin signed in too (needs serverforge's gateway after 1.9.0).

## 0.3.0

- Plugins (Server > Plugins, admins): every service on the server that has plugins, in one place.
  Jellyfin (installed and catalog, on/off, remove, restart, each plugin's settings), Navidrome (.ndp
  plugins from an https address, shown before installing: author, permissions, SHA-256; settings and
  allowed hosts), Nextcloud apps and their settings, CrowdSec hub collections, parsers and scenarios
  (filter, categories), qBittorrent search plugins. What you install or set is kept: every serverforge
  run installs it again. Needs serverforge's `plugins` module.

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
