import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../logging.dart';
import '../models/attendance_record.dart';
import '../models/staff.dart';
import '../storage/local_store.dart';

class AttendanceProvider extends ChangeNotifier {
  AttendanceProvider(
    this._api,
    this._store, {
    Stream<bool>? onlineChanges,
    this.retryEvery = const Duration(seconds: 5),
  }) {
    // Show what is already on the phone before asking the server.
    _staff = _store.cachedStaff();
    _synced = _store.cachedAttendance();
    _lastUpdated = _store.cachedAt();
    _onlineSubscription = onlineChanges?.listen((online) {
      if (online) load();
    });
  }

  final ApiClient _api;
  final LocalStore _store;
  final Duration retryEvery;

  List<Staff> _staff = [];
  List<AttendanceRecord> _synced = [];
  final List<AttendanceRecord> _sentThisSession = [];
  final Map<String, String> _errors = {};
  bool _isLoading = false;
  String? _error;
  DateTime? _lastUpdated;
  int _loadId = 0;
  bool _disposed = false;
  Future<void>? _syncing;
  Timer? _retryTimer;
  StreamSubscription<bool>? _onlineSubscription;

  List<Staff> get staff => List.unmodifiable(_staff);
  bool get isLoading => _isLoading;
  String? get error => _error;
  DateTime? get lastUpdated => _lastUpdated;
  bool get hasData => _lastUpdated != null || _store.pending().isNotEmpty;

  /// Today's check-ins: confirmed by the server plus those still on the phone.
  List<AttendanceRecord> get records {
    final synced = _synced.where(_isToday).toList();
    final ids = synced.map((r) => r.staffId).toSet();
    return [
      ...synced,
      ..._store
          .pending()
          .where((r) => _isToday(r) && !ids.contains(r.staffId)),
    ]..sort((a, b) => a.checkedInAt.compareTo(b.checkedInAt));
  }

  AttendanceRecord? recordFor(String staffId) {
    for (final record in records) {
      if (record.staffId == staffId) return record;
    }
    return null;
  }

  /// Why the last save or send failed for this person, if it did.
  String? checkInError(String staffId) => _errors[staffId];

  Future<void> load() async {
    final id = ++_loadId;
    _isLoading = true;
    _error = null;
    _notify();

    // Send what is waiting first, so the lists we fetch already include it.
    await syncPending();
    if (_disposed || id != _loadId) return;
    final mark = _sentThisSession.length;

    try {
      final results = await Future.wait([
        _api.fetchStaff(),
        _api.fetchTodayAttendance(),
      ]);
      // A newer load has started (or we are gone): ignore this old answer.
      if (_disposed || id != _loadId) return;
      final staff = results[0] as List<Staff>;
      var attendance = results[1] as List<AttendanceRecord>;
      // Keep check-ins that were confirmed while this request was in flight.
      for (final record in _sentThisSession.skip(mark)) {
        attendance = _merge(attendance, record);
      }
      _staff = staff;
      _synced = attendance;
      _lastUpdated = DateTime.now();
      await _store.saveCache(staff, attendance);
    } catch (e) {
      if (_disposed || id != _loadId) return;
      _error = _messageFor(e);
    }
    if (_disposed || id != _loadId) return;
    _isLoading = false;
    _notify();
  }

  Future<void> refresh() => load();

  /// Saves on the phone first, then tries the server.
  Future<void> checkIn(String staffId) async {
    if (recordFor(staffId) != null) return;
    _errors.remove(staffId);
    try {
      final person = _staff.firstWhere((s) => s.id == staffId);
      await _store.addPending(AttendanceRecord(
        id: _newId(),
        staffId: staffId,
        staffName: person.name,
        checkedInAt: DateTime.now(),
        pending: true,
      ));
    } catch (e, s) {
      logError('save check-in on this phone', e, s);
      _errors[staffId] = 'Could not save on this phone. Try again.';
      _notify();
      return;
    }
    _notify();
    await syncPending();
  }

  /// Sends waiting check-ins. Only one run at a time, so nothing is sent twice
  /// in parallel.
  Future<void> syncPending() {
    return _syncing ??= _sendPending().whenComplete(() {
      _syncing = null;
      _scheduleRetry();
    });
  }

  Future<void> _sendPending() async {
    final tried = <String>{};
    while (!_disposed) {
      final waiting = _store.pending().where((r) => !tried.contains(r.id));
      if (waiting.isEmpty) return;
      final record = waiting.first;
      tried.add(record.id);
      try {
        final saved = await _api.checkIn(record);
        // Store the confirmed copy before removing the pending one.
        await _store.addToCache(saved);
        await _store.removePending(record.id);
        _synced = _merge(_synced, saved);
        _sentThisSession.add(saved);
        _errors.remove(record.staffId);
      } on NetworkException {
        return; // Still offline: keep everything and try later.
      } on RequestTimeoutException {
        return;
      } catch (e) {
        _errors[record.staffId] = 'Not sent yet. ${_messageFor(e)}';
      }
      _notify();
    }
  }

  /// Connectivity events cannot tell us that the server itself is back, so keep
  /// trying while something is waiting.
  void _scheduleRetry() {
    _retryTimer?.cancel();
    if (_disposed || _store.pending().isEmpty) return;
    _retryTimer = Timer(retryEvery, () async {
      await syncPending();
      // Everything went through, so the server is back: clear the old error.
      if (!_disposed && _error != null && _store.pending().isEmpty) {
        await load();
      }
    });
  }

  List<AttendanceRecord> _merge(
    List<AttendanceRecord> list,
    AttendanceRecord record,
  ) =>
      [...list.where((r) => r.staffId != record.staffId), record];

  bool _isToday(AttendanceRecord record) =>
      DateUtils.isSameDay(record.checkedInAt, DateTime.now());

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}-'
      '${Random().nextInt(1000000000)}';

  String _messageFor(Object error) {
    if (error is ApiException) return error.message;
    logError('unexpected error', error);
    return 'Something went wrong.';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _onlineSubscription?.cancel();
    super.dispose();
  }
}
