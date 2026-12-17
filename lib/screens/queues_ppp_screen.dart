import 'package:material_ui/material_ui.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

class QueuesPppScreen extends StatefulWidget {
  final RouterOsApiClient api;
  const QueuesPppScreen({super.key, required this.api});

  @override
  State<QueuesPppScreen> createState() => _QueuesPppScreenState();
}

class _QueuesPppScreenState extends State<QueuesPppScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  List<Map<String, String>> _rows = [];
  bool _loading = true;
  String? _error;

  static const _paths = [
    '/queue/simple/print',
    '/ppp/secret/print',
    '/ppp/active/print',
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

  Future<void> _toggleQueue(Map<String, String> r) async {
    final id = r['.id'];
    if (id == null) return;
    final disabled = r['disabled'] == 'true';
    try {
      await widget.api.sendCommand([disabled ? '/queue/simple/enable' : '/queue/simple/disable', '=.id=$id']);
      await _load();
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _dropPpp(Map<String, String> r) async {
    final id = r['.id'];
    if (id == null) return;
    try {
      await widget.api.sendCommand(['/ppp/active/remove', '=.id=$id']);
      if (!mounted) return;
      showAppSnack(context, 'تم قطع اتصال PPPoE');
      await _load();
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Simple Queues'),
            Tab(text: 'PPP Secrets'),
            Tab(text: 'PPP Active'),
          ],
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? ErrorRetryView(message: _error!, onRetry: _load)
                  : _rows.isEmpty
                      ? const EmptyListView(text: 'لا توجد سجلات')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _rows.length,
                            itemBuilder: (ctx, i) {
                              final r = _rows[i];
                              if (_tabs.index == 0) {
                                final disabled = r['disabled'] == 'true';
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('Target: ${r['target'] ?? '-'} · Max: ${r['max-limit'] ?? '-'}'),
                                    trailing: Switch(value: !disabled, onChanged: (_) => _toggleQueue(r)),
                                  ),
                                );
                              }
                              if (_tabs.index == 1) {
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('Service: ${r['service'] ?? '-'} · Profile: ${r['profile'] ?? '-'}'),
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
                                  subtitle: Text('${r['address'] ?? '-'} · Uptime: ${r['uptime'] ?? '-'}'),
                                  trailing: TextButton(onPressed: () => _dropPpp(r), child: const Text('Drop', style: TextStyle(color: Colors.redAccent))),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}
