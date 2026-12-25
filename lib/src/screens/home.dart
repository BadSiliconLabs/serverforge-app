import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'account.dart';
import 'apps.dart';
import 'media.dart';
import 'overview.dart';
import 'server.dart';
import 'want_shared.dart';

/// One server, signed in. Family accounts see Media, Apps and Account; admins also Overview and Server.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final gw = app.gw!;
    final admin = gw.isAdmin;
    NavigationDestination dest(IconData off, IconData on, String label) => NavigationDestination(icon: Icon(off), selectedIcon: Icon(on), label: label);
    final tabs = <(NavigationDestination, Widget)>[
      if (admin) (dest(Icons.speed_outlined, Icons.speed, 'Overview'), OverviewTab(gw: gw)),
      (dest(Icons.movie_outlined, Icons.movie, 'Media'), MediaTab(gw: gw)),
      (dest(Icons.apps_outlined, Icons.apps, 'Apps'), AppsTab(gw: gw)),
      if (admin) (dest(Icons.tune_outlined, Icons.tune, 'Server'), ServerTab(gw: gw)),
      (dest(Icons.person_outline, Icons.person, 'Account'), AccountTab(gw: gw)),
    ];
    final i = _i.clamp(0, tabs.length - 1);
    final shared = app.shared;
    if (shared != null) {
      app.shared = null;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => mounted
            ? Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => WantSharedScreen(gw: gw, text: shared),
                ),
              )
            : null,
      );
    }
    // back goes to the first tab, then leaves the app
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _i = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(app.current!.kf.serverName),
          leading: app.servers.length > 1 ? IconButton(icon: const Icon(Icons.swap_horiz), tooltip: 'Other servers', onPressed: app.close) : null,
        ),
        body: IndexedStack(index: i, children: [for (final t in tabs) t.$2]),
        bottomNavigationBar: NavigationBar(selectedIndex: i, onDestinationSelected: (v) => setState(() => _i = v), destinations: [for (final t in tabs) t.$1]),
      ),
    );
  }
}
