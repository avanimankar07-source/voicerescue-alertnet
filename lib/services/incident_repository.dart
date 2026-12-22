import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/incident.dart';
import 'triage_rules.dart';

/// Abstraction for live sync between the Survivor app and Rescuer view.
///
/// - When built with `--dart-define=USE_FIREBASE=true` and Firebase is configured
///   (`flutterfire configure`), uses real Cloud Firestore.
/// - Otherwise defaults to `LocalIncidentRepository` (persisted via
///   SharedPreferences and streamed in-memory) so the prototype runs immediately
///   and clearly labels itself as **LOCAL DEMO SYNC**.
abstract class IncidentRepository {
  bool get isFirebaseLive;
  Stream<List<IncidentReport>> watchIncidents();
  Future<void> saveIncident(IncidentReport report);
  Future<void> verifyIncident(String id, String verifiedBy);

  static Future<IncidentRepository> create() async {
    const useFirebase = bool.fromEnvironment('USE_FIREBASE', defaultValue: false);
    if (useFirebase) {
      try {
        await Firebase.initializeApp();
        return FirestoreIncidentRepository();
      } catch (e) {
        debugPrint('Firebase init failed, falling back to local demo sync: $e');
      }
    }
    final local = LocalIncidentRepository();
    await local.load();
    return local;
  }
}

class FirestoreIncidentRepository implements IncidentRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _collection = 'incidents';

  @override
  bool get isFirebaseLive => true;

  @override
  Stream<List<IncidentReport>> watchIncidents() {
    return _db
        .collection(_collection)
        .orderBy('created_at', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => IncidentReport.fromJson(doc.data()))
              .toList(),
        );
  }

  @override
  Future<void> saveIncident(IncidentReport report) async {
    final synced = report.copyWith(syncStatus: 'synced');
    await _db.collection(_collection).doc(report.id).set(synced.toJson());
  }

  @override
  Future<void> verifyIncident(String id, String verifiedBy) async {
    await _db.collection(_collection).doc(id).update({
      'human_verified': true,
      'verified_by': verifiedBy,
      'verified_at': DateTime.now().toIso8601String(),
    });
  }
}

class LocalIncidentRepository implements IncidentRepository {
  static const String _storageKey = 'voicerescue_demo_incidents_v1';
  final _controller = StreamController<List<IncidentReport>>.broadcast();
  List<IncidentReport> _items = [];

  @override
  bool get isFirebaseLive => false;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        _items = decoded
            .whereType<Map>()
            .map((e) => IncidentReport.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {
        _items = [];
      }
    }

