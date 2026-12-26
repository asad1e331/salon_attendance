import 'package:flutter/material.dart';

import '../demo/demo_backend.dart';

/// Only used in demo mode: switches the simulated connection on and off.
class DemoOfflineButton extends StatelessWidget {
  const DemoOfflineButton({super.key, required this.demo});

  final DemoBackend demo;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: demo.offline,
      builder: (context, offline, _) => IconButton(
        tooltip: offline
            ? 'Demo: connection is off, tap to go online'
            : 'Demo: tap to simulate no connection',
        onPressed: () => demo.setOffline(!offline),
        icon: Icon(offline ? Icons.wifi_off : Icons.wifi),
      ),
    );
  }
}
