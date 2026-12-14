import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/staff.dart';
import '../providers/attendance_provider.dart';
import 'check_in_time.dart';

class StaffTile extends StatelessWidget {
  const StaffTile({super.key, required this.staff});

  final Staff staff;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();
    final record = provider.recordFor(staff.id);
    final error = provider.checkInError(staff.id);

    final Widget trailing = record != null
        ? CheckInTime(record: record)
        : FilledButton(
            onPressed: () => provider.checkIn(staff.id),
            child: const Text('Check in'),
          );

    return ListTile(
      title: Text(staff.name),
      subtitle: error == null
          ? Text(staff.role)
          : Text(error,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
      trailing: trailing,
    );
  }
}
