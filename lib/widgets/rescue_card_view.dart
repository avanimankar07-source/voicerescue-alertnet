import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/incident.dart';
import '../theme/command_theme.dart';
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
    final triageColor = CommandTheme.colorForTriage(card.overallColor);

    return Container(
      decoration: BoxDecoration(
        color: CommandTheme.bgSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: triageColor.withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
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
                  color: CommandTheme.warningOrange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: CommandTheme.warningOrange.withValues(alpha: 0.5),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      LucideIcons.triangleAlert,
                      size: 15,
                      color: CommandTheme.warningOrange,
                    ),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'AI reply was incomplete or broken — missing fields are marked "unknown" instead of guessing.',
                        style: TextStyle(fontSize: 11.5, color: CommandTheme.textMain),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            _FieldRow(
              icon: LucideIcons.users,
              label: 'Number of people',
              value: card.numberOfPeople,
            ),
            _FieldRow(
              icon: LucideIcons.mapPin,
              label: 'Location (in message)',
              value: card.locationText,
            ),
            _FieldRow(
              icon: LucideIcons.heartPulse,
              label: 'Injuries',
              value: card.injuries,
            ),
            _FieldRow(
              icon: LucideIcons.accessibility,
              label: 'Vulnerable people',
              value: card.vulnerablePeople,
            ),
            _FieldRow(
              icon: LucideIcons.triangleAlert,
              label: 'Hazards',
              value: card.hazards,
              isLast: true,
            ),
            if (card.people.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Per-Person Classification (fixed code rules)',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: CommandTheme.textMain,
                ),
              ),
              const SizedBox(height: 6),
              for (final person in card.people)
                _PersonTile(person: person, showRuleDetails: showRuleDetails),
            ],
            if (card.missingInfo.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: CommandTheme.warningOrange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: CommandTheme.warningOrange.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Missing Info (Ask survivor / verify)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        color: CommandTheme.warningOrange,
                      ),
                    ),
                    const SizedBox(height: 3),
                    for (final m in card.missingInfo)
                      Text(
                        '• $m',
                        style: const TextStyle(fontSize: 11.5, color: CommandTheme.textMain),
                      ),
                  ],
                ),
              ),
            ],
            if (showRuleDetails && card.urgencyReasons.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Urgency Reasons',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                  color: CommandTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              for (final r in card.urgencyReasons)
                Text(
                  '• $r',
                  style: const TextStyle(fontSize: 11.5, color: CommandTheme.textSecondary),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  final PersonTriage person;
  final bool showRuleDetails;

  const _PersonTile({
    required this.person,
    required this.showRuleDetails,
  });

  @override
  Widget build(BuildContext context) {
    final color = CommandTheme.colorForTriage(person.triageColor);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55)),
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
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: CommandTheme.textMain,
                ),
              ),
              TriageBadge(triage: person.triageColor, compact: true),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Condition: ${person.conditionNote}',
            style: const TextStyle(fontSize: 11.5, color: CommandTheme.textMain),
          ),
          if (showRuleDetails)
            Text(
              person.ruleReason,
              style: const TextStyle(fontSize: 10.5, color: CommandTheme.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  const _FieldRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    final isUnknown = value.trim().toLowerCase() == 'unknown';
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: CommandTheme.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(color: CommandTheme.textMain, fontSize: 12.5),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: CommandTheme.textMain,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontStyle: isUnknown ? FontStyle.italic : FontStyle.normal,
                      color: isUnknown ? CommandTheme.textSecondary : CommandTheme.textMain,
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
