import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/login_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/reports/reports_screen.dart';
import '../../features/budget/budget_screen.dart';
import '../../features/budget/set_budget_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/transactions/transaction_list_screen.dart';
import '../../features/transactions/transaction_form_screen.dart';
import '../../features/transactions/transaction_detail_screen.dart';
import '../models/transaction_model.dart';
import '../widgets/dashboard_widgets.dart' show NavDestination, PillNavBar;

/// Application router configuration using GoRouter
///
/// This class centralizes all route definitions for the application,
/// making it easier to manage navigation and add new routes.
class AppRouter {
  AppRouter._(); // Private constructor to prevent instantiation

  /// Route names as constants for type-safe navigation
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String dashboard = '/dashboard';
  static const String reports = '/reports';
  static const String budget = '/budget';
  static const String transactions = '/transactions';
  static const String addTransaction = '/add-transaction';
  static const String editTransaction = '/edit-transaction';
  static const String transactionDetail = '/transaction-detail';

  /// Check if user is authenticated
  static Future<String?> _redirectIfNotAuthenticated(
    BuildContext context,
    GoRouterState state,
  ) async {
    final session = Supabase.instance.client.auth.currentSession;
    // Allow access to auth pages when not authenticated
    if (session == null &&
        (state.matchedLocation == login ||
            state.matchedLocation == register ||
            state.matchedLocation == forgotPassword)) {
      return null;
    }
    // Redirect unauthenticated users to login
    if (session == null) {
      return login;
    }
    // If already logged in and trying to access auth pages, redirect to dashboard
    if (state.matchedLocation == login ||
        state.matchedLocation == register ||
        state.matchedLocation == forgotPassword) {
      return dashboard;
    }
    return null;
  }

  /// GoRouter configuration with all application routes
  static final GoRouter router = GoRouter(
    initialLocation: login,
    debugLogDiagnostics: true,
    redirect: _redirectIfNotAuthenticated,
    routes: [
      // Auth routes
      // Combined auth screen — /login and /register show the same screen
      // with a different initial mode (segmented toggle switches in place).
      GoRoute(
        path: login,
        name: 'login',
        builder: (context, state) => const AuthScreen(initialMode: 'login'),
      ),
      GoRoute(
        path: register,
        name: 'register',
        builder: (context, state) => const AuthScreen(initialMode: 'register'),
      ),
      GoRoute(
        path: forgotPassword,
        name: 'forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),

      // Main app shell — one persistent PillNavBar hosts the 5 tabs in the
      // revised design order: Giao dịch, Báo cáo, Tổng quan (center),
      // Ngân sách, Cài đặt. StatefulShellRoute.indexedStack keeps each
      // tab's scroll/state alive; the nav bar mounts exactly once.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: transactions,
                name: 'transactions',
                builder: (context, state) => const TransactionListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: reports,
                name: 'reports',
                builder: (context, state) => const ReportsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: dashboard,
                name: 'dashboard',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: budget,
                name: 'budget',
                builder: (context, state) => const BudgetScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                name: 'settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),

      // Transaction routes (full-screen, outside the nav shell)
      GoRoute(
        path: addTransaction,
        name: 'add-transaction',
        builder: (context, state) => const TransactionFormScreen(),
      ),
      GoRoute(
        path: editTransaction,
        name: 'edit-transaction',
        builder: (context, state) {
          final transaction = state.extra as TransactionModel?;
          return TransactionFormScreen(transaction: transaction);
        },
      ),
      GoRoute(
        path: '/set-budget',
        name: 'set-budget',
        builder: (context, state) {
          final extra = state.extra as Map?;
          return SetBudgetScreen(
            initialCategoryId: extra?['categoryId'] as String?,
            selectedMonth: extra?['selectedMonth'] as DateTime?,
          );
        },
      ),
      GoRoute(
        path: transactionDetail,
        name: 'transaction-detail',
        builder: (context, state) {
          final transaction = state.extra as TransactionModel;
          return TransactionDetailScreen(initialTransaction: transaction);
        },
      ),
    ],

    // Error handling
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Lỗi')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Không tìm thấy trang: ${state.uri.path}',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.go(login),
              child: const Text('Về trang đăng nhập'),
            ),
          ],
        ),
      ),
    ),
  );

  /// Navigation helper methods for type-safe navigation
  static void goToLogin(BuildContext context) => context.go(login);
  static void goToRegister(BuildContext context) => context.go(register);
  static void goToForgotPassword(BuildContext context) =>
      context.go(forgotPassword);
  static void goToDashboard(BuildContext context) => context.go(dashboard);
  static void goToTransactions(BuildContext context) =>
      context.go(transactions);
  static void goToAddTransaction(
    BuildContext context, {
    String type = 'expense',
  }) {
    context.go(addTransaction, extra: {'type': type});
  }

  static void goToEditTransaction(
    BuildContext context,
    TransactionModel transaction,
  ) {
    context.go(editTransaction, extra: transaction);
  }

  static void goToTransactionDetail(
    BuildContext context,
    TransactionModel transaction,
  ) {
    context.go(transactionDetail, extra: transaction);
  }
}

