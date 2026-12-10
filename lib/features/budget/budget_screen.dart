import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/category/category_cubit.dart';
import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Key for the total monthly budget limit (shared preferences).
const kMonthlyBudgetKey = 'monthly_budget_limit';

/// Default total monthly budget limit (VND) when none has been set.
const double kDefaultMonthlyBudget = 12000000;

/// Per-category budget keys are prefixed with this, e.g. `budget_cat_<id>`;
/// the set of configured ids is tracked under [kCategoryBudgetKeysKey].
String categoryBudgetKey(String categoryId) => 'budget_cat_$categoryId';
const kCategoryBudgetKeysKey = 'budget_cat_keys';

/// Shared-preferences key for a category's alert threshold, e.g.
/// `budget_threshold_<id>`; configured ids tracked in the keys list.
String categoryThresholdKey(String categoryId) =>
    'budget_threshold_$categoryId';
const kCategoryThresholdKeysKey = 'budget_threshold_keys';

/// Key for the TOTAL budget's alert threshold; default 80% (design).
const kTotalThresholdKey = 'budget_threshold_total';

/// Fallback alert threshold when none is set.
const double kDefaultWarnRatio = 0.80;

/// Budget screen — "Ngân sách theo danh mục" (design code.html).
///
/// Layout per design: shared shell header, total monthly budget card
/// (large amount + remaining badge + progress + days-left footer),
/// "Hạn mức theo danh mục" section with a "Đặt hạn mức" action opening a
/// per-category editor sheet, and one outlined budget card per category
/// with amber/teal status colors, pill nav with the Budget tab active.
class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _BudgetView();
  }
}

class _BudgetView extends StatefulWidget {
  const _BudgetView();

  @override
  State<_BudgetView> createState() => _BudgetViewState();
}

