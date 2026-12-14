import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salon_attendance/api/api_client.dart';
import 'package:salon_attendance/main.dart';
import 'package:salon_attendance/models/staff.dart';
import 'package:salon_attendance/providers/attendance_provider.dart';
import 'package:salon_attendance/storage/memory_local_store.dart';

ApiClient apiWith(Future<http.Response> Function(http.Request) handler) =>
    ApiClient(baseUrl: 'http://test', client: MockClient(handler));

Future<MemoryLocalStore> storeWithStaff() async {
  final store = MemoryLocalStore();
  await store.saveCache(
    const [Staff(id: '1', name: 'Ayesha', role: 'Stylist')],
    [],
  );
  return store;
}

void main() {
  testWidgets('shows loading, then the empty message', (tester) async {
    final gate = Completer<void>();
    await tester.pumpWidget(SalonApp(
      store: MemoryLocalStore(),
      api: apiWith((_) async {
        await gate.future;
        return http.Response('[]', 200);
      }),
    ));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('No check-ins yet today.'), findsOneWidget);
  });

  testWidgets('shows an error card and Retry recovers', (tester) async {
    var online = false;
    await tester.pumpWidget(SalonApp(
      store: MemoryLocalStore(),
      api: apiWith((_) async {
        if (!online) throw http.ClientException('offline');
        return http.Response('[]', 200);
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);

    online = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No check-ins yet today.'), findsOneWidget);
  });

  test('offline check-in is saved as pending, then sent once', () async {
    var online = false;
    var posts = 0;
    final store = await storeWithStaff();
    final provider = AttendanceProvider(
      apiWith((request) async {
        if (!online) throw http.ClientException('offline');
        posts++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({...body, 'staffName': 'Ayesha'}),
          201,
        );
      }),
      store,
    );

    await provider.checkIn('1');
    await provider.checkIn('1'); // second tap
    expect(store.pending(), hasLength(1));
    expect(provider.recordFor('1')!.pending, isTrue);

    online = true;
    await Future.wait([provider.syncPending(), provider.syncPending()]);
    expect(posts, 1);
    expect(store.pending(), isEmpty);
    expect(provider.records, hasLength(1));
    expect(provider.records.single.pending, isFalse);
    provider.dispose();
  });

  test('a retry after a failed reply uses the same id', () async {
    final ids = <String>[];
    final store = await storeWithStaff();
    final provider = AttendanceProvider(
      apiWith((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        ids.add(body['id'] as String);
        if (ids.length == 1) return http.Response('', 500);
        return http.Response(
          jsonEncode({...body, 'staffName': 'Ayesha'}),
          200,
        );
      }),
      store,
    );

    await provider.checkIn('1');
    expect(store.pending(), hasLength(1));
    await provider.syncPending();

    expect(ids, hasLength(2));
    expect(ids.first, ids.last);
    expect(provider.records, hasLength(1));
    provider.dispose();
  });

  test('disposing during a load does not throw', () async {
    final gate = Completer<void>();
    final provider = AttendanceProvider(
      apiWith((_) async {
        await gate.future;
        return http.Response('[]', 200);
      }),
      MemoryLocalStore(),
    );

    final loading = provider.load();
    provider.dispose();
    gate.complete();

    await expectLater(loading, completes);
  });
}
