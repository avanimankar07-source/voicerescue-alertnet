import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/incident.dart';
import 'extraction_service.dart';
import 'incident_repository.dart';
import 'place_matcher.dart';

/// Persists SOS transcript requests locally when there is no signal or the
/// backend cannot be reached, and retries sending them when online again.
class OfflineQueueService {
  static const String _storageKey = 'voicerescue_offline_queue_v1';
  final _controller = StreamController<List<QueuedSosRequest>>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  List<QueuedSosRequest> _items = [];

  List<QueuedSosRequest> get items => List.unmodifiable(_items);
  Stream<List<QueuedSosRequest>> watchQueue() async* {
    yield List.unmodifiable(_items);
    yield* _controller.stream;
  }

  Future<void> init({
    required ExtractionService extractionService,
    required IncidentRepository repository,
  }) async {
    await _load();
    _connSub?.cancel();
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final hasNetwork = results.any((r) => r != ConnectivityResult.none);
      if (hasNetwork && _items.isNotEmpty) {
        syncAll(
          extractionService: extractionService,
          repository: repository,
        );
      }
    });
  }

  Future<void> enqueue(QueuedSosRequest req) async {
    _items.insert(0, req);
    await _persist();
    _emit();
  }

  Future<int> syncAll({
    required ExtractionService extractionService,
    required IncidentRepository repository,
  }) async {
    if (_items.isEmpty) return 0;
    var syncedCount = 0;
    final remaining = <QueuedSosRequest>[];

    for (final req in _items) {
      try {
        final result = await extractionService.extractCard(
          transcript: req.transcript,
          language: req.language,
        );
        final loc = PlaceMatcher.resolve(
          gpsLat: req.gpsLat,
          gpsLng: req.gpsLng,
          namedLocationText: result.card.locationText,
        );
        final report = IncidentReport(
          id: req.id,
          transcript: req.transcript,
          language: req.language,
          card: result.card,
          createdAt: req.savedAt,
          gpsLat: req.gpsLat,
          gpsLng: req.gpsLng,
          namedPlaceLat: loc.matchedPlace?.lat,
          namedPlaceLng: loc.matchedPlace?.lng,
          locationWarning: loc.warning,
          locationSource: loc.locationSource,
          localAudioPath: req.localAudioPath,
          audioDurationSeconds: req.audioDurationSeconds,
          syncStatus:
              repository.isFirebaseLive ? 'synced' : 'local_demo',
        );
        await repository.saveIncident(report);
        syncedCount++;
      } catch (e) {
        remaining.add(req.copyWith(status: 'failed', lastError: e.toString()));
      }
    }

    _items = remaining;
    await _persist();
    _emit();
    return syncedCount;
  }

  Future<void> remove(String id) async {
    _items.removeWhere((i) => i.id == id);
    await _persist();
    _emit();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        _items = decoded
            .whereType<Map>()
            .map((e) => QueuedSosRequest.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {
        _items = [];
      }
    }
    _emit();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_items.map((e) => e.toJson()).toList()),
    );
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_items));
    }
  }

  void dispose() {
    _connSub?.cancel();
    _controller.close();
  }
}
