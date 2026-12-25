import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'account.dart';
import 'apps.dart';
import 'media.dart';
import 'overview.dart';
import 'server.dart';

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
    final tabs = <(NavigationDestination, Widget)>[
      if (admin) (const NavigationDestination(icon: Icon(Icons.speed_outlined), selectedIcon: Icon(Icons.speed), label: 'Overview'), OverviewTab(gw: gw)),
      (const NavigationDestination(icon: Icon(Icons.movie_outlined), selectedIcon: Icon(Icons.movie), label: 'Media'), MediaTab(gw: gw)),
      (const NavigationDestination(icon: Icon(Icons.apps_outlined), selectedIcon: Icon(Icons.apps), label: 'Apps'), AppsTab(gw: gw)),
      if (admin) (const NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune), label: 'Server'), ServerTab(gw: gw)),
      (const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'), AccountTab(gw: gw)),
    ];
    final i = _i.clamp(0, tabs.length - 1);
    return Scaffold(
      appBar: AppBar(
        title: Text(app.current!.kf.serverName),
        leading: app.servers.length > 1 ? IconButton(icon: const Icon(Icons.swap_horiz), tooltip: 'Other servers', onPressed: app.close) : null,
      ),
      body: IndexedStack(index: i, children: [for (final t in tabs) t.$2]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [for (final t in tabs) t.$1],
      ),
    );
  }
}
