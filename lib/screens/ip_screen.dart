import 'package:material_ui/material_ui.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

class IpScreen extends StatefulWidget {
  final RouterOsApiClient api;
  const IpScreen({super.key, required this.api});

  @override
  State<IpScreen> createState() => _IpScreenState();
}

class _IpScreenState extends State<IpScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 6, vsync: this);
  List<Map<String, String>> _rows = [];
  bool _loading = true;
  String? _error;

  static const _paths = [
    '/ip/address/print',
    '/ip/dhcp-server/lease/print',
    '/ip/route/print',
    '/ip/pool/print',
    '/ip/arp/print',
    '/ip/service/print',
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

  Future<void> _toggleService(Map<String, String> row) async {
    final id = row['.id'];
    if (id == null) return;
    final disabled = row['disabled'] == 'true';
    try {
      await widget.api.sendCommand([
        disabled ? '/ip/service/enable' : '/ip/service/disable',
        '=.id=$id',
      ]);
      await _load();
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _makeStatic(Map<String, String> row) async {
    final id = row['.id'];
    if (id == null) return;
    try {
      await widget.api.sendCommand(['/ip/dhcp-server/lease/make-static', '=.id=$id']);
      if (!mounted) return;
      showAppSnack(context, 'تم تحويل العنوان إلى Static');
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
            Tab(text: 'Addresses'),
            Tab(text: 'DHCP Leases'),
            Tab(text: 'Routes'),
            Tab(text: 'Pools'),
            Tab(text: 'ARP'),
            Tab(text: 'Services'),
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
                            itemBuilder: (ctx, i) => _buildRow(_rows[i]),
                          ),
                        ),
        ),
      ],
    );
  }

  Widget _buildRow(Map<String, String> r) {
    switch (_tabs.index) {
      case 0:
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(r['address'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Iface: ${r['interface'] ?? '-'} · Net: ${r['network'] ?? '-'}'),
            trailing: StatusBadge(label: r['dynamic'] == 'true' ? 'D' : 'S', color: const Color(0xFF0EA5E9)),
          ),
        );
      case 1:
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(r['address'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${r['host-name'] ?? ''} · ${r['mac-address'] ?? ''}\n${r['status'] ?? ''}'),
            trailing: r['dynamic'] == 'true'
                ? TextButton(onPressed: () => _makeStatic(r), child: const Text('Static'))
                : const StatusBadge(label: 'Static', color: Colors.green),
          ),
        );
      case 2:
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(r['dst-address'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('GW: ${r['gateway'] ?? '-'} · Dist: ${r['distance'] ?? '-'}'),
            trailing: StatusBadge(
              label: r['active'] == 'true' ? 'Active' : 'Inactive',
              color: r['active'] == 'true' ? Colors.green : Colors.grey,
            ),
          ),
        );
      case 3:
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(r['ranges'] ?? '-'),
          ),
        );
      case 4:
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(r['address'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${r['mac-address'] ?? '-'} · ${r['interface'] ?? '-'}'),
          ),
        );
      default:
        final disabled = r['disabled'] == 'true';
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text('${r['name'] ?? '-'} (:${r['port'] ?? '-'})', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('From: ${r['address']?.isNotEmpty == true ? r['address'] : '0.0.0.0/0'}'),
            trailing: Switch(value: !disabled, onChanged: (_) => _toggleService(r)),
          ),
        );
    }
  }
}

