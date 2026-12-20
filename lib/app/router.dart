import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_repository.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/budget/budget_screen.dart';
import '../features/expense/add_expense_screen.dart';
import '../features/expense/expense.dart';
import '../features/expense/expense_repository.dart';
import '../features/family/family_repository.dart';
import '../features/family/family_setup_screen.dart';
import '../features/history/history_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/home/home_screen.dart';
import '../features/income/add_income_screen.dart';
import '../features/income/income.dart';
import '../features/income/income_screen.dart';
import '../main.dart';
import '../splash_scrren.dart';
import 'app_shell.dart';

const _authRoutes = {'/login', '/signup'};

/// Where the router sends the user from [location], or null to stay. Kept free
/// of Supabase so it can be tested on its own.
///
/// - `/` (splash) decides for itself when to leave.
/// - Signed out: only `/login` and `/signup`; everything else goes to `/login`.
/// - Signed in: `/login` and `/signup` go to `/home`.
/// - While the family is loading or failed to load, stay put: an unknown
///   family is not "no family".
/// - No family: everything goes to `/family-setup`.
/// - A family: `/family-setup` goes to `/home`.
String? redirectFor({
  required String location,
  required bool signedIn,
  required AsyncValue<Map<String, dynamic>?> family,
}) {
  if (location == '/') return null;
  if (!signedIn) return _authRoutes.contains(location) ? null : '/login';
  if (_authRoutes.contains(location)) return '/home';
  if (family.isLoading || family.hasError) return null;
  final hasFamily = family.value != null;
  if (!hasFamily && location != '/family-setup') return '/family-setup';
  if (hasFamily && location == '/family-setup') return '/home';
  return null;
}

/// Routes: / (splash), /login, /signup, /family-setup, the tabs /home,
/// /transactions, /reports and /settings (inside [AppShell]), /expenses/new, /expenses/:id/edit, /budgets, /income,
/// /income/new, /income/:id/edit.
///
/// Redirects: signed out → /login; signed in without a family → /family-setup;
/// signed in with a family → away from /login, /signup and /family-setup.
final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever the session or the user's family changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.listen(myFamilyProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(
      location: state.matchedLocation,
      signedIn: supabase.auth.currentSession != null,
      family: ref.read(myFamilyProvider),
    ),
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
      GoRoute(
        path: '/family-setup',
        builder: (_, _) => Consumer(
          builder: (context, ref, _) => FamilySetupScreen(
            // Reload the family; the router then redirects to /home.
            onComplete: (_) => ref.invalidate(myFamilyProvider),
          ),
        ),
      ),
      // The signed-in tabs. The add and edit screens sit outside the shell so
      // they open full screen on top of it.
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                builder: (_, state) => Consumer(
                  // A new key when the filters change, so the screen restarts
                  // with them (the tab otherwise keeps its old state).
                  key: ValueKey(state.uri.toString()),
                  builder: (context, ref, _) {
                    final family = ref.watch(myFamilyProvider).value;
                    if (family == null) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final q = state.uri.queryParameters;
                    final from = DateTime.tryParse(q['from'] ?? '');
                    final to = DateTime.tryParse(q['to'] ?? '');
                    return HistoryScreen(
                      familyId: family['id'] as String,
                      currency: family['currency'] as String? ?? '',
                      initialCategoryIds: {
                        if (q['category'] != null) q['category']!,
                      },
                      initialRange: from != null && to != null
                          ? DateTimeRange(start: from, end: to)
                          : null,
                    );
                  },
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reports',
                builder: (_, _) => Consumer(
                  builder: (context, ref, _) {
                    final family = ref.watch(myFamilyProvider).value;
                    if (family == null) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return ReportsScreen(
                      familyId: family['id'] as String,
                      currency: family['currency'] as String? ?? '',
                    );
                  },
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => Consumer(
                  builder: (context, ref, _) {
                    final family = ref.watch(myFamilyProvider).value;
                    if (family == null) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return SettingsScreen(
                      familyId: family['id'] as String,
                      familyName: family['name'] as String? ?? 'Family',
                      currency: family['currency'] as String? ?? '',
                      inviteCode: family['invite_code'] as String?,
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/income',
        builder: (_, _) => Consumer(
          builder: (context, ref, _) {
            final family = ref.watch(myFamilyProvider).value;
            if (family == null) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return IncomeScreen(
              familyId: family['id'] as String,
              currency: family['currency'] as String? ?? '',
            );
          },
        ),
      ),
      GoRoute(
        path: '/income/new',
        builder: (_, _) => Consumer(
          builder: (context, ref, _) {
            final familyId =
                ref.watch(myFamilyProvider).value?['id'] as String?;
            if (familyId == null) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return AddIncomeScreen(familyId: familyId);
          },
        ),
      ),
      GoRoute(
        path: '/income/:id/edit',
        builder: (_, state) =>
            _EditIncomeRoute(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/budgets',
        builder: (_, _) => Consumer(
          builder: (context, ref, _) {
            final family = ref.watch(myFamilyProvider).value;
            if (family == null) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return BudgetScreen(
              familyId: family['id'] as String,
              currency: family['currency'] as String? ?? '',
            );
          },
        ),
      ),
      GoRoute(
        path: '/expenses/new',
        builder: (_, _) => Consumer(
          builder: (context, ref, _) {
            final familyId =
                ref.watch(myFamilyProvider).value?['id'] as String?;
            if (familyId == null) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return AddExpenseScreen(familyId: familyId);
          },
        ),
      ),
      GoRoute(
        path: '/expenses/:id/edit',
        builder: (_, state) =>
            _EditExpenseRoute(id: state.pathParameters['id']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Loads the expense by id and opens it for editing.
class _EditExpenseRoute extends ConsumerWidget {
  const _EditExpenseRoute({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final familyId = ref.watch(myFamilyProvider).value?['id'] as String?;
    if (familyId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ref
        .watch(expenseByIdProvider(id))
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const Scaffold(
            body: Center(child: Text('Could not load this expense.')),
          ),
          data: (row) => row == null
              ? const Scaffold(body: Center(child: Text('Expense not found.')))
              : AddExpenseScreen(
                  familyId: familyId,
                  initial: Expense.fromMap(row),
                ),
        );
  }
}

/// Loads the income entry by id and opens it for editing.
class _EditIncomeRoute extends ConsumerWidget {
  const _EditIncomeRoute({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final familyId = ref.watch(myFamilyProvider).value?['id'] as String?;
    if (familyId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ref
        .watch(incomeByIdProvider(id))
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const Scaffold(
            body: Center(child: Text('Could not load this income.')),
          ),
          data: (income) => income == null
              ? const Scaffold(body: Center(child: Text('Income not found.')))
              : AddIncomeScreen(familyId: familyId, initial: income),
        );
  }
}
