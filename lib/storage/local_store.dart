import '../models/attendance_record.dart';
import '../models/staff.dart';

/// What the app keeps on the phone.
abstract class LocalStore {
  /// Check-ins the server has not confirmed yet, oldest first.
  List<AttendanceRecord> pending();
  Future<void> addPending(AttendanceRecord record);
  Future<void> removePending(String id);

  /// Last data received from the server, for use without a connection.
  List<Staff> cachedStaff();
  List<AttendanceRecord> cachedAttendance();
  DateTime? cachedAt();
  Future<void> saveCache(List<Staff> staff, List<AttendanceRecord> attendance);
  Future<void> addToCache(AttendanceRecord record);
}
