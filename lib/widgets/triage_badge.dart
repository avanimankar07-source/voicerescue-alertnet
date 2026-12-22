import 'package:flutter/material.dart';
import '../models/incident.dart';
import '../theme/command_theme.dart';

class TriageBadge extends StatelessWidget {
  final TriageColor triage;
  final bool compact;

  const TriageBadge({
    super.key,
    required this.triage,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = CommandTheme.colorForTriage(triage);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: compact
            ? badgeColor.withValues(alpha: 0.22)
            : badgeColor.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: badgeColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: compact ? badgeColor : Colors.white,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            compact
                ? triage.label.toUpperCase()
                : '${triage.label.toUpperCase()} · ${triage.meaning}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class UrgencyPill extends StatelessWidget {
  final int score;

  const UrgencyPill({super.key, required this.score});

  @override
  Widget build(BuildContext context) {
    final color = score >= 5
        ? CommandTheme.emergencyRed
        : score >= 4
            ? CommandTheme.warningOrange
            : score >= 3
                ? CommandTheme.infoBlue
                : CommandTheme.successGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Urgency $score/5',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class StatusTag extends StatelessWidget {
  final String label;
  final bool isSimulated;

  const StatusTag({
    super.key,
    required this.label,
    this.isSimulated = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isSimulated ? CommandTheme.warningOrange : CommandTheme.successGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.65)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
