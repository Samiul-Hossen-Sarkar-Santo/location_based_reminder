import 'package:flutter/material.dart';

import '../../../../app/app_scope.dart';
import '../../../../app/theme.dart';
import '../../../../core/l10n/strings.dart';
import '../../../editor/editor_screen.dart';
import '../../domain/reminder_timing.dart';
import '../../model/reminder.dart';
import '../reminder_actions.dart';
import '../reminder_text.dart';

/// Opens the details sheet for the reminder with [id] (if it still exists).
Future<void> showReminderSheet(BuildContext context, String id) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ReminderSheet(reminderId: id),
  );
}

/// Everything about one reminder, with big, clear actions: Done, Edit and a
/// separate red Delete.
class ReminderSheet extends StatelessWidget {
  const ReminderSheet({super.key, required this.reminderId});

  final String reminderId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.store, app.engine]),
      builder: (context, _) {
        final r = app.store.byId(reminderId);
        if (r == null) return const SizedBox(height: 120);
        return _content(context, r);
      },
    );
  }

  Widget _content(BuildContext context, Reminder r) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final f = app.format;
    final text = ReminderText(f);
    final scheme = Theme.of(context).colorScheme;
    final now = app.engine.now;
    final due = r.isDue(now);

    void close() => Navigator.of(context).pop();

    final rows = <(IconData, String)>[
      if (r.isTime) (Icons.event, text.headline(r, now)),
      if (r.isTime && r.recurrence != Recurrence.none) (Icons.repeat, text.repeatRule(r)),
      if (r.isTime && r.preReminders.isNotEmpty)
        (Icons.notifications_active_outlined, r.preReminders.map((m) => s.before(f.offset(m))).join(' · ')),
      if (r.isPlace) (
          switch (r.shownTrigger) {
            TriggerType.arrive => Icons.login,
            TriggerType.leave => Icons.logout,
            TriggerType.both => Icons.swap_horiz,
          },
          text.trigger(r),
        ),
      if (r.category != null && r.firedAt != null && r.matchedPlace.isNotEmpty) (Icons.place_outlined, r.matchedPlace),
      if (r.isPlace) (Icons.radio_button_checked, s.radius(r.radiusMeters.round())),
      if (r.isPlace && r.window != null) (Icons.schedule, text.window(r.window!)),
      if (r.isPlace && r.repeat) (Icons.repeat, text.placeRepeat(r)),
      if (r.isCompleted) (Icons.check_circle_outline, text.headline(r, now)),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(r.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          if (due) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: Icon(Icons.notifications_active, size: 18, color: scheme.onPrimary),
                label: Text(s.dueNow, style: TextStyle(color: scheme.onPrimary)),
                backgroundColor: scheme.primary,
                side: BorderSide.none,
              ),
            ),
          ],
          if (r.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(r.note, style: Theme.of(context).textTheme.bodyLarge),
          ],
          const SizedBox(height: 12),
          for (final (icon, label) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 20, color: scheme.primary),
                  const SizedBox(width: 12),
                  Expanded(child: Text(label)),
                ],
              ),
            ),
          if (!r.isCompleted) ...[
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.active),
              value: r.enabled,
              onChanged: (v) => app.engine.setEnabled(r, v),
            ),
          ],
          const SizedBox(height: 12),
          if (r.isCompleted)
            FilledButton.icon(
              onPressed: () {
                ReminderActions.restore(context, r);
                close();
              },
              icon: const Icon(Icons.undo),
              label: Text(s.restore),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      ReminderActions.done(context, r);
                      close();
                    },
                    icon: const Icon(Icons.check),
                    // Repeating and nothing due: "Done" skips the next one.
                    label: Text(!due && r.isTime && r.recurrence != Recurrence.none ? s.skipNext : s.markDone),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      close();
                      EditorScreen.open(context, existing: r);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(s.edit),
                  ),
                ),
              ],
            ),
            if (due && r.isTime) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  ReminderActions.snooze(context, r);
                  close();
                },
                icon: const Icon(Icons.snooze),
                label: Text('${s.snooze} · ${s.minutesLong(app.settings.snoozeMinutes)}'),
              ),
            ],
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              close();
              EditorScreen.open(context, copyOf: r);
            },
            icon: const Icon(Icons.copy_outlined),
            label: Text(s.copy),
          ),
          const SizedBox(height: 10),
          DeleteButton(
            onPressed: () {
              ReminderActions.delete(context, r);
              close();
            },
          ),
        ],
      ),
    );
  }
}

/// The one, consistent, clearly red delete button.
class DeleteButton extends StatelessWidget {
  const DeleteButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.danger,
        side: BorderSide(color: scheme.danger.withValues(alpha: 0.6)),
      ),
      icon: const Icon(Icons.delete_outline),
      label: Text(S.of(context).deleteReminder),
    );
  }
}
