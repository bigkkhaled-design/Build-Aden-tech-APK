import 'package:material_ui/material_ui.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

class InterfacesScreen extends StatefulWidget {
  final RouterOsApiClient api;
  const InterfacesScreen({super.key, required this.api});

  @override
  State<InterfacesScreen> createState() => _InterfacesScreenState();
}

class _InterfacesScreenState extends State<InterfacesScreen> {
  List<Map<String, String>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await widget.api.sendCommand(['/interface/print']);
      if (mounted) setState(() { _items = res; _error = null; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _toggle(Map<String, String> item) async {
    final id = item['.id'];
    if (id == null) return;
    final isDisabled = item['disabled'] == 'true';
    try {
      await widget.api.sendCommand([
        isDisabled ? '/interface/enable' : '/interface/disable',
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
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorRetryView(message: _error!, onRetry: _load);
    if (_items.isEmpty) return const EmptyListView(text: 'لا توجد واجهات');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _items.length,
        itemBuilder: (ctx, i) {
          final it = _items[i];
          final running = it['running'] == 'true';
          final disabled = it['disabled'] == 'true';
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Row(
                children: [
                  Text(it['name'] ?? '-', style: TextStyle(fontWeight: FontWeight.bold, color: disabled ? Colors.grey : null)),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: disabled ? 'Disabled' : (running ? 'R' : 'Down'),
                    color: disabled ? Colors.grey : (running ? Colors.green : Colors.amber),
                  ),
                ],
              ),
              subtitle: Text(
                '${it['type'] ?? ''} · Rx: ${formatBytes(it['rx-byte'])} · Tx: ${formatBytes(it['tx-byte'])}${(it['comment'] ?? '').isNotEmpty ? '\n${it['comment']}' : ''}',
              ),
              trailing: Switch(value: !disabled, onChanged: (_) => _toggle(it)),
            ),
          );
        },
      ),
    );
  }
}
