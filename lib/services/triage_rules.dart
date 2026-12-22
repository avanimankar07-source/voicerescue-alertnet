import '../models/incident.dart';

/// Deterministic rule engine for survivor triage colour and urgency score.
///
/// CORE SAFETY RULE:
/// - Colour ALWAYS comes from fixed rules in this file, NEVER from AI opinion.
/// - If a person's condition is not stated or ambiguous, FORCE grey.
/// - A human rescuer still reviews every report.
class TriageRules {
  static final List<String> _unconsciousKeywords = [
    'unconscious',
    'unresponsive',
    'not waking',
    'not breathing',
    'passed out',
    'fainted',
    'collapsed',
    'behosh',
    'बेहोश',
    'सांस नहीं',
    'नहीं उठ',
  ];

  static final List<String> _needsHelpKeywords = [
    'injured',
    'bleeding',
    'blood',
    'trapped',
    'stuck',
    'broken',
    'fracture',
    'burn',
    'pain',
    'help',
    'hurt',
    'cannot move',
    'cant move',
    'can\'t move',
    'chest pain',
    'dizzy',
    'breathing hard',
    'ghayal',
    'fansa',
    'madad',
    'घायल',
    'खून',
    'फंस',
    'फंसे',
    'मदद',
    'दर्द',
    'चोट',
  ];

  static final List<String> _stableKeywords = [
    'stable',
    'fine',
    'okay',
    'ok ',
    'unhurt',
    'safe',
    'no injury',
    'not injured',
    'alright',
    'theek',
    'surakshit',
    'ठीक',
    'सुरक्षित',
  ];

  static final List<String> _severeHazardKeywords = [
    'fire',
    'gas leak',
    'smoke',
    'collapse',
    'flood',
    'rising water',
    'landslide',
    'electric',
    'live wire',
    'aag',
    'baadh',
    'आग',
    'गैस',
    'बाढ़',
    'धुआं',
    'मलबे',
  ];

  /// Classifies one person using fixed rules.
  /// Any missing/unknown/contradictory condition is FORCED to Grey.
  static PersonTriage classifyPerson({
    required String label,
    required String reportedStatus,
    required String conditionNote,
  }) {
    final status = reportedStatus.trim().toLowerCase();
    final note = conditionNote.trim().toLowerCase();
    final noteIsMissing = note.isEmpty || note == 'unknown';

    // Check explicit unconscious signals first (highest priority).
    if (status == 'unconscious' || _containsAny(note, _unconsciousKeywords)) {
      return PersonTriage(
        label: label.trim().isEmpty ? 'Person' : label.trim(),
        reportedStatus: 'unconscious',
        conditionNote: noteIsMissing ? 'unconsciousness reported' : conditionNote.trim(),
        triageColor: TriageColor.red,
        ruleReason: 'Rule: Unconsciousness keyword/status reported → RED',
      );
    }

    // Check explicit conscious-needs-help signals.
    if (status == 'conscious_needs_help' || _containsAny(note, _needsHelpKeywords)) {
      return PersonTriage(
        label: label.trim().isEmpty ? 'Person' : label.trim(),
        reportedStatus: 'conscious_needs_help',
        conditionNote: noteIsMissing ? 'needs help' : conditionNote.trim(),
        triageColor: TriageColor.orange,
        ruleReason: 'Rule: Conscious and needs help/injured → ORANGE',
      );
    }

    // Check explicit stable signals (ONLY if not negated by injury/unconscious).
    final explicitlyStable =
        status == 'stable' || _containsAny(' $note ', _stableKeywords);
    if (explicitlyStable && !note.contains('not stable') && !note.contains('not ok')) {
      return PersonTriage(
        label: label.trim().isEmpty ? 'Person' : label.trim(),
        reportedStatus: 'stable',
        conditionNote: noteIsMissing ? 'reported stable' : conditionNote.trim(),
        triageColor: TriageColor.green,
        ruleReason: 'Rule: Explicitly reported stable → GREEN',
      );
    }

    // Force GREY whenever condition is not stated or ambiguous.
    return PersonTriage(
      label: label.trim().isEmpty ? 'Person' : label.trim(),
      reportedStatus: 'unknown',
      conditionNote: noteIsMissing ? 'unknown' : conditionNote.trim(),
      triageColor: TriageColor.grey,
      ruleReason: 'Rule: Condition not clearly stated → forced GREY',
    );
  }

  /// Picks the highest-priority overall colour across all people in a card.
  /// Empty people list -> GREY (never assume green!).
  static TriageColor computeOverallColor(List<PersonTriage> people) {
    if (people.isEmpty) return TriageColor.grey;
    var best = people.first.triageColor;
    for (final p in people.skip(1)) {
      if (p.triageColor.severityRank > best.severityRank) {
        best = p.triageColor;
      }
    }
    return best;
  }

