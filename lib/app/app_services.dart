import 'package:shared_preferences/shared_preferences.dart';

import '../core/ads/ads_service.dart';
import '../core/l10n/formatters.dart';
import '../core/l10n/strings.dart';
import '../core/platform/native_bridge.dart';
import '../core/settings/settings_store.dart';
import '../features/location/data/location_monitor.dart';
import '../features/location/data/nearby_places.dart';
import '../features/location/data/place_search.dart';
import '../features/location/data/shared_place_resolver.dart';
import '../features/reminders/data/reminder_store.dart';
import '../features/reminders/domain/reminder_engine.dart';

/// Everything the app needs, created once and wired together here. Screens
/// get it through `AppScope.of(context)`.
class AppServices {
  AppServices._({
    required this.prefs,
    required this.settings,
    required this.store,
    required this.bridge,
    required this.engine,
    required this.monitor,
    required this.placeSearch,
    required this.sharedPlaces,
    required this.ads,
  });

  final SharedPreferences prefs;
  final SettingsStore settings;
  final ReminderStore store;
  final NativeBridge bridge;
  final ReminderEngine engine;
  final LocationMonitor monitor;
  final PlaceSearch placeSearch;
  final SharedPlaceResolver sharedPlaces;
  final AdsService ads;

  S get strings => settings.strings;
  Formatters get format => Formatters(strings);

  static AppServices create(SharedPreferences prefs, {NativeBridge? bridge}) {
    final settings = SettingsStore(prefs);
    final store = ReminderStore(prefs);
    final nativeBridge = bridge ?? NativeBridge();
    final engine = ReminderEngine(store: store, settings: settings, bridge: nativeBridge);
    final search = PlaceSearch();
    final monitor = LocationMonitor(
      store: store,
      settings: settings,
      prefs: prefs,
      nearby: NearbyPlaces(search: search, prefs: prefs),
      onTriggered: engine.placesTriggered,
    );
    return AppServices._(
      prefs: prefs,
      settings: settings,
      store: store,
      bridge: nativeBridge,
      engine: engine,
      monitor: monitor,
      placeSearch: search,
      sharedPlaces: SharedPlaceResolver(search: search),
      ads: AdsService(prefs),
    );
  }

  void dispose() {
    monitor.dispose();
    engine.dispose();
    ads.dispose();
  }
}
