// Mock API. Run:  dart run tool/mock_server.dart          (normal)
//                 dart run tool/mock_server.dart --slow   (5 s delay)
//                 dart run tool/mock_server.dart --reset       (clear data)
//                 dart run tool/mock_server.dart --drop-reply  (saves the first
//                   attempt of each check-in but answers with an error)
// Check-ins are kept in a temp file, so they survive a server restart.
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
final dropped = <String>{};
var dropReply = false;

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
  if (args.contains('--reset') && dataFile.existsSync()) dataFile.deleteSync();
  if (dataFile.existsSync()) {
    for (final item in jsonDecode(dataFile.readAsStringSync()) as List) {
      attendance.add(Map<String, String>.from(item as Map));
    }
  }
  final server = await HttpServer.bind(InternetAddress.anyIPv4, 8080);
  stdout.writeln('Mock API on http://localhost:8080');
  await for (final request in server) {
    handle(request, delay);
  }
}

Future<void> handle(HttpRequest request, Duration delay) async {
  final response = request.response;
  response.headers
    ..add('Access-Control-Allow-Origin', '*')
    ..add('Access-Control-Allow-Headers', 'Content-Type');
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
      final input = jsonDecode(await utf8.decoder.bind(request).join()) as Map;
      final id = input['id'] as String;
      final checkedInAt = input['checkedInAt'] as String;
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
