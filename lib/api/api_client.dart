import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../logging.dart';
import '../models/attendance_record.dart';
import '../models/leave_request.dart';
import '../models/staff.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    required this.baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final Duration timeout;
  final http.Client _client;

  Future<List<Staff>> fetchStaff() async {
    const label = 'GET /staff';
    final body = await _send(label, () => _client.get(_uri('/staff')));
    return _parse(label, () => (jsonDecode(body) as List)
        .map((e) => Staff.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  Future<List<AttendanceRecord>> fetchTodayAttendance() async {
    const label = 'GET /attendance/today';
    final body =
        await _send(label, () => _client.get(_uri('/attendance/today')));
    return _parse(label, () => (jsonDecode(body) as List)
        .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  /// Safe to repeat: the server recognises the record's id and will not
  /// create it twice.
  Future<AttendanceRecord> checkIn(AttendanceRecord record) async {
    const label = 'POST /attendance';
    final body = await _send(label, () => _client.post(
          _uri('/attendance'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(record.toJson()),
        ));
    return _parse(label, () =>
        AttendanceRecord.fromJson(jsonDecode(body) as Map<String, dynamic>));
  }

  Future<List<LeaveRequest>> fetchLeaveRequests() async {
    const label = 'GET /leave';
    final body = await _send(label, () => _client.get(_uri('/leave')));
    return _parse(label, () => (jsonDecode(body) as List)
        .map((e) => LeaveRequest.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  /// Safe to repeat with the same decision. Throws [ConflictException] if the
  /// request was already decided the other way.
  Future<LeaveRequest> decideLeave(String id, LeaveStatus status) async {
    const label = 'PATCH /leave/:id';
    // The id comes from the server; encode it so it cannot change the path.
    final body = await _send(label, () => _client.patch(
          _uri('/leave/${Uri.encodeComponent(id)}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'status': status.name}),
        ));
    return _parse(label, () =>
        LeaveRequest.fromJson(jsonDecode(body) as Map<String, dynamic>));
  }

  void close() => _client.close();

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Future<String> _send(
    String label,
    Future<http.Response> Function() request,
  ) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      logWarning('$label timed out after ${timeout.inSeconds}s');
      throw const RequestTimeoutException();
    } on http.ClientException catch (e) {
      logWarning('$label could not connect: ${e.message}');
      throw const NetworkException();
    }
    if (response.statusCode == 409) {
      logWarning('$label returned 409');
      throw const ConflictException();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      logWarning('$label returned ${response.statusCode}');
      throw ServerException(response.statusCode);
    }
    return response.body;
  }

  T _parse<T>(String label, T Function() parse) {
    try {
      return parse();
    } on FormatException catch (e) {
      logError('$label parse', e);
      throw const BadResponseException();
    } on TypeError catch (e) {
      logError('$label parse', e);
      throw const BadResponseException();
    }
  }
}
