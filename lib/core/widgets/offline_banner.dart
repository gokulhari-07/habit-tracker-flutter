import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

void showOfflineSnackbar(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();

  final controller = messenger.showSnackBar(
    SnackBar(
      content: const Text(
        "You're offline. Connect to sync your habits.",
        style: TextStyle(color: Colors.white),
        textAlign: TextAlign.center,
      ),
      backgroundColor: Colors.orange.shade800,
      duration: const Duration(seconds: 3),
    ),
  );

  late StreamSubscription<List<ConnectivityResult>> subscription;
  subscription = Connectivity().onConnectivityChanged.listen((results) {
    if (results.any((r) => r != ConnectivityResult.none)) {
      messenger.hideCurrentSnackBar();
      subscription.cancel();
    }
  });

  controller.closed.then((_) => subscription.cancel());
}

void showSyncSuccessSnackbar(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: const Text(
          'Habits synced ✓',
          style: TextStyle(color: Colors.white),
          textAlign: TextAlign.center,
        ),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 2),
      ),
    );
}
