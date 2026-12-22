import 'package:flutter/material.dart';

/// Fixed triage colour categories.
/// IMPORTANT: These are ALWAYS decided by deterministic rules in
/// `triage_rules.dart` — NEVER by the AI's opinion.
enum TriageColor {
  green,
  orange,
  red,
  grey;

  String get label {
    switch (this) {
      case TriageColor.green:
        return 'Green';
      case TriageColor.orange:
        return 'Orange';
      case TriageColor.red:
        return 'Red';
      case TriageColor.grey:
        return 'Grey';
    }
  }

  String get meaning {
    switch (this) {
      case TriageColor.green:
        return 'Reported stable';
      case TriageColor.orange:
        return 'Conscious, needs help';
      case TriageColor.red:
        return 'Unconsciousness reported';
      case TriageColor.grey:
        return 'Unknown';
    }
  }

  Color get color {
    switch (this) {
      case TriageColor.green:
        return const Color(0xFF1B873F);
      case TriageColor.orange:
        return const Color(0xFFD97706);
      case TriageColor.red:
        return const Color(0xFFC62828);
      case TriageColor.grey:
        return const Color(0xFF607D8B);
    }
  }

  int get severityRank {
    switch (this) {
      case TriageColor.red:
        return 4;
      case TriageColor.orange:
        return 3;
      case TriageColor.grey:
        return 2;
      case TriageColor.green:
        return 1;
    }
  }

  static TriageColor fromName(String? value) {
    switch (value?.toLowerCase()) {
      case 'red':
        return TriageColor.red;
      case 'orange':
        return TriageColor.orange;
      case 'green':
        return TriageColor.green;
      default:
        return TriageColor.grey;
    }
  }
}

/// One person extracted from the survivor's message.
class PersonTriage {
  final String label;
  final String reportedStatus; // stable | conscious_needs_help | unconscious | unknown
  final String conditionNote;
  final TriageColor triageColor;
  final String ruleReason;

  const PersonTriage({
    required this.label,
    required this.reportedStatus,
    required this.conditionNote,
    required this.triageColor,
    required this.ruleReason,
  });

  PersonTriage copyWith({
    String? label,
    String? reportedStatus,
    String? conditionNote,
    TriageColor? triageColor,
    String? ruleReason,
  }) {
    return PersonTriage(
      label: label ?? this.label,
      reportedStatus: reportedStatus ?? this.reportedStatus,
      conditionNote: conditionNote ?? this.conditionNote,
      triageColor: triageColor ?? this.triageColor,
      ruleReason: ruleReason ?? this.ruleReason,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'reported_status': reportedStatus,
        'condition_note': conditionNote,
        'triage_color': triageColor.name,
        'rule_reason': ruleReason,
      };

  factory PersonTriage.fromJson(Map<String, dynamic> json) {
    return PersonTriage(
      label: _safeUnknown(json['label']),
      reportedStatus: _safeUnknown(json['reported_status']),
      conditionNote: _safeUnknown(json['condition_note']),
      triageColor: TriageColor.fromName(json['triage_color']?.toString()),
      ruleReason: _safeUnknown(json['rule_reason']),
    );
  }
}

/// Structured emergency card generated from the survivor's message.
class RescueCard {
  final String numberOfPeople;
  final String locationText;
  final List<PersonTriage> people;
  final String injuries;
  final String vulnerablePeople;
  final String hazards;
  final List<String> missingInfo;
  final TriageColor overallColor;
  final int urgencyScore; // 1 to 5
  final int? aiSuggestedUrgency; // Raw AI suggestion (1 to 5) before rule checks
  final List<String> urgencyReasons;
  final String extractionSource; // 'gemini' | 'offline_fallback' | 'manual_edit'
  final bool hadParseWarning;

