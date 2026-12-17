import 'package:material_ui/material_ui.dart';
import '../models/router_models.dart';
import '../services/routeros_api.dart';
import '../services/router_storage.dart';
import 'home_shell.dart';

class ConnectScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  const ConnectScreen({super.key, required this.onToggleTheme});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _hostCtrl = TextEditingController(text: '192.168.88.1');
  final _portCtrl = TextEditingController(text: '8728');
  final _userCtrl = TextEditingController(text: 'admin');
  final _passCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  bool _useTls = false;
  bool _legacyLogin = false;
  bool _saveRouter = true;
  bool _connecting = false;
  String? _error;
  List<SavedRouter> _saved = [];

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final list = await RouterStorage.loadRouters();
    if (mounted) setState(() => _saved = list);
  }

  Future<void> _connect() async {
    final host = _hostCtrl.text.trim();
    final port = int.tryParse(_portCtrl.text.trim()) ?? (_useTls ? 8729 : 8728);
    final user = _userCtrl.text.trim();
    final pass = _passCtrl.text;

    if (host.isEmpty || user.isEmpty) {
      setState(() => _error = 'يرجى إدخال عنوان الراوتر واسم المستخدم');
      return;
    }

    setState(() {
      _connecting = true;
      _error = null;
    });

    final api = RouterOsApiClient();
    try {
      await api.connect(
        host: host,
        port: port,
        username: user,
        password: pass,
        useTls: _useTls,
        forceLegacyLogin: _legacyLogin,
      );

      final session = RouterSessionInfo(
        host: host,
        port: port,
        username: user,
        useTls: _useTls,
      );

      try {
        final res = await api.sendCommand(['/system/resource/print']);
        if (res.isNotEmpty) {
          final r = res.first;
          session.version = r['version'] ?? '';
          session.boardName = r['board-name'] ?? '';
          session.architecture = r['architecture-name'] ?? '';
          final major = int.tryParse(session.version.split('.').first);
          if (major != null) session.majorVersion = major;
        }
      } catch (_) {}

      try {
        final idRes = await api.sendCommand(['/system/identity/print']);
        if (idRes.isNotEmpty && idRes.first['name'] != null) {
          session.identity = idRes.first['name']!;
        }
      } catch (_) {}

      if (_saveRouter) {
        final entry = SavedRouter(
          id: '$host:$port:$user',
          host: host,
          port: port,
          username: user,
          password: pass,
          note: _noteCtrl.text.trim().isEmpty ? session.identity : _noteCtrl.text.trim(),
          useTls: _useTls,
          legacyLogin: _legacyLogin,
        );
        final updated = [entry, ..._saved.where((e) => e.id != entry.id)];
        await RouterStorage.saveRouters(updated);
        _saved = updated;
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomeShell(
            api: api,
            session: session,
            onToggleTheme: widget.onToggleTheme,
          ),
        ),
      );
    } catch (e) {
      await api.disconnect();
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  void _selectSaved(SavedRouter r) {
    setState(() {
      _hostCtrl.text = r.host;
      _portCtrl.text = r.port.toString();
      _userCtrl.text = r.username;
      _passCtrl.text = r.password;
      _noteCtrl.text = r.note;
      _useTls = r.useTls;
      _legacyLogin = r.legacyLogin;
      _error = null;
    });
  }

  Future<void> _deleteSaved(SavedRouter r) async {
    final updated = _saved.where((e) => e.id != r.id).toList();
    await RouterStorage.saveRouters(updated);
    if (mounted) setState(() => _saved = updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.router_rounded, color: Color(0xFF0EA5E9)),
            SizedBox(width: 10),
            Text('Aden tech', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: widget.onToggleTheme,
            icon: const Icon(Icons.brightness_6_outlined),
            tooltip: 'تغيير المظهر',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'اتصال مباشر براوتر MikroTik (RouterOS v6 & v7)',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _hostCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Connect To (IP / Domain)',
                              prefixIcon: Icon(Icons.dns_outlined),
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 1,
                          child: TextField(
                            controller: _portCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Port',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _userCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Login (Username)',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Note (Optional)',
                        prefixIcon: Icon(Icons.bookmark_border),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('API-SSL (TLS / Port 8729)'),
                      value: _useTls,
                      onChanged: (v) {
                        setState(() {
                          _useTls = v;
                          _portCtrl.text = v ? '8729' : '8728';
                        });
                      },
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Legacy v6 Login (< 6.43 MD5)'),
                      value: _legacyLogin,
                      onChanged: (v) => setState(() => _legacyLogin = v),
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('حفظ بيانات الراوتر في القائمة'),
                      value: _saveRouter,
                      onChanged: (v) => setState(() => _saveRouter = v ?? true),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                        ),
                        child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _connecting ? null : _connect,
                        icon: _connecting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.login_rounded),
                        label: Text(_connecting ? 'جاري الاتصال...' : 'Connect'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Managed Routers (${_saved.length})',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            if (_saved.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('لا توجد راوترات محفوظة بعد.', style: TextStyle(color: Colors.grey)),
                ),
              )
            else
              ..._saved.map(
                (r) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () => _selectSaved(r),
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF0EA5E9).withValues(alpha: 0.15),
                      child: const Icon(Icons.router, color: Color(0xFF0EA5E9)),
                    ),
                    title: Text(r.note.isEmpty ? r.host : r.note, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${r.username}@${r.host}:${r.port}${r.useTls ? ' (TLS)' : ''}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      onPressed: () => _deleteSaved(r),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
