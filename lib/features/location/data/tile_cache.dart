import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:path_provider/path_provider.dart';

/// Keeps map tiles you have looked at on the phone so the map still shows
/// them offline. flutter_map caches by default, but in a folder Android may
/// clear and only while the server's freshness lasts; here tiles go to app
/// storage and count as fresh for 30 days.
class TileCache {
  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      final dir = await getApplicationSupportDirectory();
      BuiltInMapCachingProvider.getOrCreateInstance(
        cacheDirectory: '${dir.path}/map_tiles',
        maxCacheSize: 300 * 1024 * 1024,
        overrideFreshAge: const Duration(days: 30),
      );
    } catch (e) {
      debugPrint('Map tile cache unavailable: $e');
    }
  }
}
