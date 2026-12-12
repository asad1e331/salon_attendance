import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'providers/attendance_provider.dart';
import 'screens/today_screen.dart';

const _apiUrlOverride = String.fromEnvironment('API_URL');

String get _apiUrl {
  if (_apiUrlOverride.isNotEmpty) return _apiUrlOverride;
  // The Android emulator reaches the host computer through 10.0.2.2.
  final isAndroid =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return isAndroid ? 'http://10.0.2.2:8080' : 'http://localhost:8080';
}

void main() {
  runApp(SalonApp(api: ApiClient(baseUrl: _apiUrl)));
}

class SalonApp extends StatelessWidget {
  const SalonApp({super.key, required this.api});

  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AttendanceProvider(api)..load(),
      child: MaterialApp(
        title: 'Salon Attendance',
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        home: const TodayScreen(),
      ),
    );
  }
}
