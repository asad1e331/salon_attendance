import 'dart:ui' show PlatformDispatcher;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'config.dart';
import 'demo/demo_backend.dart';
import 'logging.dart';
import 'providers/attendance_provider.dart';
import 'providers/leave_provider.dart';
import 'screens/today_screen.dart';
import 'storage/hive_local_store.dart';
import 'storage/local_store.dart';

/// `--dart-define=DEMO=true` runs the app against an in-memory fake server.
const _demoMode = bool.fromEnvironment('DEMO');
const _apiUrlOverride = String.fromEnvironment('API_URL');

String get _apiUrl {
  if (_apiUrlOverride.isNotEmpty) return validateApiUrl(_apiUrlOverride);
  // The Android emulator reaches the host computer through 10.0.2.2.
  final isAndroid =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return isAndroid ? 'http://10.0.2.2:8080' : 'http://localhost:8080';
}

void _logUncaughtErrors() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    logError('Flutter framework', details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logError('uncaught error', error, stack);
    return true;
  };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _logUncaughtErrors();
  final store = await HiveLocalStore.open();

  if (_demoMode) {
    final demo = DemoBackend();
    runApp(SalonApp(
      api: ApiClient(baseUrl: 'http://demo.local', client: demo.client),
      store: store,
      onlineChanges: demo.onlineChanges,
      demo: demo,
    ));
    return;
  }

  final onlineChanges = Connectivity()
      .onConnectivityChanged
      .map((results) => !results.contains(ConnectivityResult.none));
  runApp(SalonApp(
    api: ApiClient(baseUrl: _apiUrl),
    store: store,
    onlineChanges: onlineChanges,
  ));
}

class SalonApp extends StatelessWidget {
  const SalonApp({
    super.key,
    required this.api,
    required this.store,
    this.onlineChanges,
    this.demo,
  });

  final ApiClient api;
  final LocalStore store;
  final Stream<bool>? onlineChanges;

  /// Set only in demo mode.
  final DemoBackend? demo;

  @override
  Widget build(BuildContext context) {
    final demo = this.demo;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              AttendanceProvider(api, store, onlineChanges: onlineChanges)
                ..load(),
        ),
        ChangeNotifierProvider(create: (_) => LeaveProvider(api)..load()),
      ],
      child: MaterialApp(
        title: 'Salon Attendance',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        builder: demo == null
            ? null
            : (context, child) => Banner(
                  message: 'DEMO',
                  location: BannerLocation.bottomStart,
                  child: child,
                ),
        home: TodayScreen(demo: demo),
      ),
    );
  }
}
