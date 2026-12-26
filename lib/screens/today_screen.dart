import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/attendance_provider.dart';
import '../providers/leave_provider.dart';
import '../widgets/attendance_state_view.dart';
import '../demo/demo_backend.dart';
import '../widgets/check_in_time.dart';
import '../widgets/demo_offline_button.dart';
import '../widgets/empty_message.dart';
import 'leave_screen.dart';
import 'staff_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, this.demo});

  /// Set only in demo mode.
  final DemoBackend? demo;

  @override
  Widget build(BuildContext context) {
    // Nothing in this method listens to a provider, so it runs once. Only the
    // small widgets below listen, so only they rebuild when data changes.
    final demo = this.demo;
    return Scaffold(
      appBar: AppBar(
        title: const Text("Today's attendance"),
        actions: [
          if (demo != null) DemoOfflineButton(demo: demo),
          const _LeaveButton(),
        ],
      ),
      body: const AttendanceStateView(child: _RecordList()),
      floatingActionButton: const _CheckInButton(),
    );
  }
}

class _LeaveButton extends StatelessWidget {
  const _LeaveButton();

  @override
  Widget build(BuildContext context) {
    final pendingLeave =
        context.select<LeaveProvider, int>((p) => p.pendingCount);
    return IconButton(
      tooltip: 'Leave requests',
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const LeaveScreen()),
      ),
      icon: Badge.count(
        count: pendingLeave,
        isLabelVisible: pendingLeave > 0,
        child: const Icon(Icons.event_note),
      ),
    );
  }
}

class _RecordList extends StatelessWidget {
  const _RecordList();

  @override
  Widget build(BuildContext context) {
    final records = context.watch<AttendanceProvider>().records;
    if (records.isEmpty) {
      return const EmptyMessage(message: 'No check-ins yet today.');
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: records.length,
      itemBuilder: (context, index) {
        final record = records[index];
        return ListTile(
          leading:
              Icon(record.pending ? Icons.schedule : Icons.check_circle),
          title: Text(record.staffName),
          trailing: CheckInTime(record: record),
        );
      },
    );
  }
}

class _CheckInButton extends StatelessWidget {
  const _CheckInButton();

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const StaffScreen()),
      ),
      icon: const Icon(Icons.login),
      label: const Text('Check in'),
    );
  }
}
