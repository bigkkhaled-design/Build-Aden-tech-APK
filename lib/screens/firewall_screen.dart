import 'package:material_ui/material_ui.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

class FirewallScreen extends StatefulWidget {
  final RouterOsApiClient api;
  const FirewallScreen({super.key, required this.api});

  @override
  State<FirewallScreen> createState() => _FirewallScreenState();
}

class _FirewallScreenState extends State<FirewallScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  List<Map<String, String>> _rows = [];
  bool _loading = true;
  String? _error;

  static const _base = [
    '/ip/firewall/filter',
    '/ip/firewall/nat',
    '/ip/firewall/mangle',
    '/ip/firewall/address-list',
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
      final res = await widget.api.sendCommand(['${_base[_tabs.index]}/print']);
      if (mounted) setState(() { _rows = res; _error = null; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _toggle(Map<String, String> row) async {
    final id = row['.id'];
    if (id == null) return;
    final disabled = row['disabled'] == 'true';
    try {
      await widget.api.sendCommand([
        '${_base[_tabs.index]}/${disabled ? 'enable' : 'disable'}',
        '=.id=$id',
      ]);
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
          isScrollable: true,
          tabs: const [
            Tab(text: 'Filter Rules'),
            Tab(text: 'NAT'),
            Tab(text: 'Mangle'),
            Tab(text: 'Address Lists'),
          ],
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? ErrorRetryView(message: _error!, onRetry: _load)
                  : _rows.isEmpty
                      ? const EmptyListView(text: 'لا توجد قواعد')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _rows.length,
                            itemBuilder: (ctx, i) {
                              final r = _rows[i];
                              final disabled = r['disabled'] == 'true';
                              if (_tabs.index == 3) {
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(r['list'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('${r['address'] ?? '-'}${(r['comment'] ?? '').isNotEmpty ? ' · ${r['comment']}' : ''}'),
                                    trailing: Switch(value: !disabled, onChanged: (_) => _toggle(r)),
                                  ),
                                );
                              }
                              final action = r['action'] ?? '-';
                              final color = action == 'drop' || action == 'reject'
                                  ? Colors.redAccent
                                  : action == 'accept'
                                      ? Colors.green
                                      : const Color(0xFF0EA5E9);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Row(
                                    children: [
                                      Text(r['chain'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      const SizedBox(width: 8),
                                      StatusBadge(label: action, color: color),
                                    ],
                                  ),
                                  subtitle: Text(
                                    'Bytes: ${formatBytes(r['bytes'])} · ${r['protocol'] ?? 'any'}${r['dst-port'] != null ? ':${r['dst-port']}' : ''}${(r['comment'] ?? '').isNotEmpty ? '\n${r['comment']}' : ''}',
                                  ),
                                  trailing: Switch(value: !disabled, onChanged: (_) => _toggle(r)),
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
