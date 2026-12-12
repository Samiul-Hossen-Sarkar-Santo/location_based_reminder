import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/reminder.dart';

/// All reminders, in memory and saved on the device. Nothing is sent
/// anywhere, so everything works offline.
class ReminderStore extends ChangeNotifier {
  ReminderStore(this._prefs) {
    _load();
  }

  /// Same key as version 1, so existing reminders carry over.
  static const _key = 'reminders_v1';

  final SharedPreferences _prefs;
  final List<Reminder> _items = [];

  List<Reminder> get all => List.unmodifiable(_items);

  Reminder? byId(String? id) {
    if (id == null) return null;
    for (final r in _items) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Place reminders that should currently be watched.
  List<Reminder> get watchedPlaces => _items
      .where((r) => r.isPlace && r.hasPlace && r.enabled && !r.isCompleted && r.firedAt == null)
      .toList();

  bool get hasWatchedPlaces => watchedPlaces.isNotEmpty;

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      _items
        ..clear()
        ..addAll(list.map((e) => Reminder.fromJson((e as Map).cast<String, dynamic>())));
    } catch (e) {
      debugPrint('Could not read saved reminders: $e');
    }
  }

  Future<void> _save() => _prefs.setString(
        _key,
        jsonEncode(_items.map((r) => r.toJson()).toList()),
      );

  Future<void> upsert(Reminder reminder) => upsertAll([reminder]);

  /// Saves several changes with a single notification and write.
  Future<void> upsertAll(Iterable<Reminder> reminders) async {
    var changed = false;
    for (final reminder in reminders) {
      final i = _items.indexWhere((r) => r.id == reminder.id);
      if (i == -1) {
        _items.insert(0, reminder);
      } else {
        _items[i] = reminder;
      }
      changed = true;
    }
    if (!changed) return;
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) => removeWhere((r) => r.id == id);

  Future<void> removeWhere(bool Function(Reminder r) test) async {
    final before = _items.length;
    _items.removeWhere(test);
    if (_items.length == before) return;
    notifyListeners();
    await _save();
  }
}
