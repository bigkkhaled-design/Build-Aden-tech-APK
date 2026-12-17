import 'package:material_ui/material_ui.dart';
import '../models/router_models.dart';
import '../services/routeros_api.dart';
import '../widgets/common_widgets.dart';

class SystemToolsScreen extends StatefulWidget {
  final RouterOsApiClient api;
  final RouterSessionInfo session;
  const SystemToolsScreen({super.key, required this.api, required this.session});

  @override
  State<SystemToolsScreen> createState() => _SystemToolsScreenState();
}

class _SystemToolsScreenState extends State<SystemToolsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  List<Map<String, String>> _rows = [];
  bool _loading = false;
  String? _error;

  final _pingHostCtrl = TextEditingController(text: '8.8.8.8');
  String _pingOutput = 'أدخل العنوان واضغط Ping';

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
    _pingHostCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_tabs.index == 0) {
      setState(() { _loading = false; _error = null; });
      return;
    }
    setState(() => _loading = true);
    try {
      final path = _tabs.index == 1
          ? '/log/print'
          : _tabs.index == 2
              ? '/file/print'
              : '/system/script/print';
      final res = await widget.api.sendCommand([path]);
      if (mounted) setState(() { _rows = res.reversed.toList(); _error = null; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _runPing() async {
    setState(() => _pingOutput = 'جاري إرسال Ping...');
    try {
      final res = await widget.api.sendCommand([
        '/ping',
        '=address=${_pingHostCtrl.text.trim()}',
        '=count=4',
      ]);
      final lines = res.map((r) => 'seq=${r['seq'] ?? '-'} host=${r['host'] ?? '-'} time=${r['time'] ?? 'timeout'} status=${r['status'] ?? 'ok'}');
      setState(() => _pingOutput = lines.join('\n'));
    } catch (e) {
      setState(() => _pingOutput = 'خطأ: $e');
    }
  }

  Future<void> _backupNow() async {
    final name = 'aden-${DateTime.now().millisecondsSinceEpoch}';
    try {
      await widget.api.sendCommand(['/system/backup/save', '=name=$name']);
      if (!mounted) return;
      showAppSnack(context, 'تم حفظ النسخة الاحتياطية: $name.backup');
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _rebootConfirm() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تشغيل الراوتر؟'),
        content: Text('سيتم عمل Reboot لراوتر ${widget.session.identity} فوراً.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reboot'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await widget.api.sendCommand(['/system/reboot']);
        if (!mounted) return;
        showAppSnack(context, 'تم إرسال أمر إعادة التشغيل');
      } catch (e) {
        if (!mounted) return;
        showAppSnack(context, e.toString(), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Tools'),
            Tab(text: 'Log'),
            Tab(text: 'Files'),
            Tab(text: 'Scripts'),
          ],
        ),
        Expanded(
          child: _tabs.index == 0
              ? ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Ping Tool', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _pingHostCtrl,
                                    decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(onPressed: _runPing, child: const Text('Ping')),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: const Color(0xFF090D12), borderRadius: BorderRadius.circular(8)),
                              child: Text(_pingOutput, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.greenAccent)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _backupNow,
                            icon: const Icon(Icons.save_outlined),
                            label: const Text('Save Backup'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _rebootConfirm,
                            icon: const Icon(Icons.restart_alt, color: Colors.redAccent),
                            label: const Text('Reboot', style: TextStyle(color: Colors.redAccent)),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : _loading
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
                                  if (_tabs.index == 1) {
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      child: ListTile(
                                        dense: true,
                                        title: Text(r['message'] ?? '-', style: const TextStyle(fontSize: 13)),
                                        subtitle: Text('${r['time'] ?? ''} · ${r['topics'] ?? ''}', style: const TextStyle(fontSize: 11)),
                                      ),
                                    );
                                  }
                                  if (_tabs.index == 2) {
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      child: ListTile(
                                        title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        subtitle: Text('${r['type'] ?? ''} · ${formatBytes(r['size'])}'),
                                      ),
                                    );
                                  }
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    child: ListTile(
                                      title: Text(r['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      trailing: TextButton(
                                        onPressed: () async {
                                          final id = r['.id'];
                                          if (id == null) return;
                                          await widget.api.sendCommand(['/system/script/run', '=.id=$id']);
                                          if (!context.mounted) return;
                                          showAppSnack(context, 'تم تشغيل السكربت ${r['name']}');
                                        },
                                        child: const Text('Run'),
                                      ),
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
