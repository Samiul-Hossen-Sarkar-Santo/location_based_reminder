import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/section_card.dart';
import '../../reminders/model/reminder.dart';
import '../../reminders/ui/reminder_text.dart';
import 'heads_up_editor.dart';
import 'repeat_conditions.dart';
import 'time_window_editor.dart';

/// Date, time, repeat and heads-ups for a time reminder.
class TimeSection extends StatelessWidget {
  const TimeSection({
    super.key,
    required this.dueAt,
    required this.recurrence,
    required this.interval,
    required this.weekdays,
    required this.window,
    required this.repeatUntil,
    required this.headsUps,
    required this.onDueAtChanged,
    required this.onRecurrenceChanged,
    required this.onIntervalChanged,
    required this.onWeekdaysChanged,
    required this.onWindowChanged,
    required this.onRepeatUntilChanged,
    required this.onHeadsUpsChanged,
  });

  final DateTime dueAt;
  final Recurrence recurrence;
  final int interval;
  final Set<int> weekdays;

  /// Hours an hourly reminder runs through.
  final TimeWindow? window;
  final DateTime? repeatUntil;
  final List<int> headsUps;
  final ValueChanged<DateTime> onDueAtChanged;
  final ValueChanged<Recurrence> onRecurrenceChanged;
  final ValueChanged<int> onIntervalChanged;
  final ValueChanged<Set<int>> onWeekdaysChanged;
  final ValueChanged<TimeWindow?> onWindowChanged;
  final ValueChanged<DateTime?> onRepeatUntilChanged;
  final ValueChanged<List<int>> onHeadsUpsChanged;

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: dueAt.isBefore(now) ? now : dueAt,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 20),
    );
    if (picked != null) {
      onDueAtChanged(DateTime(picked.year, picked.month, picked.day, dueAt.hour, dueAt.minute));
    }
  }

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(dueAt));
    if (picked != null) {
      onDueAtChanged(DateTime(dueAt.year, dueAt.month, dueAt.day, picked.hour, picked.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final f = app.format;
    final text = ReminderText(f);
    final past = recurrence == Recurrence.none && !dueAt.isAfter(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          children: [
            ValueTile(icon: Icons.calendar_today_outlined, label: s.date, value: f.dayLabel(dueAt), onTap: () => _pickDate(context)),
            ValueTile(icon: Icons.access_time, label: s.time, value: f.time(dueAt), onTap: () => _pickTime(context)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.repeat, color: Theme.of(context).colorScheme.primary),
              title: Text(s.repeat),
              trailing: DropdownButton<Recurrence>(
                value: recurrence,
                underline: const SizedBox.shrink(),
                borderRadius: BorderRadius.circular(16),
                items: [
                  for (final r in Recurrence.values) DropdownMenuItem(value: r, child: Text(text.recurrence(r))),
                ],
                onChanged: (v) => v == null ? null : onRecurrenceChanged(v),
              ),
            ),
            if (recurrence != Recurrence.none) ...[
              IntervalPicker(recurrence: recurrence, value: interval, onChanged: onIntervalChanged),
              if (recurrence == Recurrence.daily && interval == 1)
                WeekdayPicker(value: weekdays, onChanged: onWeekdaysChanged),
              if (recurrence == Recurrence.hourly)
                TimeWindowEditor(value: window, onChanged: onWindowChanged, hint: s.onlyCertainHoursHint),
              RepeatEndTile(value: repeatUntil, earliest: dueAt, onChanged: onRepeatUntilChanged),
            ],
            if (past)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 18, color: Theme.of(context).colorScheme.error),
                    const SizedBox(width: 8),
                    Text(s.timeInPast, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                ),
              ),
          ],
        ),
        // Warnings days ahead make no sense for something that is hourly.
        if (recurrence != Recurrence.hourly) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: s.headsUps,
            subtitle: s.headsUpsHint,
            children: [HeadsUpEditor(value: headsUps, onChanged: onHeadsUpsChanged)],
          ),
        ],
      ],
    );
  }
}
