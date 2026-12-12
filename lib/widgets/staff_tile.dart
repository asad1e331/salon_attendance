import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/staff.dart';
import '../providers/attendance_provider.dart';
import 'time_format.dart';

class StaffTile extends StatelessWidget {
  const StaffTile({super.key, required this.staff});

  final Staff staff;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();
    final record = provider.recordFor(staff.id);
    final error = provider.checkInError(staff.id);

    final Widget trailing;
    if (record != null) {
      trailing = Text('In at ${formatTime(record.checkedInAt)}');
    } else if (provider.isCheckingIn(staff.id)) {
      trailing = const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else {
      trailing = FilledButton(
        onPressed: () => provider.checkIn(staff.id),
        child: Text(error == null ? 'Check in' : 'Retry'),
      );
    }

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