  /// Computes a transparent 1–5 urgency score using rules + AI suggestion.
  /// Returns both the final score and human-readable reasons.
  static ({int score, List<String> reasons}) computeUrgency({
    required TriageColor overallColor,
    required String numberOfPeople,
    required String injuries,
    required String vulnerablePeople,
    required String hazards,
    required int? aiSuggestedUrgency,
    required List<String> aiReasons,
  }) {
    final reasons = <String>[];
    var score = 1;

    switch (overallColor) {
      case TriageColor.red:
        score = 5;
        reasons.add('Rule: Unconsciousness reported (minimum urgency 5).');
      case TriageColor.orange:
        score = 3;
        reasons.add('Rule: Person conscious and needs help (base urgency 3).');
      case TriageColor.grey:
        score = 3;
        reasons.add('Rule: Condition unknown — treated cautiously (base urgency 3).');
      case TriageColor.green:
        score = 1;
        reasons.add('Rule: Reported stable (base urgency 1).');
    }

    final hazardsLower = hazards.toLowerCase();
    if (hazardsLower != 'unknown' && hazardsLower.isNotEmpty) {
      if (_containsAny(hazardsLower, _severeHazardKeywords)) {
        score = _clamp1to5(score + 1);
        reasons.add('Rule: Active hazard mentioned ($hazards).');
      }
    }

    final vulnLower = vulnerablePeople.toLowerCase();
    if (vulnLower != 'unknown' && vulnLower.isNotEmpty) {
      score = _clamp1to5(score + 1);
      reasons.add('Rule: Vulnerable person(s) present ($vulnerablePeople).');
    }

    final parsedCount = int.tryParse(numberOfPeople.trim());
    if (parsedCount != null && parsedCount >= 4) {
      score = _clamp1to5(score + 1);
      reasons.add('Rule: Multiple people involved ($parsedCount).');
    }

    final injLower = injuries.toLowerCase();
    if (injLower != 'unknown' && injLower.isNotEmpty && score < 3) {
      score = 3;
      reasons.add('Rule: Injuries reported ($injuries).');
    }

    // Include AI suggestion transparently (it can raise urgency or add context,
    // but can never lower a rule-enforced critical score below the rule floor).
    if (aiSuggestedUrgency != null) {
      final clampedAi = _clamp1to5(aiSuggestedUrgency);
      if (clampedAi > score) {
        score = clampedAi;
        reasons.add('AI suggested higher urgency ($clampedAi/5).');
      } else if (clampedAi < score) {
        reasons.add(
          'AI suggested $clampedAi/5, kept at $score/5 by safety rules.',
        );
      }
    }

    for (final r in aiReasons) {
      if (r.trim().isNotEmpty && !reasons.contains(r.trim())) {
        reasons.add('AI note: ${r.trim()}');
      }
    }

    return (score: _clamp1to5(score), reasons: reasons);
  }

  /// Applies the full rule layer to any card (whether from Gemini, fallback, or manual edit).
  static RescueCard applyRules(RescueCard card) {
    final normalizedPeople = card.people.isEmpty
        ? [
            // If no individual people were listed, ensure at least 1 GREY card entry
            // so the report never accidentally defaults to green.
            classifyPerson(
              label: card.numberOfPeople == 'unknown'
                  ? 'Reported person(s)'
                  : 'Group (${card.numberOfPeople})',
              reportedStatus: 'unknown',
              conditionNote: card.injuries == 'unknown' ? 'unknown' : card.injuries,
            ),
          ]
        : card.people
            .map(
              (p) => classifyPerson(
                label: p.label,
                reportedStatus: p.reportedStatus,
                conditionNote: p.conditionNote,
              ),
            )
            .toList();

    final overall = computeOverallColor(normalizedPeople);
    final urgency = computeUrgency(
      overallColor: overall,
      numberOfPeople: card.numberOfPeople,
      injuries: card.injuries,
      vulnerablePeople: card.vulnerablePeople,
      hazards: card.hazards,
      aiSuggestedUrgency: card.aiSuggestedUrgency,
      aiReasons: card.urgencyReasons
          .where((r) => !r.startsWith('Rule:') && !r.startsWith('AI note:') && !r.startsWith('AI suggested'))
          .toList(),
    );

    final missing = List<String>.from(card.missingInfo);
    if (card.locationText == 'unknown' &&
        !missing.any((m) => m.toLowerCase().contains('location'))) {
      missing.add('Exact location or nearby landmark');
    }
    if (card.numberOfPeople == 'unknown' &&
        !missing.any((m) => m.toLowerCase().contains('people'))) {
      missing.add('Number of people affected');
    }
    if (normalizedPeople.any((p) => p.triageColor == TriageColor.grey) &&
        !missing.any((m) => m.toLowerCase().contains('condition'))) {
      missing.add('Condition of person(s) marked unknown/grey');
    }

    return card.copyWith(
      people: normalizedPeople,
      overallColor: overall,
      urgencyScore: urgency.score,
      urgencyReasons: urgency.reasons,
      missingInfo: missing,
    );
  }

  static bool _containsAny(String haystack, List<String> needles) {
    for (final raw in needles) {
      final n = raw.trim();
      if (n.isEmpty) continue;
      final isAscii = RegExp(r'^[a-z0-9\s\x27]+$').hasMatch(n);
      if (isAscii) {
        final pattern = RegExp(r'\b' + RegExp.escape(n) + r'\b');
        if (pattern.hasMatch(haystack)) return true;
      } else {
        if (haystack.contains(n)) return true;
      }
    }
    return false;
  }

  static int _clamp1to5(int value) {
    if (value < 1) return 1;
    if (value > 5) return 5;
    return value;
  }
}
