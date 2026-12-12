import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';

/// Edits the list of heads-ups (minutes before the reminder), e.g. 30 days
/// and 10 days before. Shown as removable chips plus an "Add" chip.
class HeadsUpEditor extends StatelessWidget {
  const HeadsUpEditor({super.key, required this.value, required this.onChanged});

  final List<int> value;
  final ValueChanged<List<int>> onChanged;

  static const presets = [10, 60, 24 * 60, 3 * 24 * 60, 7 * 24 * 60, 10 * 24 * 60, 30 * 24 * 60];

  Future<void> _add(BuildContext context) async {
    final minutes = await pickHeadsUp(context, exclude: value);
    if (minutes != null && !value.contains(minutes)) {
      onChanged([...value, minutes]..sort((a, b) => b.compareTo(a)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final m in value)
          InputChip(
            avatar: const Icon(Icons.notifications_none, size: 18),
            label: Text(s.before(app.format.offset(m))),
            onDeleted: () => onChanged([...value]..remove(m)),
          ),
        ActionChip(
          avatar: const Icon(Icons.add, size: 18),
          label: Text(s.addHeadsUp),
          onPressed: () => _add(context),
        ),
      ],
    );
  }
}

/// Lets the user pick a preset or type a custom "N units before".
Future<int?> pickHeadsUp(BuildContext context, {List<int> exclude = const []}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _HeadsUpPicker(exclude: exclude),
  );
}

class _HeadsUpPicker extends StatefulWidget {
  const _HeadsUpPicker({required this.exclude});

  final List<int> exclude;

  @override
  State<_HeadsUpPicker> createState() => _HeadsUpPickerState();
}

class _HeadsUpPickerState extends State<_HeadsUpPicker> {
  final _amount = TextEditingController(text: '20');
  int _unit = 24 * 60; // days

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final units = {1: s.unitMinutes, 60: s.unitHours, 24 * 60: s.unitDays, 7 * 24 * 60: s.unitWeeks};
    final amount = int.tryParse(_amount.text.trim());
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.howLongBefore, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in HeadsUpEditor.presets)
                if (!widget.exclude.contains(m))
                  ActionChip(
                    label: Text(app.format.offset(m)),
                    onPressed: () => Navigator.of(context).pop(m),
                  ),
            ],
          ),
          const SizedBox(height: 20),
          Text(s.custom, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _unit,
                  items: [for (final e in units.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: (v) => setState(() => _unit = v ?? _unit),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: amount == null || amount <= 0 ? null : () => Navigator.of(context).pop(amount * _unit),
            child: Text(s.add),
          ),
        ],
      ),
    );
  }
}
