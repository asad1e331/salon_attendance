// Counts how many times widgets on the attendance screen are rebuilt while the
// provider changes. It uses the same hook the Flutter inspector uses for
// "Track widget rebuilds", so the numbers can be compared with DevTools.
//
// Run:  flutter test test/perf/rebuild_count_test.dart
// It prints a markdown table. Copy it into the README.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:salon_attendance/main.dart';
import 'package:salon_attendance/models/attendance_record.dart';
import 'package:salon_attendance/models/staff.dart';
import 'package:salon_attendance/providers/attendance_provider.dart';
import 'package:salon_attendance/screens/today_screen.dart';
import 'package:salon_attendance/storage/memory_local_store.dart';
import 'package:salon_attendance/widgets/attendance_state_view.dart';

import '../helpers/fake_api_client.dart';

const _rounds = 10;
const _staffCount = 30;

void main() {
  testWidgets('counts rebuilds on the attendance screen', (tester) async {
    final now = DateTime.now();
    final staff = [
      for (var i = 0; i < _staffCount; i++)
        Staff(id: '$i', name: 'Staff $i', role: 'Stylist'),
    ];
    final attendance = [
      for (var i = 0; i < _staffCount; i++)
        AttendanceRecord(
          id: 'r$i',
          staffId: '$i',
          staffName: 'Staff $i',
          checkedInAt: DateTime(now.year, now.month, now.day, 8, i),
        ),
    ];
    final api = FakeApiClient(staff: staff, attendance: attendance);

    await tester.pumpWidget(SalonApp(api: api, store: MemoryLocalStore()));
    await tester.pumpAndSettle();
    final provider =
        tester.element(find.byType(TodayScreen)).read<AttendanceProvider>();
    final visibleTiles = find.byType(ListTile).evaluate().length;

    final counts = <Type, int>{};
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      counts.update(element.widget.runtimeType, (n) => n + 1,
          ifAbsent: () => 1);
    };
    try {
      for (var i = 0; i < _rounds; i++) {
        // One refresh = a frame with the loading bar, then a frame with data.
        api.fetchGate = Completer<void>();
        unawaited(provider.refresh());
        await tester.pump();
        api.fetchGate!.complete();
        await tester.pumpAndSettle();
      }
    } finally {
      debugOnRebuildDirtyWidget = null;
    }

    const tracked = <Type>[
      TodayScreen,
      AttendanceStateView,
      Scaffold,
      AppBar,
      FloatingActionButton,
      ListTile,
    ];
    final table = StringBuffer()
      ..writeln('$_staffCount check-ins, $visibleTiles tiles on screen, '
          '$_rounds refreshes')
      ..writeln('| Widget | Rebuilds |')
      ..writeln('| --- | --- |');
    for (final type in tracked) {
      table.writeln('| $type | ${counts[type] ?? 0} |');
    }
    // ignore: avoid_print
    print(table);

    // ListView.builder only builds what fits on screen, not all 30 rows.
    expect(visibleTiles, lessThan(_staffCount));
    expect(counts[ListTile] ?? 0, greaterThan(0));

    // The frame around the list does not depend on attendance data, so it must
    // not rebuild when the data changes. (This is what the fix achieves.)
    expect(counts[Scaffold] ?? 0, 0);
    expect(counts[AppBar] ?? 0, 0);
    expect(counts[FloatingActionButton] ?? 0, 0);
  });
}
