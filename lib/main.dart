import 'package:flutter/material.dart';

import 'screens/alertnet_screen.dart';
import 'screens/rescuer_screen.dart';
import 'screens/survivor_screen.dart';
import 'services/extraction_service.dart';
import 'services/incident_repository.dart';
import 'services/offline_queue_service.dart';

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
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFC62828),
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
      ),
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
        title: Text(
          titles[_tabIndex],
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'PROTOTYPE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF7C4A03),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.sos_outlined),
            selectedIcon: Icon(Icons.sos),
            label: 'Survivor',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Rescuer',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'AlertNet (Sim)',
          ),
        ],
      ),
    );
  }
}
