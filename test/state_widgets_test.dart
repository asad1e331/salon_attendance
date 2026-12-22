import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salon_attendance/api/api_exception.dart';
import 'package:salon_attendance/main.dart';
import 'package:salon_attendance/storage/memory_local_store.dart';
import 'package:salon_attendance/widgets/error_card.dart';

import 'helpers/fake_api_client.dart';

/// The Retry button on the error card. `FilledButton.icon` builds a subclass
/// of FilledButton, so match by type check instead of `find.byType`.
Finder retryButton() => find.ancestor(
      of: find.text('Retry'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );

void main() {
  testWidgets('loading: shows a spinner until the server answers',
      (tester) async {
    final api = FakeApiClient(staff: sampleStaff)
      ..fetchGate = Completer<void>();

    await tester.pumpWidget(SalonApp(api: api, store: MemoryLocalStore()));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(ErrorCard), findsNothing);

    api.fetchGate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('No check-ins yet today.'), findsOneWidget);
  });

  testWidgets('error: shows the message and a Retry button', (tester) async {
    final api = FakeApiClient()..fetchError = const NetworkException();

    await tester.pumpWidget(SalonApp(api: api, store: MemoryLocalStore()));
    await tester.pumpAndSettle();

    expect(find.byType(ErrorCard), findsOneWidget);
    expect(find.text(const NetworkException().message), findsOneWidget);
    expect(retryButton(), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('error: tapping Retry asks the server again and recovers',
      (tester) async {
    final api = FakeApiClient(staff: sampleStaff)
      ..fetchError = const NetworkException();
    await tester.pumpWidget(SalonApp(api: api, store: MemoryLocalStore()));
    await tester.pumpAndSettle();
    expect(api.fetchStaffCalls, 1);

    // The server is back and has one check-in.
    api
      ..fetchError = null
      ..attendance = [todayRecord(sampleStaff[0])];
    await tester.tap(retryButton());
    await tester.pumpAndSettle();

    expect(api.fetchStaffCalls, 2);
    expect(find.byType(ErrorCard), findsNothing);
    expect(find.text('Ayesha Khan'), findsOneWidget);
  });

  testWidgets('error with saved data: banner with Retry, not the full card',
      (tester) async {
    final store = MemoryLocalStore();
    await store.saveCache(sampleStaff, []);
    final api = FakeApiClient()..fetchError = const NetworkException();

    await tester.pumpWidget(SalonApp(api: api, store: store));
    await tester.pumpAndSettle();

    expect(find.byType(ErrorCard), findsNothing);
    expect(find.byType(MaterialBanner), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
    expect(find.textContaining(const NetworkException().message),
        findsOneWidget);
  });
}
