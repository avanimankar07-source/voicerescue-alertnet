import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voicerescue/main.dart';
import 'package:voicerescue/services/extraction_service.dart';
import 'package:voicerescue/services/incident_repository.dart';
import 'package:voicerescue/services/offline_queue_service.dart';

void main() {
  testWidgets('VoiceRescueApp renders Survivor SOS screen with 112 notice',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalIncidentRepository();
    await repo.load();
    final extraction = ExtractionService();
    final queue = OfflineQueueService();
    await queue.init(extractionService: extraction, repository: repo);

    await tester.pumpWidget(
      VoiceRescueApp(
        repository: repo,
        extractionService: extraction,
        offlineQueue: queue,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('112'), findsOneWidget);
    expect(find.text('TAP SOS'), findsOneWidget);
    expect(find.text('Survivor'), findsOneWidget);
    expect(find.text('Rescuer'), findsOneWidget);
    expect(find.text('AlertNet (Sim)'), findsOneWidget);

    // Switch to Rescuer tab and verify dashboard + filters render
    await tester.tap(find.text('Rescuer'));
    await tester.pumpAndSettle();
    expect(find.text('VoiceRescue · Rescuer View'), findsOneWidget);
    expect(find.textContaining('DEMO-001'), findsOneWidget);
    expect(find.text('Unverified only'), findsOneWidget);

    // Switch to AlertNet (Sim) tab and verify simulated broadcast UI renders
    await tester.tap(find.text('AlertNet (Sim)'));
    await tester.pumpAndSettle();
    expect(find.text('AlertNet (SIMULATED)'), findsOneWidget);
    expect(find.textContaining('SIMULATED AlertNet'), findsOneWidget);
    expect(find.textContaining('Simulate Alert to'), findsOneWidget);
  });
}
