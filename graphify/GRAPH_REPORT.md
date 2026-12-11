# Graph Report - socai  (2026-12-11)

## Corpus Check
- 38 files · ~27,473 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 860 nodes · 1370 edges · 30 communities (29 shown, 1 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- App Theme System
- Authentication Flow
- Transaction State Management
- Application Routing
- Reports Screen
- Login Screen
- Dashboard Widgets
- Budget Settings
- Transaction Form
- Budget Overview
- Dashboard Screen
- Core Data Models
- Category Budget Services
- Transaction History
- Loading Skeletons
- Form Input Widgets
- Flutter Widget Tests
- Settings Screen
- Shared UI Components
- Transaction Details
- Budget Data Model
- Theme Preferences Bloc
- Theme State
- Application Bootstrap
- Theme Event Handling
- Category Budget Integration
- Theme Events
- Supabase Configuration
- Theme Toggle Widget
- Theme Extension Tokens

## God Nodes (most connected - your core abstractions)
1. `TransactionBloc` - 33 edges
2. `AuthBloc` - 26 edges
3. `CategoryCubit` - 24 edges
4. `ThemeBloc` - 21 edges
5. `TransactionState` - 13 edges
6. `AuthEvent` - 10 edges
7. `LoadTransactions` - 10 edges
8. `AuthState` - 9 edges
9. `SignUpRequested` - 8 edges
10. `ThemeEvent` - 8 edges

## Surprising Connections (you probably didn't know these)
- `MockTransactionBloc` --implements--> `TransactionBloc`  [EXTRACTED]
  test/dashboard_screen_test.dart → lib/core/blocs/transaction/transaction_bloc.dart
- `_BudgetContentState` --references--> `CategoryCubit`  [EXTRACTED]
  lib/features/budget/budget_screen.dart → lib/core/blocs/category/category_cubit.dart
- `initState` --references--> `CategoryCubit`  [EXTRACTED]
  lib/features/budget/budget_screen.dart → lib/core/blocs/category/category_cubit.dart
- `_buildCategorySection` --references--> `CategoryCubit`  [EXTRACTED]
  lib/features/budget/set_budget_screen.dart → lib/core/blocs/category/category_cubit.dart
- `initState` --references--> `CategoryCubit`  [EXTRACTED]
  lib/features/budget/set_budget_screen.dart → lib/core/blocs/category/category_cubit.dart

## Import Cycles
- None detected.

## Communities (30 total, 1 thin omitted)

### Community 0 - "App Theme System"
Cohesion: 0.02
Nodes (85): AppTheme, bodyFont, _buildTheme, copyWith, dark, darkBackground, darkError, darkErrorContainer (+77 more)

### Community 1 - "Authentication Flow"
Cohesion: 0.05
Nodes (61): AuthEvent, AuthFailure, AuthInitial, AuthLoading, AuthState, AuthStateChanged, AuthSuccess, email (+53 more)

### Community 2 - "Transaction State Management"
Cohesion: 0.06
Nodes (55): AddTransaction, DeleteTransaction, error, id, LoadTransactions, message, transaction, TransactionEvent (+47 more)

### Community 3 - "Application Routing"
Cohesion: 0.04
Nodes (32): addTransaction, AppRouter, _AppShell, _AppShellState, budget, build, _controller, createState (+24 more)

### Community 4 - "Reports Screen"
Cohesion: 0.05
Nodes (34): accent, barColor, CategoryInfo, color, createState, _DonutCard, _DonutPainter, error (+26 more)

### Community 5 - "Login Screen"
Cohesion: 0.05
Nodes (33): build, _buildContent, _confirmController, createState, dispose, _emailController, formKey, initialMode (+25 more)

### Community 6 - "Dashboard Widgets"
Cohesion: 0.05
Nodes (34): actionLabel, amount, balance, build, child, color, current, dailyAllowance (+26 more)

### Community 7 - "Budget Settings"
Cohesion: 0.06
Nodes (34): _budgetService, build, _buildHeader, _buildLimitCard, _buildSettingsCard, category, createState, initialCategoryId (+26 more)

### Community 8 - "Transaction Form"
Cohesion: 0.06
Nodes (32): _amount, _amountLabel, _amountRaw, build, _buildAmountCard, _buildHeader, _buildKeypad, _buildNoteAndDateRow (+24 more)

### Community 9 - "Budget Overview"
Cohesion: 0.06
Nodes (33): _BudgetError, BudgetScreen, _budgetService, _budgetStatus, category, _categoryLimits, _categoryThresholds, createState (+25 more)

### Community 10 - "Dashboard Screen"
Cohesion: 0.07
Nodes (25): _budgetService, _buildAddExpenseButton, _buildBudgetSection, _buildEmptyState, _buildErrorBanner, _buildFinanceOverview, _buildHeader, _buildRecentTransactions (+17 more)

### Community 11 - "Core Data Models"
Cohesion: 0.07
Nodes (24): CategoryModel, color, colorValue, fromJson, icon, id, name, toJson (+16 more)

### Community 12 - "Category Budget Services"
Cohesion: 0.09
Nodes (19): categories, CategoryFailure, CategoryInitial, CategoryLoaded, CategoryLoading, CategoryState, error, loadByType (+11 more)

### Community 13 - "Transaction History"
Cohesion: 0.08
Nodes (25): _applyFilters, createState, date, _DayGroup, _DayGroupCard, error, _ErrorView, _filter (+17 more)

### Community 14 - "Loading Skeletons"
Cohesion: 0.08
Nodes (18): build, builder, _controller, createState, DashboardSkeleton, dispose, _divider, height (+10 more)

### Community 15 - "Form Input Widgets"
Cohesion: 0.08
Nodes (18): AppTextField, _AppTextFieldState, build, controller, createState, didUpdateWidget, enabled, _error (+10 more)

### Community 16 - "Flutter Widget Tests"
Cohesion: 0.11
Nodes (8): bloc, main, MockTransactionBloc, wrap, main, main, wrap, main

### Community 17 - "Settings Screen"
Cohesion: 0.09
Nodes (20): accent, compact, createState, icon, _IdentityCard, initState, _kReminderKey, label (+12 more)

### Community 18 - "Shared UI Components"
Cohesion: 0.10
Nodes (20): BalanceCard, BudgetCard, DesignCard, DesignIconAvatar, FilterChipRow, IncomeExpenseSummary, _NavItem, PillNavBar (+12 more)

### Community 19 - "Transaction Details"
Cohesion: 0.12
Nodes (11): TransactionModel, _buildAttributesCard, _buildBottomActions, _buildHeader, _buildHeroCard, createState, _deleteArmed, _DeletedNotice (+3 more)

### Community 20 - "Budget Data Model"
Cohesion: 0.11
Nodes (16): alertEnabled, amount, BudgetModel, categoryId, first, firstOfMonthIso, fromJson, id (+8 more)

### Community 21 - "Theme Preferences Bloc"
Cohesion: 0.12
Nodes (14): accent, _kAccentKey, _kThemeModeKey, message, mode, _onPrefsLoaded, _onSetAccentColor, _onSetThemeMode (+6 more)

### Community 22 - "Theme State"
Cohesion: 0.16
Nodes (12): accent, color, fromName, label, message, props, seed, ThemeError (+4 more)

### Community 23 - "Application Bootstrap"
Cohesion: 0.14
Nodes (8): authBloc, build, categoryCubit, initialize, load, main, themeBloc, transactionBloc

### Community 24 - "Theme Event Handling"
Cohesion: 0.26
Nodes (11): ThemeBloc, ThemeLoadFailed, _ThemePrefsLoaded, SetAccentColor, SetThemeMode, ThemeEvent, _AccentButton, _AccentCard (+3 more)

### Community 25 - "Category Budget Integration"
Cohesion: 0.18
Nodes (10): CategoryCubit, initState, _buildCategorySection, initState, _save, build, initState, _buildCategorySection (+2 more)

### Community 26 - "Theme Events"
Cohesion: 0.25
Nodes (4): accent, mode, props, AccentColor

### Community 27 - "Supabase Configuration"
Cohesion: 0.25
Nodes (4): isConfigured, supabaseAnonKey, SupabaseConfig, supabaseUrl

### Community 28 - "Theme Toggle Widget"
Cohesion: 0.33
Nodes (3): ToggleTheme, build, ThemeToggleWidget

## Knowledge Gaps
- **511 isolated node(s):** `_client`, `session`, `props`, `_restoreAuthState`, `_onSignInRequested` (+506 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 569 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **1 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `TransactionBloc` connect `Transaction State Management` to `Budget Settings`, `Transaction Form`, `Budget Overview`, `Dashboard Screen`, `Transaction History`, `Flutter Widget Tests`, `Transaction Details`, `Application Bootstrap`, `Theme Event Handling`?**
  _High betweenness centrality (0.039) - this node is a cross-community bridge._
- **What connects `_client`, `session`, `props` to the rest of the system?**
  _511 weakly-connected nodes found - possible missing edges._
- **Should `App Theme System` be split into smaller, more focused modules?**
  _Cohesion score 0.022222222222222223 - nodes in this community are weakly interconnected._
- **Why does `AuthBloc` connect `Authentication Flow` to `Theme Event Handling`, `Login Screen`, `Application Bootstrap`?**
  _High betweenness centrality (0.023) - this node is a cross-community bridge._
- **Should `Authentication Flow` be split into smaller, more focused modules?**
  _Cohesion score 0.0502283105022831 - nodes in this community are weakly interconnected._
- **Why does `CategoryCubit` connect `Category Budget Integration` to `Transaction State Management`, `Budget Settings`, `Transaction Form`, `Budget Overview`, `Category Budget Services`, `Transaction Details`, `Application Bootstrap`?**
  _High betweenness centrality (0.019) - this node is a cross-community bridge._
- **Should `Transaction State Management` be split into smaller, more focused modules?**
  _Cohesion score 0.06400409626216078 - nodes in this community are weakly interconnected._