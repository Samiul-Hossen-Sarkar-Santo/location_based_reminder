import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/section_card.dart';
import '../../reminders/model/reminder.dart';
import 'repeat_conditions.dart';

/// "Only at certain times": hours and weekdays when a place reminder may
/// go off. [value] null = any time.
class TimeWindowEditor extends StatelessWidget {
  const TimeWindowEditor({super.key, required this.value, required this.onChanged, this.hint});

  final TimeWindow? value;
  final ValueChanged<TimeWindow?> onChanged;

  /// Replaces the explanation for place reminders.
  final String? hint;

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.onlyCertainTimes),
          subtitle: Text(hint ?? s.onlyCertainTimesHint),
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
          WeekdayPicker(value: w.weekdays, onChanged: (days) => onChanged(w.copyWith(weekdays: days))),
        ],
      ],
    );
  }
}
