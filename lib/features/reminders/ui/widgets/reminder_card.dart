import 'package:flutter/material.dart';

import '../../../../app/app_scope.dart';
import '../../../../app/theme.dart';
import '../../../../core/l10n/strings.dart';
import '../../../location/ui/category_icon.dart';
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
    this.grouped = false,
  });

  final Reminder reminder;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onDone;
  final VoidCallback onDelete;
  final VoidCallback? onSnooze;

  /// A row inside a shared card (the home list's grouped card), not a card
  /// of its own.
  final bool grouped;

  static Widget _rowShell({required bool grouped, required Widget child}) =>
      grouped ? Material(type: MaterialType.transparency, child: child) : Card(child: child);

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
    final away = app.monitor.distanceTo(r);
    if (away != null && !due && !muted) {
      trailing = app.format.compactDistance(away);
    }
    final facts = text.facts(r);
    final tones = TonalColors.of(context);
    final tone = r.isTime ? tones.time : tones.place;

    final Widget card = due
        ? _NowCard(
            title: r.title,
            // The "Now" section header already says it is due.
            label: text.headline(r, now),
            // The key fact, set huge: the time it was due. Places have none
            // worth more than the label.
            keyFact: r.isTime && r.dueAt != null ? app.format.time(r.dueOccurrence(now) ?? r.dueAt!) : null,
            onTap: onTap,
            onDone: onDone,
            onSnooze: onSnooze,
            doneLabel: s.done,
            snoozeLabel: s.snooze,
          )
        : _rowShell(
            grouped: grouped,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _KindIcon(reminder: r, tone: tone, muted: muted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: muted ? scheme.outline : scheme.onSurface,
                              decoration: r.isCompleted ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            text.headline(r, now),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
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
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: muted ? scheme.outline : tone.accent,
                        ),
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

/// The "due now" hero: peach, the key fact set huge, Done / Snooze below.
class _NowCard extends StatelessWidget {
  const _NowCard({
    required this.title,
    required this.label,
    required this.keyFact,
    required this.onTap,
    required this.onDone,
    required this.onSnooze,
    required this.doneLabel,
    required this.snoozeLabel,
  });

  final String title;
  final String label;
  final String? keyFact;
  final VoidCallback onTap;
  final VoidCallback onDone;
  final VoidCallback? onSnooze;
  final String doneLabel;
  final String snoozeLabel;

  @override
  Widget build(BuildContext context) {
    final t = TonalColors.of(context);
    final ink = t.now.onContainer;
    return Material(
      color: t.now.container,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: t.now.edge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t.nowLabel),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ink),
                        ),
                      ],
                    ),
                  ),
                  if (keyFact != null) ...[
                    const SizedBox(width: 12),
                    Text(
                      keyFact!,
                      style: TextStyle(
                        fontFamily: kDisplayFont,
                        fontFamilyFallback: kFontFallback,
                        fontSize: 34,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: t.nowAction,
                        foregroundColor: t.onNowAction,
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: onDone,
                      child: Text(doneLabel),
                    ),
                  ),
                  if (onSnooze != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: t.nowGhost,
                          foregroundColor: ink,
                          minimumSize: const Size(0, 44),
                        ),
                        onPressed: onSnooze,
                        child: Text(snoozeLabel),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.reminder, required this.tone, required this.muted});

  final Reminder reminder;
  final KindTone tone;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = reminder.isTime
        ? (reminder.recurrence == Recurrence.none ? Icons.schedule : Icons.event_repeat)
        : reminder.category != null
            ? categoryIcon(reminder.category!)
            : switch (reminder.shownTrigger) {
                TriggerType.arrive => Icons.where_to_vote_outlined,
                TriggerType.leave => Icons.directions_walk,
                TriggerType.both => Icons.swap_horiz,
              };
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: muted ? scheme.surfaceContainerHighest : tone.container,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 20, color: muted ? scheme.outline : tone.accent),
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
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(24)),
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

/// A big tile from the Tonal design: the kind's colour, its icon, the key
/// fact set huge (a time, or how far away), and the title below.
class ReminderTile extends StatelessWidget {
  const ReminderTile({
    super.key,
    required this.reminder,
    required this.keyFact,
    required this.caption,
    required this.onTap,
  });

  final Reminder reminder;
  final String? keyFact;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tones = TonalColors.of(context);
    final tone = reminder.isTime ? tones.time : tones.place;
    final ink = tone.onContainer;
    return Material(
      color: tone.container,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: tone.edge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 132),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(reminder.isTime ? Icons.schedule : Icons.place_outlined, size: 22, color: tone.accent),
                const SizedBox(height: 18),
                if (keyFact != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      keyFact!,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: kDisplayFont,
                        fontFamilyFallback: kFontFallback,
                        fontSize: 30,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  reminder.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w600, color: ink),
                ),
                if (caption.isNotEmpty)
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: ink.withValues(alpha: 0.75)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
