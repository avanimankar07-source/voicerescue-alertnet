import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../models/incident.dart';
import '../services/incident_repository.dart';
import '../services/place_matcher.dart';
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
  TriageColor? _filterColor;
  bool _onlyUnverified = false;
  final _verifierNameCtrl = TextEditingController(text: 'Coordinator-1');

  @override
  void dispose() {
    _verifierNameCtrl.dispose();
    super.dispose();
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

    return StreamBuilder<List<IncidentReport>>(
      stream: widget.repository.watchIncidents(),
      builder: (context, snapshot) {
        final all = snapshot.data ?? [];
        final filtered = all.where((r) {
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
          padding: const EdgeInsets.all(14),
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
                  label: '${all.where((i) => !i.humanVerified).length} AWAITING HUMAN REVIEW',
                  isSimulated: true,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // OpenStreetMap with coloured incident pins
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 240,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: initialCenter,
                    initialZoom: 11.8,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.voicerescue.alertnet',
                    ),
                    MarkerLayer(
                      markers: [
                        for (final inc in mapPoints)
                          Marker(
                            point: LatLng(inc.effectiveLat!, inc.effectiveLng!),
                            width: 42,
                            height: 42,
                            child: Tooltip(
                              message:
                                  '${inc.id} · ${inc.card.overallColor.label} · ${inc.card.locationText}',
                              child: Icon(
                                Icons.location_pin,
                                color: inc.card.overallColor.color,
                                size: 40,
                                shadows: const [
                                  Shadow(color: Colors.black45, blurRadius: 4),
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
                              point: LatLng(inc.namedPlaceLat!, inc.namedPlaceLng!),
                              width: 34,
                              height: 34,
                              child: Tooltip(
                                message: 'Named place for ${inc.id}: ${inc.card.locationText}',
                                child: const Icon(
                                  Icons.warning_amber_rounded,
                                  color: Colors.deepPurple,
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
            Text(
              'Map: OpenStreetMap (free, no paid API key). Pins match rule-based triage colours. Purple triangle = disagreeing named place.',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),

            // Filters
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    label: Text('All (${all.length})'),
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
                      avatar: Icon(Icons.circle, size: 10, color: c.color),
                      label: Text(
                        '${c.label} (${all.where((i) => i.card.overallColor == c).length})',
                      ),
                      selected: _filterColor == c,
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
                ],
              ),
            ),
            const SizedBox(height: 10),

            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text('No incidents match the selected filter.'),
                ),
              ),

            for (final inc in filtered)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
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
                            ),
                          ),
                        ),
                        if (inc.hasMapPoint)
                          TextButton.icon(
                            onPressed: () => _focusMap(inc),
                            icon: const Icon(Icons.center_focus_strong, size: 16),
                            label: const Text('Map'),
                          ),
                      ],
                    ),

                    if (inc.locationWarning != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.deepPurple.shade300),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded, color: Colors.deepPurple),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                inc.locationWarning!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Transcript & original voice note
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '"${inc.transcript}"',
                            style: const TextStyle(
                              fontStyle: FontStyle.italic,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Location source: ${inc.locationSource.toUpperCase()}'
                            '${inc.gpsLat != null ? ' · GPS ${inc.gpsLat!.toStringAsFixed(4)}, ${inc.gpsLng!.toStringAsFixed(4)}' : ''}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                          ),
                          if (inc.localAudioPath != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Local voice recording saved (${inc.audioDurationSeconds ?? 0}s): ${inc.localAudioPath}',
                                style: const TextStyle(fontSize: 11, color: Colors.indigo),
                              ),
                            ),
                        ],
                      ),
                    ),

                    RescueCardView(card: inc.card),
                    const SizedBox(height: 6),

                    // Human review footer
                    Row(
                      children: [
                        if (inc.humanVerified)
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(Icons.verified, color: Color(0xFF1B873F), size: 20),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Reviewed by ${inc.verifiedBy ?? 'Coordinator'}',
                                    style: const TextStyle(
                                      color: Color(0xFF1B873F),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _verifyIncident(inc),
                              icon: const Icon(Icons.fact_check),
                              label: const Text('Mark Human-Reviewed'),
                            ),
                          ),
                      ],
                    ),
                    const Divider(height: 22),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
