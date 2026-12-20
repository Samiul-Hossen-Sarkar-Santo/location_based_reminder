import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/settings/settings_store.dart';
import '../../../core/widgets/section_card.dart';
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
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(s.settings, style: Theme.of(context).textTheme.titleLarge)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SectionCard(
            title: s.appearance,
            children: [
              Text(s.theme, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined), label: Text(s.themeLight)),
                  ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined), label: Text(s.themeDark)),
                  ButtonSegment(value: ThemeMode.system, icon: const Icon(Icons.brightness_auto_outlined), label: Text(s.themeSystem)),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (v) => settings.themeMode = v.first,
              ),
              const SizedBox(height: 16),
              Text(s.accentColor, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < accentColors.length; i++)
                    InkResponse(
                      onTap: () => settings.accentIndex = i,
                      radius: 26,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accentColors[i],
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: settings.accentIndex == i ? scheme.onSurface : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: settings.accentIndex == i ? const Icon(Icons.check, color: Colors.white) : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.language,
            children: [
              SegmentedButton<AppLanguage>(
                segments: [
                  for (final l in AppLanguage.values) ButtonSegment(value: l, label: Text(l.nativeName)),
                ],
                selected: {settings.language},
                onSelectionChanged: (v) => settings.language = v.first,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.reminders,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.snooze, color: scheme.primary),
                title: Text(s.snoozeLength),
                trailing: DropdownButton<int>(
                  value: settings.snoozeMinutes,
                  underline: const SizedBox.shrink(),
                  borderRadius: BorderRadius.circular(16),
                  items: [
                    for (final m in SettingsStore.snoozeChoices)
                      DropdownMenuItem(value: m, child: Text(s.minutesLong(m))),
                  ],
                  onChanged: (v) => v == null ? null : settings.snoozeMinutes = v,
                ),
              ),
              const SizedBox(height: 4),
              Text(s.defaultHeadsUps, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              HeadsUpEditor(
                value: settings.defaultHeadsUps,
                onChanged: (v) => settings.defaultHeadsUps = v,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const ReliabilityCard(),
          const SizedBox(height: 12),
          SectionCard(
            title: s.offline,
            subtitle: s.offlineInfo,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.gpsOnly),
                subtitle: Text(s.gpsOnlyHint),
                value: settings.gpsOnly,
                onChanged: (v) => settings.gpsOnly = v,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.about,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.widgets_outlined, color: scheme.primary),
                title: Text(s.widgetHint),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.map_outlined, color: scheme.primary),
                title: Text(s.mapAttribution),
              ),
              ListenableBuilder(
                listenable: app.ads,
                builder: (context, _) => Column(
                  children: [
                    if (app.ads.ready)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.favorite_border, color: scheme.primary),
                        title: Text(s.supportApp),
                        subtitle: Text(s.supportAppHint),
                        onTap: () => showSupportSheet(context),
                      ),
                    if (app.ads.privacyOptionsRequired)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.privacy_tip_outlined, color: scheme.primary),
                        title: Text(s.privacyChoices),
                        subtitle: Text(s.privacyChoicesHint),
                        onTap: app.ads.showPrivacyOptions,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
