import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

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
    final body = await _send(() => _client.get(_uri('/staff')));
    return _parse(() => (jsonDecode(body) as List)
        .map((e) => Staff.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  Future<List<AttendanceRecord>> fetchTodayAttendance() async {
    final body = await _send(() => _client.get(_uri('/attendance/today')));
    return _parse(() => (jsonDecode(body) as List)
        .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  /// Safe to repeat: the server recognises the record's id and will not
  /// create it twice.
  Future<AttendanceRecord> checkIn(AttendanceRecord record) async {
    final body = await _send(() => _client.post(
          _uri('/attendance'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(record.toJson()),
        ));
    return _parse(() =>
        AttendanceRecord.fromJson(jsonDecode(body) as Map<String, dynamic>));
  }

  Future<List<LeaveRequest>> fetchLeaveRequests() async {
    final body = await _send(() => _client.get(_uri('/leave')));
    return _parse(() => (jsonDecode(body) as List)
        .map((e) => LeaveRequest.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  /// Safe to repeat with the same decision. Throws [ConflictException] if the
  /// request was already decided the other way.
  Future<LeaveRequest> decideLeave(String id, LeaveStatus status) async {
    final body = await _send(() => _client.patch(
          _uri('/leave/$id'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'status': status.name}),
        ));
    return _parse(() =>
        LeaveRequest.fromJson(jsonDecode(body) as Map<String, dynamic>));
  }

  void close() => _client.close();

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Future<String> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw const RequestTimeoutException();
    } on http.ClientException {
      throw const NetworkException();
    }
    if (response.statusCode == 409) throw const ConflictException();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ServerException(response.statusCode);
    }
    return response.body;
  }

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw const BadResponseException();
    } on TypeError {
      throw const BadResponseException();
    }
  }
}
