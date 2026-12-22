import 'dart:async';
import 'dart:collection';

import 'package:salon_attendance/api/api_client.dart';
import 'package:salon_attendance/models/attendance_record.dart';
import 'package:salon_attendance/models/leave_request.dart';
import 'package:salon_attendance/models/staff.dart';

const sampleStaff = [
  Staff(id: '1', name: 'Ayesha Khan', role: 'Stylist'),
  Staff(id: '2', name: 'Bilal Ahmed', role: 'Barber'),
];

/// A check-in for [staff] made today at [minute] past 8.
AttendanceRecord todayRecord(Staff staff, {int minute = 0}) {
  final now = DateTime.now();
  return AttendanceRecord(
    id: 'r-${staff.id}',
    staffId: staff.id,
    staffName: staff.name,
    checkedInAt: DateTime(now.year, now.month, now.day, 8, minute),
  );
}

class _ScriptedFailure {
  const _ScriptedFailure(this.error, this.serverSavesFirst);
  final Object error;
  final bool serverSavesFirst;
}

/// A stand-in for [ApiClient] that tests can script. No network is used.
///
/// Like the real server it keeps one record per id and one per person, so a
/// repeated check-in never creates a second row. Tests read [savedRecords] to
/// see what the "server" holds.
class FakeApiClient implements ApiClient {
  FakeApiClient({List<Staff>? staff, List<AttendanceRecord>? attendance})
      : staff = staff ?? [],
        attendance = attendance ?? [];

  /// What `GET /staff` returns.
  List<Staff> staff;

  /// What `GET /attendance/today` returns, before check-ins sent by the app.
  List<AttendanceRecord> attendance;

  /// While set, both GET calls throw this.
  Object? fetchError;

  /// While set, every check-in throws this and nothing is saved (offline).
  Object? checkInError;

  /// While set, both GET calls wait for it. Lets a test look at the loading
  /// state.
  Completer<void>? fetchGate;

  int fetchStaffCalls = 0;
  int fetchAttendanceCalls = 0;
  int checkInCalls = 0;

  /// The id of every check-in sent, in order, including failed attempts.
  final List<String> checkInIds = [];

  final Queue<_ScriptedFailure> _failures = Queue();
  final Map<String, AttendanceRecord> _saved = {};

  /// Check-ins the "server" has stored.
  List<AttendanceRecord> get savedRecords => List.unmodifiable(_saved.values);

  /// Makes the next check-in fail once with [error]. With [serverSavesFirst]
  /// the server stores the record and only the reply is lost.
  void failNextCheckIn(Object error, {bool serverSavesFirst = false}) =>
      _failures.add(_ScriptedFailure(error, serverSavesFirst));

  @override
  String get baseUrl => 'http://fake';

  @override
  Duration get timeout => const Duration(seconds: 8);

  @override
  Future<List<Staff>> fetchStaff() async {
    fetchStaffCalls++;
    await _waitForGate();
    _throwIfFetchFails();
    return List.of(staff);
  }

  @override
  Future<List<AttendanceRecord>> fetchTodayAttendance() async {
    fetchAttendanceCalls++;
    await _waitForGate();
    _throwIfFetchFails();
    return [...attendance, ..._saved.values];
  }

  @override
  Future<AttendanceRecord> checkIn(AttendanceRecord record) async {
    checkInCalls++;
    checkInIds.add(record.id);
    final offline = checkInError;
    if (offline != null) throw offline;
    if (_failures.isNotEmpty) {
      final failure = _failures.removeFirst();
      if (failure.serverSavesFirst) _save(record);
      throw failure.error;
    }
    return _save(record);
  }

  @override
  Future<List<LeaveRequest>> fetchLeaveRequests() async => [];

  @override
  Future<LeaveRequest> decideLeave(String id, LeaveStatus status) =>
      throw UnimplementedError('Leave is not needed by these tests.');

  @override
  void close() {}

  AttendanceRecord _save(AttendanceRecord record) {
    for (final saved in _saved.values) {
      if (saved.id == record.id || saved.staffId == record.staffId) {
        return saved;
      }
    }
    // Round trip through JSON, as the real server reply would be.
    final saved = AttendanceRecord.fromJson(record.toJson());
    _saved[saved.id] = saved;
    return saved;
  }

  Future<void> _waitForGate() async {
    final gate = fetchGate;
    if (gate != null) await gate.future;
  }

  void _throwIfFetchFails() {
    final error = fetchError;
    if (error != null) throw error;
  }
}
