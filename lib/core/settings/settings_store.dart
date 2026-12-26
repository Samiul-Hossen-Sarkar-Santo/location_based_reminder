import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';

/// Accent colours offered in Settings (Material 3 seed colours).
const accentColors = <Color>[
  Color(0xFF2E7D6B), // teal green (default)
  Color(0xFF3F5AA8), // indigo
  Color(0xFF8E4A9C), // plum
  Color(0xFFC0392B), // brick
  Color(0xFFD08A1C), // amber
  Color(0xFF4E6A2E), // olive
];

/// User preferences, persisted on the device. Light theme and English are
/// the defaults; whatever the user picks is remembered.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs) {
    _themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == _prefs.getString(_kTheme),
      orElse: () => ThemeMode.light,
    );
    _accent = (_prefs.getInt(_kAccent) ?? 0).clamp(0, accentColors.length - 1);
    _language = AppLanguage.fromCode(_prefs.getString(_kLanguage));
    _snoozeMinutes = _prefs.getInt(_kSnooze) ?? 10;
    _gpsOnly = _prefs.getBool(_kGpsOnly) ?? false;
    _defaultHeadsUps = (_prefs.getStringList(_kHeadsUps) ?? const [])
        .map(int.tryParse)
        .whereType<int>()
        .toList();
  }

  static const _kTheme = 'settings.theme';
  static const _kAccent = 'settings.accent';
  static const _kLanguage = 'settings.language';
  static const _kSnooze = 'settings.snooze';
  static const _kGpsOnly = 'settings.gpsOnly';
  static const _kHeadsUps = 'settings.defaultHeadsUps';

  static const snoozeChoices = [5, 10, 15, 30, 60];

  final SharedPreferences _prefs;

  late ThemeMode _themeMode;
  late int _accent;
  late AppLanguage _language;
  late int _snoozeMinutes;
  late bool _gpsOnly;
  late List<int> _defaultHeadsUps;

  ThemeMode get themeMode => _themeMode;
  int get accentIndex => _accent;
  Color get accentColor => accentColors[_accent];
  AppLanguage get language => _language;
  S get strings => S(_language);
  int get snoozeMinutes => _snoozeMinutes;
  bool get gpsOnly => _gpsOnly;
  List<int> get defaultHeadsUps => List.unmodifiable(_defaultHeadsUps);

  set themeMode(ThemeMode v) => _update(() => _themeMode = v, () => _prefs.setString(_kTheme, v.name));
  set accentIndex(int v) => _update(() => _accent = v, () => _prefs.setInt(_kAccent, v));
  set language(AppLanguage v) => _update(() => _language = v, () => _prefs.setString(_kLanguage, v.code));
  set snoozeMinutes(int v) => _update(() => _snoozeMinutes = v, () => _prefs.setInt(_kSnooze, v));
  set gpsOnly(bool v) => _update(() => _gpsOnly = v, () => _prefs.setBool(_kGpsOnly, v));
  set defaultHeadsUps(List<int> v) => _update(
        () => _defaultHeadsUps = [...v]..sort((a, b) => b.compareTo(a)),
        () => _prefs.setStringList(_kHeadsUps, v.map((e) => '$e').toList()),
      );

  /// For the export file. Same names are read back by [applyJson].
  Map<String, dynamic> toJson() => {
        'theme': _themeMode.name,
        'accent': _accent,
        'language': _language.code,
        'snoozeMinutes': _snoozeMinutes,
        'gpsOnly': _gpsOnly,
        'defaultHeadsUps': _defaultHeadsUps,
      };

  /// Applies settings from an export file. Anything missing or not
  /// understood keeps its current value.
  void applyJson(Map<String, dynamic> j) {
    final theme = ThemeMode.values.asNameMap()[j['theme']];
    if (theme != null) themeMode = theme;
    if (j['accent'] case final int v when v >= 0 && v < accentColors.length) accentIndex = v;
    if (j['language'] case final String v when AppLanguage.values.any((l) => l.code == v)) {
      language = AppLanguage.fromCode(v);
    }
    if (j['snoozeMinutes'] case final int v when snoozeChoices.contains(v)) snoozeMinutes = v;
    if (j['gpsOnly'] case final bool v) gpsOnly = v;
    if (j['defaultHeadsUps'] case final List<dynamic> v) {
      defaultHeadsUps = v.whereType<int>().where((m) => m > 0).toList();
    }
  }

  void _update(void Function() apply, Future<bool> Function() persist) {
    apply();
    notifyListeners();
    persist();
  }
}
