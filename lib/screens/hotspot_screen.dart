import 'package:material_ui/material_ui.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

class HotspotScreen extends StatefulWidget {
  final RouterOsApiClient api;
  const HotspotScreen({super.key, required this.api});

  @override
  State<HotspotScreen> createState() => _HotspotScreenState();
}

class _HotspotScreenState extends State<HotspotScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  List<Map<String, String>> _rows = [];
  bool _loading = true;
  String? _error;

  static const _paths = [
    '/ip/hotspot/active/print',
    '/ip/hotspot/user/print',
    '/ip/hotspot/user/profile/print',
  ];

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) _load();
    });
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.sendCommand([_paths[_tabs.index]]);
      if (mounted) setState(() { _rows = res; _error = null; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _kick(Map<String, String> r) async {
    final id = r['.id'];
    if (id == null) return;
    try {
      await widget.api.sendCommand(['/ip/hotspot/active/remove', '=.id=$id']);
      if (!mounted) return;
      showAppSnack(context, 'تم فصل المستخدم ${r['user'] ?? ''}');
      await _load();
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _addUserDialog() async {
    final nameCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final profileCtrl = TextEditingController(text: 'default');
    final limitCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة مستخدم / كرت هوتسبوت'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Username')),
              TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password')),
              TextField(controller: profileCtrl, decoration: const InputDecoration(labelText: 'Profile')),
              TextField(controller: limitCtrl, decoration: const InputDecoration(labelText: 'Limit Uptime (e.g. 1d, 2h)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    try {
      final cmd = [
        '/ip/hotspot/user/add',
        '=name=${nameCtrl.text.trim()}',
        '=password=${passCtrl.text}',
        '=profile=${profileCtrl.text.trim().isEmpty ? 'default' : profileCtrl.text.trim()}',
      ];
      if (limitCtrl.text.trim().isNotEmpty) cmd.add('=limit-uptime=${limitCtrl.text.trim()}');
      await widget.api.sendCommand(cmd);
      if (!mounted) return;
      showAppSnack(context, 'تمت إضافة المستخدم بنجاح');
      _tabs.animateTo(1);
      await _load();
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addUserDialog,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('إضافة كرت'),
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            tabs: const [
              Tab(text: 'Active'),
              Tab(text: 'Users'),
              Tab(text: 'Profiles'),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ErrorRetryView(message: _error!, onRetry: _load)
                    : _rows.isEmpty
                        ? const EmptyListView(text: 'لا توجد بيانات هوتسبوت')
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                              itemCount: _rows.length,
                              itemBuilder: (ctx, i) {
                                final r = _rows[i];
                                if (_tabs.index == 0) {
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ListTile(
                                      title: Text(r['user'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text('${r['address'] ?? '-'} · ${r['mac-address'] ?? ''}\nUptime: ${r['uptime'] ?? '-'}'),
                                      trailing: TextButton(
                                        onPressed: () => _kick(r),
                                        child: const Text('Kick', style: TextStyle(color: Colors.redAccent)),
                                      ),
                                    ),
                                  );
                                }
                                if (_tabs.index == 1) {
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ListTile(
                                      title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text('Profile: ${r['profile'] ?? '-'} · In: ${formatBytes(r['bytes-in'])} · Out: ${formatBytes(r['bytes-out'])}'),
                                      trailing: StatusBadge(
                                        label: r['disabled'] == 'true' ? 'Off' : 'On',
                                        color: r['disabled'] == 'true' ? Colors.grey : Colors.green,
                                      ),
                                    ),
                                  );
                                }
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('Rate: ${r['rate-limit'] ?? 'unlimited'} · Shared: ${r['shared-users'] ?? '1'}'),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
