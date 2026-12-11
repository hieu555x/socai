import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/category/category_cubit.dart';
import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/services/budget_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/month_picker_dialog.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Default total monthly budget limit (VND) when none has been set
/// on Supabase.
const double kDefaultMonthlyBudget = 12000000;

/// Key for the TOTAL budget's alert threshold; default 80% (design).
const kTotalThresholdKey = 'budget_threshold_total';

/// Default alert threshold when none is set.
const double kDefaultWarnRatio = 0.80;

/// Auto-assigns the limits of the given [categories] the user has NOT
/// edited yet: the part of the [totalLimit] left after their explicitly
/// saved limits ([savedLimits]) is split evenly across them. Categories
/// with a saved limit keep their value; a saved limit for a category that
/// is not in [categories] is ignored instead of consuming the total — pass
/// only the visible (spending) categories so hidden ones never take a
/// share of the total.
///
/// Returns 0 when every given category has been edited or the saved limits
/// already exceed the total.
double fallbackCategoryLimit({
  required double totalLimit,
  required Map<String, double> savedLimits,
  required List<CategoryModel> categories,
}) {
  var editedSum = 0.0;
  var uneditedCount = 0;
  for (final category in categories) {
    final saved = savedLimits[category.id];
    if (saved == null) {
      uneditedCount++;
    } else {
      editedSum += saved;
    }
  }
  if (uneditedCount == 0) return 0;
  final remaining = totalLimit - editedSum;
  if (remaining <= 0) return 0;
  return remaining / uneditedCount;
}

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
            final selectedMonth = effective is TransactionLoaded
                ? effective.selectedMonth
                : null;
            final showAllTime = effective is TransactionLoaded
                ? effective.showAllTime
                : false;
            final error = effective is TransactionFailure
                ? effective.error
                : null;

            if (error != null) {
              return _BudgetError(error: error);
            }

            return _BudgetContent(
              transactions: transactions,
              selectedMonth: selectedMonth,
              showAllTime: showAllTime,
              onMonthPicked: (result) => dispatchMonthFilter(context, result),
            );
          },
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Content — loads limits from Supabase (budgets table) and renders the
// design. Falls back to defaults when nothing is saved or offline.
// ----------------------------------------------------------------------
class _BudgetContent extends StatefulWidget {
  final List<TransactionModel> transactions;
  final DateTime? selectedMonth;

  /// Reflected in the header label only — budget limits are monthly, so the
  /// cards below always compute on the selected (or current) month.
  final bool showAllTime;
  final ValueChanged<MonthPickerResult> onMonthPicked;

  const _BudgetContent({
    required this.transactions,
    required this.selectedMonth,
    required this.showAllTime,
    required this.onMonthPicked,
  });

  @override
  State<_BudgetContent> createState() => _BudgetContentState();
}

class _BudgetContentState extends State<_BudgetContent> {
  final BudgetService _budgetService = BudgetService();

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
    final budgets = await _budgetService.loadBudgets();
    if (!mounted) return;

    final limits = <String, double>{};
    final thresholds = <String, double>{};
    double? totalLimit;
    double? totalThreshold;
    for (final b in budgets) {
      if (b.isTotal) {
        totalLimit = b.amount;
        totalThreshold = b.warnThreshold;
      } else {
        limits[b.categoryId!] = b.amount;
        thresholds[b.categoryId!] = b.warnThreshold;
      }
    }

    setState(() {
      _totalLimit = totalLimit ?? kDefaultMonthlyBudget;
      _totalThreshold = totalThreshold ?? kDefaultWarnRatio;
      _categoryLimits = limits;
      _categoryThresholds = thresholds;
    });
  }

  /// The month the budget cards compute on (selected or current) — passed
  /// to the budget editor so "Đã chi" and suggestions use the same month.
  DateTime get _effectiveMonth {
    final now = DateTime.now();
    return widget.selectedMonth ?? DateTime(now.year, now.month);
  }

  /// Opens the shared budget editor for the TOTAL limit (same screen as
  /// per-category editing, in total mode).
  Future<void> _editTotal() async {
    await context.push(
      '/set-budget',
      extra: {'selectedMonth': _effectiveMonth},
    );
    await _loadLimits(); // pick up changes from the editor
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final month = _effectiveMonth;
    final monthLabel = widget.showAllTime
        ? 'Tất cả giao dịch'
        : 'Tháng ${month.month}, ${month.year}';
    final cardMonthLabel = 'Tháng ${month.month}, ${month.year}';
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 1);

    // Spent per category in the selected month.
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
          _ShellHeader(
            monthLabel: monthLabel,
            initialAllTime: widget.showAllTime,
            onMonthPicked: widget.onMonthPicked,
          ),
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
    final isCurrentMonth = month.year == now.year && month.month == now.month;
    final daysLeft = isCurrentMonth
        ? monthEnd.difference(DateTime(now.year, now.month, now.day)).inDays
        : 0;

    return BlocBuilder<CategoryCubit, CategoryState>(
      builder: (context, categoryState) {
        final categories = categoryState is CategoryLoaded
            ? categoryState.categories
            : <CategoryModel>[];
        // Only categories that actually have spending this month get a
        // budget card — unused categories carry no useful progress.
        final spendingCategories = categories
            .where((c) => (spentByCategory[c.id] ?? 0) > 0)
            .toList();
        // Unedited VISIBLE categories share what's left of the total after
        // the edited visible limits; saved limits on hidden (no-spending)
        // categories never consume the total.
        final fallbackLimit = fallbackCategoryLimit(
          totalLimit: totalLimit,
          savedLimits: _categoryLimits!,
          categories: spendingCategories,
        );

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
              _ShellHeader(
                monthLabel: monthLabel,
                initialAllTime: widget.showAllTime,
                onMonthPicked: widget.onMonthPicked,
              ),
              const SizedBox(height: 16),
              // Total budget summary card
              _TotalBudgetCard(
                monthLabel: cardMonthLabel,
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
              Text('Hạn mức theo danh mục', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              if (categories.isEmpty)
                DesignCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Chưa có danh mục nào',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else if (spendingCategories.isEmpty)
                DesignCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Chưa có chi tiêu trong tháng này',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else
                for (final category in spendingCategories) ...[
                  _CategoryBudgetCard(
                    category: category,
                    spent: spentByCategory[category.id] ?? 0,
                    limit: _categoryLimits?[category.id] ?? fallbackLimit,
                    warnRatio:
                        _categoryThresholds?[category.id] ?? kDefaultWarnRatio,
                    onTap: () async {
                      await context.push(
                        '/set-budget',
                        extra: {
                          'categoryId': category.id,
                          'selectedMonth': month,
                        },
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
  final bool initialAllTime;
  final ValueChanged<MonthPickerResult> onMonthPicked;

  const _ShellHeader({
    required this.monthLabel,
    required this.initialAllTime,
    required this.onMonthPicked,
  });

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
              MonthPickerLabel(
                label: monthLabel,
                initialAllTime: initialAllTime,
                onPicked: onMonthPicked,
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
