import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salon_attendance/api/api_client.dart';
import 'package:salon_attendance/main.dart';
import 'package:salon_attendance/providers/attendance_provider.dart';

ApiClient apiWith(Future<http.Response> Function(http.Request) handler) =>
    ApiClient(baseUrl: 'http://test', client: MockClient(handler));

void main() {
  testWidgets('shows loading, then the empty message', (tester) async {
    final gate = Completer<void>();
    await tester.pumpWidget(SalonApp(api: apiWith((_) async {
      await gate.future;
      return http.Response('[]', 200);
    })));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('No check-ins yet today.'), findsOneWidget);
  });

  testWidgets('shows an error card and Retry recovers', (tester) async {
    var online = false;
    await tester.pumpWidget(SalonApp(api: apiWith((_) async {
      if (!online) throw http.ClientException('offline');
      return http.Response('[]', 200);
    })));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);

    online = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No check-ins yet today.'), findsOneWidget);
  });

  test('a failed check-in is not shown as checked in', () async {
    final provider = AttendanceProvider(apiWith((_) async {
      throw http.ClientException('offline');
    }));

    await provider.checkIn('1');

    expect(provider.recordFor('1'), isNull);
    expect(provider.checkInError('1'), startsWith('Not confirmed.'));
    expect(provider.isCheckingIn('1'), isFalse);
  });

  test('disposing during a load does not throw', () async {
    final gate = Completer<void>();
    final provider = AttendanceProvider(apiWith((_) async {
      await gate.future;
      return http.Response('[]', 200);
    }));

    final loading = provider.load();
    provider.dispose();
    gate.complete();

    await expectLater(loading, completes);
  });
}
