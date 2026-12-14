import 'package:flutter/material.dart';

import '../models/attendance_record.dart';
import 'pending_badge.dart';
import 'time_format.dart';

/// Check-in time, with a badge while the server does not have it yet.
class CheckInTime extends StatelessWidget {
  const CheckInTime({super.key, required this.record});

  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (record.pending) ...[
          const PendingBadge(),
          const SizedBox(width: 8),
        ],
        Text(formatTime(record.checkedInAt)),
      ],
    );
  }
}
