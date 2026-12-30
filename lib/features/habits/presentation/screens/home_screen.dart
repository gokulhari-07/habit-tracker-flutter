import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onward/core/providers/connectivity_provider.dart';
import 'package:onward/core/widgets/offline_banner.dart';
import 'package:onward/features/auth/presentation/providers/auth_controller.dart';
import 'package:onward/features/habits/presentation/providers/habit_providers.dart';
import 'package:onward/features/habits/presentation/widgets/habit_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isSigningOut = false;

  void _showLogoutSyncFailedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text("Couldn't sync your habits"),
        content: const Text(
          "No internet connection. Your latest changes couldn't be saved to the cloud. "
          "You can retry or sign out anyway — your habits will restore from the last "
          "successful sync next time you sign in.",
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _signOut(isRetry: true);
            },
            child: const Text('Retry'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await ref.read(authControllerProvider.notifier).signOutAnyway();
            },
            child: const Text('Sign out anyway'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut({bool isRetry = false}) async {
    if (isRetry) {
      final isOnline = await checkConnectivityNow();
      if (!isOnline) {
        if (mounted) _showLogoutSyncFailedDialog();
        return;
      }
      if (!mounted) return;
    }
    setState(() => _isSigningOut = true);
    try {
      await ref.read(authControllerProvider.notifier).signOut();
    } on TimeoutException {
      if (!mounted) return;
      _showLogoutSyncFailedDialog();
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    FlutterNativeSplash.remove();
    final habitsAsync = ref.watch(habitsProvider);
    final user = ref.watch(authControllerProvider).valueOrNull;
    final isSyncing = ref.watch(isSyncingProvider);

    ref.listen(syncSuccessProvider, (_, success) {
      if (success) {
        showSyncSuccessSnackbar(context);
        ref.read(syncSuccessProvider.notifier).state = false;
      }
    });

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: const Text('My Habits'),
            actions: [
              IconButton(
                icon: const Icon(Icons.settings),
                onPressed: () => Navigator.pushNamed(context, '/settings'),
              ),
              if (user != null)
                IconButton(
                  icon: const Icon(Icons.logout),
                  onPressed: _isSigningOut ? null : _signOut,
                )
              else
                IconButton(
                  icon: const Icon(Icons.login),
                  onPressed: () => Navigator.of(
                    context,
                  ).pushNamedAndRemoveUntil('/', (_) => false),
                ),
            ],
          ),
          body: (isSyncing && !_isSigningOut)
              ? const Center(child: CircularProgressIndicator())
              : habitsAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error: $e')),
                  data: (habits) {
                    if (habits.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.self_improvement,
                              size: 64,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.4),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No habits yet',
                              style: TextStyle(
                                fontSize: 20,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.4),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap + to add your first habit',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.4),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: habits.length,
                      itemBuilder: (context, index) =>
                          HabitCard(habit: habits[index]),
                    );
                  },
                ),
          floatingActionButton: FloatingActionButton(
            onPressed: isSyncing
                ? null
                : () => Navigator.pushNamed(context, '/add'),
            child: const Icon(Icons.add),
          ),
        ),
        if (_isSigningOut)
          ModalBarrier(
            dismissible: false,
            color: Colors.black.withValues(alpha: 0.3),
          ),
        if (_isSigningOut) const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}
