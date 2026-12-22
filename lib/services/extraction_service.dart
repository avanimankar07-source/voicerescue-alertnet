import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/incident.dart';
import 'triage_rules.dart';

/// Calls the VoiceRescue backend proxy (never Gemini directly from the app!).
///
/// Configure the backend URL at build/run time:
///   flutter run --dart-define=API_BASE_URL=http://localhost:3000
///
/// If API_BASE_URL is empty, offline, or returns broken/incomplete JSON:
/// - Broken/incomplete JSON -> fills missing fields with "unknown" instead of failing.
/// - Offline/no backend -> returns a clearly labelled rule-based fallback card
///   (`extractionSource = 'offline_fallback'`).
class ExtractionService {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  final http.Client _client;

  ExtractionService({http.Client? client}) : _client = client ?? http.Client();

  bool get hasBackendConfigured => apiBaseUrl.trim().isNotEmpty;

  Future<({RescueCard card, bool usedRemoteBackend, String? notice})>
      extractCard({
    required String transcript,
    required String language,
  }) async {
    final cleanText = transcript.trim();
    if (cleanText.isEmpty) {
      final emptyCard = TriageRules.applyRules(
        const RescueCard(
          numberOfPeople: 'unknown',
          locationText: 'unknown',
          people: [],
          injuries: 'unknown',
          vulnerablePeople: 'unknown',
          hazards: 'unknown',
          missingInfo: ['No emergency message provided'],
          overallColor: TriageColor.grey,
          urgencyScore: 3,
          urgencyReasons: ['Empty message — cannot determine situation.'],
          extractionSource: 'offline_fallback',
          hadParseWarning: true,
        ),
      );
      return (
        card: emptyCard,
        usedRemoteBackend: false,
        notice: 'Empty message — showing unknown fields.',
      );
    }

    if (!hasBackendConfigured) {
      final fallback = extractOfflineFallback(cleanText);
      return (
        card: fallback,
        usedRemoteBackend: false,
        notice:
            'SIMULATED AI: No API_BASE_URL configured. Using local keyword preview (set --dart-define=API_BASE_URL=... for live Gemini).',
      );
    }

    try {
      final base = apiBaseUrl.endsWith('/')
          ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
          : apiBaseUrl;
      final uri = Uri.parse('$base/api/extract');

      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'text': cleanText,
              'language': language,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        final fallback = extractOfflineFallback(cleanText);
        return (
          card: fallback,
          usedRemoteBackend: false,
          notice:
              'Backend returned HTTP ${response.statusCode}. Showing local offline fallback preview.',
        );
      }

      final card = parseBackendResponseBody(response.body);
      return (
        card: card,
        usedRemoteBackend: true,
        notice: card.hadParseWarning
            ? 'AI response was incomplete or broken — missing fields set to "unknown".'
            : null,
      );
    } catch (_) {
      final fallback = extractOfflineFallback(cleanText);
      return (
        card: fallback,
        usedRemoteBackend: false,
        notice:
            'Could not reach AI backend (offline or server stopped). Saved/previewed with local fallback.',
      );
    }
  }

  /// Safely parses raw backend JSON into a rule-verified [RescueCard].
  /// Never throws on broken or incomplete JSON — fills missing values with "unknown".
  static RescueCard parseBackendResponseBody(String rawBody) {
    var hadWarning = false;
    Map<String, dynamic> cardJson = {};
    var source = 'gemini';

    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map) {
        if (decoded['source'] is String) {
          source = decoded['source'] as String;
        }
        final inner = decoded['card'];
        if (inner is Map) {
          cardJson = Map<String, dynamic>.from(inner);
        } else {
          hadWarning = true;
          cardJson = Map<String, dynamic>.from(decoded);
        }
      } else {
        hadWarning = true;
      }
    } catch (_) {
      hadWarning = true;
    }

    String safeField(String key) {
      final v = cardJson[key];
      if (v == null) {
        hadWarning = true;
        return 'unknown';
      }
      final s = v.toString().trim();
      if (s.isEmpty) {
        hadWarning = true;
        return 'unknown';
      }
      return s;
    }

    final rawPeople = cardJson['people'];
    final people = <PersonTriage>[];
    if (rawPeople is List) {
      for (var i = 0; i < rawPeople.length; i++) {
        final item = rawPeople[i];
        if (item is Map) {
          final label = item['label']?.toString().trim();
          final status = item['reported_status']?.toString().trim() ?? 'unknown';
          final note = item['condition_note']?.toString().trim() ?? 'unknown';
          people.add(
            TriageRules.classifyPerson(
              label: (label == null || label.isEmpty) ? 'Person ${i + 1}' : label,
              reportedStatus: status,
              conditionNote: note,
            ),
          );
        } else {
          hadWarning = true;
        }
      }
    } else if (rawPeople != null) {
      hadWarning = true;
    }

    final missingInfo = cardJson['missing_info'] is List
        ? (cardJson['missing_info'] as List)
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    final aiReasons = cardJson['ai_urgency_reasons'] is List
        ? (cardJson['ai_urgency_reasons'] as List)
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    final rawUrgency = cardJson['ai_suggested_urgency'];
    final aiUrgency = rawUrgency is num ? rawUrgency.round() : null;

    final rawCard = RescueCard(
      numberOfPeople: safeField('number_of_people'),
      locationText: safeField('location_text'),
      people: people,
      injuries: safeField('injuries'),
      vulnerablePeople: safeField('vulnerable_people'),
      hazards: safeField('hazards'),
      missingInfo: missingInfo,
      overallColor: TriageColor.grey,
      urgencyScore: 3,
      aiSuggestedUrgency: aiUrgency,
      urgencyReasons: aiReasons,
      extractionSource: source,
      hadParseWarning: hadWarning,
    );

    // ALWAYS run the deterministic rule layer on top of AI output.
    return TriageRules.applyRules(rawCard);
  }

  /// Clearly labelled local keyword parser used ONLY when offline or when
  /// the Gemini backend is not configured yet. Strictly prefers "unknown"
  /// over guessing.
  static RescueCard extractOfflineFallback(String text) {
    final lower = text.toLowerCase();

    // 1. Number of people (digit or simple word).
    var countText = 'unknown';
    final digitMatch = RegExp(
      r'\b(\d{1,2})\s*(people|persons|log|लोग|adults|children|kids|of us|men|women|family)\b',
    ).firstMatch(lower);
    if (digitMatch != null) {
      countText = digitMatch.group(1)!;
    } else {
      const words = {
        'one ': '1',
        'two ': '2',
        'three ': '3',
        'four ': '4',
        'five ': '5',
        'six ': '6',
        'ek ': '1',
        'do ': '2',
        'teen ': '3',
        'char ': '4',
        'एक ': '1',
        'दो ': '2',
        'तीन ': '3',
        'चार ': '4',
      };
      for (final entry in words.entries) {
        if (lower.contains(entry.key)) {
          countText = entry.value;
          break;
        }
      }
    }

    // 2. Named location phrase.
    var locationText = 'unknown';
    final locMatch = RegExp(
      r'\b(?:near|at|outside|behind|opposite|by)\s+([a-z0-9\s\-]{3,35})',
      caseSensitive: false,
    ).firstMatch(text);
    if (locMatch != null) {
      locationText = locMatch
          .group(1)!
          .split(RegExp(r'[,.!;]'))
          .first
          .trim();
    } else if (lower.contains('bridge') || lower.contains('पुल')) {
      locationText = 'bridge';
    } else if (lower.contains('station') || lower.contains('स्टेशन')) {
      locationText = 'railway station';
    } else if (lower.contains('shivajinagar')) {
      locationText = 'Shivajinagar';
    } else if (lower.contains('kothrud')) {
      locationText = 'Kothrud';
    } else if (lower.contains('swargate')) {
      locationText = 'Swargate';
    } else if (lower.contains('deccan')) {
      locationText = 'Deccan Gymkhana';
    } else if (lower.contains('hinjewadi')) {
      locationText = 'Hinjewadi';
    } else if (lower.contains('mumbai')) {
      locationText = 'Mumbai';
    } else if (lower.contains('delhi')) {
      locationText = 'Delhi';
    } else if (lower.contains('nagpur')) {
      locationText = 'Nagpur';
    }

    // 3. Injuries.
    final foundInjuries = <String>[];
    for (final k in [
      'bleeding',
      'broken leg',
      'broken arm',
      'fracture',
      'burn',
      'head injury',
      'injured',
      'trapped',
      'घायल',
      'खून',
      'चोट',
    ]) {
      if (lower.contains(k)) foundInjuries.add(k);
    }
    final injuries =
        foundInjuries.isEmpty ? 'unknown' : foundInjuries.join(', ');

    // 4. Vulnerable people.
    final foundVuln = <String>[];
    for (final k in [
      'child',
      'children',
      'baby',
      'kid',
      'elderly',
      'old man',
      'old woman',
      'grandmother',
      'grandfather',
      'pregnant',
      'disabled',
      'wheelchair',
      'बच्चा',
      'बच्चे',
      'बुजुर्ग',
      'गर्भवती',
    ]) {
      if (lower.contains(k)) foundVuln.add(k);
    }
    final vulnerable = foundVuln.isEmpty ? 'unknown' : foundVuln.join(', ');

    // 5. Hazards.
    final foundHazards = <String>[];
    for (final k in [
      'fire',
      'smoke',
      'gas leak',
      'flood',
      'rising water',
      'water',
      'collapse',
      'debris',
      'landslide',
      'live wire',
      'आग',
      'धुआं',
      'गैस',
      'बाढ़',
      'पानी',
    ]) {
      if (lower.contains(k)) foundHazards.add(k);
    }
    final hazards = foundHazards.isEmpty ? 'unknown' : foundHazards.join(', ');

    // 6. Per-person entries (only what is explicitly stated).
    final people = <PersonTriage>[];
    final hasUnconscious = lower.contains('unconscious') ||
        lower.contains('unresponsive') ||
        lower.contains('not waking') ||
        lower.contains('passed out') ||
        lower.contains('behosh') ||
        lower.contains('बेहोश');
    final hasNeedsHelp = lower.contains('injured') ||
        lower.contains('bleeding') ||
        lower.contains('trapped') ||
        lower.contains('broken') ||
        lower.contains('pain') ||
        lower.contains('help') ||
        lower.contains('ghayal') ||
        lower.contains('घायल') ||
        lower.contains('फंसे');
    final hasStable = lower.contains('stable') ||
        lower.contains('safe') ||
        lower.contains('unhurt') ||
        lower.contains('fine') ||
        lower.contains('theek') ||
        lower.contains('ठीक') ||
        lower.contains('सुरक्षित');

    if (hasUnconscious) {
      people.add(
        TriageRules.classifyPerson(
          label: 'Person (unconscious)',
          reportedStatus: 'unconscious',
          conditionNote: 'unconscious reported in message',
        ),
      );
    }
    if (hasNeedsHelp) {
      people.add(
        TriageRules.classifyPerson(
          label: 'Person (needs help)',
          reportedStatus: 'conscious_needs_help',
          conditionNote: injuries == 'unknown' ? 'needs help' : injuries,
        ),
      );
    }
    if (hasStable) {
      people.add(
        TriageRules.classifyPerson(
          label: 'Person (stable)',
          reportedStatus: 'stable',
          conditionNote: 'reported stable',
        ),
      );
    }

    // If the message gave a headcount higher than classified entries, mark the
    // remaining people as UNKNOWN (forced grey!).
    final parsedCount = int.tryParse(countText);
    if (people.isEmpty) {
      people.add(
        TriageRules.classifyPerson(
          label: countText == 'unknown' ? 'Person(s)' : 'Group ($countText)',
          reportedStatus: 'unknown',
          conditionNote: 'unknown',
        ),
      );
    } else if (parsedCount != null && parsedCount > people.length) {
      final remaining = parsedCount - people.length;
      people.add(
        TriageRules.classifyPerson(
          label: 'Other $remaining ${remaining == 1 ? 'person' : 'people'}',
          reportedStatus: 'unknown',
          conditionNote: 'condition not stated',
        ),
      );
    }

    final rawCard = RescueCard(
      numberOfPeople: countText,
      locationText: locationText,
      people: people,
      injuries: injuries,
      vulnerablePeople: vulnerable,
      hazards: hazards,
      missingInfo: const [],
      overallColor: TriageColor.grey,
      urgencyScore: 3,
      aiSuggestedUrgency: null,
      urgencyReasons: const [
        'Offline fallback parser used (no live Gemini backend connected).'
      ],
      extractionSource: 'offline_fallback',
      hadParseWarning: false,
    );

    return TriageRules.applyRules(rawCard);
  }
}
