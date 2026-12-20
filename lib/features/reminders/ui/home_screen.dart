import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/ads/home_banner_ad.dart';
import '../../../core/l10n/strings.dart';
import '../../location/ui/location_status_banner.dart';
import '../../settings/ui/settings_screen.dart';
import '../../voice/ui/voice_sheet.dart';
import '../model/reminder.dart';
import 'home_sections.dart';
import 'reminder_actions.dart';
import 'widgets/new_reminder_sheet.dart';
import 'widgets/reminder_card.dart';
import 'widgets/reminder_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeFilter _filter = HomeFilter.all;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          IconButton(
            tooltip: s.settings,
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'voice',
            tooltip: s.byVoice,
            backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
            foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
            onPressed: () => startVoiceReminder(context),
            child: const Icon(Icons.mic_none),
          ),
          const SizedBox(width: 12),
          FloatingActionButton.extended(
            heroTag: 'new',
            onPressed: () => showNewReminderSheet(context),
            icon: const Icon(Icons.add),
            label: Text(s.newReminder),
          ),
        ],
      ),
      bottomNavigationBar: HomeBannerAd(ads: app.ads),
      body: ListenableBuilder(
        listenable: Listenable.merge([app.store, app.engine, app.monitor]),
        builder: (context, _) {
          final now = app.engine.now;
          final sections = buildHomeSections(app.store.all, _filter, now);
          return Column(
            children: [
              _FilterBar(value: _filter, onChanged: (f) => setState(() => _filter = f)),
              const LocationStatusBanner(),
              Expanded(
                child: sections.isEmpty
                    ? _EmptyState(doneTab: _filter == HomeFilter.done)
                    : _SectionList(sections: sections, now: now),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.value, required this.onChanged});

  final HomeFilter value;
  final ValueChanged<HomeFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final labels = {
      HomeFilter.all: s.filterAll,
      HomeFilter.time: s.filterTime,
      HomeFilter.places: s.filterPlaces,
      HomeFilter.done: s.filterDone,
    };
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        children: [
          for (final e in labels.entries) ...[
            ChoiceChip(
              label: Text(e.value),
              selected: value == e.key,
              showCheckmark: false,
              onSelected: (_) => onChanged(e.key),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _SectionList extends StatelessWidget {
  const _SectionList({required this.sections, required this.now});

  final Map<HomeSection, List<Reminder>> sections;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    String title(HomeSection sec) => switch (sec) {
          HomeSection.due => s.sectionDue,
          HomeSection.upcoming => s.sectionUpcoming,
          HomeSection.places => s.sectionPlaces,
          HomeSection.paused => s.sectionPaused,
          HomeSection.done => s.filterDone,
        };

    final children = <Widget>[];
    for (final entry in sections.entries) {
      children.add(_SectionHeader(
        title: title(entry.key),
        action: entry.key == HomeSection.done
            ? TextButton.icon(
                onPressed: app.engine.clearCompleted,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: Text(s.clearDone),
              )
            : null,
      ));
      for (final r in entry.value) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ReminderCard(
            reminder: r,
            now: now,
            onTap: () => showReminderSheet(context, r.id),
            onDone: () => r.isCompleted ? ReminderActions.restore(context, r) : ReminderActions.done(context, r),
            onDelete: () => ReminderActions.delete(context, r),
            onSnooze: r.isTime ? () => ReminderActions.snooze(context, r) : null,
          ),
        ));
      }
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
      children: children,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 0, 8),
      child: Row(
        children: [
          Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const Spacer(),
          ?action,
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.doneTab});

  final bool doneTab;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 0, 40, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
              child: Icon(
                doneTab ? Icons.task_alt : Icons.notifications_none,
                size: 44,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            if (!doneTab)
              Text(s.emptyTitle, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              doneTab ? s.emptyDone : s.emptyBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
