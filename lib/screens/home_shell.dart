import 'package:material_ui/material_ui.dart';
import '../models/router_models.dart';
import '../services/routeros_api.dart';
import 'connect_screen.dart';
import 'dashboard_screen.dart';
import 'interfaces_screen.dart';
import 'ip_screen.dart';
import 'firewall_screen.dart';
import 'hotspot_screen.dart';
import 'queues_ppp_screen.dart';
import 'wireless_bridge_screen.dart';
import 'system_tools_screen.dart';
import 'terminal_screen.dart';

class HomeShell extends StatefulWidget {
  final RouterOsApiClient api;
  final RouterSessionInfo session;
  final VoidCallback onToggleTheme;

  const HomeShell({
    super.key,
    required this.api,
    required this.session,
    required this.onToggleTheme,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selected = 0;

  late final List<({String title, IconData icon, Widget page})> _sections = [
    (title: 'Dashboard', icon: Icons.dashboard_outlined, page: DashboardScreen(api: widget.api, session: widget.session)),
    (title: 'Interfaces', icon: Icons.settings_ethernet, page: InterfacesScreen(api: widget.api)),
    (title: 'IP Settings', icon: Icons.language, page: IpScreen(api: widget.api)),
    (title: 'Firewall & NAT', icon: Icons.shield_outlined, page: FirewallScreen(api: widget.api)),
    (title: 'Hotspot', icon: Icons.local_fire_department_outlined, page: HotspotScreen(api: widget.api)),
    (title: 'Queues & PPP', icon: Icons.speed_outlined, page: QueuesPppScreen(api: widget.api)),
    (title: 'WiFi & Bridge', icon: Icons.wifi_outlined, page: WirelessBridgeScreen(api: widget.api, session: widget.session)),
    (title: 'System & Tools', icon: Icons.build_outlined, page: SystemToolsScreen(api: widget.api, session: widget.session)),
    (title: 'New Terminal', icon: Icons.terminal, page: TerminalScreen(api: widget.api, session: widget.session)),
  ];

  Future<void> _disconnect() async {
    await widget.api.disconnect();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ConnectScreen(onToggleTheme: widget.onToggleTheme)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _sections[_selected];
    final bottomMap = [0, 1, 2, 4, 8]; // Dashboard, Interfaces, IP, Hotspot, Terminal
    final bottomIdx = bottomMap.indexOf(_selected);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Aden tech · ${current.title}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            Text(
              '${widget.session.identity} (${widget.session.host}) · v${widget.session.version}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          IconButton(onPressed: widget.onToggleTheme, icon: const Icon(Icons.brightness_6_outlined)),
          IconButton(onPressed: _disconnect, icon: const Icon(Icons.logout, color: Colors.redAccent), tooltip: 'Disconnect'),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Aden tech', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(widget.session.identity, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      '${widget.session.boardName}\nRouterOS ${widget.session.version}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _sections.length,
                  itemBuilder: (ctx, idx) {
                    final s = _sections[idx];
                    return ListTile(
                      selected: idx == _selected,
                      leading: Icon(s.icon),
                      title: Text(s.title),
                      onTap: () {
                        setState(() => _selected = idx);
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text('Disconnect', style: TextStyle(color: Colors.redAccent)),
                onTap: _disconnect,
              ),
            ],
          ),
        ),
      ),
      body: current.page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIdx >= 0 ? bottomIdx : 0,
        onDestinationSelected: (i) => setState(() => _selected = bottomMap[i]),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.settings_ethernet), label: 'Ifaces'),
          NavigationDestination(icon: Icon(Icons.language), label: 'IP'),
          NavigationDestination(icon: Icon(Icons.local_fire_department_outlined), label: 'Hotspot'),
          NavigationDestination(icon: Icon(Icons.terminal), label: 'CLI'),
        ],
      ),
    );
  }
}
