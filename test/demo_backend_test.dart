import 'package:flutter_test/flutter_test.dart';
import 'package:salon_attendance/api/api_client.dart';
import 'package:salon_attendance/api/api_exception.dart';
import 'package:salon_attendance/demo/demo_backend.dart';
import 'package:salon_attendance/models/attendance_record.dart';
import 'package:salon_attendance/models/leave_request.dart';

AttendanceRecord record(String id, String staffId) => AttendanceRecord(
      id: id,
      staffId: staffId,
      staffName: 'ignored by the server',
      checkedInAt: DateTime.now(),
    );

void main() {
  late DemoBackend demo;
  late ApiClient api;

  setUp(() {
    demo = DemoBackend(latency: Duration.zero);
    api = ApiClient(baseUrl: 'http://demo.local', client: demo.client);
  });

  test('the same check-in sent twice is stored once', () async {
    await api.checkIn(record('a-1', '1'));
    await api.checkIn(record('a-1', '1'));

    expect(await api.fetchTodayAttendance(), hasLength(1));
  });

  test('one person cannot check in twice in a day', () async {
    await api.checkIn(record('a-1', '1'));
    final second = await api.checkIn(record('a-2', '1'));

    expect(second.id, 'a-1');
    expect(await api.fetchTodayAttendance(), hasLength(1));
  });

  test('with no connection nothing is stored', () async {
    demo.setOffline(true);

    await expectLater(
      api.checkIn(record('a-1', '1')),
      throwsA(isA<NetworkException>()),
    );

    demo.setOffline(false);
    expect(await api.fetchTodayAttendance(), isEmpty);
  });

  test('a bad id or an unknown person is refused', () async {
    await expectLater(
      api.checkIn(record('bad id!', '1')),
      throwsA(isA<ServerException>()
          .having((e) => e.statusCode, 'statusCode', 400)),
    );
    await expectLater(
      api.checkIn(record('a-3', '99')),
      throwsA(isA<ServerException>()
          .having((e) => e.statusCode, 'statusCode', 404)),
    );
  });

  test('leave: repeating a decision is fine, reversing it is a conflict',
      () async {
    final approved = await api.decideLeave('l1', LeaveStatus.approved);
    expect(approved.status, LeaveStatus.approved);

    await api.decideLeave('l1', LeaveStatus.approved);

    await expectLater(
      api.decideLeave('l1', LeaveStatus.rejected),
      throwsA(isA<ConflictException>()),
    );
  });

  test('going back online is announced', () async {
    final events = <bool>[];
    final subscription = demo.onlineChanges.listen(events.add);

    demo.setOffline(true);
    demo.setOffline(false);
    await Future<void>.delayed(Duration.zero);

    expect(events, [false, true]);
    await subscription.cancel();
  });
}
