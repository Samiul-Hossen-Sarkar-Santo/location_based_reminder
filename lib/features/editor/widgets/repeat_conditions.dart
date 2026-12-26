import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/section_card.dart';
import '../../reminders/model/reminder.dart';
import '../../reminders/ui/reminder_text.dart';

/// "Every 2 weeks": how many steps of the repeat to jump each time.
class IntervalPicker extends StatelessWidget {
  const IntervalPicker({super.key, required this.recurrence, required this.value, required this.onChanged});

  final Recurrence recurrence;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = ReminderText(AppScope.of(context).format);
    final max = Reminder.maxInterval(recurrence);
    return Row(
      children: [
        Expanded(child: Text(text.every(recurrence, value), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
        IconButton(
          tooltip: s.moreOften,
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
        ),
        IconButton(
          tooltip: s.lessOften,
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

/// Seven day chips plus shortcuts. Empty [value] = every day.
class WeekdayPicker extends StatelessWidget {
  const WeekdayPicker({super.key, required this.value, required this.onChanged});

  final Set<int> value;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final names = AppScope.of(context).format.weekdayInitials();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                label: Text(names[d - 1]),
                showCheckmark: false,
                selected: value.isEmpty || value.contains(d),
                onSelected: (sel) {
                  final days = value.isEmpty ? {1, 2, 3, 4, 5, 6, 7} : {...value};
                  sel ? days.add(d) : days.remove(d);
                  if (days.isEmpty) return; // at least one day
                  onChanged(days.length == 7 ? <int>{} : days);
                },
              ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(label: Text(s.everyDay), onPressed: () => onChanged(<int>{})),
            ActionChip(label: Text(s.weekdaysOnly), onPressed: () => onChanged({1, 2, 3, 4, 5})),
          ],
        ),
      ],
    );
  }
}

/// "Ends": the last day a repeating reminder may go off, or never.
class RepeatEndTile extends StatelessWidget {
  const RepeatEndTile({super.key, required this.value, required this.earliest, required this.onChanged});

  final DateTime? value;
  final DateTime earliest;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final first = DateTime(earliest.year, earliest.month, earliest.day);
    final start = value ?? DateTime(first.year, first.month + 1, first.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: start.isBefore(first) ? first : start,
      firstDate: first,
      lastDate: DateTime(first.year + 20),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final f = AppScope.of(context).format;
    return Row(
      children: [
        Expanded(
          child: ValueTile(
            icon: Icons.event_busy_outlined,
            label: s.repeatEnds,
            value: value == null ? s.repeatEndsNever : f.date(value!),
            onTap: () => _pick(context),
          ),
        ),
        if (value != null)
          IconButton(tooltip: s.repeatEndsClear, icon: const Icon(Icons.close), onPressed: () => onChanged(null)),
      ],
    );
  }
}
