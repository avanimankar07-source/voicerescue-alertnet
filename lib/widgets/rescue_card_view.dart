import 'package:flutter/material.dart';
import '../models/incident.dart';
import 'triage_badge.dart';

/// Displays a structured VoiceRescue card with rule-enforced colour badges,
/// urgency score, reasons, missing info, and clear REAL/SIMULATED AI labelling.
class RescueCardView extends StatelessWidget {
  final RescueCard card;
  final bool showRuleDetails;

  const RescueCardView({
    super.key,
    required this.card,
    this.showRuleDetails = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: card.overallColor.color.withValues(alpha: 0.55), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TriageBadge(triage: card.overallColor),
                UrgencyPill(score: card.urgencyScore),
                StatusTag(
                  label: card.isSimulatedAi
                      ? 'SIMULATED / OFFLINE AI'
                      : 'LIVE GEMINI AI',
                  isSimulated: card.isSimulatedAi,
                ),
              ],
            ),
            if (card.hadParseWarning) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade400),
                ),
                child: const Text(
                  'AI reply was incomplete or broken — missing fields are marked "unknown" instead of guessing.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _FieldRow(icon: Icons.groups, label: 'Number of people', value: card.numberOfPeople),
            _FieldRow(icon: Icons.place, label: 'Location (in message)', value: card.locationText),
            _FieldRow(icon: Icons.healing, label: 'Injuries', value: card.injuries),
            _FieldRow(icon: Icons.accessible_forward, label: 'Vulnerable people', value: card.vulnerablePeople),
            _FieldRow(icon: Icons.warning_amber, label: 'Hazards', value: card.hazards),
            if (card.people.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Per-Person Classification (fixed code rules)',
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              for (final person in card.people)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: person.triageColor.color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: person.triageColor.color.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            person.label,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          TriageBadge(triage: person.triageColor, compact: true),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Condition: ${person.conditionNote}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (showRuleDetails)
                        Text(
                          person.ruleReason,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                    ],
                  ),
                ),
            ],
            if (card.missingInfo.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Missing Info (Ask survivor / verify)',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Colors.deepOrange.shade800,
                ),
              ),
              const SizedBox(height: 4),
              for (final m in card.missingInfo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('• $m', style: const TextStyle(fontSize: 12)),
                ),
            ],
            if (showRuleDetails && card.urgencyReasons.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Urgency Reasons',
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              for (final r in card.urgencyReasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('• $r', style: TextStyle(fontSize: 12, color: Colors.grey.shade800)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _FieldRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final isUnknown = value.trim().toLowerCase() == 'unknown';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: Colors.grey.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.black87, fontSize: 13),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontStyle: isUnknown ? FontStyle.italic : FontStyle.normal,
                      color: isUnknown ? Colors.blueGrey : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
