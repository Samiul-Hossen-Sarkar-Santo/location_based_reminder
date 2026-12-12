import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/section_card.dart';
import '../../reminders/model/reminder.dart';

/// "Only at certain times": hours and weekdays when a place reminder may
/// go off. [value] null = any time.
class TimeWindowEditor extends StatelessWidget {
  const TimeWindowEditor({super.key, required this.value, required this.onChanged});

  final TimeWindow? value;
  final ValueChanged<TimeWindow?> onChanged;

  Future<void> _pick(BuildContext context, bool start) async {
    final w = value!;
    final minutes = start ? w.startMinute : w.endMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null) return;
    final m = picked.hour * 60 + picked.minute;
    onChanged(start ? w.copyWith(startMinute: m) : w.copyWith(endMinute: m));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final f = app.format;
    final w = value;
    final names = f.weekdayInitials();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.onlyCertainTimes),
          subtitle: Text(s.onlyCertainTimesHint),
          value: w != null,
          onChanged: (on) => onChanged(on ? const TimeWindow(weekdays: {1, 2, 3, 4, 5}) : null),
        ),
        if (w != null) ...[
          Row(
            children: [
              Expanded(child: ValueTile(icon: Icons.wb_sunny_outlined, label: s.from, value: f.minuteOfDay(w.startMinute), onTap: () => _pick(context, true))),
              const SizedBox(width: 8),
              Expanded(child: ValueTile(icon: Icons.nights_stay_outlined, label: s.to, value: f.minuteOfDay(w.endMinute), onTap: () => _pick(context, false))),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(names[d - 1]),
                  showCheckmark: false,
                  selected: w.weekdays.isEmpty || w.weekdays.contains(d),
                  onSelected: (sel) {
                    final days = w.weekdays.isEmpty ? {1, 2, 3, 4, 5, 6, 7} : {...w.weekdays};
                    sel ? days.add(d) : days.remove(d);
                    if (days.isEmpty) return; // at least one day
                    onChanged(w.copyWith(weekdays: days.length == 7 ? <int>{} : days));
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(label: Text(s.everyDay), onPressed: () => onChanged(w.copyWith(weekdays: <int>{}))),
              ActionChip(label: Text(s.weekdaysOnly), onPressed: () => onChanged(w.copyWith(weekdays: {1, 2, 3, 4, 5}))),
            ],
          ),
        ],
      ],
    );
  }
}
