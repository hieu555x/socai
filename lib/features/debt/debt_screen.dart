import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/services/debt_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Sổ nợ screen (design sono.html) — pushed from the Ngân sách screen.
///
/// Debts are recorded through ordinary transactions carrying one of the
/// three debt categories (Cho mượn / Được trả / Được mượn). Those
/// categories are hidden from the regular transaction form's picker; this
/// screen is the only place that reads and writes them (via
/// [DebtCategoryService], which seeds them on first open).
class DebtScreen extends StatelessWidget {
  const DebtScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _DebtView();
  }
}

enum _DebtFilter { all, lend, borrow, settled }

class _DebtView extends StatefulWidget {
  const _DebtView();

  @override
  State<_DebtView> createState() => _DebtViewState();
}

class _DebtViewState extends State<_DebtView> {
  TransactionState? _lastRelevantState;

  /// Last loaded list — failures that happen while data is on screen (a
  /// failed settle, for example) keep the list visible and only raise a
  /// snackbar instead of replacing it with the error view.
  List<TransactionModel>? _lastTransactions;

  /// The seeded debt trio; null until [DebtCategoryService] answers.
  List<CategoryModel>? _debtCategories;

  _DebtFilter _filter = _DebtFilter.all;

  @override
  void initState() {
    super.initState();
    _ensureCategories();
  }

  Future<void> _ensureCategories() async {
    final categories = await DebtCategoryService().ensureDebtCategories();
    if (!mounted) return;
    setState(() => _debtCategories = categories);
  }

  String? _currentUserId() {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      // Supabase not initialized (widget tests) — treated as signed out.
      return null;
    }
  }

  Future<void> _retry() async {
    context.read<TransactionBloc>().add(const LoadTransactions());
    await _ensureCategories();
  }

  void _settle(DebtEntry entry) {
    final userId = _currentUserId();
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn cần đăng nhập để tất toán')),
      );
      return;
    }
    final debtCategories = _debtCategories;
    if (debtCategories == null || debtCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa tải được danh mục nợ — vui lòng thử lại'),
        ),
      );
      return;
    }
    final kind = entry.isLend ? DebtKind.lend : DebtKind.borrow;
    final category = settlementCategoryFor(
      kind: kind,
      categories: debtCategories,
    );
    if (category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không tìm thấy danh mục tất toán — vui lòng thử lại'),
        ),
      );
      return;
    }

    // Settling a lend = they paid me back ('Được trả' income); settling a
    // borrow = I paid them back ('Cho mượn' expense).
    final now = DateTime.now();
    context.read<TransactionBloc>().add(
      AddTransaction(
        transaction: TransactionModel(
          userId: userId,
          amount: entry.amount,
          type: kind == DebtKind.lend ? 'income' : 'expense',
          categoryId: category.id,
          description: entry.person,
          transactionDate: now,
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              current is TransactionOperationSuccess ||
              current is TransactionFailure,
          listener: (context, state) {
            if (state is TransactionOperationSuccess) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.message)));
            } else if (state is TransactionFailure) {
              // Keep the list on screen (see _lastTransactions) — the
              // snackbar carries the failure.
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.error),
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
              );
            }
          },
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

            if (effective is TransactionFailure && _lastTransactions == null) {
              return _DebtError(error: effective.error, onRetry: _retry);
            }

            if (effective is TransactionLoaded) {
              _lastTransactions = effective.transactions;
            }
            final transactions =
                _lastTransactions ?? const <TransactionModel>[];

            return _DebtContent(
              transactions: transactions,
              categoriesReady: _debtCategories != null,
              filter: _filter,
              onFilterChanged: (value) => setState(() => _filter = value),
              onSettle: _settle,
            );
          },
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Content — summary pair + net banner + filter chips + per-person cards
// ----------------------------------------------------------------------
class _DebtContent extends StatelessWidget {
  final List<TransactionModel> transactions;
  final bool categoriesReady;
  final _DebtFilter filter;
  final ValueChanged<_DebtFilter> onFilterChanged;
  final ValueChanged<DebtEntry> onSettle;

