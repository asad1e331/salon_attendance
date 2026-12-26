import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The mock API from `tool/mock_server.dart`, running inside the app.
///
/// It lets the web demo and a demo APK run with no server. Data lives in
/// memory and starts fresh each time the app opens. [offline] simulates a lost
/// connection, so the Pending badge can be shown on purpose.
class DemoBackend {
  DemoBackend({this.latency = const Duration(milliseconds: 300)}) {
    _leave.addAll(_seedLeave());
  }

  /// Delay on every reply, so loading states are visible.
  final Duration latency;

  /// True while the demo pretends there is no connection.
  final ValueNotifier<bool> offline = ValueNotifier<bool>(false);

  final StreamController<bool> _online = StreamController<bool>.broadcast();

  /// Emits `true` when the demo comes back online (like `connectivity_plus`).
  Stream<bool> get onlineChanges => _online.stream;

  late final http.Client client = MockClient(_handle);

  final List<Map<String, String>> _attendance = [];
  final List<Map<String, String>> _leave = [];

  static const _staff = [
    {'id': '1', 'name': 'Ayesha Khan', 'role': 'Stylist'},
    {'id': '2', 'name': 'Bilal Ahmed', 'role': 'Barber'},
    {'id': '3', 'name': 'Sara Malik', 'role': 'Beautician'},
    {'id': '4', 'name': 'Usman Ali', 'role': 'Receptionist'},
  ];

  static final _idPattern = RegExp(r'^[A-Za-z0-9-]{1,64}$');

  void setOffline(bool value) {
    if (offline.value == value) return;
    offline.value = value;
    _online.add(!value);
  }

  Future<http.Response> _handle(http.Request request) async {
    if (offline.value) throw http.ClientException('demo: no connection');
    await Future<void>.delayed(latency);
    // Going offline while a reply is "on the wire" loses it, like a real network.
    if (offline.value) throw http.ClientException('demo: no connection');

    final segments = request.url.pathSegments;
    final route = '${request.method} ${request.url.path}';
    if (route == 'GET /staff') return _json(_staff);
    if (route == 'GET /attendance/today') {
      return _json(
          _attendance.where((r) => _isToday(r['checkedInAt']!)).toList());
    }
    if (route == 'POST /attendance') return _checkIn(request.body);
    if (route == 'GET /leave') return _json(_leave);
    if (request.method == 'PATCH' &&
        segments.length == 2 &&
        segments.first == 'leave') {
      return _decide(segments[1], request.body);
    }
    return http.Response('', 404);
  }

  http.Response _checkIn(String body) {
    try {
      final input = Map<String, dynamic>.from(jsonDecode(body) as Map);
      final id = input['id'] as String;
      final checkedInAt = input['checkedInAt'] as String;
      final when = DateTime.parse(checkedInAt);
      if (!_idPattern.hasMatch(id) ||
          when.isAfter(DateTime.now().add(const Duration(minutes: 5)))) {
        return http.Response('', 400);
      }
      final person = _staff.where((s) => s['id'] == input['staffId']);
      if (person.isEmpty) return http.Response('', 404);

      final day = when.toLocal();
      // Same id (a retry) or same person on the same day: return what we have.
      final existing = _attendance.where((r) {
        final at = DateTime.parse(r['checkedInAt']!).toLocal();
        return r['id'] == id ||
            (r['staffId'] == input['staffId'] &&
                at.year == day.year &&
                at.month == day.month &&
                at.day == day.day);
      });
      if (existing.isNotEmpty) return _json(existing.first);

      final record = {
        'id': id,
        'staffId': person.first['id']!,
        'staffName': person.first['name']!,
        'checkedInAt': checkedInAt,
      };
      _attendance.add(record);
      return _json(record);
    } catch (_) {
      return http.Response('', 400); // unreadable or incomplete body
    }
  }

  http.Response _decide(String id, String body) {
    try {
      final status = (jsonDecode(body) as Map)['status'];
      final matches = _leave.where((r) => r['id'] == id);
      if (matches.isEmpty) return http.Response('', 404);
      if (status != 'approved' && status != 'rejected') {
        return http.Response('', 400);
      }
      final item = matches.first;
      if (item['status'] == 'pending') {
        item['status'] = status as String;
      } else if (item['status'] != status) {
        return http.Response('', 409);
      }
      return _json(item);
    } catch (_) {
      return http.Response('', 400); // unreadable body
    }
  }

  http.Response _json(Object body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  static bool _isToday(String iso) {
    final date = DateTime.parse(iso).toLocal();
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  static String _day(int daysFromNow) {
    final d = DateTime.now().add(Duration(days: daysFromNow));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  static List<Map<String, String>> _seedLeave() => [
        {
          'id': 'l1',
          'staffId': '1',
          'staffName': 'Ayesha Khan',
          'startDate': _day(3),
          'endDate': _day(5),
          'reason': 'Family wedding',
          'status': 'pending',
        },
        {
          'id': 'l2',
          'staffId': '2',
          'staffName': 'Bilal Ahmed',
          'startDate': _day(7),
          'endDate': _day(7),
          'reason': 'Dentist appointment',
          'status': 'pending',
        },
        {
          'id': 'l3',
          'staffId': '3',
          'staffName': 'Sara Malik',
          'startDate': _day(10),
          'endDate': _day(14),
          'reason': 'Annual leave',
          'status': 'pending',
        },
        {
          'id': 'l4',
          'staffId': '4',
          'staffName': 'Usman Ali',
          'startDate': _day(-6),
          'endDate': _day(-5),
          'reason': 'Sick leave',
          'status': 'approved',
        },
      ];
}
