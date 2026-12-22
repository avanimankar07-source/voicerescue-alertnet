import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'screens/alertnet_screen.dart';
import 'screens/rescuer_screen.dart';
import 'screens/survivor_screen.dart';
import 'services/extraction_service.dart';
import 'services/incident_repository.dart';
import 'services/offline_queue_service.dart';
import 'theme/command_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = await IncidentRepository.create();
  final extractionService = ExtractionService();
  final offlineQueue = OfflineQueueService();
  await offlineQueue.init(
    extractionService: extractionService,
    repository: repository,
  );

  runApp(
    VoiceRescueApp(
      repository: repository,
      extractionService: extractionService,
      offlineQueue: offlineQueue,
    ),
  );
}

class VoiceRescueApp extends StatelessWidget {
  final IncidentRepository repository;
  final ExtractionService extractionService;
  final OfflineQueueService offlineQueue;

  const VoiceRescueApp({
    super.key,
    required this.repository,
    required this.extractionService,
    required this.offlineQueue,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VoiceRescue & AlertNet (Prototype)',
      debugShowCheckedModeBanner: false,
      theme: CommandTheme.build(),
      home: HomeShell(
        repository: repository,
        extractionService: extractionService,
        offlineQueue: offlineQueue,
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  final IncidentRepository repository;
  final ExtractionService extractionService;
  final OfflineQueueService offlineQueue;

  const HomeShell({
    super.key,
    required this.repository,
    required this.extractionService,
    required this.offlineQueue,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  @override
  void dispose() {
    widget.offlineQueue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'VoiceRescue · Survivor SOS',
      'VoiceRescue · Rescuer View',
      'AlertNet (SIMULATED)',
    ];

    final pages = [
      SurvivorScreen(
        extractionService: widget.extractionService,
        repository: widget.repository,
        offlineQueue: widget.offlineQueue,
      ),
      RescuerScreen(repository: widget.repository),
      const AlertNetScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 54,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: CommandTheme.emergencyRed.withValues(alpha: 0.45),
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(
                  colors: [CommandTheme.emergencyRed, CommandTheme.deepRed],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: CommandTheme.emergencyRed.withValues(alpha: 0.45),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Icon(
                LucideIcons.shieldPlus,
                color: Colors.white,
                size: 17,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                titles[_tabIndex],
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: CommandTheme.textMain,
                  letterSpacing: -0.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: CommandTheme.deepRed.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: CommandTheme.emergencyRed.withValues(alpha: 0.8),
                  ),
                ),
                child: const Text(
                  'PROTOTYPE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: CommandTheme.bgMain,
          border: Border(
            top: BorderSide(
              color: CommandTheme.emergencyRed.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _NavTabButton(
                  icon: LucideIcons.shieldAlert,
                  label: 'Survivor',
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                _NavTabButton(
                  icon: LucideIcons.users,
                  label: 'Rescuer',
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
                _NavTabButton(
                  icon: LucideIcons.megaphone,
                  label: 'AlertNet (Sim)',
                  selected: _tabIndex == 2,
                  onTap: () => setState(() => _tabIndex = 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_NavTabButton> createState() => _NavTabButtonState();
}

class _NavTabButtonState extends State<_NavTabButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              gradient: widget.selected
                  ? const LinearGradient(
                      colors: [CommandTheme.emergencyRed, CommandTheme.deepRed],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    )
                  : null,
              color: widget.selected
                  ? null
                  : _hovered
                      ? CommandTheme.bgSecondary
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: widget.selected
                    ? CommandTheme.emergencyRed
                    : Colors.transparent,
              ),
              boxShadow: widget.selected
                  ? [
                      BoxShadow(
                        color: CommandTheme.emergencyRed.withValues(alpha: 0.45),
                        blurRadius: 12,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.icon,
                  size: 18,
                  color: widget.selected ? Colors.white : CommandTheme.textSecondary,
                ),
                const SizedBox(height: 3),
                Text(
                  widget.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: widget.selected ? FontWeight.w800 : FontWeight.w600,
                    color: widget.selected ? Colors.white : CommandTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
