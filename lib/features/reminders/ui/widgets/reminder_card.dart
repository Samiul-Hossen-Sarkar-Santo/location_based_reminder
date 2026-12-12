import 'package:flutter/material.dart';

import '../../../../app/app_scope.dart';
import '../../../../app/theme.dart';
import '../../../../core/l10n/strings.dart';
import '../../../location/domain/geofence_evaluator.dart';
import '../../domain/reminder_timing.dart';
import '../../model/reminder.dart';
import '../reminder_text.dart';

/// One reminder in the list. Tap for details; swipe right = done, swipe
/// left = delete (with Undo). Due reminders show Done / Snooze buttons.
class ReminderCard extends StatelessWidget {
  const ReminderCard({
    super.key,
    required this.reminder,
    required this.now,
    required this.onTap,
    required this.onDone,
    required this.onDelete,
    this.onSnooze,
  });

  final Reminder reminder;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onDone;
  final VoidCallback onDelete;
  final VoidCallback? onSnooze;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final text = ReminderText(app.format);
    final scheme = Theme.of(context).colorScheme;
    final r = reminder;
    final due = r.isDue(now);
    final muted = !r.enabled || r.isCompleted;

    var trailing = text.trailing(r, now);
    final pos = app.monitor.lastPosition;
    if (r.isPlace && r.hasPlace && pos != null && !due && !muted) {
      trailing = app.format.distance(GeofenceEvaluator.distanceMeters(r, pos.latitude, pos.longitude));
    }
    final facts = text.facts(r);

    final card = Card(
      color: due ? scheme.primaryContainer : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _KindIcon(reminder: r, due: due, muted: muted),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: muted ? scheme.outline : null,
                                decoration: r.isCompleted ? TextDecoration.lineThrough : null,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          text.headline(r, now),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        if (facts.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [for (final f in facts) _Fact(f)],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      trailing,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: due ? scheme.primary : scheme.onSurfaceVariant,
                            fontWeight: due ? FontWeight.w700 : null,
                          ),
                    ),
                  ],
                ],
              ),
              if (due) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onDone,
                        icon: const Icon(Icons.check),
                        label: Text(s.done),
                      ),
                    ),
                    if (onSnooze != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onSnooze,
                          icon: const Icon(Icons.snooze),
                          label: Text(s.snooze),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('card-${r.id}'),
      direction: r.isCompleted ? DismissDirection.endToStart : DismissDirection.horizontal,
      background: _SwipeBackground(
        alignment: Alignment.centerLeft,
        color: scheme.success,
        icon: Icons.check,
        label: s.swipeDone,
      ),
      secondaryBackground: _SwipeBackground(
        alignment: Alignment.centerRight,
        color: scheme.danger,
        icon: Icons.delete_outline,
        label: s.swipeDelete,
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onDone();
          return false; // the card updates in place (or moves to Done)
        }
        return true;
      },
      onDismissed: (_) => onDelete(),
      child: card,
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.reminder, required this.due, required this.muted});

  final Reminder reminder;
  final bool due;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = reminder.isTime
        ? (reminder.recurrence == Recurrence.none ? Icons.schedule : Icons.event_repeat)
        : (reminder.trigger == TriggerType.arrive ? Icons.where_to_vote_outlined : Icons.directions_walk);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: due
            ? scheme.primary
            : muted
                ? scheme.surfaceContainerHighest
                : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        icon,
        size: 22,
        color: due
            ? scheme.onPrimary
            : muted
                ? scheme.outline
                : scheme.onSecondaryContainer,
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.alignment,
    required this.color,
    required this.icon,
    required this.label,
  });

  final Alignment alignment;
  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final left = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!left) Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          if (!left) const SizedBox(width: 8),
          Icon(icon, color: Colors.white),
          if (left) const SizedBox(width: 8),
          if (left) Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
