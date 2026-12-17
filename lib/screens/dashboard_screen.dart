import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/router_models.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

class DashboardScreen extends StatefulWidget {
  final RouterOsApiClient api;
  final RouterSessionInfo session;
  const DashboardScreen({super.key, required this.api, required this.session});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, String> _resource = {};
  Map<String, String> _health = {};
  bool _loading = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final res = await widget.api.sendCommand(['/system/resource/print']);
      final h = <String, String>{};
      try {
        final hList = await widget.api.sendCommand(['/system/health/print']);
        if (hList.isNotEmpty) {
          // Handle both RouterOS v6 (single map) and v7 (name/value rows)
          if (hList.first.containsKey('name') && hList.first.containsKey('value')) {
            for (final row in hList) {
              h[row['name']!] = '${row['value']} ${row['type'] ?? ''}'.trim();
            }
          } else {
            h.addAll(hList.first);
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          if (res.isNotEmpty) _resource = res.first;
          _health = h;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorRetryView(message: _error!, onRetry: _load);

    final cpu = int.tryParse(_resource['cpu-load'] ?? '0') ?? 0;
    final freeMem = int.tryParse(_resource['free-memory'] ?? '0') ?? 0;
    final totalMem = int.tryParse(_resource['total-memory'] ?? '1') ?? 1;
    final memUsedPct = (((totalMem - freeMem) / totalMem) * 100).clamp(0, 100).round();

    final freeHdd = int.tryParse(_resource['free-hdd-space'] ?? '0') ?? 0;
    final totalHdd = int.tryParse(_resource['total-hdd-space'] ?? '1') ?? 1;
    final hddUsedPct = (((totalHdd - freeHdd) / totalHdd) * 100).clamp(0, 100).round();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _kpi('CPU Load', '$cpu%', _resource['cpu-frequency'] != null ? '${_resource['cpu-frequency']} MHz' : '', cpu / 100),
              _kpi('Memory Used', '$memUsedPct%', '${formatBytes(_resource['free-memory'])} free', memUsedPct / 100),
              _kpi('Storage Used', '$hddUsedPct%', '${formatBytes(_resource['free-hdd-space'])} free', hddUsedPct / 100),
              _kpi('Uptime', _resource['uptime'] ?? '-', 'RouterOS ${_resource['version'] ?? ''}', 1),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('System Information', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const Divider(),
                  _row('Identity', widget.session.identity),
                  _row('Board Name', _resource['board-name'] ?? '-'),
                  _row('Architecture', _resource['architecture-name'] ?? '-'),
                  _row('Version', _resource['version'] ?? '-'),
                  _row('CPU Count', _resource['cpu-count'] ?? '-'),
                  _row('Total Memory', formatBytes(_resource['total-memory'])),
                  _row('Total HDD', formatBytes(_resource['total-hdd-space'])),
                  if (_health.isNotEmpty) ..._health.entries.map((e) => _row(e.key, e.value)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpi(String title, String value, String sub, double progress) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            LinearProgressIndicator(value: progress.clamp(0.0, 1.0).toDouble(), minHeight: 5, borderRadius: BorderRadius.circular(6)),
            if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 10, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(color: Colors.grey, fontSize: 13)),
            Flexible(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), textAlign: TextAlign.end)),
          ],
        ),
      );
}
