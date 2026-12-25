import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:home_widget/home_widget.dart';
import 'package:workmanager/workmanager.dart';

import 'keyfile.dart';

/// The phone's background check: every ~15 minutes, with each watched server's read-only watch token
/// (status and alerts, nothing else), a notification for each new problem, and the home-screen widget.
/// The full sign-in never runs in the background, so it cannot disturb the app's own session.
class Watch {
  static const _s = FlutterSecureStorage();
  static const _key = 'watch.v1';
  static const task = 'serverforge-watch';

  static Future<List<Map>> load() async {
    try {
      return ((jsonDecode(await _s.read(key: _key) ?? '[]')) as List).cast<Map>();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(List<Map> all) => _s.write(key: _key, value: jsonEncode(all));

  static Future<bool> watching(String serverId) async => (await load()).any((w) => w['server_id'] == serverId);

  /// Starts watching a server with a watch token the gateway gave this device.
  static Future<void> add(Keyfile kf, String? caPem, String token) async {
    final all = (await load()).where((w) => w['server_id'] != kf.serverId).toList()
      ..add({'server_id': kf.serverId, 'name': kf.serverName, 'url': kf.serverUrl, 'ca_sha256': kf.caSha256, 'ca_pem': caPem, 'token': token});
    await _save(all);
    await _notifications().resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      task,
      task,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
    unawaited(checkAll());
  }

  static Future<void> remove(String serverId) async {
    final all = (await load()).where((w) => w['server_id'] != serverId).toList();
    await _save(all);
    await _s.delete(key: 'watch.seen.$serverId');
    if (all.isEmpty) {
      await Workmanager().cancelByUniqueName(task);
      await HomeWidget.saveWidgetData<String>('w_name', 'serverforge');
      await HomeWidget.saveWidgetData<String>('w_state', 'Alerts are off');
      await HomeWidget.saveWidgetData<String>('w_detail', 'Turn them on in Account');
      await HomeWidget.saveWidgetData<String>('w_when', '');
      await HomeWidget.saveWidgetData<bool>('w_ok', true);
      await HomeWidget.updateWidget(androidName: 'ServerWidget');
    }
  }

  static FlutterLocalNotificationsPlugin _notifications() => FlutterLocalNotificationsPlugin();

  /// One round: every watched server's status and alerts.
  static Future<void> checkAll() async {
    final all = await load();
    final n = _notifications();
    await n.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_anvil')));
    var first = true;
    for (final w in all) {
      try {
        final st = await _get(w, '/api/v1/status') as Map;
        final al = await _get(w, '/api/v1/alerts') as Map;
        final problems = [...((al['problems'] as List?) ?? []).map((e) => '$e')];
        final down = ((st['containers'] as List?) ?? [])
            .cast<Map>()
            .where((c) => c['healthy'] == false || !'${c['status']}'.startsWith('Up'))
            .map((c) => '${c['name']} is ${'${c['status']}'.startsWith('Up') ? 'unhealthy' : 'stopped'}')
            .toList();
        final now = {...problems, ...down};
        final seenKey = 'watch.seen.${w['server_id']}';
        final seen = ((jsonDecode(await _s.read(key: seenKey) ?? '[]')) as List).map((e) => '$e').toSet();
        final fresh = now.difference(seen).toList();
        if (fresh.isNotEmpty) {
          await n.show(
            id: '${w['server_id']}'.hashCode & 0x7fffffff,
            title: '${w['name']}: ${fresh.length == 1 ? 'something needs you' : '${fresh.length} things need you'}',
            body: fresh.take(3).join('\n'),
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                'alerts',
                'Server alerts',
                channelDescription: 'Problems on your servers (a failed backup, a service down, a disk filling up)',
                importance: Importance.high,
                priority: Priority.high,
                icon: '@drawable/ic_stat_anvil',
                color: Color(0xFFFF7A1A),
                styleInformation: BigTextStyleInformation(''),
              ),
            ),
          );
        }
        await _s.write(key: seenKey, value: jsonEncode(now.toList())); // a problem that goes and comes back is told again
        if (first) {
          first = false;
          final live = (st['live'] as Map?) ?? const {};
          String pct(num? used, num? total) => total == null || total == 0 ? '?' : '${(used ?? 0) * 100 ~/ total}%';
          final cpu = ((live['load'] as List?)?.cast<num>().first ?? 0) * 100 ~/ ((live['ncpu'] as num?) ?? 1);
          final mem = pct((live['mem_total'] as num? ?? 0) - (live['mem_available'] as num? ?? 0), live['mem_total'] as num?);
          final disk = pct((live['disk_total'] as num? ?? 0) - (live['disk_free'] as num? ?? 0), live['disk_total'] as num?);
          final t = DateTime.now();
          await HomeWidget.saveWidgetData<String>('w_name', '${w['name']}');
          await HomeWidget.saveWidgetData<String>('w_state', now.isEmpty ? 'All good' : (now.length == 1 ? now.first : '${now.length} things need you'));
          await HomeWidget.saveWidgetData<String>('w_detail', 'CPU $cpu% · memory $mem · disk $disk');
          await HomeWidget.saveWidgetData<String>('w_when', '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
          await HomeWidget.saveWidgetData<bool>('w_ok', now.isEmpty);
          await HomeWidget.updateWidget(androidName: 'ServerWidget');
        }
      } catch (e) {
        if (first) {
          first = false;
          await HomeWidget.saveWidgetData<String>('w_name', '${w['name']}');
          await HomeWidget.saveWidgetData<String>('w_state', 'Not reachable');
          await HomeWidget.saveWidgetData<String>('w_detail', e is _Expired ? 'Open the app to turn alerts on again' : 'Checked again in 15 minutes');
          await HomeWidget.saveWidgetData<bool>('w_ok', false);
          await HomeWidget.updateWidget(androidName: 'ServerWidget');
        }
      }
    }
  }

  static Future<Object?> _get(Map w, String path) async {
    final pem = w['ca_pem'] as String?;
    final client = w['ca_sha256'] != null && pem != null
        ? HttpClient(context: SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(utf8.encode(pem)))
        : HttpClient();
    client.connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse('${w['url']}$path'));
      req.headers.set('Authorization', 'Bearer ${w['token']}');
      final res = await req.close().timeout(const Duration(seconds: 60));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 401) throw _Expired();
      if (res.statusCode != 200) throw HttpException('${res.statusCode}');
      return jsonDecode(body);
    } finally {
      client.close();
    }
  }
}

class _Expired implements Exception {}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, data) async {
    await Watch.checkAll();
    return true;
  });
}