  const _DebtContent({
    required this.transactions,
    required this.categoriesReady,
    required this.filter,
    required this.onFilterChanged,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = computeDebts(transactions);

    final lendEntries = entries.where((e) => e.isLend).toList();
    final borrowEntries = entries.where((e) => e.isBorrow).toList();
    final lendTotal = lendEntries.fold(0.0, (sum, e) => sum + e.amount);
    final borrowTotal = borrowEntries.fold(0.0, (sum, e) => sum + e.amount);
    final net = lendTotal - borrowTotal;

    final visibleEntries = switch (filter) {
      _DebtFilter.all => entries,
      _DebtFilter.lend => lendEntries,
      _DebtFilter.borrow => borrowEntries,
      _DebtFilter.settled => entries.where((e) => e.settled).toList(),
    };

    final dateFormat = DateFormat('dd/MM');

    return RefreshIndicator(
      color: theme.colorScheme.primary,
      onRefresh: () async {
        context.read<TransactionBloc>().add(const LoadTransactions());
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const _DebtHeader(),
          const SizedBox(height: 16),
          // Summary pair — Cho vay vs Đi vay (IntrinsicHeight keeps both
          // cards equally tall without forcing an infinite height)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.call_received,
                    label: 'Cho vay',
                    amountLabel: '+${formatCurrency(lendTotal)}',
                    amountColor: theme.colorScheme.secondary,
                    detail: '${lendEntries.length} người chưa trả',
                    avatarBackground: theme.colorScheme.surfaceContainerLow,
                    iconColor: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.call_made,
                    label: 'Đi vay',
                    amountLabel: '-${formatCurrency(borrowTotal)}',
                    amountColor: theme.colorScheme.primary,
                    detail: '${borrowEntries.length} khoản cần trả',
                    avatarBackground: DesignTokens.of(context).surfaceVariant,
                    iconColor: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Net balance banner
          _NetBalanceBanner(net: net),
          const SizedBox(height: 24),
          // Section header + add action
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Chi tiết công nợ', style: theme.textTheme.titleMedium),
              _AddDebtButton(enabled: categoriesReady),
            ],
          ),
          const SizedBox(height: 12),
          // Filter chips
          _DebtFilterRow(
            current: filter,
            onChanged: onFilterChanged,
            lendCount: lendEntries.length,
            borrowCount: borrowEntries.length,
            settledCount: entries.where((e) => e.settled).length,
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            const _EmptyDebtState()
          else if (visibleEntries.isEmpty)
            DesignCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Không có khoản nợ phù hợp bộ lọc',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
          else
            for (final entry in visibleEntries) ...[
              _DebtCard(
                entry: entry,
                dateFormat: dateFormat,
                onSettle: () => onSettle(entry),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Header — circular back + centered title (same pattern as the other
// pushed screens; the design's tab shell header doesn't apply here)
// ----------------------------------------------------------------------
class _DebtHeader extends StatelessWidget {
  const _DebtHeader();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = DesignTokens.of(context);
    return Row(
      children: [
        Tooltip(
          message: 'Quay lại',
          child: InkWell(
            onTap: () => context.pop(),
            customBorder: const CircleBorder(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tokens.surfaceLowest,
                shape: BoxShape.circle,
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Icon(
                Icons.arrow_back,
                size: 20,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            'Sổ nợ',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: 40),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Summary card + net banner
// ----------------------------------------------------------------------
class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String amountLabel;
  final Color amountColor;
  final String detail;
  final Color avatarBackground;
  final Color iconColor;

  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.amountLabel,
    required this.amountColor,
    required this.detail,
    required this.avatarBackground,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: avatarBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: '$label: $amountLabel, $detail',
            child: Text(
              amountLabel,
              style: theme.textTheme.titleLarge!.copyWith(
                color: amountColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(detail, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _NetBalanceBanner extends StatelessWidget {
  final double net;

  const _NetBalanceBanner({required this.net});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Positive: people owe me more than I owe (teal). Negative: I owe more.
    final color = net >= 0
        ? theme.colorScheme.secondary
        : theme.colorScheme.primary;
    final sign = net > 0 ? '+' : (net < 0 ? '-' : '');
    final amountLabel = '$sign${formatCurrency(net.abs())}';

    return DesignCard(
      child: Row(
        children: [
          Icon(Icons.balance, size: 20, color: theme.colorScheme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Chênh lệch ròng', style: theme.textTheme.bodyMedium),
          ),
          Semantics(
            label: 'Chênh lệch ròng: $amountLabel',
            child: Text(
              amountLabel,
              style: monoStyle(context, 16).copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Add button + filter chips
// ----------------------------------------------------------------------
class _AddDebtButton extends StatelessWidget {
  final bool enabled;

  const _AddDebtButton({required this.enabled});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    return Semantics(
      button: true,
      label: 'Thêm khoản nợ',
      child: InkWell(
        onTap: enabled ? () => context.push('/add-debt') : null,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.surfaceVariant,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_add,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 4),
              Text(
                'Thêm khoản nợ',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebtFilterRow extends StatelessWidget {
  final _DebtFilter current;
  final ValueChanged<_DebtFilter> onChanged;
  final int lendCount;
  final int borrowCount;
  final int settledCount;

  const _DebtFilterRow({
    required this.current,
    required this.onChanged,
    required this.lendCount,
    required this.borrowCount,
    required this.settledCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);

    Widget chip(_DebtFilter value, String label) {
      final selected = current == value;
      return Semantics(
        button: true,
        selected: selected,
        label: 'Lọc $label',
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? tokens.surfaceVariant : tokens.surfaceLowest,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium!.copyWith(
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chip(_DebtFilter.all, 'Tất cả'),
          const SizedBox(width: 8),
          chip(_DebtFilter.lend, 'Cho vay ($lendCount)'),
          const SizedBox(width: 8),
          chip(_DebtFilter.borrow, 'Đi vay ($borrowCount)'),
          const SizedBox(width: 8),
          chip(_DebtFilter.settled, 'Đã tất toán ($settledCount)'),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Debt card — avatar + person + amount + type badge + settle action
// ----------------------------------------------------------------------
class _DebtCard extends StatelessWidget {
  final DebtEntry entry;
  final DateFormat dateFormat;
  final VoidCallback onSettle;

  const _DebtCard({
    required this.entry,
    required this.dateFormat,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final isLend = entry.isLend;
    final settled = entry.settled;

    final accent = isLend
        ? theme.colorScheme.secondary
        : theme.colorScheme.primary;
    final avatarBackground = settled
        ? tokens.surfaceContainer
        : (isLend ? tokens.surfaceLow : tokens.surfaceVariant);
    final amountLabel = settled
        ? formatCurrency(entry.amount)
        : '${isLend ? '+' : '-'}${formatCurrency(entry.amount)}';
    final badgeLabel = settled
        ? 'Đã tất toán • ${dateFormat.format(entry.lastDate)}'
        : (isLend ? 'Cho vay' : 'Đi vay');

    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: avatarBackground,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  entry.person.isEmpty ? '?' : entry.person[0].toUpperCase(),
                  style: theme.textTheme.titleMedium!.copyWith(
                    color: settled
                        ? theme.colorScheme.onSurfaceVariant
                        : accent,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.person,
                      style: theme.textTheme.labelLarge!.copyWith(
                        color: settled
                            ? theme.colorScheme.onSurfaceVariant
                            : theme.colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${entry.transactionCount} giao dịch • '
                      '${dateFormat.format(entry.lastDate)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Semantics(
                label:
                    '${settled ? "Đã tất toán" : (isLend ? "Cho vay" : "Đi vay")} '
                    '${entry.person}: $amountLabel',
                child: Text(
                  amountLabel,
                  style: monoStyle(context, 16).copyWith(
                    color: settled
                        ? theme.colorScheme.onSurfaceVariant
                        : accent,
                    decoration: settled ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: settled ? tokens.surfaceLowest : tokens.surfaceVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeLabel,
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: settled
                        ? theme.colorScheme.secondary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (settled)
                Text(
                  'Hoàn tất',
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                )
              else
                _SettleButton(
                  label: isLend ? 'Đã thu' : 'Đã trả',
                  onTap: onSettle,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettleButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _SettleButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.surfaceLow,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                size: 16,
                color: theme.colorScheme.onSurface,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Empty state + error view
// ----------------------------------------------------------------------
class _EmptyDebtState extends StatelessWidget {
  const _EmptyDebtState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesignCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 64,
              color: theme.colorScheme.primary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text('Chưa có khoản nợ nào', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Ghi lại khoản đã cho vay hoặc đã đi vay để theo dõi tại đây',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _DebtError extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _DebtError({required this.error, required this.onRetry});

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
            const SizedBox(height: 16),
            Text('Không thể tải sổ nợ', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              error,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}
