import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/login_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/debt/add_debt_screen.dart';
import '../../features/debt/debt_screen.dart';
import '../../features/reports/reports_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/transactions/transaction_list_screen.dart';
import '../../features/transactions/transaction_form_screen.dart';
import '../../features/transactions/transaction_detail_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../models/transaction_model.dart';
import '../routing/shell_nav_observer.dart';
import '../widgets/dashboard_widgets.dart' show NavDestination, ShellNavBar;

/// Application router configuration using GoRouter
///
/// This class centralizes all route definitions for the application,
/// making it easier to manage navigation and add new routes.
class AppRouter {
  AppRouter._(); // Private constructor to prevent instantiation

  /// The root navigator — every full-screen sub page is hosted here, on top
  /// of the tab shell, so it covers the whole screen (including the
  /// floating nav bar) instead of being squeezed into a shell branch.
  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'root');

  /// Route names as constants for type-safe navigation
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String dashboard = '/dashboard';
  static const String reports = '/reports';

  /// Debt ledger tab (Sổ nợ) — cho vay / đi vay / tất toán. The debt
  /// categories stay out of the regular transaction form's picker.
  static const String debts = '/debts';
  static const String addDebt = '/add-debt';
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
    // Allow access to auth pages and the launch screen when not
    // authenticated — the splash routes onward itself and the redirect
    // below then picks dashboard or login from the session.
    if (session == null &&
        (state.matchedLocation == login ||
            state.matchedLocation == register ||
            state.matchedLocation == forgotPassword ||
            state.matchedLocation == splash)) {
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
    initialLocation: splash,
    debugLogDiagnostics: true,
    redirect: _redirectIfNotAuthenticated,
    navigatorKey: rootNavigatorKey,
    // The observer lives on the root navigator — the same one that hosts
    // the tab shell and every full-screen sub page pushed above it.
    observers: [shellRouteObserver],
    routes: [
      // Launch screen — full-screen, outside the nav shell
      GoRoute(
        path: splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),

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
      // Sổ nợ, Cài đặt. StatefulShellRoute.indexedStack keeps each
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
                path: debts,
                name: 'debts',
                builder: (context, state) => const DebtScreen(),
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
        // Hosted in the root navigator: the form covers the tab shell (and
        // its nav bar) instead of sharing the screen with it.
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          // Optional type hint (income/expense) as a constructor param —
          // reading it inside the widget after initState is too late (the
          // default 'expense' categories would already be loading).
          final extra = state.extra as Map?;
          return TransactionFormScreen(initialType: extra?['type'] as String?);
        },
      ),
      GoRoute(
        path: editTransaction,
        name: 'edit-transaction',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final transaction = state.extra as TransactionModel?;
          return TransactionFormScreen(transaction: transaction);
        },
      ),
      GoRoute(
        path: transactionDetail,
        name: 'transaction-detail',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final transaction = state.extra as TransactionModel;
          return TransactionDetailScreen(initialTransaction: transaction);
        },
      ),

      // Debt entry screen (full-screen, outside the nav shell)
      GoRoute(
        path: addDebt,
        name: 'add-debt',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const AddDebtScreen(),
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
    // push (not go): go() would replace the whole stack, leaving nothing
    // below the form, so the system back button would exit the app instead
    // of returning to the tab the user came from.
    context.push(addTransaction, extra: {'type': type});
  }

  static void goToEditTransaction(
    BuildContext context,
    TransactionModel transaction,
  ) {
    // push (not go), like goToAddTransaction: the tab shell must stay
    // underneath so the nav bar hides on the form and comes back on pop.
    context.push(editTransaction, extra: transaction);
  }

  static void goToTransactionDetail(
    BuildContext context,
    TransactionModel transaction,
  ) {
    context.push(transactionDetail, extra: transaction);
  }
}

/// Back-button policy for the tab shell:
/// - On any branch other than the home (Tổng quan) branch, the system back
///   button returns to the home branch instead of popping the whole shell.
/// - On the home branch the first back press shows a "press back again to
///   exit" hint; only a second press within [kExitWindow] exits. An
///   accidental double-back (e.g. right after closing the add-transaction
///   form, or after being teleported home from another tab) must not close
///   the app out of nowhere.
class HomeTabBackScope extends StatefulWidget {
  const HomeTabBackScope({
    super.key,
    required this.currentIndex,
    required this.homeIndex,
    required this.onReturnHome,
    required this.child,
  });

  final int currentIndex;
  final int homeIndex;
  final VoidCallback onReturnHome;
  final Widget child;

  @override
  State<HomeTabBackScope> createState() => _HomeTabBackScopeState();
}

class _HomeTabBackScopeState extends State<HomeTabBackScope> {
  static const Duration kExitWindow = Duration(seconds: 2);

  bool _exitArmed = false;
  Timer? _disarmTimer;

  @override
  void dispose() {
    _disarmTimer?.cancel();
    super.dispose();
  }

  void _handleBack(bool isHome) {
    if (!isHome) {
      widget.onReturnHome();
      return;
    }

    if (_exitArmed) {
      // Second press within the window — exit like the OS would at the root.
      // (SystemNavigator.pop is Android-only; the app ships to Android.)
      SystemNavigator.pop();
      return;
    }

    setState(() => _exitArmed = true);
    _disarmTimer?.cancel();
    _disarmTimer = Timer(kExitWindow, () {
      if (mounted) setState(() => _exitArmed = false);
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Nhấn Back lần nữa để thoát'),
          duration: kExitWindow,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isHome = widget.currentIndex == widget.homeIndex;
    // canPop is always false: the shell is the stack root, so allowing a
    // pop would close the app instantly. Back is handled manually instead.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack(isHome);
      },
      child: widget.child,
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
      NavDestination.debts,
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
        // it never moves during the transition. It slides out of view while
        // a full-screen sub page covers the shell and slides back in when
        // the user returns.
        bottomNavigationBar: ShellNavBar(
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
