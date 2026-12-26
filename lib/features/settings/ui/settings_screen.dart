import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/theme.dart';
import '../../../core/ads/banner_ad_slot.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/settings/settings_store.dart';
import '../../../core/widgets/app_mark.dart';
import '../../../core/widgets/pill_segmented.dart';
import '../../../core/widgets/section_card.dart';
import '../../backup/backup_card.dart';
import '../../editor/widgets/heads_up_editor.dart';
import '../../support/support_sheet.dart';
import 'reliability_card.dart';

/// Appearance, language, reminder defaults, reliability and offline info.
/// Every choice is saved immediately and remembered.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final settings = app.settings;
    final s = S.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.settings, style: Theme.of(context).textTheme.titleLarge)),
      bottomNavigationBar: BannerAdSlot(ads: app.ads),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Theme and language: two pill switches in one card, as designed.
          SectionCard(
            title: s.appearance,
            padding: const EdgeInsets.all(12),
            children: [
              PillSegmented<ThemeMode>(
                options: {
                  ThemeMode.light: s.themeLight,
                  ThemeMode.dark: s.themeDark,
                  ThemeMode.system: s.themeSystem,
                },
                value: settings.themeMode,
                onChanged: (v) => settings.themeMode = v,
              ),
              const SizedBox(height: 8),
              PillSegmented<AppLanguage>(
                options: {for (final l in AppLanguage.values) l: l.nativeName},
                value: settings.language,
                onChanged: (v) => settings.language = v,
              ),
            ],
          ),
          const SizedBox(height: 12),
          RowGroup(
            title: s.reminders,
            rows: [
              SettingsRow(
                label: s.snoozeLength,
                value: s.minutesLong(settings.snoozeMinutes),
                onTap: () => _pickSnooze(context),
              ),
              SettingsRow(
                label: s.defaultHeadsUpsShort,
                value: _headsUpSummary(context, settings.defaultHeadsUps),
                onTap: () => _editHeadsUps(context),
              ),
            ],
          ),
          ListenableBuilder(
            listenable: app.ads,
            builder: (context, _) => app.ads.ready
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _SupportCard(
                      title: s.supportApp,
                      subtitle: s.supportAppHint,
                      onTap: () => showSupportSheet(context),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 12),
          const BackupCard(),
          const SizedBox(height: 12),
          const ReliabilityCard(),
          const SizedBox(height: 12),
          RowGroup(
            title: s.offline,
            rows: [
              SettingsRow(
                label: s.gpsOnly,
                hint: s.gpsOnlyHint,
                trailing: Switch(value: settings.gpsOnly, onChanged: (v) => settings.gpsOnly = v),
                onTap: () => settings.gpsOnly = !settings.gpsOnly,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: app.ads,
            builder: (context, _) => RowGroup(
              title: s.about,
              rows: [
                if (app.ads.privacyOptionsRequired)
                  SettingsRow(
                    label: s.privacyChoices,
                    hint: s.privacyChoicesHint,
                    onTap: app.ads.showPrivacyOptions,
                  ),
                SettingsRow(label: s.widgetHint),
                SettingsRow(label: s.mapAttribution),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _headsUpSummary(BuildContext context, List<int> minutes) {
    final s = S.of(context);
    if (minutes.isEmpty) return s.none;
    if (minutes.length > 1) return s.headsUpCount(minutes.length);
    return s.before(AppScope.of(context).format.offset(minutes.first));
  }

  static Future<void> _pickSnooze(BuildContext context) {
    final settings = AppScope.read(context).settings;
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheet) {
        final s = S.of(sheet);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Text(s.snoozeLength, style: Theme.of(sheet).textTheme.headlineSmall),
                ),
                RowGroup(rows: [
                  for (final m in SettingsStore.snoozeChoices)
                    SettingsRow(
                      label: s.minutesLong(m),
                      trailing: settings.snoozeMinutes == m
                          ? Icon(Icons.check, color: Theme.of(sheet).colorScheme.onSurface)
                          : const SizedBox(width: 24),
                      onTap: () {
                        settings.snoozeMinutes = m;
                        Navigator.of(sheet).pop();
                      },
                    ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<void> _editHeadsUps(BuildContext context) {
    final settings = AppScope.read(context).settings;
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => ListenableBuilder(
        listenable: settings,
        builder: (sheet, _) {
          final s = S.of(sheet);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.defaultHeadsUpsShort, style: Theme.of(sheet).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(s.defaultHeadsUps, style: TextStyle(color: Theme.of(sheet).colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 16),
                  HeadsUpEditor(
                    value: settings.defaultHeadsUps,
                    onChanged: (v) => settings.defaultHeadsUps = v,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Support the app": the opt-in rewarded ad, as its own sky-blue card with
/// the app mark, so it reads as a friendly ask and not a setting.
class _SupportCard extends StatelessWidget {
  const _SupportCard({required this.title, required this.subtitle, required this.onTap});

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = TonalColors.of(context).time;
    return Material(
      color: tone.container,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              const AppMark(size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: tone.onContainer)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontSize: 13, height: 1.35, color: tone.onContainer)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: tone.accent),
            ],
          ),
        ),
      ),
    );
  }
}
