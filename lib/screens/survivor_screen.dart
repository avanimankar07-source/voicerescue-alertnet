import 'package:flutter/material.dart';

import '../models/incident.dart';
import '../services/audio_service.dart';
import '../services/extraction_service.dart';
import '../services/incident_repository.dart';
import '../services/location_service.dart';
import '../services/offline_queue_service.dart';
import '../services/place_matcher.dart';
import '../services/speech_service.dart';
import '../services/triage_rules.dart';
import '../widgets/rescue_card_view.dart';
import '../widgets/triage_badge.dart';

class SurvivorScreen extends StatefulWidget {
  final ExtractionService extractionService;
  final IncidentRepository repository;
  final OfflineQueueService offlineQueue;

  const SurvivorScreen({
    super.key,
    required this.extractionService,
    required this.repository,
    required this.offlineQueue,
  });

  @override
  State<SurvivorScreen> createState() => _SurvivorScreenState();
}

class _SurvivorScreenState extends State<SurvivorScreen> {
  final _textController = TextEditingController();
  final _speechService = SpeechService();
  final _audioService = AudioService();
  final _locationService = LocationService();

  String _selectedLanguage = 'en-IN';
  bool _isListening = false;
  bool _isExtracting = false;
  bool _isSending = false;
  bool _simulateOffline = false;

  String? _statusMessage;
  String? _lastAudioPath;
  int? _lastAudioDuration;
  GpsResult? _gpsResult;
  RescueCard? _previewCard;
  bool _readBackConfirmed = false;
  String? _sentNotice;

  @override
  void dispose() {
    _textController.dispose();
    _speechService.stopListening();
    _speechService.stopSpeaking();
    _audioService.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speechService.stopListening();
      final recorded = await _audioService.stopRecording();
      setState(() {
        _isListening = false;
        _lastAudioPath = recorded.path;
        _lastAudioDuration = recorded.durationSeconds;
        _statusMessage = recorded.path != null
            ? 'Stopped. Original voice saved locally (${recorded.durationSeconds ?? 0}s).'
            : 'Stopped listening. Check the transcript and tap Create Rescue Card.';
      });
      return;
    }

    setState(() {
      _sentNotice = null;
      _previewCard = null;
      _readBackConfirmed = false;
    });

