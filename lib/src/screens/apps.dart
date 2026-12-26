import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController;
// Android's own CookieManager: the plugin's cookie API percent-encodes values and cannot set a Domain,
// and Authelia's session values contain characters such as \$ and #. (Pinned version in pubspec.yaml.)
// ignore: implementation_imports
import 'package:webview_flutter_android/src/android_webkit.g.dart' as android;

import '../api.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'addons.dart';

const _names = {
  'jellyfin': 'Jellyfin',
  'jellyseerr': 'Requests',
  'navidrome': 'Music',
  'audiobookshelf': 'Audiobooks',
  'photos': 'Photos',
  'sonarr': 'Sonarr',
  'radarr': 'Radarr',
  'lidarr': 'Lidarr',
  'prowlarr': 'Prowlarr',
  'bazarr': 'Subtitles',
  'qbittorrent': 'Downloads',
  'sabnzbd': 'Usenet',
  'portainer': 'Containers',
  'vaultwarden': 'Passwords',
  'syncthing': 'Sync',
  'paperless': 'Documents',
  'forgejo': 'Git',
  'uptime': 'Uptime',
  'dns': 'Ad blocking',
};
const _icons = {
  'jellyfin': Icons.live_tv_rounded,
  'jellyseerr': Icons.playlist_add_rounded,
  'navidrome': Icons.library_music_rounded,
  'audiobookshelf': Icons.headphones_rounded,
  'photos': Icons.photo_library_rounded,
  'sonarr': Icons.tv_rounded,
  'radarr': Icons.movie_rounded,
  'lidarr': Icons.album_rounded,
  'prowlarr': Icons.travel_explore_rounded,
  'bazarr': Icons.subtitles_rounded,
  'qbittorrent': Icons.download_rounded,
  'sabnzbd': Icons.cloud_download_rounded,
  'vaultwarden': Icons.password_rounded,
  'syncthing': Icons.sync_rounded,
  'paperless': Icons.description_rounded,
  'forgejo': Icons.code_rounded,
  'uptime': Icons.monitor_heart_rounded,
  'dns': Icons.shield_rounded,
  'portainer': Icons.view_in_ar_rounded,
};

String appName(String n) => _names[n.toLowerCase()] ?? (n.isEmpty ? n : n[0].toUpperCase() + n.substring(1));

class AppsTab extends StatelessWidget {
  final Gateway gw;
  const AppsTab({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Loader<List>(
    load: () async {
      // the web apps, and (for admins) the add-ons this server runs
      final r = await Future.wait([gw.get('/api/v1/services'), if (gw.isAdmin) gw.get('/api/v1/addons').catchError((_) => <dynamic>[])]);
      return [r[0], r.length > 1 ? r[1] : <dynamic>[]];
    },
    builder: (context, both, reload) {
      final list = both[0] as List;
      final addons = (both[1] as List).cast<Map>();
      final running = addons.where((a) => a['installed'] == true).toList();
      if (list.isEmpty && addons.isEmpty) {
        return ListView(
          children: const [
            Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'No web apps to open from here. They appear when the server has local names (the dns module with LOCAL_HTTPS).',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        );
      }
      final all = list.cast<Map>();
      final family = all.where((s) => s['family'] == true).toList();
      final tools = all.where((s) => s['family'] != true).toList();
      Widget grid(List<Map> items) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 128,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.02,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => _AppTile(gw: gw, service: items[i]),
      );
      Widget addonGrid() => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 128,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.02,
        ),
        itemCount: running.length + 1,
        itemBuilder: (context, i) => i < running.length
            ? AddonTile(gw: gw, addon: running[i], onBack: reload)
            : _MoreAddons(gw: gw, available: addons.length - running.length, onBack: reload),
      );
      Widget header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (family.isNotEmpty) ...[header('Watch, listen, read'), grid(family)],
          if (addons.isNotEmpty) ...[header('Add-ons'), addonGrid()],
          if (tools.isNotEmpty) ...[header('Run the server'), grid(tools)],
        ],
      );
    },
  );
}

