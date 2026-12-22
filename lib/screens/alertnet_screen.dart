import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../models/incident.dart';
import '../services/alertnet_service.dart';
import '../services/place_matcher.dart';
import '../widgets/triage_badge.dart';

/// SIMULATED AlertNet screen.
///
/// Clearly labelled SIMULATED everywhere:
/// - Does NOT send real push notifications or SMS.
/// - Uses fake anonymised subscriber data.
/// - Uses the REAL Haversine distance formula to find opted-in subscribers within 5 km.
/// - Enforces a privacy check (no survivor details) and authorised coordinator approval.
class AlertNetScreen extends StatefulWidget {
  const AlertNetScreen({super.key});

  @override
  State<AlertNetScreen> createState() => _AlertNetScreenState();
}

class _AlertNetScreenState extends State<AlertNetScreen> {
  final _messageCtrl = TextEditingController(
    text:
        'SIMULATED SAFETY ALERT: Flooding reported near Shivajinagar Bridge. Please avoid low-lying roads and move to higher ground. Call 112 for emergencies.',
  );
  final _coordinatorCtrl = TextEditingController(text: 'Auth-Coord-01');
  final _mapController = MapController();

  double _centerLat = 18.5250;
  double _centerLng = 73.8567;
  bool _coordinatorApproved = false;
  final List<SimulatedAlertLog> _dispatchLog = [];

  void _setCenter(double lat, double lng) {
    setState(() {
      _centerLat = lat;
      _centerLng = lng;
    });
    _mapController.move(LatLng(lat, lng), 11.7);
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    _coordinatorCtrl.dispose();
    super.dispose();
  }

