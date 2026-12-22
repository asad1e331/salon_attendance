import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:salon_attendance/api/api_exception.dart';
import 'package:salon_attendance/providers/attendance_provider.dart';
import 'package:salon_attendance/storage/memory_local_store.dart';

import 'helpers/fake_api_client.dart';

/// Lets queued async work (stream events, retries) finish.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeApiClient api;
  late MemoryLocalStore store;
  late AttendanceProvider provider;

  setUp(() {
    api = FakeApiClient(staff: sampleStaff);
    store = MemoryLocalStore();
    // A long retry delay so no background timer fires during a test.
    provider = AttendanceProvider(
      api,
      store,
      retryEvery: const Duration(hours: 1),
    );
    addTearDown(provider.dispose);
  });

  group('load', () {
    test('success fills staff and today\'s records', () async {
      api.attendance = [todayRecord(sampleStaff[0])];

      await provider.load();

      expect(provider.staff.map((s) => s.name), ['Ayesha Khan', 'Bilal Ahmed']);
      expect(provider.records, hasLength(1));
      expect(provider.records.single.staffName, 'Ayesha Khan');
      expect(provider.error, isNull);
      expect(provider.isLoading, isFalse);
      expect(provider.hasData, isTrue);
      expect(store.cachedStaff(), hasLength(2)); // saved for offline use
    });

    test('tells listeners when loading starts and ends', () async {
      final states = <bool>[];
      provider.addListener(() => states.add(provider.isLoading));

      await provider.load();

      expect(states, [true, false]);
    });

    test('failure sets a readable error and no data', () async {
      api.fetchError = const NetworkException();

      await provider.load();

      expect(provider.error, const NetworkException().message);
      expect(provider.isLoading, isFalse);
      expect(provider.hasData, isFalse);
      expect(provider.staff, isEmpty);
    });

    test('a server error is shown with its status code', () async {
      api.fetchError = const ServerException(500);

      await provider.load();

      expect(provider.error, 'The server returned an error (500).');
    });

    test('loading again after a failure clears the error', () async {
      api.fetchError = const NetworkException();
      await provider.load();

      api.fetchError = null;
      await provider.load();

      expect(provider.error, isNull);
      expect(provider.hasData, isTrue);
      expect(provider.staff, hasLength(2));
    });

    test('a failed refresh keeps the data already on screen', () async {
      await provider.load();

      api.fetchError = const RequestTimeoutException();
      await provider.load();

      expect(provider.error, const RequestTimeoutException().message);
      expect(provider.staff, hasLength(2));
      expect(provider.hasData, isTrue);
    });
  });

  group('sync queue', () {
    Future<void> loadThenGoOffline() async {
      await provider.load();
      api.checkInError = const NetworkException();
    }

    test('an offline check-in stays pending and a second tap is ignored',
        () async {
      await loadThenGoOffline();

      await provider.checkIn('1');
      await provider.checkIn('1');

      expect(store.pending(), hasLength(1));
      expect(provider.recordFor('1')!.pending, isTrue);
      expect(api.checkInCalls, 1);
      expect(api.savedRecords, isEmpty);
    });

    test('successful sync sends the check-in once and clears pending',
        () async {
      await loadThenGoOffline();
      await provider.checkIn('1');
      api.checkInError = null;
      final callsBefore = api.checkInCalls;

      // Two overlapping syncs must still send only once.
      await Future.wait([provider.syncPending(), provider.syncPending()]);

      expect(api.checkInCalls - callsBefore, 1);
      expect(api.savedRecords, hasLength(1));
      expect(store.pending(), isEmpty);
      expect(provider.records, hasLength(1));
      expect(provider.records.single.pending, isFalse);
      expect(provider.checkInError('1'), isNull);
    });

    test('failed sync (reply lost) retries with the same id, no duplicate',
        () async {
      await provider.load();
      // The server stores the record, but the app never hears back.
      api.failNextCheckIn(const NetworkException(), serverSavesFirst: true);

      await provider.checkIn('1');
      expect(store.pending(), hasLength(1)); // app still thinks it is unsent
      expect(api.savedRecords, hasLength(1));

      await provider.syncPending(); // the retry

      expect(api.checkInIds, hasLength(2));
      expect(api.checkInIds.first, api.checkInIds.last);
      expect(api.savedRecords, hasLength(1)); // still one row on the server
      expect(store.pending(), isEmpty);
      expect(provider.records, hasLength(1));
      expect(provider.records.single.pending, isFalse);
    });

    test('a server error keeps it pending with a message, then recovers',
        () async {
      await provider.load();
      api.failNextCheckIn(const ServerException(500));

      await provider.checkIn('1');

      expect(store.pending(), hasLength(1));
      expect(provider.checkInError('1'), contains('Not sent yet'));
      expect(provider.checkInError('1'), contains('(500)'));
      expect(api.savedRecords, isEmpty);

      await provider.syncPending();

      expect(store.pending(), isEmpty);
      expect(provider.checkInError('1'), isNull);
      expect(api.savedRecords, hasLength(1));
    });

    test('several offline check-ins are sent in the order they were made',
        () async {
      await loadThenGoOffline();
      await provider.checkIn('1');
      await provider.checkIn('2');
      final queued = store.pending().map((r) => r.id).toList();
      expect(queued, hasLength(2));
      api.checkInError = null;
      api.checkInIds.clear();

      await provider.syncPending();

      expect(api.checkInIds, queued);
      expect(api.savedRecords.map((r) => r.staffId), ['1', '2']);
      expect(store.pending(), isEmpty);
      expect(provider.records, hasLength(2));
    });

    test('the network coming back sends what is waiting', () async {
      final online = StreamController<bool>();
      addTearDown(online.close);
      final listening = AttendanceProvider(
        api,
        store,
        onlineChanges: online.stream,
        retryEvery: const Duration(hours: 1),
      );
      addTearDown(listening.dispose);
      await listening.load();
      api.checkInError = const NetworkException();
      await listening.checkIn('1');
      expect(store.pending(), hasLength(1));

      api.checkInError = null;
      online.add(true);
      await settle();

      expect(store.pending(), isEmpty);
      expect(api.savedRecords, hasLength(1));
    });
  });
}
