import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/attendance_provider.dart';
import 'error_card.dart';
import 'time_format.dart';

/// Shared loading / error / stale-data handling for both screens.
class AttendanceStateView extends StatelessWidget {
  const AttendanceStateView({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();

    if (!provider.hasData) {
      final error = provider.error;
      if (error != null) {
        return ErrorCard(message: error, onRetry: provider.load);
      }
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        if (provider.isLoading) const LinearProgressIndicator(),
        if (provider.error != null)
          MaterialBanner(
            content: Text('${provider.error} Showing data from '
                '${formatTime(provider.lastUpdated!)}.'),
            actions: [
              TextButton(
                onPressed: provider.refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        Expanded(
          child: RefreshIndicator(onRefresh: provider.refresh, child: child),
        ),
      ],
    );
  }
}