/// The last add-on tile: every add-on, including the ones the server could run.
class _MoreAddons extends StatelessWidget {
  final Gateway gw;
  final int available;
  final VoidCallback onBack;
  const _MoreAddons({required this.gw, required this.available, required this.onBack});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AddonsScreen(gw: gw)));
          onBack();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: cs.outlineVariant, width: 1.5),
                ),
                child: Icon(Icons.add_rounded, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Text(available > 0 ? '$available more' : 'All add-ons', maxLines: 1, style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  final Gateway gw;
  final Map service;
  const _AppTile({required this.gw, required this.service});
  @override
  Widget build(BuildContext context) {
    final name = '${service['name']}';
    final cs = Theme.of(context).colorScheme;
    final auto = service['auth'] == 'authelia' || const {'jellyfin', 'jellyseerr', 'navidrome', 'audiobookshelf'}.contains(name.toLowerCase());
    return Material(
      color: cs.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WebAppScreen(gw: gw, service: service),
          ),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Bubble(_icons[name.toLowerCase()] ?? Icons.public, Forge.app(name), size: 52),
                  const SizedBox(height: 10),
                  Text(appName(name), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                ],
              ),
            ),
            if (auto) Positioned(top: 10, right: 10, child: Icon(Icons.key_rounded, size: 14, color: cs.onSurfaceVariant.withValues(alpha: 0.7))),
          ],
        ),
      ),
    );
  }
}

/// A web app inside the app. Behind Authelia it opens signed in (the gateway hands over the session).
/// With the server's own certificate authority, a page is accepted only when its certificate is the one
/// the pinned connection sees for that host.
class WebAppScreen extends StatefulWidget {
  final Gateway gw;
  final Map service;
  const WebAppScreen({super.key, required this.gw, required this.service});
  @override
  State<WebAppScreen> createState() => _WebAppScreenState();
}

