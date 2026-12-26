import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/ads/banner_ad_slot.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/app_mark.dart';
import '../../location/ui/location_status_banner.dart';
import '../../map/domain/map_places.dart';
import '../../map/ui/home_map_panel.dart';
import '../../map/ui/reminders_map_screen.dart';
import '../../settings/ui/settings_screen.dart';
import '../domain/reminder_timing.dart';
import '../model/reminder.dart';
import 'home_sections.dart';
import 'reminder_actions.dart';
import 'reminder_text.dart';
import 'widgets/new_reminder_sheet.dart';
import 'widgets/reminder_card.dart';
import 'widgets/reminder_sheet.dart';
import 'widgets/straight_line_note.dart';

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
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: 20,
        title: Row(
          children: [
            const AppMark(size: 34),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                s.reminders,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ),
          ],
        ),
        actions: [
          IconButton.filled(
            tooltip: s.mapOpen,
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              fixedSize: const Size(48, 48),
            ),
            icon: const Icon(Icons.map_outlined),
            onPressed: () => RemindersMapScreen.open(context),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: s.settings,
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              fixedSize: const Size(48, 48),
            ),
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new',
        onPressed: () => showNewReminderSheet(context),
        icon: const Icon(Icons.add),
        label: Text(s.newReminder),
      ),
      // No banner on the main "All" list; one sits under Time, Places and Done.
      bottomNavigationBar: _filter == HomeFilter.all ? null : BannerAdSlot(ads: app.ads),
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
                    : _filter == HomeFilter.done
                        ? _SectionList(sections: sections, now: now)
                        : _filter == HomeFilter.all
                            ? _ListWithMap(sections: sections, now: now)
                            : _TonalList(sections: sections, now: now),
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
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
          padding: const EdgeInsets.only(bottom: 12),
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
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 120),
      children: children,
    );
  }
}

/// "All": only the list scrolls. The two big tiles stay above it, the map
/// stays between it and the New reminder button.
class _ListWithMap extends StatelessWidget {
  const _ListWithMap({required this.sections, required this.now});

  final Map<HomeSection, List<Reminder>> sections;
  final DateTime now;

  /// Space between the scrolling list (with its note) and the map.
  static const _listMapGap = 10.0;

  /// Room for the New reminder button (56 high, 16 from the edge).
  static const _buttonSpace = 90.0;

  @override
  Widget build(BuildContext context) {
    final places = mapReminders(AppScope.of(context).store.all);
    return LayoutBuilder(
      builder: (context, box) {
        // Nothing to pin, or (landscape, split screen) no room to spare.
        if (places.isEmpty || box.maxHeight < 420) return _TonalList(sections: sections, now: now);
        final mapHeight = (box.maxHeight * 0.30).clamp(160.0, 340.0);
        final below = _buttonSpace + MediaQuery.paddingOf(context).bottom;
        // The tiles only stay put if that leaves the list about two rows;
        // on small screens or with large text they scroll along instead.
        final tilesHeight = MediaQuery.textScalerOf(context).scale(160);
        final pinTiles = box.maxHeight - mapHeight - below - _listMapGap - tilesHeight >= 130;
        return Column(
          children: [
            Expanded(
              child: _TonalList(sections: sections, now: now, bottomPadding: 8, pinTiles: pinTiles, noteBelow: true),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12, _listMapGap, 12, below),
              child: SizedBox(
                height: mapHeight,
                child: HomeMapPanel(places: places),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The Tonal home list: what is due as peach hero cards, then the next time
/// reminder and the nearest place reminder as two big tiles, then everything
/// else in one shared card. The straight line note never scrolls away.
class _TonalList extends StatelessWidget {
  const _TonalList({
    required this.sections,
    required this.now,
    this.bottomPadding = 120,
    this.pinTiles = false,
    this.noteBelow = false,
  });

  final Map<HomeSection, List<Reminder>> sections;
  final DateTime now;

  final double bottomPadding;

  /// Keep the two tiles above the scrolling part, instead of in it after
  /// the due cards.
  final bool pinTiles;

  /// Put the note under the list rather than above it, where the New
  /// reminder button would cover it.
  final bool noteBelow;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final f = app.format;
    final pos = app.monitor.lastPosition;
    double? away(Reminder r) => app.monitor.distanceTo(r);

    final due = sections[HomeSection.due] ?? const <Reminder>[];
    final upcoming = sections[HomeSection.upcoming] ?? const <Reminder>[];
    final places = [...?sections[HomeSection.places]];
    if (pos != null) {
      places.sort((a, b) => (away(a) ?? double.infinity).compareTo(away(b) ?? double.infinity));
    }
    final paused = sections[HomeSection.paused] ?? const <Reminder>[];

    // Two tiles: one of each kind when there is one; otherwise the next two.
    final tiles = <Reminder>[
      if (upcoming.isNotEmpty) upcoming.first,
      if (places.isNotEmpty) places.first,
    ];
    for (final r in [...upcoming, ...places]) {
      if (tiles.length >= 2) break;
      if (!tiles.contains(r)) tiles.add(r);
    }
    final rest = [
      for (final r in [...upcoming, ...places]) if (!tiles.contains(r)) r,
      ...paused,
    ];

    Widget card(Reminder r, {bool grouped = false}) => ReminderCard(
          reminder: r,
          now: now,
          grouped: grouped,
          onTap: () => showReminderSheet(context, r.id),
          onDone: () => ReminderActions.done(context, r),
          onDelete: () => ReminderActions.delete(context, r),
          onSnooze: r.isTime ? () => ReminderActions.snooze(context, r) : null,
        );

    Widget tile(Reminder r) {
      final String? fact;
      final String caption;
      if (r.isTime) {
        final next = r.nextFire(now);
        fact = next == null ? null : f.time(next);
        caption = next == null || f.dayLabel(next, now: now) == f.s.today ? '' : f.dayLabel(next, now: now);
      } else {
        final d = away(r);
        fact = d == null ? null : f.compactDistance(d);
        caption = ReminderText(f).trigger(r);
      }
      return ReminderTile(reminder: r, keyFact: fact, caption: caption, onTap: () => showReminderSheet(context, r.id));
    }

    final tileRow = tiles.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tile(tiles.first)),
                  const SizedBox(width: 12),
                  Expanded(child: tiles.length > 1 ? tile(tiles[1]) : const SizedBox.shrink()),
                ],
              ),
            ),
          );
    final note = places.any((r) => away(r) != null)
        ? const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: StraightLineNote())
        : null;

    return Column(
      children: [
        if (!noteBelow) ?note,
        if (pinTiles && tileRow != null)
          Padding(padding: const EdgeInsets.fromLTRB(12, 2, 12, 0), child: tileRow),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(12, 2, 12, bottomPadding),
            children: [
              for (final r in due) Padding(padding: const EdgeInsets.only(bottom: 12), child: card(r)),
              if (!pinTiles) ?tileRow,
              if (rest.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(children: [for (final r in rest) card(r, grouped: true)]),
                  ),
                ),
            ],
          ),
        ),
        if (noteBelow) ?note,
      ],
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
      padding: const EdgeInsets.fromLTRB(4, 10, 0, 8),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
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
              decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(32)),
              child: Icon(
                doneTab ? Icons.task_alt : Icons.notifications_none,
                size: 44,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            if (!doneTab)
              Text(s.emptyTitle, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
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
