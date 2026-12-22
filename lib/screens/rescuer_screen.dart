import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/incident.dart';
import '../services/incident_repository.dart';
import '../services/place_matcher.dart';
import '../theme/command_theme.dart';
import '../widgets/rescue_card_view.dart';
import '../widgets/triage_badge.dart';

class RescuerScreen extends StatefulWidget {
  final IncidentRepository repository;

  const RescuerScreen({super.key, required this.repository});

  @override
  State<RescuerScreen> createState() => _RescuerScreenState();
}

class _RescuerScreenState extends State<RescuerScreen> {
  final _mapController = MapController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<void>? _playerCompleteSub;
  String? _playingIncidentId;
  TriageColor? _filterColor;
  bool _onlyUnverified = false;
  bool _showDemoIncidents = true;
  final _verifierNameCtrl = TextEditingController(text: 'Coordinator-1');

  @override
  void initState() {
    super.initState();
    _playerCompleteSub = _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() => _playingIncidentId = null);
      }
    });
  }

  @override
  void dispose() {
    _playerCompleteSub?.cancel();
    _audioPlayer.dispose();
    _verifierNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleAudioPlayback(IncidentReport report) async {
    final path = report.localAudioPath;
    if (path == null || path.trim().isEmpty) return;

    try {
      if (_playingIncidentId == report.id) {
        await _audioPlayer.stop();
        if (mounted) setState(() => _playingIncidentId = null);
        return;
      }

      await _audioPlayer.stop();
      final isWebUrl = kIsWeb ||
          path.startsWith('blob:') ||
          path.startsWith('http://') ||
          path.startsWith('https://');
      final source = isWebUrl ? UrlSource(path) : DeviceFileSource(path);
      await _audioPlayer.play(source);
      if (mounted) setState(() => _playingIncidentId = report.id);
    } catch (e) {
      debugPrint('Audio playback error: $e');
      if (!mounted) return;
      setState(() => _playingIncidentId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not play this voice recording. It may be unavailable on this device or browser tab.',
          ),
        ),
      );
    }
  }

  Future<void> _verifyIncident(IncidentReport report) async {
    final name = _verifierNameCtrl.text.trim().isEmpty
        ? 'Coordinator'
        : _verifierNameCtrl.text.trim();
    await widget.repository.verifyIncident(report.id, name);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Marked ${report.id} as human-reviewed by $name.')),
    );
  }

  void _focusMap(IncidentReport report) {
    if (!report.hasMapPoint) return;
    _mapController.move(
      LatLng(report.effectiveLat!, report.effectiveLng!),
      13.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd MMM, HH:mm');
    final isWide = MediaQuery.of(context).size.width >= 760;

    return StreamBuilder<List<IncidentReport>>(
      stream: widget.repository.watchIncidents(),
      builder: (context, snapshot) {
        final all = snapshot.data ?? [];
        final demoCount = all.where((r) => r.id.startsWith('DEMO-')).length;
        final visiblePool = _showDemoIncidents
            ? all
            : all.where((r) => !r.id.startsWith('DEMO-')).toList();
        final filtered = visiblePool.where((r) {
          if (_filterColor != null && r.card.overallColor != _filterColor) {
            return false;
          }
          if (_onlyUnverified && r.humanVerified) return false;
          return true;
        }).toList();

        final mapPoints = filtered.where((r) => r.hasMapPoint).toList();
        final initialCenter = mapPoints.isNotEmpty
            ? LatLng(mapPoints.first.effectiveLat!, mapPoints.first.effectiveLng!)
            : const LatLng(PlaceMatcher.demoCenterLat, PlaceMatcher.demoCenterLng);

        return ListView(
          children: [
            CommandContainer(
              maxWidth: 1080,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: CommandTheme.commandPanelDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sync status header
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusTag(
                          label: widget.repository.isFirebaseLive
                              ? 'FIREBASE LIVE SYNC'
                              : 'LOCAL DEMO SYNC (OFFLINE/NO FIREBASE)',
                          isSimulated: !widget.repository.isFirebaseLive,
                        ),
                        StatusTag(
                          label:
                              '${visiblePool.where((i) => !i.humanVerified).length} AWAITING HUMAN REVIEW',
                          isSimulated: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Wide interactive OpenStreetMap
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: isWide ? 245 : 220,
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: initialCenter,
                            initialZoom: 11.8,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.voicerescue.alertnet',
                            ),
                            MarkerLayer(
                              markers: [
                                for (final inc in mapPoints)
                                  Marker(
                                    point: LatLng(
                                      inc.effectiveLat!,
                                      inc.effectiveLng!,
                                    ),
                                    width: 42,
                                    height: 42,
                                    child: Tooltip(
                                      message:
                                          '${inc.id} · ${inc.card.overallColor.label} · ${inc.card.locationText}',
                                      child: Icon(
                                        Icons.location_pin,
                                        color: CommandTheme.colorForTriage(
                                          inc.card.overallColor,
                                        ),
                                        size: 40,
                                        shadows: const [
                                          Shadow(
                                            color: Colors.black87,
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                // Also show named-place pin if GPS and named place disagree
                                for (final inc in mapPoints)
                                  if (inc.locationWarning != null &&
                                      inc.gpsLat != null &&
                                      inc.namedPlaceLat != null &&
                                      inc.namedPlaceLng != null)
                                    Marker(
                                      point: LatLng(
                                        inc.namedPlaceLat!,
                                        inc.namedPlaceLng!,
                                      ),
                                      width: 34,
                                      height: 34,
                                      child: Tooltip(
                                        message:
                                            'Named place for ${inc.id}: ${inc.card.locationText}',
                                        child: const Icon(
                                          Icons.warning_amber_rounded,
                                          color: Colors.deepPurpleAccent,
                                          size: 28,
                                        ),
                                      ),
                                    ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Map: OpenStreetMap (free, no paid API key). Pins match rule-based triage colours. Purple triangle = disagreeing named place.',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: CommandTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Filters
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilterChip(
                            label: Text('All (${visiblePool.length})'),
                            selected: _filterColor == null,
                            onSelected: (_) => setState(() => _filterColor = null),
                          ),
                          const SizedBox(width: 6),
                          for (final c in [
                            TriageColor.red,
                            TriageColor.orange,
                            TriageColor.grey,
                            TriageColor.green,
                          ]) ...[
                            FilterChip(
                              avatar: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: CommandTheme.colorForTriage(c),
                                ),
                              ),
                              label: Text(
                                '${c.label} (${visiblePool.where((i) => i.card.overallColor == c).length})',
                              ),
                              selected: _filterColor == c,
                              selectedColor: CommandTheme.colorForTriage(c),
                              onSelected: (sel) =>
                                  setState(() => _filterColor = sel ? c : null),
                            ),
                            const SizedBox(width: 6),
                          ],
                          FilterChip(
                            label: const Text('Unverified only'),
                            selected: _onlyUnverified,
                            onSelected: (v) => setState(() => _onlyUnverified = v),
                          ),
                          if (demoCount > 0) ...[
                            const SizedBox(width: 6),
                            FilterChip(
                              label: Text('Show demo samples ($demoCount)'),
                              selected: _showDemoIncidents,
                              onSelected: (v) => setState(() => _showDemoIncidents = v),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (filtered.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No incidents match the selected filter.',
                            style: TextStyle(color: CommandTheme.textSecondary),
                          ),
                        ),
                      ),

                    for (final inc in filtered)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: CommandTheme.bgMain,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: CommandTheme.colorForTriage(inc.card.overallColor)
                                .withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Incident metadata bar
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${inc.id} · ${dateFmt.format(inc.createdAt)} · ${inc.language}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: CommandTheme.textMain,
                                    ),
                                  ),
                                ),
                                if (inc.hasMapPoint)
                                  TextButton.icon(
                                    onPressed: () => _focusMap(inc),
                                    icon: const Icon(
                                      LucideIcons.mapPin,
                                      size: 14,
                                      color: CommandTheme.emergencyRed,
                                    ),
                                    label: const Text(
                                      'Map',
                                      style: TextStyle(
                                        color: CommandTheme.emergencyRed,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),

                            if (inc.locationWarning != null)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.deepPurple.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.deepPurpleAccent.withValues(alpha: 0.55),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.triangleAlert,
                                      color: Colors.deepPurpleAccent,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        inc.locationWarning!,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: CommandTheme.textMain,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // Transcript & original voice note
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '"${inc.transcript}"',
                                    style: const TextStyle(
                                      fontStyle: FontStyle.italic,
                                      fontSize: 12.5,
                                      color: CommandTheme.textMain,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Location source: ${inc.locationSource.toUpperCase()}'
                                    '${inc.gpsLat != null ? ' · GPS ${inc.gpsLat!.toStringAsFixed(4)}, ${inc.gpsLng!.toStringAsFixed(4)}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: CommandTheme.textSecondary,
                                    ),
                                  ),
                                  if (inc.localAudioPath != null &&
                                      inc.localAudioPath!.trim().isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Row(
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () => _toggleAudioPlayback(inc),
                                            icon: Icon(
                                              _playingIncidentId == inc.id
                                                  ? LucideIcons.square
                                                  : LucideIcons.play,
                                              size: 14,
                                              color: CommandTheme.emergencyRed,
                                            ),
                                            label: Text(
                                              _playingIncidentId == inc.id
                                                  ? 'Stop'
                                                  : 'Play',
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              foregroundColor: CommandTheme.textMain,
                                              side: BorderSide(
                                                color: CommandTheme.emergencyRed
                                                    .withValues(alpha: 0.6),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Original voice (${inc.audioDurationSeconds ?? 0}s)',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: CommandTheme.textSecondary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            RescueCardView(card: inc.card),
                            const SizedBox(height: 8),

                            // Human review footer
                            Row(
                              children: [
                                if (inc.humanVerified)
                                  Expanded(
                                    child: Row(
                                      children: [
                                        const Icon(
                                          LucideIcons.badgeCheck,
                                          color: CommandTheme.successGreen,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Reviewed by ${inc.verifiedBy ?? 'Coordinator'}',
                                            style: const TextStyle(
                                              color: CommandTheme.successGreen,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  Expanded(
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: CommandTheme.bgSecondary,
                                        foregroundColor: CommandTheme.textMain,
                                        side: const BorderSide(
                                          color: CommandTheme.borderSubtle,
                                        ),
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                      ),
                                      onPressed: () => _verifyIncident(inc),
                                      icon: const Icon(
                                        LucideIcons.clipboardCheck,
                                        size: 16,
                                        color: CommandTheme.successGreen,
                                      ),
                                      label: const Text('Mark Human-Reviewed'),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
