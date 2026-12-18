import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:salon_attendance/api/api_client.dart';
import 'package:salon_attendance/models/leave_request.dart';
import 'package:salon_attendance/providers/leave_provider.dart';

Map<String, String> leave(String id, String status) => {
      'id': id,
      'staffId': '1',
      'staffName': 'Ayesha Khan',
      'startDate': '2026-12-20',
      'endDate': '2026-12-22',
      'reason': 'Family wedding',
      'status': status,
    };

List<Map<String, String>> sample() =>
    [leave('l1', 'pending'), leave('l2', 'pending'), leave('l3', 'approved')];

LeaveProvider providerFor(Future<http.Response> Function(http.Request) h) =>
    LeaveProvider(ApiClient(baseUrl: 'http://test', client: MockClient(h)));

LeaveStatus statusOf(LeaveProvider p, String id) =>
    p.requests.firstWhere((r) => r.id == id).status;

void main() {
  test('approving updates the list after the server confirms', () async {
    final data = sample();
    final provider = providerFor((request) async {
      if (request.method == 'GET') return http.Response(jsonEncode(data), 200);
      final id = request.url.pathSegments.last;
      final item = data.firstWhere((r) => r['id'] == id);
      item['status'] = (jsonDecode(request.body) as Map)['status'] as String;
      return http.Response(jsonEncode(item), 200);
    });
    await provider.load();
    expect(provider.pendingCount, 2);

    final message = await provider.decide('l1', LeaveStatus.approved);

    expect(message, contains('approved'));
    expect(statusOf(provider, 'l1'), LeaveStatus.approved);
    expect(provider.pendingCount, 1);
    expect(provider.isBusy('l1'), isFalse);
    provider.dispose();
  });

  test('a failed decision leaves the request pending', () async {
    final provider = providerFor((request) async {
      if (request.method == 'GET') {
        return http.Response(jsonEncode(sample()), 200);
      }
      throw http.ClientException('offline');
    });
    await provider.load();

    final message = await provider.decide('l1', LeaveStatus.rejected);

    expect(message, startsWith('Not saved.'));
    expect(statusOf(provider, 'l1'), LeaveStatus.pending);
    expect(provider.isBusy('l1'), isFalse);
    provider.dispose();
  });

  test('a conflict reloads the list from the server', () async {
    final data = sample();
    final provider = providerFor((request) async {
      if (request.method == 'GET') return http.Response(jsonEncode(data), 200);
      data[0]['status'] = 'rejected'; // someone else got there first
      return http.Response('', 409);
    });
    await provider.load();

    final message = await provider.decide('l1', LeaveStatus.approved);

    expect(message, contains('already decided'));
    expect(statusOf(provider, 'l1'), LeaveStatus.rejected);
    provider.dispose();
  });

  test('disposing during a decision does not throw', () async {
    final gate = Completer<void>();
    final provider = providerFor((request) async {
      if (request.method == 'GET') {
        return http.Response(jsonEncode(sample()), 200);
      }
      await gate.future;
      return http.Response(jsonEncode(leave('l1', 'approved')), 200);
    });
    await provider.load();

    final deciding = provider.decide('l1', LeaveStatus.approved);
    provider.dispose();
    gate.complete();

    await expectLater(deciding, completes);
  });
}
