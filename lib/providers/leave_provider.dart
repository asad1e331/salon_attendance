import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../logging.dart';
import '../models/leave_request.dart';

class LeaveProvider extends ChangeNotifier {
  LeaveProvider(this._api);

  final ApiClient _api;

  List<LeaveRequest> _requests = [];
  final Set<String> _busy = {};
  bool _isLoading = false;
  bool _loaded = false;
  String? _error;
  int _loadId = 0;
  bool _disposed = false;

  /// Waiting requests first, then decided ones.
  List<LeaveRequest> get requests => List.unmodifiable(_requests);
  bool get isLoading => _isLoading;
  bool get hasData => _loaded;
  String? get error => _error;
  int get pendingCount =>
      _requests.where((r) => r.status == LeaveStatus.pending).length;

  bool isBusy(String id) => _busy.contains(id);

  Future<void> load() async {
    final id = ++_loadId;
    _isLoading = true;
    _error = null;
    _notify();

    try {
      final list = await _api.fetchLeaveRequests();
      // A newer load has started (or we are gone): ignore this old answer.
      if (_disposed || id != _loadId) return;
      _requests = _sorted(list);
      _loaded = true;
    } catch (e) {
      if (_disposed || id != _loadId) return;
      _error = _messageFor(e);
    }
    _isLoading = false;
    _notify();
  }

  Future<void> refresh() => load();

  /// Approves or rejects. The list changes only after the server confirms.
  /// Returns the message to show the manager, or null if nothing happened.
  Future<String?> decide(String id, LeaveStatus status) async {
    if (_busy.contains(id)) return null;
    _busy.add(id);
    _notify();

    try {
      final saved = await _api.decideLeave(id, status);
      _requests = _sorted([..._requests.where((r) => r.id != id), saved]);
      // A load already in flight may carry the old status, so restart it.
      if (_isLoading) await load();
      return '${saved.staffName}: leave ${saved.status.name}.';
    } on ConflictException catch (e) {
      await load(); // show what the server says now
      return '${e.message} The list was updated.';
    } catch (e) {
      return 'Not saved. ${_messageFor(e)}'; // the request stays pending
    } finally {
      _busy.remove(id);
      _notify();
    }
  }

  List<LeaveRequest> _sorted(List<LeaveRequest> list) => [...list]..sort((a, b) {
      final byStatus = a.status.index.compareTo(b.status.index);
      return byStatus != 0 ? byStatus : a.startDate.compareTo(b.startDate);
    });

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
    super.dispose();
  }
}