  const RescueCard({
    required this.numberOfPeople,
    required this.locationText,
    required this.people,
    required this.injuries,
    required this.vulnerablePeople,
    required this.hazards,
    required this.missingInfo,
    required this.overallColor,
    required this.urgencyScore,
    this.aiSuggestedUrgency,
    required this.urgencyReasons,
    required this.extractionSource,
    this.hadParseWarning = false,
  });

  bool get isSimulatedAi => extractionSource != 'gemini';

  RescueCard copyWith({
    String? numberOfPeople,
    String? locationText,
    List<PersonTriage>? people,
    String? injuries,
    String? vulnerablePeople,
    String? hazards,
    List<String>? missingInfo,
    TriageColor? overallColor,
    int? urgencyScore,
    int? aiSuggestedUrgency,
    List<String>? urgencyReasons,
    String? extractionSource,
    bool? hadParseWarning,
  }) {
    return RescueCard(
      numberOfPeople: numberOfPeople ?? this.numberOfPeople,
      locationText: locationText ?? this.locationText,
      people: people ?? this.people,
      injuries: injuries ?? this.injuries,
      vulnerablePeople: vulnerablePeople ?? this.vulnerablePeople,
      hazards: hazards ?? this.hazards,
      missingInfo: missingInfo ?? this.missingInfo,
      overallColor: overallColor ?? this.overallColor,
      urgencyScore: urgencyScore ?? this.urgencyScore,
      aiSuggestedUrgency: aiSuggestedUrgency ?? this.aiSuggestedUrgency,
      urgencyReasons: urgencyReasons ?? this.urgencyReasons,
      extractionSource: extractionSource ?? this.extractionSource,
      hadParseWarning: hadParseWarning ?? this.hadParseWarning,
    );
  }

  /// Generates the spoken/displayed read-back summary for the survivor.
  String buildReadBackSummary() {
    final peoplePart = numberOfPeople == 'unknown'
        ? 'an unknown number of people'
        : '$numberOfPeople ${numberOfPeople == '1' ? 'person' : 'people'}';
    final locPart = locationText == 'unknown'
        ? 'at an unknown location'
        : 'near $locationText';
    final injuryPart = injuries == 'unknown' ? '' : ', injuries: $injuries';
    return 'We understood: $peoplePart, $locPart$injuryPart. Correct?';
  }

  Map<String, dynamic> toJson() => {
        'number_of_people': numberOfPeople,
        'location_text': locationText,
        'people': people.map((p) => p.toJson()).toList(),
        'injuries': injuries,
        'vulnerable_people': vulnerablePeople,
        'hazards': hazards,
        'missing_info': missingInfo,
        'overall_color': overallColor.name,
        'urgency_score': urgencyScore,
        'ai_suggested_urgency': aiSuggestedUrgency,
        'urgency_reasons': urgencyReasons,
        'extraction_source': extractionSource,
        'had_parse_warning': hadParseWarning,
      };

  factory RescueCard.fromJson(Map<String, dynamic> json) {
    final rawPeople = json['people'];
    final peopleList = rawPeople is List
        ? rawPeople
            .whereType<Map>()
            .map((e) => PersonTriage.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <PersonTriage>[];

    return RescueCard(
      numberOfPeople: _safeUnknown(json['number_of_people']),
      locationText: _safeUnknown(json['location_text']),
      people: peopleList,
      injuries: _safeUnknown(json['injuries']),
      vulnerablePeople: _safeUnknown(json['vulnerable_people']),
      hazards: _safeUnknown(json['hazards']),
      missingInfo: _safeStringList(json['missing_info']),
      overallColor: TriageColor.fromName(json['overall_color']?.toString()),
      urgencyScore: _safeUrgency(json['urgency_score']) ?? 3,
      aiSuggestedUrgency: _safeUrgency(json['ai_suggested_urgency']),
      urgencyReasons: _safeStringList(json['urgency_reasons']),
      extractionSource: _safeUnknown(json['extraction_source']),
      hadParseWarning: json['had_parse_warning'] == true,
    );
  }
}

/// Complete incident record shared between Survivor and Rescuer views.
class IncidentReport {
  final String id;
  final String transcript;
  final String language; // e.g. en-IN, hi-IN
  final RescueCard card;
  final DateTime createdAt;
  final double? gpsLat;
  final double? gpsLng;
  final double? namedPlaceLat;
  final double? namedPlaceLng;
  final String? locationWarning;
  final String locationSource; // 'gps' | 'named_place' | 'unknown'
  final String? localAudioPath;
  final int? audioDurationSeconds;
  final bool humanVerified;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final String syncStatus; // 'synced' | 'queued_offline' | 'local_demo'

