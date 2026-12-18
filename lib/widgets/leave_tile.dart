import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/leave_request.dart';
import '../providers/leave_provider.dart';
import 'date_format.dart';

class LeaveTile extends StatelessWidget {
  const LeaveTile({super.key, required this.request});

  final LeaveRequest request;

  Future<void> _decide(BuildContext context, LeaveStatus status) async {
    final provider = context.read<LeaveProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final message = await provider.decide(request.id, status);
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<LeaveProvider>().isBusy(request.id);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(request.staffName,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                _StatusChip(status: request.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(formatDateRange(request.startDate, request.endDate)),
            Text(request.reason),
            if (request.status == LeaveStatus.pending) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (busy)
                    const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else ...[
                    OutlinedButton(
                      onPressed: () => _decide(context, LeaveStatus.rejected),
                      child: const Text('Reject'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => _decide(context, LeaveStatus.approved),
                      child: const Text('Approve'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final LeaveStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      LeaveStatus.pending => (colors.tertiaryContainer, colors.onTertiaryContainer),
      LeaveStatus.approved => (colors.primaryContainer, colors.onPrimaryContainer),
      LeaveStatus.rejected => (colors.errorContainer, colors.onErrorContainer),
    };
    final label = status.name[0].toUpperCase() + status.name.substring(1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, style: TextStyle(color: foreground, fontSize: 12)),
    );
  }
}
