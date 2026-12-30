import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onward/core/database/database_provider.dart';
import 'package:onward/features/habits/data/sync/sync_providers.dart';
import 'package:onward/features/habits/domain/services/streak_service.dart';
import 'package:onward/features/habits/presentation/ui_models/habit_ui_model.dart';

class HabitController extends AsyncNotifier<List<HabitUiModel>> {
  @override
  Future<List<HabitUiModel>> build() async {
    final repo = ref.watch(habitRepositoryProvider);

    final habits = await repo.getAllHabits();
    final List<HabitUiModel> uiModels = [];

    for (final habit in habits) {
      final completions = await repo.getCompletionsForHabit(habit.id);
      final completedDates = completions
          .where((c) => c.isCompleted)
          .map((c) => c.date)
          .toList();
      final streak = StreakService.calculateCurrentStreak(completedDates);
      final isCompletedToday = await repo.isCompletedToday(habit.id);

      uiModels.add(HabitUiModel(
        id: habit.id,
        name: habit.name,
        createdAt: habit.createdAt,
        updatedAt: habit.updatedAt,
        isCompletedToday: isCompletedToday,
        currentStreak: streak,
      ));
    }

    return uiModels;
  }

  // Fire-and-forget: local write already succeeded; cloud sync is best-effort.
  void _syncToCloud() async {
    final uid = ref.read(currentUidProvider);
    debugPrint('[Sync] _syncToCloud — uid: $uid');
    if (uid == null) {
      debugPrint('[Sync] skipping — no current user');
      return;
    }
    try {
      debugPrint('[Sync] calling syncHabitsToCloud...');
      await ref.read(habitSyncServiceProvider).syncHabitsToCloud(uid: uid);
      debugPrint('[Sync] syncHabitsToCloud done');
    } catch (e, st) {
      debugPrint('[Sync] syncHabitsToCloud ERROR: $e\n$st');
    }
  }

  void _deleteFromCloud(String cloudId) async {
    final uid = ref.read(currentUidProvider);
    debugPrint('[Sync] _deleteFromCloud — uid: $uid, cloudId: $cloudId');
    if (uid == null) {
      debugPrint('[Sync] skipping — no current user');
      return;
    }
    try {
      debugPrint('[Sync] calling deleteHabitFromCloud...');
      await ref.read(habitSyncServiceProvider).deleteHabitFromCloud(
            uid: uid,
            cloudId: cloudId,
          );
      debugPrint('[Sync] deleteHabitFromCloud done');
    } catch (e, st) {
      debugPrint('[Sync] deleteHabitFromCloud ERROR: $e\n$st');
    }
  }

  Future<void> addHabit(String name) async {
    await ref.read(habitRepositoryProvider).addHabit(name);
    ref.invalidateSelf();
    _syncToCloud();
  }

  Future<void> updateHabit(int id, String name) async {
    await ref.read(habitRepositoryProvider).updateHabit(id, name);
    ref.invalidateSelf();
    _syncToCloud();
  }

  Future<void> deleteHabit(int id) async {
    final repo = ref.read(habitRepositoryProvider);
    final habit = await repo.getHabitById(id);
    await repo.deleteHabit(id);
    ref.invalidateSelf();
    if (habit?.cloudId != null) _deleteFromCloud(habit!.cloudId!);
  }

  Future<void> toggleHabitCompletion({
    required int habitId,
    required DateTime date,
    required bool isCompleted,
  }) async {
    await ref.read(habitRepositoryProvider).toggleCompletion(
          habitId,
          date,
          isCompleted,
        );
    ref.invalidateSelf();
    _syncToCloud();
  }
}

final habitsProvider =
    AsyncNotifierProvider<HabitController, List<HabitUiModel>>(
      HabitController.new,
    );
