import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/l10n/strings.dart';
import '../core/settings/settings_store.dart';
import '../features/reminders/ui/home_screen.dart';
import 'action_router.dart';
import 'app_scope.dart';
import 'app_services.dart';
import 'theme.dart';

class ReminderApp extends StatefulWidget {
  const ReminderApp({super.key, required this.services, this.routeActions = true});

  final AppServices services;

  /// Off in widget tests (no platform channel).
  final bool routeActions;

  @override
  State<ReminderApp> createState() => _ReminderAppState();
}

class _ReminderAppState extends State<ReminderApp> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  ActionRouter? _router;

  AppServices get _services => widget.services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.routeActions) _router = ActionRouter(_services, _navigatorKey)..start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _services.engine.sync();
      _services.monitor.sync();
      _services.bridge.cancelResumeHint();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: _services,
      child: ListenableBuilder(
        listenable: _services.settings,
        builder: (context, _) {
          final settings = _services.settings;
          final seed = accentColors[settings.accentIndex];
          return MaterialApp(
            navigatorKey: _navigatorKey,
            debugShowCheckedModeBanner: false,
            onGenerateTitle: (_) => settings.strings.appTitle,
            theme: buildTheme(seed, Brightness.light),
            darkTheme: buildTheme(seed, Brightness.dark),
            themeMode: settings.themeMode,
            locale: settings.language.locale,
            supportedLocales: [for (final l in AppLanguage.values) l.locale],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
