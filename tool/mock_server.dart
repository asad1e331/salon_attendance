// Mock API. Run:  dart run tool/mock_server.dart          (normal)
//                 dart run tool/mock_server.dart --slow   (5 s delay)
//                 dart run tool/mock_server.dart --reset       (clear data)
//                 dart run tool/mock_server.dart --drop-reply  (saves the first
//                   attempt of each check-in but answers with an error)
//                 dart run tool/mock_server.dart --lan    (let other devices
//                   on your network connect; default is this computer only)
//                 Leave requests: GET /leave, PATCH /leave/<id> {"status": ...}
// Check-ins and leave requests are kept in temp files, so they survive a
// restart. --reset also restores the 4 sample leave requests.
import 'dart:convert';
import 'dart:io';

const staff = [
  {'id': '1', 'name': 'Ayesha Khan', 'role': 'Stylist'},
  {'id': '2', 'name': 'Bilal Ahmed', 'role': 'Barber'},
  {'id': '3', 'name': 'Sara Malik', 'role': 'Beautician'},
  {'id': '4', 'name': 'Usman Ali', 'role': 'Receptionist'},
];

final attendance = <Map<String, String>>[];
final dataFile = File('${Directory.systemTemp.path}/salon_mock_data.json');
final leave = <Map<String, String>>[];
final leaveFile = File('${Directory.systemTemp.path}/salon_mock_leave.json');
final dropped = <String>{};
var dropReply = false;

/// Ids made by the app are digits and dashes; this is deliberately stricter.
final idPattern = RegExp(r'^[A-Za-z0-9-]{1,64}$');
const maxBodyBytes = 10 * 1024;

Future<Map<String, dynamic>> readJson(HttpRequest request) async {
  if (request.contentLength > maxBodyBytes) {
    throw const FormatException('body too large');
  }
  final text = await utf8.decoder.bind(request).join();
  if (text.length > maxBodyBytes) throw const FormatException('body too large');
  return Map<String, dynamic>.from(jsonDecode(text) as Map);
}

