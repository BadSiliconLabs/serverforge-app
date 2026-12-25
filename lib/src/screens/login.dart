import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../store.dart';
import '../ui.dart';

/// Username (from the keyfile) + password; the keyfile signs the server's challenge.
class LoginScreen extends StatefulWidget {
  final SavedServer server;
  const LoginScreen({super.key, required this.server});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _pw = TextEditingController();
  bool _busy = false, _show = false;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_pw.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.of(context).signIn(widget.server, _pw.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    } finally {
      _pw.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kf = widget.server.kf;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(kf.serverName, style: t.headlineMedium),
            const SizedBox(height: 4),
            Text(Uri.parse(kf.serverUrl).host, style: t.bodyMedium),
            const SizedBox(height: 32),
            TextField(
              enabled: false,
              controller: TextEditingController(text: kf.user),
              decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.person_outline), border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pw,
              autofocus: true,
              obscureText: !_show,
              enableSuggestions: false,
              autocorrect: false,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _go(),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _show = !_show)),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.key, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Keyfile for "${kf.device}" on this phone', style: t.bodySmall)),
              ],
            ),
            if (_error != null) ...[const SizedBox(height: 16), Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _go,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Sign in'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
