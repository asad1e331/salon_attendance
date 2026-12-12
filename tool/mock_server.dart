// Mock API. Run:  dart run tool/mock_server.dart          (normal)
//                 dart run tool/mock_server.dart --slow   (5 s delay)
// Data is kept in memory, so restarting the server clears today's check-ins.
import 'dart:convert';
import 'dart:io';

const staff = [
  {'id': '1', 'name': 'Ayesha Khan', 'role': 'Stylist'},
  {'id': '2', 'name': 'Bilal Ahmed', 'role': 'Barber'},
  {'id': '3', 'name': 'Sara Malik', 'role': 'Beautician'},
  {'id': '4', 'name': 'Usman Ali', 'role': 'Receptionist'},
];

final attendance = <Map<String, String>>[];

bool isToday(String iso) {
  final date = DateTime.parse(iso).toLocal();
  final now = DateTime.now();
  return date.year == now.year &&
      date.month == now.month &&
      date.day == now.day;
}

Future<void> main(List<String> args) async {
  final delay = Duration(seconds: args.contains('--slow') ? 5 : 0);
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
      final matches = staff.where((s) => s['id'] == input['staffId']);
      if (matches.isEmpty) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      final person = matches.first;
      body = attendance.firstWhere(
        (r) => r['staffId'] == person['id'] && isToday(r['checkedInAt']!),
        orElse: () {
          final record = {
            'staffId': person['id']!,
            'staffName': person['name']!,
            'checkedInAt': DateTime.now().toUtc().toIso8601String(),
          };
          attendance.add(record);
          return record;
        },
      );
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
