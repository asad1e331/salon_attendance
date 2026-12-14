import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/attendance_provider.dart';
import '../widgets/attendance_state_view.dart';
import '../widgets/check_in_time.dart';
import '../widgets/empty_message.dart';
import 'staff_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final records = context.watch<AttendanceProvider>().records;

    return Scaffold(
      appBar: AppBar(title: const Text("Today's attendance")),
      body: AttendanceStateView(
        child: records.isEmpty
            ? const EmptyMessage(message: 'No check-ins yet today.')
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: records.length,
                itemBuilder: (context, index) {
                  final record = records[index];
                  return ListTile(
                    leading: Icon(
                        record.pending ? Icons.schedule : Icons.check_circle),
                    title: Text(record.staffName),
                    trailing: CheckInTime(record: record),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const StaffScreen()),
        ),
        icon: const Icon(Icons.login),
        label: const Text('Check in'),
      ),
    );
  }
}