class _WebAppScreenState extends State<WebAppScreen> {
  WebViewController? _c;
  String? _error;
  int _progress = 0;
  final Map<String, List<int>?> _leaf = {};
  final Set<String> _hosts = {}; // the hosts this view may show: the app's, and Authelia's
  String? _signIn; // script that signs the web client in, run once on its first page
  String _plainPage = '/System/Info/Public'; // a page of the same host that does not start the web client
  bool _ready = true; // false while the sign-in detour runs (a spinner covers it)

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final url = Uri.parse('${widget.service['url']}');
    _hosts.add(url.host);
    try {
      if (widget.service['auth'] == 'authelia') {
        try {
          final r = await widget.gw.post('/api/v1/sessions/authelia') as Map;
          final ck = r['cookie'] as Map;
          final domain = '${ck['domain']}';
          _hosts.add('auth.$domain');
          // for the whole domain, as Authelia sets it (replaces an earlier anonymous session)
          await android.CookieManager.instance.setCookie(
            'https://auth.$domain',
            '${ck['name']}=${ck['value']}; Domain=$domain; Path=/; Secure; HttpOnly; SameSite=Lax',
          );
        } on ApiError catch (e) {
          if (e.code != 404) rethrow; // no single sign-on account: the app's own login shows
        }
      }
      final app = '${widget.service['name']}'.toLowerCase();
      if (app == 'jellyfin') _signIn = await _jellyfinSignIn();
      if (app == 'navidrome') {
        _signIn = await _navidromeSignIn();
        _plainPage = '/rest/ping.view';
      }
      if (app == 'jellyseerr') await _cookieSignIn('seerr', url);
      if (app == 'audiobookshelf') await _cookieSignIn('audiobookshelf', url);
      final c = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (p) => mounted ? setState(() => _progress = p) : null,
            onSslAuthError: _sslError,
            onNavigationRequest: _navigation,
            onPageFinished: _pageFinished,
          ),
        );
      _c = c;
      // the web client must not be running while its sign-in is written (it would write its own state
      // back): go to a plain JSON page of the same host first, sign in there, then open the app
      final first = _signIn == null ? url : url.replace(path: _plainPage, query: null, fragment: null);
      _ready = _signIn == null;
      // flutter build ... --dart-define=SF_WEBVIEW_DEBUG=true: inspect the web views from Chrome on a computer
      if (const bool.fromEnvironment('SF_WEBVIEW_DEBUG')) await AndroidWebViewController.enableDebugging(true);
      await c.loadRequest(first);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  /// Jellyfin's web client keeps its sign-in in localStorage, per server: the gateway's token goes there.
  /// Null when there is none to have (a family account, or no Jellyfin account on the server).
  Future<String?> _jellyfinSignIn() async {
    try {
      final r = await widget.gw.post('/api/v1/sessions/jellyfin') as Map;
      final server = {
        'Id': r['server_id'],
        'Name': r['server_name'],
        'UserId': r['user_id'],
        'AccessToken': r['token'],
        'LastConnectionMode': 2,
        'manualAddressOnly': true,
      };
      return '(function(){var s=${jsonEncode(server)};s.ManualAddress=location.origin;s.DateLastAccessed=Date.now();'
          'localStorage.setItem("jellyfin_credentials",JSON.stringify({Servers:[s]}));})();';
    } on ApiError {
      return null; // its own login page shows
    }
  }

  /// Navidrome's web client keeps its sign-in in localStorage (as its own login page would write it).
  Future<String?> _navidromeSignIn() async {
    try {
      final r = await widget.gw.post('/api/v1/sessions/navidrome') as Map;
      final a = r['auth'] as Map;
      final items = {
        'token': a['token'],
        'userId': a['id'],
        'name': a['name'] ?? a['username'],
        'username': a['username'],
        'role': a['isAdmin'] == true ? 'admin' : 'regular',
        'subsonic-salt': a['subsonicSalt'],
        'subsonic-token': a['subsonicToken'],
        'is-authenticated': 'true',
        if (a['avatar'] != null) 'avatar': a['avatar'],
      };
      return '(function(){var s=${jsonEncode(items)};for(var k in s){localStorage.setItem(k,String(s[k]));}})();';
    } on ApiError {
      return null; // its own login page shows
    }
  }

  /// Apps that keep their sign-in in cookies (Jellyseerr, Audiobookshelf): the gateway signs in for this
  /// user and hands over the cookies, set for the app's address before the page loads.
  Future<void> _cookieSignIn(String session, Uri url) async {
    try {
      final r = await widget.gw.post('/api/v1/sessions/$session') as Map;
      final cookies = [if (r['cookie'] is Map) r['cookie'] as Map, ...((r['cookies'] as List?) ?? const []).cast<Map>()];
      for (final ck in cookies) {
        await android.CookieManager.instance.setCookie('https://${url.host}', '${ck['name']}=${ck['value']}; Path=/; Secure; HttpOnly; SameSite=Lax');
      }
    } on ApiError {
      // its own sign-in page shows
    }
  }

  Future<void> _pageFinished(String page) async {
    final js = _signIn, c = _c;
    if (js == null || c == null || Uri.tryParse(page)?.host != Uri.parse('${widget.service['url']}').host) return;
    _signIn = null;
    await c.runJavaScript(js);
    await c.loadRequest(Uri.parse('${widget.service['url']}'));
    if (mounted) setState(() => _ready = true);
  }

  /// Apps behind the proxy sometimes redirect to http:// (their own idea of the address): the server's
  /// hosts are HTTPS only, so those go to https:// instead of failing (Android refuses cleartext).
  NavigationDecision _navigation(NavigationRequest req) {
    final u = Uri.tryParse(req.url);
    if (u != null && u.scheme == 'http' && req.isMainFrame) {
      final base = Uri.parse('${widget.service['url']}').host.split('.').skip(1).join('.');
      if (u.host == base || u.host.endsWith('.$base')) {
        _c?.loadRequest(u.replace(scheme: 'https', port: 443));
        return NavigationDecision.prevent;
      }
    }
    return NavigationDecision.navigate;
  }

  Future<void> _sslError(SslAuthError err) async {
    final data = err.certificate?.data;
    final cur = Uri.tryParse(await _c?.currentUrl() ?? '')?.host;
    final hosts = {..._hosts, if (cur != null && cur.isNotEmpty) cur};
    String why;
    if (widget.gw.kf.caSha256 == null) {
      why = 'its certificate is not valid';
    } else if (data == null) {
      why = 'the web view did not show its certificate';
    } else {
      // accepted only if it is exactly the certificate one of these hosts shows over the pinned connection
      for (final h in hosts) {
        final want = _leaf.containsKey(h) ? _leaf[h] : (_leaf[h] = await widget.gw.leafCertificate(h));
        if (want != null && listEquals(want, data)) {
          await err.proceed();
          return;
        }
      }
      why = 'its certificate is not one this server uses';
    }
    await err.cancel();
    if (mounted) setState(() => _error = '${cur ?? hosts.first} was not opened: $why.');
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (c != null && await c.canGoBack()) {
          await c.goBack();
        } else if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(appName('${widget.service['name']}')),
          actions: [if (c != null) IconButton(icon: const Icon(Icons.refresh), onPressed: c.reload)],
          bottom: _progress > 0 && _progress < 100
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(2),
                  child: LinearProgressIndicator(value: _progress / 100),
                )
              : null,
        ),
        body: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error!, textAlign: TextAlign.center),
                ),
              )
            : c == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                children: [
                  WebViewWidget(controller: c),
                  if (!_ready)
                    ColoredBox(
                      color: Theme.of(context).colorScheme.surface,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
      ),
    );
  }
}