  void _simulateSend(List<SubscriberMatch> eligible, List<String> privacyWarnings) {
    final msg = _messageCtrl.text.trim();
    if (msg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write a safety message first.')),
      );
      return;
    }
    if (privacyWarnings.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Blocked: Remove potential survivor details before sending.'),
        ),
      );
      return;
    }
    if (!_coordinatorApproved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('An authorised coordinator must approve this alert first.'),
        ),
      );
      return;
    }

    setState(() {
      _dispatchLog.insert(
        0,
        SimulatedAlertLog(
          id: 'SIM-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
          message: msg,
          centerLat: _centerLat,
          centerLng: _centerLng,
          radiusKm: AlertNetService.alertRadiusKm,
          recipientCount: eligible.length,
          approvedBy: _coordinatorCtrl.text.trim().isEmpty
              ? 'Authorised Coordinator'
              : _coordinatorCtrl.text.trim(),
          approvedAt: DateTime.now(),
        ),
      );
      _coordinatorApproved = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'SIMULATED ONLY: Preview logged for ${eligible.length} fake opted-in subscriber(s). No real alert sent.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matches = AlertNetService.findMatches(
      centerLat: _centerLat,
      centerLng: _centerLng,
    );
    final eligible = matches.where((m) => m.eligibleToReceive).toList();
    final privacyWarnings = AlertNetService.checkPrivacy(_messageCtrl.text);
    final timeFmt = DateFormat('HH:mm:ss');

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Prominent SIMULATED banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFE65100),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Icon(Icons.science, color: Colors.white),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'SIMULATED AlertNet — No real alerts, SMS, or push notifications are sent. All subscribers below are FAKE demo entries.',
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

        // Quick centre selector
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            const Text('Alert centre (tap map or pick):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ActionChip(
              label: const Text('Shivajinagar'),
              onPressed: () => _setCenter(18.5308, 73.8475),
            ),
            ActionChip(
              label: const Text('Pune Centre'),
              onPressed: () =>
                  _setCenter(PlaceMatcher.demoCenterLat, PlaceMatcher.demoCenterLng),
            ),
            ActionChip(
              label: const Text('Kothrud'),
              onPressed: () => _setCenter(18.5074, 73.8077),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // OpenStreetMap with 5 km Haversine circle
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 250,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: LatLng(_centerLat, _centerLng),
                initialZoom: 11.7,
                onTap: (_, point) {
                  setState(() {
                    _centerLat = point.latitude;
                    _centerLng = point.longitude;
                  });
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.voicerescue.alertnet',
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: LatLng(_centerLat, _centerLng),
                      radius: AlertNetService.alertRadiusKm * 1000,
                      useRadiusInMeter: true,
                      color: const Color(0xFFE65100).withValues(alpha: 0.16),
                      borderColor: const Color(0xFFE65100),
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(_centerLat, _centerLng),
                      width: 34,
                      height: 34,
                      child: const Icon(
                        Icons.campaign,
                        color: Color(0xFFE65100),
                        size: 32,
                      ),
                    ),
                    for (final m in matches)
                      Marker(
                        point: LatLng(m.subscriber.lat, m.subscriber.lng),
                        width: 24,
                        height: 24,
                        child: Tooltip(
                          message:
                              '${m.subscriber.alias} · ${m.distanceKm.toStringAsFixed(2)} km · ${m.subscriber.optedIn ? 'Opted in' : 'Opted out'}',
                          child: Icon(
                            Icons.person_pin_circle,
                            size: 24,
                            color: m.eligibleToReceive
                                ? const Color(0xFF1B873F)
                                : m.withinRadius
                                    ? Colors.grey
                                    : Colors.blueGrey.shade300,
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
        Wrap(
          spacing: 8,
          children: [
            StatusTag(
              label: '5 KM CIRCLE (REAL HAVERSINE)',
              isSimulated: false,
            ),
            StatusTag(
              label: '${eligible.length} FAKE SUBSCRIBERS MATCH',
              isSimulated: true,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Safety message composer
        TextField(
          controller: _messageCtrl,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Safety message (SIMULATED — never include survivor details)',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        if (privacyWarnings.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.red.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Privacy Guard Blocked Sending:',
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFC62828)),
                ),
                for (final w in privacyWarnings)
                  Text('• $w', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),

        // Outgoing message preview
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.orange.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PREVIEW — Message that WOULD go out (SIMULATED):',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(_messageCtrl.text.trim(), style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Authorised coordinator approval
        TextField(
          controller: _coordinatorCtrl,
          decoration: const InputDecoration(
            labelText: 'Authorised Coordinator ID',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _coordinatorApproved,
          onChanged: (v) => setState(() => _coordinatorApproved = v ?? false),
          title: const Text(
            'I confirm this SIMULATED safety alert contains NO survivor details and is approved for preview dispatch.',
            style: TextStyle(fontSize: 12.5),
          ),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE65100),
            minimumSize: const Size.fromHeight(46),
          ),
          onPressed: () => _simulateSend(eligible, privacyWarnings),
          icon: const Icon(Icons.campaign),
          label: Text('Simulate Alert to ${eligible.length} Opted-In Subscriber(s)'),
        ),

        // Fake subscriber list
        const SizedBox(height: 18),
        const Text(
          'Fake Subscribers (Haversine distance from alert centre)',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 6),
        for (final m in matches)
          Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 6),
            color: m.eligibleToReceive ? Colors.green.shade50 : Colors.grey.shade100,
            child: ListTile(
              dense: true,
              leading: Icon(
                m.eligibleToReceive
                    ? Icons.notifications_active
                    : Icons.notifications_off,
                color: m.eligibleToReceive ? const Color(0xFF1B873F) : Colors.grey,
              ),
              title: Text('${m.subscriber.alias} · ${m.subscriber.neighbourhood}'),
              subtitle: Text(
                '${m.distanceKm.toStringAsFixed(2)} km away · '
                '${m.subscriber.optedIn ? 'Opted in' : 'Opted OUT'}',
              ),
              trailing: Text(
                m.eligibleToReceive
                    ? 'WOULD RECEIVE'
                    : !m.subscriber.optedIn
                        ? 'OPTED OUT'
                        : 'OUTSIDE 5 KM',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: m.eligibleToReceive ? const Color(0xFF1B873F) : Colors.blueGrey,
                ),
              ),
            ),
          ),

        // Simulated dispatch log
        if (_dispatchLog.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Simulated Dispatch Log (no real pushes sent)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 6),
          for (final entry in _dispatchLog)
            Card(
              elevation: 0,
              color: Colors.amber.shade50,
              child: ListTile(
                dense: true,
                title: Text(
                  '${entry.id} · ${entry.recipientCount} fake subscriber(s) · Approved by ${entry.approvedBy}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
                subtitle: Text(
                  '${timeFmt.format(entry.approvedAt)} — "${entry.message}"',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