    final rec = await _audioService.startRecording();
    final stt = await _speechService.startListening(
      localeId: _selectedLanguage,
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() {
          _textController.text = text;
          _textController.selection = TextSelection.fromPosition(
            TextPosition(offset: _textController.text.length),
          );
        });
      },
    );

    if (!mounted) return;
    setState(() {
      _isListening = stt.started;
      _statusMessage = stt.started
          ? stt.message
          : '${stt.message ?? ''}${rec.message != null ? '\n${rec.message}' : ''}';
    });
  }

  Future<void> _fetchGps() async {
    setState(() => _statusMessage = 'Requesting device GPS location...');
    final gps = await _locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _gpsResult = gps;
      _statusMessage = gps.statusMessage;
    });
  }

  Future<void> _extractCard() async {
    final transcript = _textController.text.trim();
    if (transcript.isEmpty) {
      setState(() => _statusMessage = 'Please speak or type the emergency first.');
      return;
    }

    setState(() {
      _isExtracting = true;
      _sentNotice = null;
      _readBackConfirmed = false;
    });

    // Fetch GPS in the background if we don't have one yet.
    _gpsResult ??= await _locationService.getCurrentLocation();

    final result = await widget.extractionService.extractCard(
      transcript: transcript,
      language: _selectedLanguage,
    );

    if (!mounted) return;
    setState(() {
      _isExtracting = false;
      _previewCard = result.card;
      _statusMessage = result.notice ?? 'Structured card created from Gemini backend.';
    });

    await _speechService.speakReadBack(
      result.card.buildReadBackSummary(),
      language: _selectedLanguage,
    );
  }

  Future<void> _saveToOfflineQueue() async {
    final transcript = _textController.text.trim();
    if (transcript.isEmpty) return;

    final req = QueuedSosRequest(
      id: 'SOS-${DateTime.now().millisecondsSinceEpoch}',
      transcript: transcript,
      language: _selectedLanguage,
      gpsLat: _gpsResult?.lat,
      gpsLng: _gpsResult?.lng,
      localAudioPath: _lastAudioPath,
      audioDurationSeconds: _lastAudioDuration,
      savedAt: DateTime.now(),
    );
    await widget.offlineQueue.enqueue(req);
    if (!mounted) return;
    setState(() {
      _sentNotice =
          'No signal mode: Saved "${req.id}" locally on this device. It will send when connection returns.';
    });
  }

  Future<void> _sendToRescuers() async {
    final card = _previewCard;
    if (card == null) return;

    if (_simulateOffline) {
      await _saveToOfflineQueue();
      return;
    }

    setState(() => _isSending = true);

    final loc = PlaceMatcher.resolve(
      gpsLat: _gpsResult?.lat,
      gpsLng: _gpsResult?.lng,
      namedLocationText: card.locationText,
    );

    final report = IncidentReport(
      id: 'INC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      transcript: _textController.text.trim(),
      language: _selectedLanguage,
      card: card,
      createdAt: DateTime.now(),
      gpsLat: _gpsResult?.lat,
      gpsLng: _gpsResult?.lng,
      namedPlaceLat: loc.matchedPlace?.lat,
      namedPlaceLng: loc.matchedPlace?.lng,
      locationWarning: loc.warning,
      locationSource: loc.locationSource,
      localAudioPath: _lastAudioPath,
      audioDurationSeconds: _lastAudioDuration,
      syncStatus: widget.repository.isFirebaseLive ? 'synced' : 'local_demo',
    );

    await widget.repository.saveIncident(report);
    if (!mounted) return;
    setState(() {
      _isSending = false;
      _sentNotice =
          'Sent ${report.id} to Rescuer View (${widget.repository.isFirebaseLive ? 'Firebase live sync' : 'Local demo sync'}). Awaiting human review.';
    });
  }

  Future<void> _editPreviewCard() async {
    final current = _previewCard;
    if (current == null) return;

    final peopleCtrl = TextEditingController(text: current.numberOfPeople);
    final locCtrl = TextEditingController(text: current.locationText);
    final injCtrl = TextEditingController(text: current.injuries);
    final vulnCtrl = TextEditingController(text: current.vulnerablePeople);
    final hazCtrl = TextEditingController(text: current.hazards);

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Fix Understood Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: peopleCtrl, decoration: const InputDecoration(labelText: 'Number of people')),
              TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Location / landmark')),
              TextField(controller: injCtrl, decoration: const InputDecoration(labelText: 'Injuries')),
              TextField(controller: vulnCtrl, decoration: const InputDecoration(labelText: 'Vulnerable people')),
              TextField(controller: hazCtrl, decoration: const InputDecoration(labelText: 'Hazards')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (updated == true && mounted) {
      final fixed = TriageRules.applyRules(
        current.copyWith(
          numberOfPeople: peopleCtrl.text.trim().isEmpty ? 'unknown' : peopleCtrl.text.trim(),
          locationText: locCtrl.text.trim().isEmpty ? 'unknown' : locCtrl.text.trim(),
          injuries: injCtrl.text.trim().isEmpty ? 'unknown' : injCtrl.text.trim(),
          vulnerablePeople: vulnCtrl.text.trim().isEmpty ? 'unknown' : vulnCtrl.text.trim(),
          hazards: hazCtrl.text.trim().isEmpty ? 'unknown' : hazCtrl.text.trim(),
          extractionSource: 'manual_edit',
        ),
      );
      setState(() {
        _previewCard = fixed;
        _readBackConfirmed = true;
      });
    }

    peopleCtrl.dispose();
    locCtrl.dispose();
    injCtrl.dispose();
    vulnCtrl.dispose();
    hazCtrl.dispose();
  }

  void _fillSample(String lang, String text) {
    setState(() {
      _selectedLanguage = lang;
      _textController.text = text;
      _previewCard = null;
      _sentNotice = null;
      _readBackConfirmed = false;
      _statusMessage = 'Sample loaded. Tap "Create Rescue Card".';
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Prominent emergency disclaimer banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFC62828),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Icon(Icons.emergency, color: Colors.white, size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'PROTOTYPE ONLY — For real emergencies, call 112 immediately.',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Language & offline toggle row
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('English (en-IN)'),
              selected: _selectedLanguage == 'en-IN',
              onSelected: (_) => setState(() => _selectedLanguage = 'en-IN'),
            ),
            ChoiceChip(
              label: const Text('हिन्दी (hi-IN)'),
              selected: _selectedLanguage == 'hi-IN',
              onSelected: (_) => setState(() => _selectedLanguage = 'hi-IN'),
            ),
            FilterChip(
              avatar: Icon(
                _simulateOffline ? Icons.cloud_off : Icons.cloud_done,
                size: 16,
              ),
              label: Text(_simulateOffline ? 'No-signal test ON' : 'Online'),
              selected: _simulateOffline,
              onSelected: (v) => setState(() => _simulateOffline = v),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Big SOS Voice button
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: _toggleListening,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 138,
                  height: 138,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isListening
                        ? const Color(0xFF8E0000)
                        : const Color(0xFFD32F2F),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFD32F2F).withValues(alpha: _isListening ? 0.45 : 0.25),
                        blurRadius: _isListening ? 28 : 16,
                        spreadRadius: _isListening ? 6 : 2,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: 48,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isListening ? 'STOP SOS' : 'TAP SOS',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  StatusTag(
                    label: widget.extractionService.hasBackendConfigured
                        ? 'GEMINI BACKEND SET'
                        : 'SIMULATED AI FALLBACK',
                    isSimulated: !widget.extractionService.hasBackendConfigured,
                  ),
                  StatusTag(
                    label: widget.repository.isFirebaseLive
                        ? 'FIREBASE LIVE'
                        : 'LOCAL DEMO SYNC',
                    isSimulated: !widget.repository.isFirebaseLive,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Transcript / text input
        TextField(
          controller: _textController,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Describe the emergency (voice transcript or type)',
            hintText: _selectedLanguage == 'hi-IN'
                ? 'उदाहरण: पुल के पास 3 लोग हैं, एक व्यक्ति बेहोश है...'
                : 'Example: 3 people near Shivajinagar bridge, one unconscious, water rising...',
            border: const OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 8),

        // Quick demo samples
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ActionChip(
              label: const Text('Sample: EN Red'),
              onPressed: () => _fillSample(
                'en-IN',
                '3 people near Shivajinagar bridge. My grandfather is unconscious and flood water is rising. One child is crying.',
              ),
            ),
            ActionChip(
              label: const Text('Sample: HI Orange'),
              onPressed: () => _fillSample(
                'hi-IN',
                'कोथरूड डिपो के पास 2 लोग फंसे हैं। एक महिला घायल है।',
              ),
            ),
            ActionChip(
              label: const Text('Sample: Incomplete (Grey)'),
              onPressed: () => _fillSample(
                'en-IN',
                'Please send help near Deccan.',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // GPS + Extract buttons
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _fetchGps,
              icon: const Icon(Icons.my_location, size: 18),
              label: Text(_gpsResult?.hasFix == true ? 'GPS Ready' : 'Get GPS'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _isExtracting ? null : _extractCard,
                icon: _isExtracting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(_isExtracting ? 'Creating Card...' : 'Create Rescue Card'),
              ),
            ),
          ],
        ),

        if (_statusMessage != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.blueGrey.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(_statusMessage!, style: const TextStyle(fontSize: 12)),
          ),
        ],

        if (_lastAudioPath != null) ...[
          const SizedBox(height: 8),
          Text(
            'Original voice saved locally (${_lastAudioDuration ?? 0}s): $_lastAudioPath',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
          ),
        ],

        // Structured card preview + read-back confirmation
        if (_previewCard != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.indigo.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.record_voice_over, color: Colors.indigo),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Read-Back Confirmation',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Play read-back aloud',
                      onPressed: () => _speechService.speakReadBack(
                        _previewCard!.buildReadBackSummary(),
                        language: _selectedLanguage,
                      ),
                      icon: const Icon(Icons.volume_up),
                    ),
                  ],
                ),
                Text(
                  _previewCard!.buildReadBackSummary(),
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => setState(() => _readBackConfirmed = true),
                      icon: Icon(_readBackConfirmed ? Icons.check_circle : Icons.thumb_up),
                      label: Text(_readBackConfirmed ? 'Confirmed' : 'Yes, Correct'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _editPreviewCard,
                      icon: const Icon(Icons.edit),
                      label: const Text('Fix Details'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          RescueCardView(card: _previewCard!),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _simulateOffline
                  ? Colors.blueGrey.shade700
                  : const Color(0xFF1B873F),
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _isSending ? null : _sendToRescuers,
            icon: Icon(_simulateOffline ? Icons.save : Icons.send),
            label: Text(
              _simulateOffline
                  ? 'Save to Offline Queue (No Signal)'
                  : 'Send Card to Rescuers',
            ),
          ),
        ],

        if (_sentNotice != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.green.shade300),
            ),
            child: Text(_sentNotice!, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],

        // Offline queue panel
        const SizedBox(height: 18),
        StreamBuilder<List<QueuedSosRequest>>(
          stream: widget.offlineQueue.watchQueue(),
          builder: (context, snapshot) {
            final queue = snapshot.data ?? [];
            if (queue.isEmpty) {
              return const SizedBox.shrink();
            }
            return Card(
              color: Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.cloud_off, color: Colors.deepOrange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Offline Queue (${queue.length} saved on device)',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final count = await widget.offlineQueue.syncAll(
                              extractionService: widget.extractionService,
                              repository: widget.repository,
                            );
                            if (mounted) {
                              setState(() => _statusMessage = 'Synced $count queued report(s).');
                            }
                          },
                          icon: const Icon(Icons.sync, size: 18),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                    for (final item in queue)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '• ${item.id}: "${item.transcript}"',
                          style: const TextStyle(fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
