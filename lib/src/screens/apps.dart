import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../api.dart';
import '../ui.dart';

const _names = {
  'jellyfin': 'Jellyfin', 'jellyseerr': 'Requests', 'navidrome': 'Music', 'audiobookshelf': 'Audiobooks', 'photos': 'Photos',
  'sonarr': 'Sonarr', 'radarr': 'Radarr', 'lidarr': 'Lidarr', 'prowlarr': 'Prowlarr', 'bazarr': 'Subtitles', 'qbittorrent': 'Downloads',
  'sabnzbd': 'Usenet', 'portainer': 'Containers', 'vaultwarden': 'Passwords', 'syncthing': 'Sync', 'paperless': 'Documents',
  'forgejo': 'Git', 'dns': 'Ad blocking',
};
const _icons = {
  'jellyfin': Icons.live_tv, 'jellyseerr': Icons.playlist_add, 'navidrome': Icons.library_music, 'audiobookshelf': Icons.headphones,
  'photos': Icons.photo_library, 'qbittorrent': Icons.download, 'vaultwarden': Icons.password, 'syncthing': Icons.sync,
  'paperless': Icons.description, 'forgejo': Icons.code, 'dns': Icons.shield_outlined, 'portainer': Icons.view_in_ar,
};

String appName(String n) => _names[n.toLowerCase()] ?? (n.isEmpty ? n : n[0].toUpperCase() + n.substring(1));

class AppsTab extends StatelessWidget {
  final Gateway gw;
  const AppsTab({super.key, required this.gw});

  @override
  Widget build(BuildContext context) => Loader<List>(
        load: () async => await gw.get('/api/v1/services') as List,
        builder: (context, list, reload) {
          if (list.isEmpty) {
            return ListView(children: const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Text('No web apps to open from here. They appear when the server has local names (the dns module with LOCAL_HTTPS).', textAlign: TextAlign.center),
              ),
            ]);
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 160, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.1),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final s = list[i] as Map;
              final name = '${s['name']}';
              return Card.outlined(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WebAppScreen(gw: gw, service: s))),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(_icons[name.toLowerCase()] ?? Icons.web, size: 36, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 8),
                      Text(appName(name), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall),
                      if (s['auth'] == 'authelia') Text('signed in for you', style: Theme.of(context).textTheme.bodySmall),
                    ]),
                  ),
                ),
              );
            },
          );
        },
      );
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

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final url = Uri.parse('${widget.service['url']}');
    try {
      if (widget.service['auth'] == 'authelia') {
        try {
          final r = await widget.gw.post('/api/v1/sessions/authelia') as Map;
          final ck = r['cookie'] as Map;
          await WebViewCookieManager().setCookie(WebViewCookie(name: '${ck['name']}', value: '${ck['value']}', domain: '${ck['domain']}'));
        } on ApiError catch (e) {
          if (e.code != 404) rethrow; // no single sign-on account: the app's own login shows
        }
      }
      final c = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(NavigationDelegate(
          onProgress: (p) => mounted ? setState(() => _progress = p) : null,
          onSslAuthError: _sslError,
        ));
      await c.loadRequest(url);
      if (mounted) setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _sslError(SslAuthError err) async {
    final data = err.certificate?.data;
    final cur = await _c?.currentUrl();
    final host = Uri.tryParse(cur ?? '')?.host ?? Uri.parse('${widget.service['url']}').host;
    if (widget.gw.kf.caSha256 != null && data != null) {
      final want = _leaf.containsKey(host) ? _leaf[host] : (_leaf[host] = await widget.gw.leafCertificate(host));
      if (want != null && listEquals(want, data)) {
        await err.proceed();
        return;
      }
    }
    await err.cancel();
    if (mounted) setState(() => _error = 'The certificate of $host is not the one this server uses. Not opened.');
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
          bottom: _progress > 0 && _progress < 100 ? PreferredSize(preferredSize: const Size.fromHeight(2), child: LinearProgressIndicator(value: _progress / 100)) : null,
        ),
        body: _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
            : c == null
                ? const Center(child: CircularProgressIndicator())
                : WebViewWidget(controller: c),
      ),
    );
  }
}
