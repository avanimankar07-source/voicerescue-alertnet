import 'package:flutter_test/flutter_test.dart';
import 'package:voicerescue/models/incident.dart';
import 'package:voicerescue/services/triage_rules.dart';

void main() {
  group('TriageRules.classifyPerson', () {
    test('unconscious status/keyword forces RED', () {
      final p = TriageRules.classifyPerson(
        label: 'Grandfather',
        reportedStatus: 'unknown',
        conditionNote: 'He is unconscious near the bridge',
      );
      expect(p.triageColor, TriageColor.red);
      expect(p.reportedStatus, 'unconscious');
    });

    test('Hindi unconscious keyword forces RED', () {
      final p = TriageRules.classifyPerson(
        label: 'Person 1',
        reportedStatus: 'unknown',
        conditionNote: 'एक व्यक्ति बेहोश है',
      );
      expect(p.triageColor, TriageColor.red);
    });

    test('conscious injured / needs help forces ORANGE', () {
      final p = TriageRules.classifyPerson(
        label: 'Sister',
        reportedStatus: 'conscious_needs_help',
        conditionNote: 'bleeding leg',
      );
      expect(p.triageColor, TriageColor.orange);
    });

    test('explicitly stable forces GREEN', () {
      final p = TriageRules.classifyPerson(
        label: 'Caller',
        reportedStatus: 'stable',
        conditionNote: 'unhurt and safe',
      );
      expect(p.triageColor, TriageColor.green);
    });

    test('missing or unstated condition is FORCED GREY', () {
      final p = TriageRules.classifyPerson(
        label: 'Person 2',
        reportedStatus: 'unknown',
        conditionNote: 'unknown',
      );
      expect(p.triageColor, TriageColor.grey);
      expect(p.ruleReason.toLowerCase(), contains('grey'));
    });

    test('not stable is NOT classified green', () {
      final p = TriageRules.classifyPerson(
        label: 'Person 3',
        reportedStatus: 'unknown',
        conditionNote: 'not stable',
      );
      expect(p.triageColor, TriageColor.grey);
    });
  });

  group('TriageRules.applyRules', () {
    test('empty people list defaults overall colour to GREY (never green)', () {
      final card = TriageRules.applyRules(
        const RescueCard(
          numberOfPeople: 'unknown',
          locationText: 'unknown',
          people: [],
          injuries: 'unknown',
          vulnerablePeople: 'unknown',
          hazards: 'unknown',
          missingInfo: [],
          overallColor: TriageColor.green,
          urgencyScore: 1,
          urgencyReasons: [],
          extractionSource: 'gemini',
        ),
      );
      expect(card.overallColor, TriageColor.grey);
      expect(card.people.single.triageColor, TriageColor.grey);
    });

    test('AI cannot lower urgency below safety rule floor for RED', () {
      final card = TriageRules.applyRules(
        RescueCard(
          numberOfPeople: '1',
          locationText: 'Bridge',
          people: [
            TriageRules.classifyPerson(
              label: 'Person 1',
              reportedStatus: 'unconscious',
              conditionNote: 'unconscious',
            ),
          ],
          injuries: 'unknown',
          vulnerablePeople: 'unknown',
          hazards: 'unknown',
          missingInfo: const [],
          overallColor: TriageColor.green,
          urgencyScore: 1,
          aiSuggestedUrgency: 1,
          urgencyReasons: const [],
          extractionSource: 'gemini',
        ),
      );
      expect(card.overallColor, TriageColor.red);
      expect(card.urgencyScore, 5);
    });
  });
}
