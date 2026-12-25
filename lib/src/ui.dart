import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

String errText(Object e) => e is ApiError ? e.message : 'Something went wrong: $e';

/// The gateway shows these settings as ••• (same rule as SECRET_KEY_RE in sf-gateway).
final _secretKey = RegExp(r'PASS|TOKEN|KEY|SECRET|HASH|PRIVATE', caseSensitive: false);
bool isSecretKey(String key) => _secretKey.hasMatch(key);

/// "1 title", "3 titles"
String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

const mono = TextStyle(fontFamily: 'monospace', fontSize: 13);

/// Loads something: a spinner, an error with "Try again", or the result. Pull down to reload.
/// With [every], it reloads quietly in the background and keeps what it shows if that fails.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;
  final Duration? every;
  const Loader({super.key, required this.load, required this.builder, this.every});
  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> _f = widget.load();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.every != null) {
      _timer = Timer.periodic(widget.every!, (_) async {
        try {
          final v = await widget.load();
          if (mounted) setState(() => _f = Future.value(v));
        } catch (_) {}
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> reload() async {
    final f = widget.load();
    setState(() => _f = f);
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _f,
    builder: (context, snap) {
      if (snap.hasError) {
        return EmptyState(
          icon: Icons.cloud_off_outlined,
          text: errText(snap.error!),
          action: FilledButton.tonal(onPressed: reload, child: const Text('Try again')),
        );
      }
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      return RefreshIndicator(onRefresh: reload, child: widget.builder(context, snap.data as T, reload));
    },
  );
}

/// An icon and a line of text in the middle of the screen (nothing yet, nothing found, an error).
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.text, this.action});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(), // pull to refresh works here too
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [cs.primary.withValues(alpha: 0.22), cs.primary.withValues(alpha: 0.0)]),
                    ),
                    child: Icon(icon, size: 38, color: cs.primary),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  if (action != null) ...[const SizedBox(height: 16), action!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A titled card of rows.
class Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? trailing;
  const Section(this.title, this.children, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800, letterSpacing: 1.1),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          ...children,
        ],
      ),
    ),
  );
}

/// "Do this?" with Cancel and the action; true only on the action.
Future<bool> confirm(BuildContext context, String title, String text, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    ) ==
    true;
