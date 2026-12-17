import 'package:material_ui/material_ui.dart';
import '../models/router_models.dart';
import '../services/routeros_api.dart';

class TerminalScreen extends StatefulWidget {
  final RouterOsApiClient api;
  final RouterSessionInfo session;
  const TerminalScreen({super.key, required this.api, required this.session});

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  final _cmdCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<String> _lines = [
    'Aden tech RouterOS API Terminal',
    'أرسل أوامر بصيغة API مثل: /system/identity/print أو /interface/print',
    'وللمعاملات: /ping =address=8.8.8.8 =count=3',
  ];
  bool _running = false;

  Future<void> _run() async {
    final raw = _cmdCtrl.text.trim();
    if (raw.isEmpty) return;
    _cmdCtrl.clear();

    final words = raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    setState(() {
      _lines.add('\n[${widget.session.username}@${widget.session.identity}] > $raw');
      _running = true;
    });

    try {
      final res = await widget.api.sendCommand(words);
      if (res.isEmpty) {
        setState(() => _lines.add('  (done - no output)'));
      } else {
        for (var i = 0; i < res.length; i++) {
          final entry = res[i].entries.map((e) => '${e.key}=${e.value}').join('  ');
          setState(() => _lines.add('  $i: $entry'));
        }
      }
    } catch (e) {
      setState(() => _lines.add('  ERROR: $e'));
    } finally {
      if (mounted) {
        setState(() => _running = false);
        Future.delayed(const Duration(milliseconds: 80), () {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              '/system/resource/print',
              '/interface/print',
              '/ip/address/print',
              '/ip/hotspot/active/print',
              '/ping =address=8.8.8.8 =count=3',
            ].map((cmd) {
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(cmd, style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                  onPressed: () {
                    _cmdCtrl.text = cmd;
                    _run();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF090D12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF2D3643)),
            ),
            child: ListView.builder(
              controller: _scrollCtrl,
              itemCount: _lines.length,
              itemBuilder: (_, i) => SelectableText(
                _lines[i],
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: _lines[i].startsWith('\n[')
                      ? Colors.amberAccent
                      : _lines[i].contains('ERROR:')
                          ? Colors.redAccent
                          : Colors.greenAccent,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cmdCtrl,
                  onSubmitted: (_) => _run(),
                  decoration: const InputDecoration(
                    hintText: '/interface/print',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _running ? null : _run,
                child: _running
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Run'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
