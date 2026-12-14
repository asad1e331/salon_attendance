import '../models/attendance_record.dart';
import '../models/staff.dart';
import 'local_store.dart';

/// Used by tests in place of Hive.
class MemoryLocalStore implements LocalStore {
  final Map<String, AttendanceRecord> _pending = {};
  List<Staff> _staff = [];
  List<AttendanceRecord> _attendance = [];
  DateTime? _cachedAt;

  @override
  List<AttendanceRecord> pending() => _pending.values.toList();

  @override
  Future<void> addPending(AttendanceRecord record) async {
    _pending[record.id] = AttendanceRecord.fromJson(
      record.toJson(),
      pending: true,
    );
  }

  @override
  Future<void> removePending(String id) async {
    _pending.remove(id);
  }

  @override
  List<Staff> cachedStaff() => _staff;

  @override
  List<AttendanceRecord> cachedAttendance() => _attendance;

  @override
  DateTime? cachedAt() => _cachedAt;

  @override
  Future<void> saveCache(
    List<Staff> staff,
    List<AttendanceRecord> attendance,
  ) async {
    _staff = staff;
    _attendance = attendance;
    _cachedAt = DateTime.now();
  }

  @override
  Future<void> addToCache(AttendanceRecord record) async {
    _attendance = [
      ..._attendance.where((r) => r.staffId != record.staffId),
      record,
    ];
  }
}
