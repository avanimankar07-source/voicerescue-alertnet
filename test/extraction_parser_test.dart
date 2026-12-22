import 'package:flutter_test/flutter_test.dart';
import 'package:voicerescue/models/incident.dart';
import 'package:voicerescue/services/extraction_service.dart';

void main() {
  test('broken AI JSON does not crash and marks fields unknown / grey', () {
    final card = ExtractionService.parseBackendResponseBody('{not valid json');
    expect(card.hadParseWarning, isTrue);
    expect(card.numberOfPeople, 'unknown');
    expect(card.locationText, 'unknown');
    expect(card.injuries, 'unknown');
    expect(card.overallColor, TriageColor.grey);
  });

  test('incomplete AI JSON fills missing fields with unknown', () {
    final card = ExtractionService.parseBackendResponseBody(
      '{"source":"gemini","card":{"location_text":"Deccan"}}',
    );
    expect(card.hadParseWarning, isTrue);
    expect(card.locationText, 'Deccan');
    expect(card.numberOfPeople, 'unknown');
    expect(card.hazards, 'unknown');
    expect(card.overallColor, TriageColor.grey);
  });

  test('offline fallback parses English unconscious message safely', () {
    final card = ExtractionService.extractOfflineFallback(
      '3 people near Shivajinagar bridge. My grandfather is unconscious and water is rising.',
    );
    expect(card.extractionSource, 'offline_fallback');
    expect(card.numberOfPeople, '3');
    expect(card.overallColor, TriageColor.red);
    expect(card.urgencyScore, 5);
    expect(card.vulnerablePeople, contains('grandfather'));
    expect(card.hazards, contains('water'));
  });

  test('offline fallback keeps unstated fields as unknown', () {
    final card = ExtractionService.extractOfflineFallback(
      'Please send help near Deccan.',
    );
    expect(card.numberOfPeople, 'unknown');
    expect(card.injuries, 'unknown');
    expect(card.hazards, 'unknown');
  });

  test('offline fallback recognises Hindi landmark via PlaceMatcher', () {
    final card = ExtractionService.extractOfflineFallback(
      'कोथरूड डिपो के पास 2 लोग फंसे हैं। एक महिला घायल है।',
    );
    expect(card.locationText, 'Kothrud Depot');
    expect(card.numberOfPeople, '2');
    expect(card.overallColor, TriageColor.orange);
  });
}
