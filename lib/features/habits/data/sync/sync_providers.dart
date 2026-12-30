import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:onward/core/database/database_provider.dart';
import 'package:onward/features/habits/data/remote/datasources/firestore_habit_datasource.dart';
import 'package:onward/features/habits/data/sync/habit_sync_service.dart';

// Exposes the current Firebase UID through the provider system so presentation
// layers never import firebase_auth directly.
final currentUidProvider = Provider<String?>((ref) {
  return FirebaseAuth.instance.currentUser?.uid;
});

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final firestoreHabitDataSourceProvider =
    Provider<FirestoreHabitDataSource>((ref) {
      final firestore = ref.watch(firestoreProvider);
      return FirestoreHabitDataSource(firestore: firestore);
    });

final habitSyncServiceProvider = Provider<HabitSyncService>((ref) {
  final repo = ref.watch(habitRepositoryProvider);
  final firestoreDataSource = ref.watch(firestoreHabitDataSourceProvider);

  return HabitSyncService(
    localRepository: repo,
    firestoreDataSource: firestoreDataSource,
  );
});
