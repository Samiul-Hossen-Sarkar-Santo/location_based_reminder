import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/l10n/strings.dart';
import '../../../editor/editor_screen.dart';
import '../../../voice/ui/voice_sheet.dart';
import '../../model/reminder.dart';

/// "What kind of reminder?" — three big, obvious choices.
Future<void> showNewReminderSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      final s = S.of(sheetContext);
      final tones = TonalColors.of(sheetContext);
      void pick(Future<void> Function() action) {
        Navigator.of(sheetContext).pop();
        action();
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Option(
              icon: Icons.schedule,
              tone: tones.time,
              title: s.atATime,
              subtitle: s.atATimeHint,
              onTap: () => pick(() => EditorScreen.open(context, kind: ReminderKind.time)),
            ),
            const SizedBox(height: 10),
            _Option(
              icon: Icons.place_outlined,
              tone: tones.place,
              title: s.atAPlace,
              subtitle: s.atAPlaceHint,
              onTap: () => pick(() => EditorScreen.open(context, kind: ReminderKind.place)),
            ),
            const SizedBox(height: 10),
            _Option(
              icon: Icons.mic_none,
              tone: tones.now,
              title: s.byVoice,
              subtitle: s.byVoiceHint,
              onTap: () => pick(() => startVoiceReminder(context)),
            ),
          ],
        ),
      );
    },
  );
}

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.tone, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final KindTone tone;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surfaceContainerLow,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: tone.container,
          child: Icon(icon, color: tone.accent),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
