import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/expense/add_expense_flow.dart';
import '../features/family/family_repository.dart';
import '../features/income/add_income_flow.dart';

/// The signed-in frame: a bottom navigation bar and the Add button. Each tab is
/// a branch of the router ([StatefulNavigationShell]) that keeps its own state.
/// Tabs: Home, History, Reports and Settings.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasFamily = ref.watch(myFamilyProvider).value != null;

    return Scaffold(
      body: navigationShell,
      // The Add button belongs on Home and History, not on Reports or Settings.
      floatingActionButton: hasFamily && navigationShell.currentIndex < 2
          ? FloatingActionButton(
              tooltip: 'Add',
              backgroundColor: Colors.orangeAccent,
              onPressed: () => _showAddMenu(context, ref),
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (i) => navigationShell.goBranch(
          i,
          // Tapping the tab you are on goes back to its first screen.
          initialLocation: i == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Reports'),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  /// The PRD's Add sheet: choose an expense or income.
  Future<void> _showAddMenu(BuildContext context, WidgetRef ref) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.receipt_long),
              title: const Text('Add expense'),
              onTap: () => Navigator.pop(ctx, 'expense'),
            ),
            ListTile(
              leading: const Icon(Icons.savings),
              title: const Text('Add income'),
              onTap: () => Navigator.pop(ctx, 'income'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'expense':
        await openAddExpense(context, ref);
      case 'income':
        await openAddIncome(context, ref);
    }
  }
}
