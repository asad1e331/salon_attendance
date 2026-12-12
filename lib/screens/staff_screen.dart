import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/attendance_provider.dart';
import '../widgets/attendance_state_view.dart';
import '../widgets/empty_message.dart';
import '../widgets/staff_tile.dart';

class StaffScreen extends StatelessWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<AttendanceProvider>().staff;

    return Scaffold(
      appBar: AppBar(title: const Text('Staff')),
      body: AttendanceStateView(
        child: staff.isEmpty
            ? const EmptyMessage(message: 'No staff found.')
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: staff.length,
                itemBuilder: (context, index) =>
                    StaffTile(staff: staff[index]),
              ),
      ),
    );
  }
}
