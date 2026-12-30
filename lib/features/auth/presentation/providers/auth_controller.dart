import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onward/core/providers/connectivity_provider.dart';
import 'package:onward/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:onward/features/auth/domain/entities/user_entity.dart';
import 'package:onward/features/auth/domain/repositories/auth_repository.dart';
import 'package:onward/features/habits/data/sync/sync_providers.dart';
import 'package:onward/features/habits/presentation/providers/habit_controller.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository();
});

class AuthController extends StreamNotifier<UserEntity?> {
  bool _hasInitialConnectivity = false;

  @override
  Stream<UserEntity?> build() {
    final repo = ref.watch(authRepositoryProvider);

    ref.listen(connectivityProvider, (previous, next) async {
      if (!_hasInitialConnectivity) {
        _hasInitialConnectivity = true;
        return; // skip first emission — startup sync handled by signInWithGoogle
      }
      final isOnline = next.valueOrNull ?? false;
      final wasOnline = previous?.valueOrNull ?? false;
      if (!isOnline || wasOnline) {
        return; // only fire on offline→online transition
      }

      final user = state.valueOrNull;
      if (user == null) return;
      try {
        final syncService = ref.read(habitSyncServiceProvider);
        await syncService.syncHabitsToCloud(uid: user.uid);
        await syncService.syncHabitsFromCloud(uid: user.uid);
        ref.invalidate(habitsProvider);
        ref.read(syncSuccessProvider.notifier).state = true;
      } catch (_) {
        // Silent fail — auto sync is best-effort
      }
    });

    return repo.authStateChanges();
  }

  Future<UserEntity?> signInWithGoogle() async {
    final repo = ref.read(authRepositoryProvider);

    ref.read(isSyncingProvider.notifier).state = true;

    try {
      final user = await repo.signInWithGoogle();

      if (user == null) return null;

      final syncService = ref.read(habitSyncServiceProvider);

      // Step 1: snapshot guest habits before cloud data lands
      final guestHabits = await syncService.getLocalHabits();
      debugPrint(
        '[Auth] signIn - ${guestHabits.length} guest habit(s) to merge',
      );

      // Step 2: download cloud habits into Drift
      await syncService.syncHabitsFromCloud(uid: user.uid);

      // Step 3: Drift is fully populated - refresh UI before revealing HomeScreen
      final restoredHabits = await ref.refresh(habitsProvider.future);
      debugPrint(
        '[Auth] signIn - showing ${restoredHabits.length} habit(s) after sync',
      );

      // Step 4: upload the merged cloud + guest set without blocking the UI.
      unawaited(
        syncService
            .syncHabitsToCloud(uid: user.uid)
            .timeout(const Duration(seconds: 5))
            .then((_) => debugPrint('[Auth] signIn - merged habits uploaded'))
            .catchError((Object e, StackTrace st) {
              debugPrint('[Auth] signIn - upload ERROR: $e\n$st');
            }),
      );
      return user;
    } finally {
      ref.read(isSyncingProvider.notifier).state = false;
    }
  }

  Future<void> signOut() async {
    final user = state.valueOrNull;
    debugPrint('[Auth] signOut — user: $user');

    ref.read(isSyncingProvider.notifier).state = true;

    try {
      if (user != null) {
        final syncService = ref.read(habitSyncServiceProvider);

        debugPrint('[Auth] uploading to cloud before sign out...');
        try {
          await syncService
              .syncHabitsToCloud(uid: user.uid)
              .timeout(const Duration(seconds: 15));
          debugPrint('[Auth] upload done');
        } on TimeoutException {
          rethrow;
        } catch (e, st) {
          debugPrint('[Auth] upload ERROR (continuing with sign out): $e\n$st');
        }

        debugPrint('[Auth] clearing local data...');
        await syncService.clearLocalData();
        ref.invalidate(habitsProvider);
        debugPrint('[Auth] local data cleared');
      }

      debugPrint('[Auth] calling repo.signOut()...');
      final repo = ref.read(authRepositoryProvider);
      await repo.signOut();
      debugPrint('[Auth] repo.signOut() done');
    } finally {
      ref.read(isSyncingProvider.notifier).state = false;
    }
  }

  Future<void> signOutAnyway() async {
    ref.read(isSyncingProvider.notifier).state = false;
    final user = state.valueOrNull;
    debugPrint('[Auth] signOutAnyway — user: $user');
    if (user != null) {
      final syncService = ref.read(habitSyncServiceProvider);
      await syncService.clearLocalData();
      ref.invalidate(habitsProvider);
    }
    final repo = ref.read(authRepositoryProvider);
    await repo.signOut();
  }
}

final authControllerProvider =
    StreamNotifierProvider<AuthController, UserEntity?>(AuthController.new);

final isSyncingProvider = StateProvider<bool>((ref) => false);
