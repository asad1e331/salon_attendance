import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../models/attendance_record.dart';
import '../models/staff.dart';

class AttendanceProvider extends ChangeNotifier {
  AttendanceProvider(this._api);

  final ApiClient _api;

  List<Staff> _staff = [];
  List<AttendanceRecord> _records = [];
  final Set<String> _pending = {};
  final Map<String, String> _checkInErrors = {};
  bool _isLoading = false;
  String? _error;
  DateTime? _lastUpdated;
  int _loadId = 0;
  bool _disposed = false;

  List<Staff> get staff => List.unmodifiable(_staff);
  List<AttendanceRecord> get records => List.unmodifiable(_records);
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Null until the first successful load.
  DateTime? get lastUpdated => _lastUpdated;
  bool get hasData => _lastUpdated != null;

  bool isCheckingIn(String staffId) => _pending.contains(staffId);
  String? checkInError(String staffId) => _checkInErrors[staffId];

  AttendanceRecord? recordFor(String staffId) {
    for (final record in _records) {
      if (record.staffId == staffId) return record;
    }
    return null;
  }

  Future<void> load() async {
    final id = ++_loadId;
    _isLoading = true;
    _error = null;
    _notify();

    try {
      final results = await Future.wait([
        _api.fetchStaff(),
        _api.fetchTodayAttendance(),
      ]);
      // A newer load has started (or we are gone): ignore this old answer.
      if (_disposed || id != _loadId) return;
      _staff = results[0] as List<Staff>;
      _records = results[1] as List<AttendanceRecord>;
      _lastUpdated = DateTime.now();
      _checkInErrors.clear();
    } catch (e) {
      if (_disposed || id != _loadId) return;
      _error = _messageFor(e);
    }
    _isLoading = false;
    _notify();
  }

  /// Keeps the current list on screen while fetching.
  Future<void> refresh() => load();

  /// A staff member is shown as checked in only after the server confirms it.
  Future<void> checkIn(String staffId) async {
    if (_pending.contains(staffId) || recordFor(staffId) != null) return;
    _pending.add(staffId);
    _checkInErrors.remove(staffId);
    _notify();

    try {
      final record = await _api.checkIn(staffId);
      if (_disposed) return;
      _records = [
        ..._records.where((r) => r.staffId != staffId),
        record,
      ];
      _pending.remove(staffId);
      // A load already in flight may not include this record, so restart it.
      if (_isLoading) {
        await load();
        return;
      }
    } catch (e) {
      if (_disposed) return;
      _pending.remove(staffId);
      _checkInErrors[staffId] = 'Not confirmed. ${_messageFor(e)}';
    }
    _notify();
  }

  String _messageFor(Object error) =>
      error is ApiException ? error.message : 'Something went wrong.';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