String day(int daysFromNow) {
  final d = DateTime.now().add(Duration(days: daysFromNow));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

List<Map<String, String>> seedLeave() => [
      {
        'id': 'l1',
        'staffId': '1',
        'staffName': 'Ayesha Khan',
        'startDate': day(3),
        'endDate': day(5),
        'reason': 'Family wedding',
        'status': 'pending',
      },
      {
        'id': 'l2',
        'staffId': '2',
        'staffName': 'Bilal Ahmed',
        'startDate': day(7),
        'endDate': day(7),
        'reason': 'Dentist appointment',
        'status': 'pending',
      },
      {
        'id': 'l3',
        'staffId': '3',
        'staffName': 'Sara Malik',
        'startDate': day(10),
        'endDate': day(14),
        'reason': 'Annual leave',
        'status': 'pending',
      },
      {
        'id': 'l4',
        'staffId': '4',
        'staffName': 'Usman Ali',
        'startDate': day(-6),
        'endDate': day(-5),
        'reason': 'Sick leave',
        'status': 'approved',
      },
    ];

bool isToday(String iso) {
  final date = DateTime.parse(iso).toLocal();
  final now = DateTime.now();
  return date.year == now.year &&
      date.month == now.month &&
      date.day == now.day;
}

Future<void> main(List<String> args) async {
  final delay = Duration(seconds: args.contains('--slow') ? 5 : 0);
  dropReply = args.contains('--drop-reply');
  if (args.contains('--reset')) {
    if (dataFile.existsSync()) dataFile.deleteSync();
    if (leaveFile.existsSync()) leaveFile.deleteSync();
  }
  if (dataFile.existsSync()) {
    for (final item in jsonDecode(dataFile.readAsStringSync()) as List) {
      attendance.add(Map<String, String>.from(item as Map));
    }
  }
  if (leaveFile.existsSync()) {
    for (final item in jsonDecode(leaveFile.readAsStringSync()) as List) {
      leave.add(Map<String, String>.from(item as Map));
    }
  } else {
    leave.addAll(seedLeave());
    leaveFile.writeAsStringSync(jsonEncode(leave));
  }
  final lan = args.contains('--lan');
  final server = await HttpServer.bind(
    lan ? InternetAddress.anyIPv4 : InternetAddress.loopbackIPv4,
    8080,
  );
  stdout.writeln(lan
      ? 'Mock API on port 8080, open to your network (no login!)'
      : 'Mock API on http://localhost:8080 (this computer only)');
  await for (final request in server) {
    handle(request, delay);
  }
}

Future<void> handle(HttpRequest request, Duration delay) async {
  final response = request.response;
  response.headers
    ..add('Access-Control-Allow-Origin', '*')
    ..add('Access-Control-Allow-Headers', 'Content-Type')
    ..add('Access-Control-Allow-Methods', 'GET, POST, PATCH, OPTIONS');
  try {
    if (request.method == 'OPTIONS') {
      response.statusCode = HttpStatus.noContent;
      return;
    }
    await Future<void>.delayed(delay);
    final route = '${request.method} ${request.uri.path}';
    Object? body;
    if (route == 'GET /staff') {
      body = staff;
    } else if (route == 'GET /attendance/today') {
      body = attendance.where((r) => isToday(r['checkedInAt']!)).toList();
    } else if (route == 'POST /attendance') {
      final input = await readJson(request);
      final id = input['id'] as String;
      final checkedInAt = input['checkedInAt'] as String;
      final when = DateTime.parse(checkedInAt);
      if (!idPattern.hasMatch(id) ||
          when.isAfter(DateTime.now().add(const Duration(minutes: 5)))) {
        response.statusCode = HttpStatus.badRequest;
        return;
      }
      final person = staff.where((s) => s['id'] == input['staffId']);
      if (person.isEmpty) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      final day = DateTime.parse(checkedInAt).toLocal();
      // Same id (a retry) or same person on the same day: return what we have.
      final existing = attendance.where((r) {
        final at = DateTime.parse(r['checkedInAt']!).toLocal();
        return r['id'] == id ||
            (r['staffId'] == input['staffId'] &&
                at.year == day.year &&
                at.month == day.month &&
                at.day == day.day);
      });
      if (existing.isNotEmpty) {
        stdout.writeln('Already have check-in for ${person.first['name']}');
        body = existing.first;
      } else {
        final record = {
          'id': id,
          'staffId': person.first['id']!,
          'staffName': person.first['name']!,
          'checkedInAt': checkedInAt,
        };
        attendance.add(record);
        dataFile.writeAsStringSync(jsonEncode(attendance));
        stdout.writeln('Saved check-in for ${record['staffName']}');
        body = record;
      }
      if (dropReply && dropped.add(id)) {
        response.statusCode = HttpStatus.internalServerError;
        return;
      }
    } else if (route == 'GET /leave') {
      body = leave;
    } else if (request.method == 'PATCH' &&
        request.uri.pathSegments.length == 2 &&
        request.uri.pathSegments.first == 'leave') {
      final id = request.uri.pathSegments[1];
      final input = await readJson(request);
      final status = input['status'];
      final matches = leave.where((r) => r['id'] == id);
      if (matches.isEmpty) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      if (status != 'approved' && status != 'rejected') {
        response.statusCode = HttpStatus.badRequest;
        return;
      }
      final item = matches.first;
      if (item['status'] == 'pending') {
        item['status'] = status as String;
        leaveFile.writeAsStringSync(jsonEncode(leave));
        stdout.writeln('${item['staffName']}: leave $status');
      } else if (item['status'] != status) {
        stdout.writeln('${item['staffName']}: already ${item['status']}');
        response.statusCode = HttpStatus.conflict;
        return;
      }
      body = item;
    } else {
      response.statusCode = HttpStatus.notFound;
      return;
    }
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
  } catch (_) {
    response.statusCode = HttpStatus.badRequest;
  } finally {
    await response.close();
  }
}