  const IncidentReport({
    required this.id,
    required this.transcript,
    required this.language,
    required this.card,
    required this.createdAt,
    this.gpsLat,
    this.gpsLng,
    this.namedPlaceLat,
    this.namedPlaceLng,
    this.locationWarning,
    required this.locationSource,
    this.localAudioPath,
    this.audioDurationSeconds,
    this.humanVerified = false,
    this.verifiedBy,
    this.verifiedAt,
    this.syncStatus = 'local_demo',
  });

  /// GPS first; if unavailable, fall back to the matched named place.
  double? get effectiveLat => gpsLat ?? namedPlaceLat;
  double? get effectiveLng => gpsLng ?? namedPlaceLng;
  bool get hasMapPoint => effectiveLat != null && effectiveLng != null;

  IncidentReport copyWith({
    bool? humanVerified,
    String? verifiedBy,
    DateTime? verifiedAt,
    String? syncStatus,
  }) {
    return IncidentReport(
      id: id,
      transcript: transcript,
      language: language,
      card: card,
      createdAt: createdAt,
      gpsLat: gpsLat,
      gpsLng: gpsLng,
      namedPlaceLat: namedPlaceLat,
      namedPlaceLng: namedPlaceLng,
      locationWarning: locationWarning,
      locationSource: locationSource,
      localAudioPath: localAudioPath,
      audioDurationSeconds: audioDurationSeconds,
      humanVerified: humanVerified ?? this.humanVerified,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'transcript': transcript,
        'language': language,
        'card': card.toJson(),
        'created_at': createdAt.toIso8601String(),
        'gps_lat': gpsLat,
        'gps_lng': gpsLng,
        'named_place_lat': namedPlaceLat,
        'named_place_lng': namedPlaceLng,
        'location_warning': locationWarning,
        'location_source': locationSource,
        'local_audio_path': localAudioPath,
        'audio_duration_seconds': audioDurationSeconds,
        'human_verified': humanVerified,
        'verified_by': verifiedBy,
        'verified_at': verifiedAt?.toIso8601String(),
        'sync_status': syncStatus,
      };

  factory IncidentReport.fromJson(Map<String, dynamic> json) {
    final cardRaw = json['card'];
    return IncidentReport(
      id: _safeUnknown(json['id']),
      transcript: _safeUnknown(json['transcript']),
      language: _safeUnknown(json['language']),
      card: cardRaw is Map
          ? RescueCard.fromJson(Map<String, dynamic>.from(cardRaw))
          : RescueCard.fromJson(const {}),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      gpsLat: (json['gps_lat'] as num?)?.toDouble(),
      gpsLng: (json['gps_lng'] as num?)?.toDouble(),
      namedPlaceLat: (json['named_place_lat'] as num?)?.toDouble(),
      namedPlaceLng: (json['named_place_lng'] as num?)?.toDouble(),
      locationWarning: json['location_warning']?.toString(),
      locationSource: _safeUnknown(json['location_source']),
      localAudioPath: json['local_audio_path']?.toString(),
      audioDurationSeconds: (json['audio_duration_seconds'] as num?)?.toInt(),
      humanVerified: json['human_verified'] == true,
      verifiedBy: json['verified_by']?.toString(),
      verifiedAt: DateTime.tryParse(json['verified_at']?.toString() ?? ''),
      syncStatus: _safeUnknown(json['sync_status']),
    );
  }
}

/// Fake subscriber record used ONLY inside the SIMULATED AlertNet feature.
class AlertSubscriber {
  final String id;
  final String alias; // Anonymised label, e.g. "Subscriber #104"
  final String neighbourhood;
  final double lat;
  final double lng;
  final bool optedIn;