class _BudgetViewState extends State<_BudgetView> {
  TransactionState? _lastRelevantState;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<TransactionBloc, TransactionState>(
          buildWhen: (previous, current) =>
              current is! TransactionOperationSuccess,
          builder: (context, state) {
            if (state is TransactionLoaded || state is TransactionFailure) {
              _lastRelevantState = state;
            }
            final effective = _lastRelevantState ?? state;

            if (effective is TransactionLoading) {
              return const TransactionListSkeleton();
            }

            final transactions = effective is TransactionLoaded
                ? effective.transactions
                : <TransactionModel>[];
            final error = effective is TransactionFailure
                ? effective.error
                : null;

            if (error != null) {
              return _BudgetError(error: error);
            }

            return _BudgetContent(transactions: transactions);
          },
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Content — loads limits from SharedPreferences and renders the design
// ----------------------------------------------------------------------
class _BudgetContent extends StatefulWidget {
  final List<TransactionModel> transactions;

  const _BudgetContent({required this.transactions});

  @override
  State<_BudgetContent> createState() => _BudgetContentState();
}

class _BudgetContentState extends State<_BudgetContent> {
  double? _totalLimit;
  Map<String, double>? _categoryLimits;
  double _totalThreshold = kDefaultWarnRatio;
  Map<String, double>? _categoryThresholds;

  @override
  void initState() {
    super.initState();
    // Categories for the current type must be available for the per-
    // category cards; loadByType is a no-op when already loaded.
    context.read<CategoryCubit>().loadByType('expense');
    _loadLimits();
  }

  Future<void> _loadLimits() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final keys = prefs.getStringList(kCategoryBudgetKeysKey) ?? const [];
    final limits = <String, double>{};
    for (final id in keys) {
      final value = prefs.getDouble(categoryBudgetKey(id));
      if (value != null) limits[id] = value;
    }
    final thresholdKeys =
        prefs.getStringList(kCategoryThresholdKeysKey) ?? const [];
    final thresholds = <String, double>{};
    for (final id in thresholdKeys) {
      final value = prefs.getDouble(categoryThresholdKey(id));
      if (value != null) thresholds[id] = value;
    }
    setState(() {
      _totalLimit = prefs.getDouble(kMonthlyBudgetKey) ?? kDefaultMonthlyBudget;
      _categoryLimits = limits;
      _totalThreshold =
          prefs.getDouble(kTotalThresholdKey) ?? kDefaultWarnRatio;
      _categoryThresholds = thresholds;
    });
  }

  /// Opens the shared budget editor for the TOTAL limit (same screen as
  /// per-category editing, in total mode).
  Future<void> _editTotal() async {
    await context.push('/set-budget');
    await _loadLimits(); // pick up changes from the editor
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final monthLabel = 'Tháng ${now.month}, ${now.year}';
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 1);

    // Spent per category this month.
    final spentByCategory = <String, double>{};
    var totalSpent = 0.0;
    for (final t in widget.transactions) {
      if (t.type != 'expense') continue;
      if (t.transactionDate.isBefore(monthStart) ||
          !t.transactionDate.isBefore(monthEnd)) {
        continue;
      }
      final key = t.categoryId ?? 'other';
      spentByCategory[key] = (spentByCategory[key] ?? 0) + t.amount;
      totalSpent += t.amount;
    }

    if (_totalLimit == null || _categoryLimits == null) {
      // Limits still loading — small inline progress inside a card shell.
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
        children: [
          _ShellHeader(monthLabel: monthLabel),
          const SizedBox(height: 16),
          const DesignCard(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final totalLimit = _totalLimit!;
    final remaining = totalLimit - totalSpent;
    final overTotal = totalSpent > totalLimit;
    final totalRatio = totalLimit > 0 ? (totalSpent / totalLimit) : 0.0;
    final daysLeft = monthEnd
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;

    return BlocBuilder<CategoryCubit, CategoryState>(
      builder: (context, categoryState) {
        final categories = categoryState is CategoryLoaded
            ? categoryState.categories
            : <CategoryModel>[];
        final fallbackLimit =
            totalLimit / (categories.isEmpty ? 1 : categories.length);

        return RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async {
            context.read<TransactionBloc>().add(const LoadTransactions());
            await _loadLimits();
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _ShellHeader(monthLabel: monthLabel),
              const SizedBox(height: 16),
              // Total budget summary card
              _TotalBudgetCard(
                monthLabel: monthLabel,
                totalLimit: totalLimit,
                totalSpent: totalSpent,
                remaining: remaining,
                overBudget: overTotal,
                ratio: totalRatio,
                daysLeft: daysLeft,
                warnRatio: _totalThreshold,
                onEdit: _editTotal,
              ),
              const SizedBox(height: 24),
              // Section header + per-category editor entry point
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Hạn mức theo danh mục',
                    style: theme.textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    onPressed: () => context.push('/set-budget'),
                    icon: const Icon(Icons.tune, size: 16),
                    label: const Text('Đặt hạn mức'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (categories.isEmpty)
                DesignCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Chưa có danh mục để đặt hạn mức',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else
                for (final category in categories) ...[
                  _CategoryBudgetCard(
                    category: category,
                    spent: spentByCategory[category.id] ?? 0,
                    limit: _categoryLimits?[category.id] ?? fallbackLimit,
                    warnRatio:
                        _categoryThresholds?[category.id] ?? kDefaultWarnRatio,
                    onTap: () async {
                      await context.push(
                        '/set-budget',
                        extra: {'categoryId': category.id},
                      );
                      await _loadLimits(); // pick up changes from the sheet
                    },
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        );
      },
    );
  }
}

// ----------------------------------------------------------------------
// Status colors — teal when healthy, amber near the limit, red over
// ----------------------------------------------------------------------
({Color color, String percentLabel, String remainingLabel}) _budgetStatus(
  double spent,
  double limit, {
  double warnRatio = kDefaultWarnRatio,
}) {
  final ratio = limit > 0 ? spent / limit : 0.0;
  final percent = '${(ratio * 100).round()}%';
  final diff = limit - spent;
  if (diff < 0) {
    return (
      color: const Color(0xFFBA1A1A), // light-error
      percentLabel: percent,
      remainingLabel: 'Vượt ${formatCurrency(diff.abs())}',
    );
  }
  if (ratio >= warnRatio) {
    return (
      color: const Color(0xFFB45309), // warning
      percentLabel: percent,
      remainingLabel: 'Còn ${formatCurrency(diff)}',
    );
  }
  return (
    color: const Color(0xFF0F6A65), // secondary teal
    percentLabel: percent,
    remainingLabel: 'Còn ${formatCurrency(diff)}',
  );
}

// ----------------------------------------------------------------------
// Shell header (same language as the other tab screens)
// ----------------------------------------------------------------------
class _ShellHeader extends StatelessWidget {
  final String monthLabel;

  const _ShellHeader({required this.monthLabel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var userName = 'bạn';
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final metaName = user?.userMetadata?['full_name'] as String?;
      userName = (metaName != null && metaName.isNotEmpty)
          ? metaName
          : user?.email?.split('@').first ?? 'bạn';
    } catch (_) {
      // Supabase not initialized (widget tests) — keep default greeting.
    }

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Chào $userName', style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(monthLabel, style: theme.textTheme.headlineMedium),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.expand_more,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: () =>
              context.push('/add-transaction', extra: {'type': 'expense'}),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Ghi chi tiêu'),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Total budget card — large amount + remaining badge + progress + footer
// ----------------------------------------------------------------------
class _TotalBudgetCard extends StatelessWidget {
  final String monthLabel;
  final double totalLimit;
  final double totalSpent;
  final double remaining;
  final bool overBudget;
  final double ratio;
  final int daysLeft;

  /// Ratio at or above which the card turns amber (set per total budget
  /// in the budget editor's 75/80/90% choice).
  final double warnRatio;
  final VoidCallback onEdit;

  const _TotalBudgetCard({
    required this.monthLabel,
    required this.totalLimit,
    required this.totalSpent,
    required this.remaining,
    required this.overBudget,
    required this.ratio,
    required this.daysLeft,
    required this.warnRatio,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final status = _budgetStatus(totalSpent, totalLimit, warnRatio: warnRatio);
    final daysLabel = daysLeft > 0 ? 'Còn $daysLeft ngày' : 'Ngày cuối tháng';

    return DesignCard(
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tổng ngân sách $monthLabel',
                        style: theme.textTheme.labelMedium!.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatCurrency(totalLimit),
                        style: theme.textTheme.displayMedium,
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Chỉnh sửa tổng ngân sách',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surfaceLow,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      overBudget
                          ? 'Vượt ${formatCurrency(remaining.abs())}'
                          : 'Còn ${formatCurrency(remaining)}',
                      style: theme.textTheme.labelMedium!.copyWith(
                        color: status.color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(
              label:
                  'Tổng ngân sách đã dùng '
                  '${(ratio * 100).round()}%, chi ${formatCurrency(totalSpent)} '
                  'trên hạn mức ${formatCurrency(totalLimit)}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 10,
                  backgroundColor: tokens.surfaceHigh,
                  valueColor: AlwaysStoppedAnimation(
                    overBudget ? status.color : theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Đã dùng ${formatCurrency(totalSpent)} '
                  '(${(ratio * 100).round()}%)',
                  style: theme.textTheme.bodySmall,
                ),
                Text(daysLabel, style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Category budget card — avatar + name + remaining, %, status progress
// ----------------------------------------------------------------------
class _CategoryBudgetCard extends StatelessWidget {
  final CategoryModel category;
  final double spent;
  final double limit;

  /// Ratio at or above which the card turns amber (per-category threshold).
  final double warnRatio;
  final VoidCallback onTap;

  const _CategoryBudgetCard({
    required this.category,
    required this.spent,
    required this.limit,
    required this.warnRatio,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final status = _budgetStatus(spent, limit, warnRatio: warnRatio);
    final ratio = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
    final isNearOrOver = spent / (limit > 0 ? limit : 1) >= warnRatio;

    return DesignCard(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DesignIconAvatar(
                  icon: category.iconData,
                  color: isNearOrOver ? tokens.expense : tokens.income,
                  size: 36,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.name,
                        style: theme.textTheme.labelLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        status.remainingLabel,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  status.percentLabel,
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: status.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              label:
                  'Ngân sách ${category.name}: '
                  '${status.percentLabel}, chi ${formatCurrency(spent)} '
                  'trên hạn mức ${formatCurrency(limit)}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  backgroundColor: tokens.surfaceHigh,
                  valueColor: AlwaysStoppedAnimation(status.color),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatCurrency(spent), style: theme.textTheme.bodySmall),
                Text(formatCurrency(limit), style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Error view
// ----------------------------------------------------------------------
class _BudgetError extends StatelessWidget {
  final String error;

  const _BudgetError({required this.error});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(
              'Không thể tải ngân sách',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
