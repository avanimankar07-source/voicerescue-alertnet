import 'package:flutter/material.dart';
import '../models/incident.dart';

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
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: triage.color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.circle, size: 8, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            compact ? triage.label.toUpperCase() : '${triage.label.toUpperCase()} · ${triage.meaning}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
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
        ? const Color(0xFFC62828)
        : score >= 4
            ? const Color(0xFFD97706)
            : score >= 3
                ? const Color(0xFF1565C0)
                : const Color(0xFF1B873F);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Urgency $score/5',
        style: TextStyle(
          color: color,
          fontSize: 12,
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
    final bg = isSimulated
        ? const Color(0xFFFFF3E0)
        : const Color(0xFFE8F5E9);
    final fg = isSimulated
        ? const Color(0xFFE65100)
        : const Color(0xFF2E7D32);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
