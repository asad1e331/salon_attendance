import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salon_attendance/api/api_client.dart';
import 'package:salon_attendance/api/api_exception.dart';
import 'package:salon_attendance/models/leave_request.dart';

ApiClient apiWith(
  Future<http.Response> Function(http.Request) handler, {
  Duration timeout = const Duration(seconds: 8),
}) =>
    ApiClient(
      baseUrl: 'http://test',
      client: MockClient(handler),
      timeout: timeout,
    );

const leaveJson = {
  'id': 'l1',
  'staffId': '1',
  'staffName': 'Ayesha Khan',
  'startDate': '2026-12-20',
  'endDate': '2026-12-22',
  'reason': 'Family wedding',
  'status': 'approved',
};

void main() {
  test('a server error becomes a ServerException with its status', () async {
    final api = apiWith((_) async => http.Response('', 500));

    await expectLater(
      api.fetchStaff(),
      throwsA(isA<ServerException>()
          .having((e) => e.statusCode, 'statusCode', 500)),
    );
  });

  test('409 becomes a ConflictException', () async {
    final api = apiWith((_) async => http.Response('', 409));

    await expectLater(
      api.decideLeave('l1', LeaveStatus.approved),
      throwsA(isA<ConflictException>()),
    );
  });

  test('unreadable replies become a BadResponseException', () async {
    for (final body in ['not json', '{}', '[{"id": 1}]']) {
      final api = apiWith((_) async => http.Response(body, 200));

      await expectLater(
        api.fetchStaff(),
        throwsA(isA<BadResponseException>()),
        reason: body,
      );
    }
  });

  test('a connection failure becomes a NetworkException', () async {
    final api = apiWith((_) async => throw http.ClientException('offline'));

    await expectLater(api.fetchStaff(), throwsA(isA<NetworkException>()));
  });

  test('a reply that never comes becomes a RequestTimeoutException', () async {
    final api = apiWith(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 20),
    );

    await expectLater(
      api.fetchStaff(),
      throwsA(isA<RequestTimeoutException>()),
    );
  });

  test('the leave id is encoded so it cannot change the path', () async {
    Uri? seen;
    final api = apiWith((request) async {
      seen = request.url;
      return http.Response(jsonEncode(leaveJson), 200);
    });

    await api.decideLeave('a/b?x=1', LeaveStatus.approved);

    expect(seen!.path, '/leave/a%2Fb%3Fx%3D1');
    expect(seen!.hasQuery, isFalse);
  });
}
