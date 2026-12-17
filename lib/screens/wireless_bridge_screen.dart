import 'package:material_ui/material_ui.dart';
import '../models/router_models.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

/// Automatically supports BOTH RouterOS v6 (`/interface/wireless`) and RouterOS v7 (`/interface/wifi`).
class WirelessBridgeScreen extends StatefulWidget {
  final RouterOsApiClient api;
  final RouterSessionInfo session;
  const WirelessBridgeScreen({super.key, required this.api, required this.session});

  @override
  State<WirelessBridgeScreen> createState() => _WirelessBridgeScreenState();
}

class _WirelessBridgeScreenState extends State<WirelessBridgeScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  List<Map<String, String>> _rows = [];
  bool _loading = true;
  String? _error;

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

  Future<List<Map<String, String>>> _tryPaths(List<String> paths) async {
    Object? lastErr;
    for (final p in paths) {
      try {
        return await widget.api.sendCommand([p]);
      } catch (e) {
        lastErr = e;
      }
    }
    throw lastErr ?? RouterOsException('المسار غير مدعوم على هذا الإصدار');
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      List<Map<String, String>> res;
      if (_tabs.index == 0) {
        res = await _tryPaths(widget.session.isV7
            ? ['/interface/wifi/print', '/interface/wifiwave2/print', '/interface/wireless/print']
            : ['/interface/wireless/print', '/interface/wifi/print']);
      } else if (_tabs.index == 1) {
        res = await _tryPaths(widget.session.isV7
            ? ['/interface/wifi/registration-table/print', '/interface/wifiwave2/registration-table/print', '/interface/wireless/registration-table/print']
            : ['/interface/wireless/registration-table/print', '/interface/wifi/registration-table/print']);
      } else if (_tabs.index == 2) {
        res = await widget.api.sendCommand(['/interface/bridge/print']);
      } else {
        res = await widget.api.sendCommand(['/interface/bridge/port/print']);
      }
      if (mounted) setState(() { _rows = res; _error = null; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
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
            Tab(text: 'WiFi / Wireless'),
            Tab(text: 'Registration'),
            Tab(text: 'Bridges'),
            Tab(text: 'Bridge Ports'),
          ],
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? ErrorRetryView(message: _error!, onRetry: _load)
                  : _rows.isEmpty
                      ? const EmptyListView(text: 'لا توجد بيانات')
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _rows.length,
                            itemBuilder: (ctx, i) {
                              final r = _rows[i];
                              if (_tabs.index == 0) {
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('SSID: ${r['ssid'] ?? r['configuration.ssid'] ?? '-'}'),
                                  ),
                                );
                              }
                              if (_tabs.index == 1) {
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(r['mac-address'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('Signal: ${r['signal'] ?? r['signal-strength'] ?? '-'} · Iface: ${r['interface'] ?? '-'}'),
                                  ),
                                );
                              }
                              if (_tabs.index == 2) {
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('Protocol: ${r['protocol-mode'] ?? '-'} · ARP: ${r['arp'] ?? '-'}'),
                                  ),
                                );
                              }
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Text(r['interface'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('Bridge: ${r['bridge'] ?? '-'} · PVID: ${r['pvid'] ?? '1'}'),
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
