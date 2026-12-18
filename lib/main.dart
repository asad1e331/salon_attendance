import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'providers/attendance_provider.dart';
import 'providers/leave_provider.dart';
import 'screens/today_screen.dart';
import 'storage/hive_local_store.dart';
import 'storage/local_store.dart';

const _apiUrlOverride = String.fromEnvironment('API_URL');

String get _apiUrl {
  if (_apiUrlOverride.isNotEmpty) return _apiUrlOverride;
  // The Android emulator reaches the host computer through 10.0.2.2.
  final isAndroid =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return isAndroid ? 'http://10.0.2.2:8080' : 'http://localhost:8080';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await HiveLocalStore.open();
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
  });

  final ApiClient api;
  final LocalStore store;
  final Stream<bool>? onlineChanges;

  @override
  Widget build(BuildContext context) {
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
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        home: const TodayScreen(),
      ),
    );
  }
}
