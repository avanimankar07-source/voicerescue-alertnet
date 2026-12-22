import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/incident.dart';
import '../services/alertnet_service.dart';
import '../services/place_matcher.dart';
import '../theme/command_theme.dart';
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
    final isWide = MediaQuery.of(context).size.width >= 760;

    final isShivajinagar =
        (_centerLat - 18.5308).abs() < 0.001 && (_centerLng - 73.8475).abs() < 0.001;
    final isPuneCenter = (_centerLat - PlaceMatcher.demoCenterLat).abs() < 0.001 &&
        (_centerLng - PlaceMatcher.demoCenterLng).abs() < 0.001;
    final isKothrud =
        (_centerLat - 18.5074).abs() < 0.001 && (_centerLng - 73.8077).abs() < 0.001;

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
                // Prominent SIMULATED banner
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        CommandTheme.deepRed.withValues(alpha: 0.72),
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
                          'SIMULATED AlertNet — No real alerts, SMS, or push notifications are sent. All subscribers below are FAKE demo entries.',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Quick centre selector
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'Alert centre (tap map or pick):',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CommandTheme.textSecondary,
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Shivajinagar'),
                      selected: isShivajinagar,
                      onSelected: (_) => _setCenter(18.5308, 73.8475),
                    ),
                    ChoiceChip(
                      label: const Text('Pune Centre'),
                      selected: isPuneCenter,
                      onSelected: (_) => _setCenter(
                        PlaceMatcher.demoCenterLat,
                        PlaceMatcher.demoCenterLng,
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Kothrud'),
                      selected: isKothrud,
                      onSelected: (_) => _setCenter(18.5074, 73.8077),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Wide map with 5 km red Haversine circle
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: isWide ? 235 : 210,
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
                              color: CommandTheme.emergencyRed.withValues(alpha: 0.2),
                              borderColor: CommandTheme.emergencyRed,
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
                                Icons.location_pin,
                                color: CommandTheme.emergencyRed,
                                size: 34,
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
                                        ? CommandTheme.successGreen
                                        : m.withinRadius
                                            ? CommandTheme.triageGrey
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
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const StatusTag(
                      label: '5 KM CIRCLE (REAL HAVERSINE)',
                      isSimulated: false,
                    ),
                    StatusTag(
                      label: '${eligible.length} FAKE SUBSCRIBERS MATCH',
                      isSimulated: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Safety message composer
                TextField(
                  controller: _messageCtrl,
                  maxLines: 2,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: CommandTheme.textMain, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText:
                        'Safety message (SIMULATED — never include survivor details)',
                    alignLabelWithHint: true,
                  ),
                ),
                if (privacyWarnings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: CommandTheme.emergencyRed.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: CommandTheme.emergencyRed),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Privacy Guard Blocked Sending:',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: CommandTheme.emergencyRed,
                          ),
                        ),
                        for (final w in privacyWarnings)
                          Text(
                            '• $w',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: CommandTheme.textMain,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),

                // Outgoing message preview
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: CommandTheme.warningOrange.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: CommandTheme.warningOrange.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PREVIEW — Message that WOULD go out (SIMULATED):',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: CommandTheme.warningOrange,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _messageCtrl.text.trim(),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: CommandTheme.textMain,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Authorised coordinator approval
                if (isWide)
                  Row(
                    children: [
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: _coordinatorCtrl,
                          style: const TextStyle(color: CommandTheme.textMain, fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Authorised Coordinator ID',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Material(
                          type: MaterialType.transparency,
                          child: CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            activeColor: CommandTheme.emergencyRed,
                            checkColor: Colors.white,
                            value: _coordinatorApproved,
                            onChanged: (v) =>
                                setState(() => _coordinatorApproved = v ?? false),
                            title: const Text(
                              'I confirm this SIMULATED safety alert contains NO survivor details and is approved for preview dispatch.',
                              style: TextStyle(
                                fontSize: 12,
                                color: CommandTheme.textMain,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else ...[
                  TextField(
                    controller: _coordinatorCtrl,
                    style: const TextStyle(color: CommandTheme.textMain, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Authorised Coordinator ID',
                      isDense: true,
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeColor: CommandTheme.emergencyRed,
                      checkColor: Colors.white,
                      value: _coordinatorApproved,
                      onChanged: (v) =>
                          setState(() => _coordinatorApproved = v ?? false),
                      title: const Text(
                        'I confirm this SIMULATED safety alert contains NO survivor details and is approved for preview dispatch.',
                        style: TextStyle(fontSize: 12, color: CommandTheme.textMain),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),

                Container(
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
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size.fromHeight(44),
                    ),
                    onPressed: () => _simulateSend(eligible, privacyWarnings),
                    icon: const Icon(LucideIcons.megaphone, size: 17),
                    label: Text(
                      'Simulate Alert to ${eligible.length} Opted-In Subscriber(s)',
                    ),
                  ),
                ),

                // Fake subscriber list
                const SizedBox(height: 14),
                const Text(
                  'Fake Subscribers (Haversine distance from alert centre)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: CommandTheme.textMain,
                  ),
                ),
                const SizedBox(height: 6),
                for (final m in matches)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: m.eligibleToReceive
                          ? CommandTheme.successGreen.withValues(alpha: 0.14)
                          : CommandTheme.bgSecondary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: m.eligibleToReceive
                              ? CommandTheme.successGreen.withValues(alpha: 0.6)
                              : CommandTheme.borderSubtle,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          m.eligibleToReceive
                              ? LucideIcons.bellRing
                              : LucideIcons.bellOff,
                          color: m.eligibleToReceive
                              ? CommandTheme.successGreen
                              : CommandTheme.textSecondary,
                          size: 18,
                        ),
                        title: Text(
                          '${m.subscriber.alias} · ${m.subscriber.neighbourhood}',
                          style: const TextStyle(
                            color: CommandTheme.textMain,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          '${m.distanceKm.toStringAsFixed(2)} km away · '
                          '${m.subscriber.optedIn ? 'Opted in' : 'Opted OUT'}',
                          style: const TextStyle(
                            color: CommandTheme.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (m.eligibleToReceive
                                    ? CommandTheme.successGreen
                                    : CommandTheme.triageGrey)
                                .withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: (m.eligibleToReceive
                                      ? CommandTheme.successGreen
                                      : CommandTheme.triageGrey)
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            m.eligibleToReceive
                                ? 'WOULD RECEIVE'
                                : !m.subscriber.optedIn
                                    ? 'OPTED OUT'
                                    : 'OUTSIDE 5 KM',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: m.eligibleToReceive
                                  ? CommandTheme.successGreen
                                  : CommandTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Simulated dispatch log
                if (_dispatchLog.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Simulated Dispatch Log (no real pushes sent)',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: CommandTheme.textMain,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final entry in _dispatchLog)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Material(
                        color: CommandTheme.warningOrange.withValues(alpha: 0.1),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: CommandTheme.warningOrange.withValues(alpha: 0.45),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          dense: true,
                          title: Text(
                            '${entry.id} · ${entry.recipientCount} fake subscriber(s) · Approved by ${entry.approvedBy}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: CommandTheme.textMain,
                            ),
                          ),
                          subtitle: Text(
                            '${timeFmt.format(entry.approvedAt)} — "${entry.message}"',
                            style: const TextStyle(
                              color: CommandTheme.textSecondary,
                              fontSize: 11.5,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
