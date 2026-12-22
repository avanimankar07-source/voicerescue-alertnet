import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/incident.dart';
import '../services/audio_service.dart';
import '../services/extraction_service.dart';
import '../services/geocoder_service.dart';
import '../services/haversine.dart';
import '../services/incident_repository.dart';
import '../services/location_service.dart';
import '../services/offline_queue_service.dart';
import '../services/place_matcher.dart';
import '../services/speech_service.dart';
import '../services/triage_rules.dart';
import '../theme/command_theme.dart';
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

class _SurvivorScreenState extends State<SurvivorScreen>
    with SingleTickerProviderStateMixin {
  final _textController = TextEditingController();
  final _speechService = SpeechService();
  final _audioService = AudioService();
  final _locationService = LocationService();
  final _geocoderService = GeocoderService();

  late final AnimationController _pulseCtrl;

  String _selectedLanguage = 'en-IN';
  bool _isListening = false;
  bool _isExtracting = false;
  bool _isSending = false;
  bool _simulateOffline = false;
  bool _sosHovered = false;

  String? _statusMessage;
  String? _lastAudioPath;
  int? _lastAudioDuration;
  GpsResult? _gpsResult;
  RescueCard? _previewCard;
  bool _readBackConfirmed = false;
  String? _sentNotice;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _textController.dispose();
    _speechService.stopListening();
    _speechService.stopSpeaking();
    _audioService.dispose();
    super.dispose();
  }

  void _syncListeningAnimation(bool listening) {
    if (listening) {
      if (!_pulseCtrl.isAnimating) {
        _pulseCtrl.repeat();
      }
    } else {
      _pulseCtrl.stop();
      _pulseCtrl.reset();
    }
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speechService.stopListening();
      final recorded = await _audioService.stopRecording();
      _syncListeningAnimation(false);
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
    _syncListeningAnimation(stt.started);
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

    var loc = PlaceMatcher.resolve(
      gpsLat: _gpsResult?.lat,
      gpsLng: _gpsResult?.lng,
      namedLocationText: card.locationText,
    );

    // If offline PlaceMatcher did not recognise the named place and we are online,
    // try the free OpenStreetMap Nominatim geocoder as a fallback.
    if (loc.matchedPlace == null && !_simulateOffline) {
      final onlinePlace = await _geocoderService.lookupOnline(card.locationText);
      if (onlinePlace != null) {
        final hasGps = _gpsResult?.lat != null && _gpsResult?.lng != null;
        if (hasGps) {
          final distKm = haversineDistanceKm(
            lat1: _gpsResult!.lat!,
            lng1: _gpsResult!.lng!,
            lat2: onlinePlace.lat,
            lng2: onlinePlace.lng,
          );
          loc = LocationResolution(
            locationSource: 'gps',
            matchedPlace: onlinePlace,
            warning: distKm > PlaceMatcher.disagreementThresholdKm
                ? 'Location mismatch: GPS is ${distKm.toStringAsFixed(1)} km away from named place "${onlinePlace.name}". Verify location manually.'
                : null,
          );
        } else {
          loc = LocationResolution(
            locationSource: 'named_place',
            matchedPlace: onlinePlace,
            warning:
                'No GPS fix. Using online geocoder match "${onlinePlace.name}" — verify accuracy.',
          );
        }
      }
    }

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

    const allowedStatuses = {
      'unknown',
      'stable',
      'conscious_needs_help',
      'unconscious',
    };

    final peopleCtrl = TextEditingController(text: current.numberOfPeople);
    final locCtrl = TextEditingController(text: current.locationText);
    final injCtrl = TextEditingController(text: current.injuries);
    final vulnCtrl = TextEditingController(text: current.vulnerablePeople);
    final hazCtrl = TextEditingController(text: current.hazards);

    final personStatuses = current.people.map((p) {
      final normalized = p.reportedStatus.trim().toLowerCase();
      return allowedStatuses.contains(normalized) ? normalized : 'unknown';
    }).toList();
    final personNoteCtrls = current.people
        .map((p) => TextEditingController(text: p.conditionNote))
        .toList();

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Fix Understood Details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: peopleCtrl,
                  decoration: const InputDecoration(labelText: 'Number of people'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(labelText: 'Location / landmark'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: injCtrl,
                  decoration: const InputDecoration(labelText: 'Injuries'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: vulnCtrl,
                  decoration: const InputDecoration(labelText: 'Vulnerable people'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hazCtrl,
                  decoration: const InputDecoration(labelText: 'Hazards'),
                ),
                if (current.people.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'People status',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Triage colour is always recalculated by safety rules after saving.',
                    style: TextStyle(fontSize: 11, color: CommandTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < current.people.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: CommandTheme.bgSecondary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: CommandTheme.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            current.people[i].label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue: personStatuses[i],
                            isExpanded: true,
                            dropdownColor: CommandTheme.bgSecondary,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'unknown',
                                child: Text('Unknown (Grey)'),
                              ),
                              DropdownMenuItem(
                                value: 'stable',
                                child: Text('Stable (Green)'),
                              ),
                              DropdownMenuItem(
                                value: 'conscious_needs_help',
                                child: Text('Conscious, needs help (Orange)'),
                              ),
                              DropdownMenuItem(
                                value: 'unconscious',
                                child: Text('Unconscious (Red)'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setDialogState(() => personStatuses[i] = value);
                            },
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: personNoteCtrls[i],
                            decoration: const InputDecoration(
                              labelText: 'Condition note',
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (updated == true && mounted) {
      final updatedPeople = <PersonTriage>[
        for (var i = 0; i < current.people.length; i++)
          current.people[i].copyWith(
            reportedStatus: personStatuses[i],
            conditionNote: personNoteCtrls[i].text.trim().isEmpty
                ? 'unknown'
                : personNoteCtrls[i].text.trim(),
          ),
      ];
      final fixed = TriageRules.applyRules(
        current.copyWith(
          numberOfPeople: peopleCtrl.text.trim().isEmpty ? 'unknown' : peopleCtrl.text.trim(),
          locationText: locCtrl.text.trim().isEmpty ? 'unknown' : locCtrl.text.trim(),
          injuries: injCtrl.text.trim().isEmpty ? 'unknown' : injCtrl.text.trim(),
          vulnerablePeople: vulnCtrl.text.trim().isEmpty ? 'unknown' : vulnCtrl.text.trim(),
          hazards: hazCtrl.text.trim().isEmpty ? 'unknown' : hazCtrl.text.trim(),
          people: updatedPeople,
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
    for (final ctrl in personNoteCtrls) {
      ctrl.dispose();
    }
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
      children: [
        CommandContainer(
          maxWidth: 860,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: CommandTheme.commandPanelDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Prominent emergency disclaimer banner
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        CommandTheme.deepRed.withValues(alpha: 0.7),
                        const Color(0xFF280306),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: CommandTheme.emergencyRed),
                  ),
                  child: const Row(
                    children: [
                      Icon(LucideIcons.triangleAlert, color: Colors.white, size: 18),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'PROTOTYPE ONLY — For real emergencies, call 112 immediately.',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Language & online/offline pills
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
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
                      avatar: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _simulateOffline
                              ? CommandTheme.warningOrange
                              : CommandTheme.successGreen,
                        ),
                      ),
                      label: Text(_simulateOffline ? 'No-signal test ON' : 'Online'),
                      selected: _simulateOffline,
                      selectedColor: CommandTheme.warningOrange.withValues(alpha: 0.25),
                      onSelected: (v) => setState(() => _simulateOffline = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Central Hero SOS + Horizontal Red Waveform
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: CommandTheme.emergencyRed.withValues(
                        alpha: _isListening ? 0.65 : 0.25,
                      ),
                    ),
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: 0.95,
                      colors: [
                        CommandTheme.emergencyRed.withValues(
                          alpha: _isListening ? 0.24 : 0.12,
                        ),
                        CommandTheme.bgMain.withValues(alpha: 0.95),
                      ],
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 68,
                              child: _isListening
                                  ? AnimatedBuilder(
                                      animation: _pulseCtrl,
                                      builder: (context, _) => CustomPaint(
                                        painter: _HorizontalWavePainter(
                                          progress: _pulseCtrl.value,
                                          mirror: true,
                                          active: true,
                                        ),
                                      ),
                                    )
                                  : CustomPaint(
                                      painter: _HorizontalWavePainter(
                                        progress: 0.25,
                                        mirror: true,
                                        active: false,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          MouseRegion(
                            onEnter: (_) => setState(() => _sosHovered = true),
                            onExit: (_) => setState(() => _sosHovered = false),
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: _toggleListening,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 150),
                                scale: _sosHovered ? 1.04 : 1.0,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  width: 126,
                                  height: 126,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: _isListening
                                          ? const [
                                              Color(0xFFE11D48),
                                              CommandTheme.deepRed,
                                            ]
                                          : const [
                                              CommandTheme.emergencyRed,
                                              CommandTheme.deepRed,
                                            ],
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.5),
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: CommandTheme.emergencyRed.withValues(
                                          alpha: _isListening ? 0.7 : 0.45,
                                        ),
                                        blurRadius: _isListening ? 32 : 22,
                                        spreadRadius: _isListening ? 5 : 2,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        _isListening
                                            ? LucideIcons.square
                                            : LucideIcons.mic,
                                        color: Colors.white,
                                        size: 34,
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        _isListening ? 'STOP SOS' : 'TAP SOS',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 68,
                              child: _isListening
                                  ? AnimatedBuilder(
                                      animation: _pulseCtrl,
                                      builder: (context, _) => CustomPaint(
                                        painter: _HorizontalWavePainter(
                                          progress: _pulseCtrl.value,
                                          mirror: false,
                                          active: true,
                                        ),
                                      ),
                                    )
                                  : CustomPaint(
                                      painter: _HorizontalWavePainter(
                                        progress: 0.25,
                                        mirror: false,
                                        active: false,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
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
                const SizedBox(height: 12),

                // Transcript / text input
                TextField(
                  controller: _textController,
                  maxLines: 3,
                  style: const TextStyle(color: CommandTheme.textMain, fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'Describe the emergency (voice transcript or type)',
                    hintText: _selectedLanguage == 'hi-IN'
                        ? 'उदाहरण: पुल के पास 3 लोग हैं, एक व्यक्ति बेहोश है...'
                        : 'Example: 3 people near Shivajinagar bridge, one unconscious, water rising...',
                    alignLabelWithHint: true,
                    suffixIcon: IconButton(
                      tooltip: _isListening ? 'Stop voice' : 'Start voice',
                      onPressed: _toggleListening,
                      icon: Icon(
                        _isListening ? LucideIcons.square : LucideIcons.mic,
                        color: CommandTheme.emergencyRed,
                        size: 18,
                      ),
                    ),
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
                const SizedBox(height: 10),

                // GPS + Create Rescue Card row
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _fetchGps,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        side: BorderSide(
                          color: _gpsResult?.hasFix == true
                              ? CommandTheme.successGreen
                              : CommandTheme.borderSubtle,
                        ),
                      ),
                      icon: Icon(
                        LucideIcons.locateFixed,
                        size: 16,
                        color: _gpsResult?.hasFix == true
                            ? CommandTheme.successGreen
                            : CommandTheme.emergencyRed,
                      ),
                      label: Text(_gpsResult?.hasFix == true ? 'GPS Ready' : 'Get GPS'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: const LinearGradient(
                            colors: [
                              CommandTheme.emergencyRed,
                              CommandTheme.deepRed,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: CommandTheme.emergencyRed.withValues(alpha: 0.35),
                              blurRadius: 14,
                            ),
                          ],
                        ),
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: _isExtracting ? null : _extractCard,
                          icon: _isExtracting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(LucideIcons.sparkles, size: 17),
                          label: Text(
                            _isExtracting ? 'Creating Card...' : 'Create Rescue Card',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                if (_statusMessage != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.volume2,
                        size: 14,
                        color: CommandTheme.textSecondary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: CommandTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                if (_lastAudioPath != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Original voice saved locally (${_lastAudioDuration ?? 0}s): $_lastAudioPath',
                    style: const TextStyle(
                      fontSize: 11,
                      color: CommandTheme.textSecondary,
                    ),
                  ),
                ],

                // Structured card preview + read-back confirmation
                if (_previewCard != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CommandTheme.bgSecondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: CommandTheme.borderRed),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.volume2,
                              color: CommandTheme.emergencyRed,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Read-Back Confirmation',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: CommandTheme.textMain,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Play read-back aloud',
                              onPressed: () => _speechService.speakReadBack(
                                _previewCard!.buildReadBackSummary(),
                                language: _selectedLanguage,
                              ),
                              icon: const Icon(
                                LucideIcons.volume2,
                                color: CommandTheme.emergencyRed,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          _previewCard!.buildReadBackSummary(),
                          style: const TextStyle(
                            fontSize: 13,
                            color: CommandTheme.textMain,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _readBackConfirmed
                                    ? CommandTheme.successGreen.withValues(alpha: 0.22)
                                    : CommandTheme.bgCard,
                                foregroundColor: _readBackConfirmed
                                    ? CommandTheme.successGreen
                                    : CommandTheme.textMain,
                              ),
                              onPressed: () => setState(() => _readBackConfirmed = true),
                              icon: Icon(
                                _readBackConfirmed
                                    ? LucideIcons.circleCheck
                                    : LucideIcons.thumbsUp,
                                size: 15,
                              ),
                              label: Text(_readBackConfirmed ? 'Confirmed' : 'Yes, Correct'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _editPreviewCard,
                              icon: const Icon(LucideIcons.pencil, size: 15),
                              label: const Text('Fix Details'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  RescueCardView(card: _previewCard!),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _simulateOffline
                          ? CommandTheme.bgSecondary
                          : CommandTheme.successGreen,
                      foregroundColor:
                          _simulateOffline ? CommandTheme.textMain : const Color(0xFF052E16),
                      minimumSize: const Size.fromHeight(46),
                    ),
                    onPressed: _isSending ? null : _sendToRescuers,
                    icon: Icon(
                      _simulateOffline ? LucideIcons.hardDriveDownload : LucideIcons.send,
                      size: 17,
                    ),
                    label: Text(
                      _simulateOffline
                          ? 'Save to Offline Queue (No Signal)'
                          : 'Send Card to Rescuers',
                    ),
                  ),
                ],

                if (_sentNotice != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: CommandTheme.successGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: CommandTheme.successGreen.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      _sentNotice!,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        color: CommandTheme.textMain,
                      ),
                    ),
                  ),
                ],

                // Offline queue panel
                StreamBuilder<List<QueuedSosRequest>>(
                  stream: widget.offlineQueue.watchQueue(),
                  builder: (context, snapshot) {
                    final queue = snapshot.data ?? [];
                    if (queue.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CommandTheme.bgSecondary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: CommandTheme.warningOrange.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.cloudOff,
                                color: CommandTheme.warningOrange,
                                size: 17,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Offline Queue (${queue.length} saved on device)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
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
                                icon: const Icon(LucideIcons.refreshCw, size: 15),
                                label: const Text('Retry'),
                              ),
                            ],
                          ),
                          for (final item in queue)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '• ${item.id}: "${item.transcript}"',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: CommandTheme.textSecondary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Draws horizontal red audio waveform bars flanking the SOS button.
class _HorizontalWavePainter extends CustomPainter {
  final double progress;
  final bool mirror;
  final bool active;

  _HorizontalWavePainter({
    required this.progress,
    required this.mirror,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const barCount = 14;
    final paint = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    final spacing = size.width / barCount;
    final centerY = size.height / 2;

    for (var i = 0; i < barCount; i++) {
      final idx = mirror ? (barCount - 1 - i) : i;
      // Taper height toward outer edge like a command-center waveform.
      final envelope = 1.0 - (idx / barCount) * 0.65;
      final wave = active
          ? (math.sin(progress * 2 * math.pi + idx * 0.75) + 1) / 2
          : (math.sin(idx * 0.9) + 1) / 2;
      final halfH = (4.0 + wave * 20.0) * envelope;

      paint.color = CommandTheme.emergencyRed.withValues(
        alpha: active ? (0.45 + wave * 0.5) : 0.45 * envelope + 0.15,
      );

      final x = i * spacing + spacing / 2;
      canvas.drawLine(
        Offset(x, centerY - halfH),
        Offset(x, centerY + halfH),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HorizontalWavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}