    if (_items.isEmpty) {
      _items = _seedDemoIncidents();
      await _persist();
    }
    _emit();
  }

  @override
  Stream<List<IncidentReport>> watchIncidents() async* {
    yield List<IncidentReport>.unmodifiable(_sorted());
    yield* _controller.stream;
  }

  @override
  Future<void> saveIncident(IncidentReport report) async {
    final saved = report.copyWith(syncStatus: 'local_demo');
    _items.removeWhere((i) => i.id == saved.id);
    _items.insert(0, saved);
    await _persist();
    _emit();
  }

  @override
  Future<void> verifyIncident(String id, String verifiedBy) async {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx == -1) return;
    _items[idx] = _items[idx].copyWith(
      humanVerified: true,
      verifiedBy: verifiedBy,
      verifiedAt: DateTime.now(),
    );
    await _persist();
    _emit();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_items.map((e) => e.toJson()).toList()),
    );
  }

  List<IncidentReport> _sorted() {
    final copy = List<IncidentReport>.from(_items);
    copy.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return copy;
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List<IncidentReport>.unmodifiable(_sorted()));
    }
  }

  /// Clearly labelled sample incidents so judges see a populated map immediately.
  static List<IncidentReport> _seedDemoIncidents() {
    final now = DateTime.now();
    return [
      IncidentReport(
        id: 'DEMO-001',
        transcript:
            'DEMO SAMPLE: 3 people near Shivajinagar bridge. My grandfather is unconscious, water is rising fast. My sister has a bleeding leg.',
        language: 'en-IN',
        createdAt: now.subtract(const Duration(minutes: 14)),
        gpsLat: 18.5308,
        gpsLng: 73.8475,
        namedPlaceLat: 18.5308,
        namedPlaceLng: 73.8475,
        locationSource: 'gps',
        syncStatus: 'local_demo',
        card: TriageRules.applyRules(
          RescueCard(
            numberOfPeople: '3',
            locationText: 'Shivajinagar bridge',
            people: [
              TriageRules.classifyPerson(
                label: 'Grandfather',
                reportedStatus: 'unconscious',
                conditionNote: 'unconscious',
              ),
              TriageRules.classifyPerson(
                label: 'Sister',
                reportedStatus: 'conscious_needs_help',
                conditionNote: 'bleeding leg',
              ),
              TriageRules.classifyPerson(
                label: 'Caller',
                reportedStatus: 'unknown',
                conditionNote: 'unknown',
              ),
            ],
            injuries: 'bleeding leg',
            vulnerablePeople: 'elderly (grandfather)',
            hazards: 'rising flood water',
            missingInfo: ['Exact side of the bridge', 'Condition of caller'],
            overallColor: TriageColor.red,
            urgencyScore: 5,
            urgencyReasons: ['Sample demo incident for map preview'],
            extractionSource: 'offline_fallback',
          ),
        ),
      ),
      IncidentReport(
        id: 'DEMO-002',
        transcript:
            'DEMO SAMPLE: दो लोग कोथरूड डिपो के पास फंसे हैं। एक बच्चे को चोट लगी है।',
        language: 'hi-IN',
        createdAt: now.subtract(const Duration(minutes: 32)),
        gpsLat: 18.5074,
        gpsLng: 73.8077,
        namedPlaceLat: 18.5074,
        namedPlaceLng: 73.8077,
        locationSource: 'gps',
        syncStatus: 'local_demo',
        card: TriageRules.applyRules(
          RescueCard(
            numberOfPeople: '2',
            locationText: 'Kothrud Depot',
            people: [
              TriageRules.classifyPerson(
                label: 'Child',
                reportedStatus: 'conscious_needs_help',
                conditionNote: 'injured / trapped',
              ),
              TriageRules.classifyPerson(
                label: 'Adult',
                reportedStatus: 'unknown',
                conditionNote: 'unknown',
              ),
            ],
            injuries: 'child injured',
            vulnerablePeople: 'child',
            hazards: 'unknown',
            missingInfo: ['Type of injury', 'Active hazard near depot'],
            overallColor: TriageColor.orange,
            urgencyScore: 4,
            urgencyReasons: ['Sample Hindi demo incident'],
            extractionSource: 'offline_fallback',
          ),
        ),
      ),
      IncidentReport(
        id: 'DEMO-003',
        transcript:
            'DEMO SAMPLE: We are near Pune Railway Station, waiting for evacuation.',
        language: 'en-IN',
        createdAt: now.subtract(const Duration(minutes: 55)),
        gpsLat: 18.5913,
        gpsLng: 73.7389,
        namedPlaceLat: 18.5289,
        namedPlaceLng: 73.8744,
        locationSource: 'gps',
        locationWarning:
            'Location mismatch: GPS is 15.9 km away from named place "Pune Railway Station". Verify location manually.',
        syncStatus: 'local_demo',
        card: TriageRules.applyRules(
          RescueCard(
            numberOfPeople: 'unknown',
            locationText: 'Pune Railway Station',
            people: [
              TriageRules.classifyPerson(
                label: 'Reported group',
                reportedStatus: 'unknown',
                conditionNote: 'unknown',
              ),
            ],
            injuries: 'unknown',
            vulnerablePeople: 'unknown',
            hazards: 'unknown',
            missingInfo: ['Number of people', 'Medical condition'],
            overallColor: TriageColor.grey,
            urgencyScore: 3,
            urgencyReasons: ['Sample GPS mismatch demo incident'],
            extractionSource: 'offline_fallback',
          ),
        ),
      ),
    ];
  }
}
