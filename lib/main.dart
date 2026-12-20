import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/app_services.dart';
import 'features/location/data/tile_cache.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await TileCache.init();
  final prefs = await SharedPreferences.getInstance();
  final services = AppServices.create(prefs);
  await services.engine.start();
  services.monitor.sync(requestPermission: false);
  runApp(ReminderApp(services: services));
  // Consent form (EEA/UK/CH only) and ad SDK setup. Never shows an ad.
  unawaited(services.ads.start());
}
