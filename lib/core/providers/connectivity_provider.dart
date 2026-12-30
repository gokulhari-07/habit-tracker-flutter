import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final connectivityProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  final initial = await connectivity.checkConnectivity();
  yield initial.any((r) => r != ConnectivityResult.none);
  yield* connectivity.onConnectivityChanged
      .map((results) => results.any((r) => r != ConnectivityResult.none));
});

// Defaults to true so operations aren't blocked during initial connectivity check
final isOnlineProvider = Provider<bool>((ref) {
  return ref.watch(connectivityProvider).valueOrNull ?? true;
});

final syncSuccessProvider = StateProvider<bool>((ref) => false);

// Fresh check at call time — use in button handlers instead of the cached isOnlineProvider
Future<bool> checkConnectivityNow() async {
  final results = await Connectivity().checkConnectivity();
  debugPrint('[Connectivity] raw results: $results');
  return results.any((r) => r != ConnectivityResult.none);
}