  const AlertSubscriber({
    required this.id,
    required this.alias,
    required this.neighbourhood,
    required this.lat,
    required this.lng,
    required this.optedIn,
  });
}

/// Simulated AlertNet dispatch log item (never sends a real notification).
class SimulatedAlertLog {
  final String id;
  final String message;
  final double centerLat;
  final double centerLng;
  final double radiusKm;
  final int recipientCount;
  final String approvedBy;
  final DateTime approvedAt;

  const SimulatedAlertLog({
    required this.id,
    required this.message,
    required this.centerLat,
    required this.centerLng,
    required this.radiusKm,
    required this.recipientCount,
    required this.approvedBy,
    required this.approvedAt,
  });
}

/// Pending request saved locally while offline.
class QueuedSosRequest {
  final String id;
  final String transcript;
  final String language;
  final double? gpsLat;
  final double? gpsLng;
  final String? localAudioPath;
  final int? audioDurationSeconds;
  final DateTime savedAt;
  final String status; // 'pending' | 'failed'
  final String? lastError;

  const QueuedSosRequest({
    required this.id,
    required this.transcript,
    required this.language,
    this.gpsLat,
    this.gpsLng,
    this.localAudioPath,
    this.audioDurationSeconds,
    required this.savedAt,
    this.status = 'pending',
    this.lastError,
  });

  QueuedSosRequest copyWith({String? status, String? lastError}) =>
      QueuedSosRequest(
        id: id,
        transcript: transcript,
        language: language,
        gpsLat: gpsLat,
        gpsLng: gpsLng,
        localAudioPath: localAudioPath,
        audioDurationSeconds: audioDurationSeconds,
        savedAt: savedAt,
        status: status ?? this.status,
        lastError: lastError ?? this.lastError,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'transcript': transcript,
        'language': language,
        'gps_lat': gpsLat,
        'gps_lng': gpsLng,
        'local_audio_path': localAudioPath,
        'audio_duration_seconds': audioDurationSeconds,
        'saved_at': savedAt.toIso8601String(),
        'status': status,
        'last_error': lastError,
      };

  factory QueuedSosRequest.fromJson(Map<String, dynamic> json) =>
      QueuedSosRequest(
        id: _safeUnknown(json['id']),
        transcript: _safeUnknown(json['transcript']),
        language: _safeUnknown(json['language']),
        gpsLat: (json['gps_lat'] as num?)?.toDouble(),
        gpsLng: (json['gps_lng'] as num?)?.toDouble(),
        localAudioPath: json['local_audio_path']?.toString(),
        audioDurationSeconds: (json['audio_duration_seconds'] as num?)?.toInt(),
        savedAt: DateTime.tryParse(json['saved_at']?.toString() ?? '') ??
            DateTime.now(),
        status: _safeUnknown(json['status']) == 'unknown'
            ? 'pending'
            : _safeUnknown(json['status']),
        lastError: json['last_error']?.toString(),
      );
}

String _safeUnknown(dynamic value) {
  if (value == null) return 'unknown';
  final text = value.toString().trim();
  return text.isEmpty ? 'unknown' : text;
}

List<String> _safeStringList(dynamic value) {
  if (value is! List) return const [];
  return value.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
}

int? _safeUrgency(dynamic value) {
  if (value is num) {
    final rounded = value.round();
    if (rounded < 1) return 1;
    if (rounded > 5) return 5;
    return rounded;
  }
  return null;
}