/// Back-button policy for the tab shell: on any branch other than the home
/// (Tổng quan) branch, the system back button returns to the home branch
/// instead of popping the whole shell and leaving the app. On the home
/// branch, back exits the app as usual.
class HomeTabBackScope extends StatelessWidget {
  final int currentIndex;
  final int homeIndex;
  final VoidCallback onReturnHome;
  final Widget child;

  const HomeTabBackScope({
    super.key,
    required this.currentIndex,
    required this.homeIndex,
    required this.onReturnHome,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isHome = currentIndex == homeIndex;
    return PopScope(
      canPop: isHome,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !isHome) onReturnHome();
      },
      child: child,
    );
  }
}

/// Persistent app shell hosting the 4 tab branches — the PillNavBar mounts
/// exactly once here and never re-animates when switching tabs; tab content
/// swaps inside the IndexedStack (each branch keeps its own state/scroll).
///
/// Tab changes get a brief directional slide + fade on the content area
/// (motion.md: motion is purposeful and brief — 240ms), while the pill nav
/// stays perfectly still. Honors the OS reduce-motion setting.
class _AppShell extends StatefulWidget {
  final StatefulNavigationShell shell;

  const _AppShell({required this.shell});

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );

  /// Horizontal entry direction of the incoming tab, in px at t=0.
  double _entryDx = 0;
  int _lastIndex = 0;

  @override
  void initState() {
    super.initState();
    _lastIndex = widget.shell.currentIndex;
    _controller.value = 1; // first mount: content visible, no animation
  }

  @override
  void didUpdateWidget(covariant _AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newIndex = widget.shell.currentIndex;
    if (newIndex == _lastIndex) return;

    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _controller.value = 1; // static swap, no slide/fade
    } else {
      setState(() {
        // Moving right in the tab order → the new page enters from the
        // right; moving left → from the left (matching the pill highlight).
        _entryDx = newIndex > _lastIndex ? 24 : -24;
      });
      _controller.forward(from: 0);
    }
    _lastIndex = newIndex;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  NavDestination get _current {
    const map = [
      NavDestination.transactions,
      NavDestination.reports,
      NavDestination.home,
      NavDestination.budget,
      NavDestination.settings,
    ];
    return map[widget.shell.currentIndex.clamp(0, 4)];
  }

  @override
  Widget build(BuildContext context) {
    // Back on any non-home tab returns to Tổng quan instead of leaving
    // the app (see HomeTabBackScope).
    return HomeTabBackScope(
      currentIndex: widget.shell.currentIndex,
      homeIndex: NavDestination.home.index,
      onReturnHome: () => widget.shell.goBranch(NavDestination.home.index),
      child: Scaffold(
        body: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = Curves.easeOutCubic.transform(_controller.value);
            return Opacity(
              opacity: 0.6 + 0.4 * t,
              child: Transform.translate(
                offset: Offset(_entryDx * (1 - t), 0),
                child: child,
              ),
            );
          },
          child: widget.shell, // tab content
        ),
        // Same floating pill as the designs; ONE instance for all tabs and
        // it never moves during the transition.
        bottomNavigationBar: PillNavBar(
          current: _current,
          onDestinationSelected: (destination) => widget.shell.goBranch(
            destination.index,
            initialLocation: destination.index == widget.shell.currentIndex,
          ),
        ),
      ),
    );
  }
}
