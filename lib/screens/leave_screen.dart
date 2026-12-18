import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/leave_provider.dart';
import '../widgets/empty_message.dart';
import '../widgets/error_card.dart';
import '../widgets/leave_tile.dart';

class LeaveScreen extends StatelessWidget {
  const LeaveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeaveProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Leave requests')),
      body: _body(provider),
    );
  }

  Widget _body(LeaveProvider provider) {
    if (!provider.hasData) {
      final error = provider.error;
      if (error != null) {
        return ErrorCard(message: error, onRetry: provider.load);
      }
      return const Center(child: CircularProgressIndicator());
    }

    final requests = provider.requests;
    return Column(
      children: [
        if (provider.isLoading) const LinearProgressIndicator(),
        if (provider.error != null)
          MaterialBanner(
            content: Text('${provider.error} Showing the last list.'),
            actions: [
              TextButton(
                onPressed: provider.refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: provider.refresh,
            child: requests.isEmpty
                ? const EmptyMessage(message: 'No leave requests.')
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: requests.length,
                    itemBuilder: (context, index) =>
                        LeaveTile(request: requests[index]),
                  ),
          ),
        ),
      ],
    );
  }
}
