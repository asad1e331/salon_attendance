import 'package:hive_flutter/hive_flutter.dart';

import '../models/attendance_record.dart';
import '../models/staff.dart';
import 'local_store.dart';

class HiveLocalStore implements LocalStore {
  HiveLocalStore._(this._pending, this._cache);

  static Future<HiveLocalStore> open() async {
    await Hive.initFlutter();
    return HiveLocalStore._(
      await Hive.openBox<dynamic>('pending_checkins'),
      await Hive.openBox<dynamic>('cache'),
    );
  }

  final Box<dynamic> _pending;
  final Box<dynamic> _cache;

  @override
  List<AttendanceRecord> pending() => _pending.values
      .map((e) => AttendanceRecord.fromJson(_map(e), pending: true))
      .toList()
    ..sort((a, b) => a.checkedInAt.compareTo(b.checkedInAt));

  @override
  Future<void> addPending(AttendanceRecord record) async {
    await _pending.put(record.id, record.toJson());
    await _pending.flush();
  }

  @override
  Future<void> removePending(String id) => _pending.delete(id);

  @override
  List<Staff> cachedStaff() =>
      _list('staff').map((e) => Staff.fromJson(_map(e))).toList();

  @override
  List<AttendanceRecord> cachedAttendance() => _list('attendance')
      .map((e) => AttendanceRecord.fromJson(_map(e)))
      .toList();

  @override
  DateTime? cachedAt() {
    final value = _cache.get('cachedAt') as String?;
    return value == null ? null : DateTime.parse(value);
  }

  @override
  Future<void> saveCache(
    List<Staff> staff,
    List<AttendanceRecord> attendance,
  ) =>
      _cache.putAll({
        'staff': staff.map((s) => s.toJson()).toList(),
        'attendance': attendance.map((r) => r.toJson()).toList(),
        'cachedAt': DateTime.now().toIso8601String(),
      });

  @override
  Future<void> addToCache(AttendanceRecord record) => _cache.put('attendance', [
        ..._list('attendance')
            .where((e) => _map(e)['staffId'] != record.staffId),
        record.toJson(),
      ]);

  List<dynamic> _list(String key) =>
      _cache.get(key) as List<dynamic>? ?? const [];

  Map<String, dynamic> _map(dynamic value) =>
      Map<String, dynamic>.from(value as Map);
}
