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
import '../../core/widgets/date_picker_field.dart';
import '../../core/widgets/shell_header.dart';
import '../../core/widgets/skeleton_loader.dart';
import 'debt_labels.dart';

/// Sổ nợ screen (design sono.html) — a tab of the app shell.
///
/// Debts are recorded through ordinary transactions carrying one of the
/// four debt categories (Cho mượn / Được trả / Được mượn / Trả nợ). Those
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
    // borrow = I paid them back ('Trả nợ' expense).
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

  /// Opens the "Đã trả" popup for one card: the user types how much was
  /// paid back (pre-filled with the open debt), on which date and with an
  /// optional note. The result is stored as a debt transaction on the
  /// repayment category of that person's side ('Được trả' for a lend,
  /// 'Trả nợ' for a borrow), so the ledger nets it automatically.
  Future<void> _recordRepayment(DebtEntry entry) async {
    final kind = entry.kind;
    if (kind == null) return;

    final result = await showDialog<DebtRepayment>(
      context: context,
      builder: (_) => _RepayDebtDialog(entry: entry),
    );
    if (result == null || !mounted) return;

    final userId = _currentUserId();
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn cần đăng nhập để ghi khoản trả nợ')),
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
    final category = repaymentCategoryFor(
      kind: kind,
      categories: debtCategories,
    );
    if (category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không tìm thấy danh mục trả nợ — vui lòng thử lại'),
        ),
      );
      return;
    }

    // Lending back to them means money leaves ('Trả nợ' expense); a
    // repayment of what they owe me means money arrives ('Được trả'
    // income). The person is the description so the ledger groups by them.
    final now = DateTime.now();
    context.read<TransactionBloc>().add(
      AddTransaction(
        transaction: TransactionModel(
          userId: userId,
          amount: result.amount,
          type: kind == DebtKind.lend ? 'income' : 'expense',
          categoryId: category.id,
          description: entry.person,
          notes: result.note,
          transactionDate: result.date,
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
  }

  /// Opens the per-person transaction list and dispatches the selected
  /// row update or delete. Renaming the person remains a separate group
  /// action so moving one row cannot silently split the person's ledger.
  Future<void> _editEntry(
    DebtEntry entry,
    List<TransactionModel> personTransactions,
  ) async {
    final result = await showDialog<DebtEditResult>(
      context: context,
      builder: (_) => _DebtTransactionsDialog(
        entry: entry,
        transactions: personTransactions,
      ),
    );
    if (result == null || !mounted) return;

    final event = debtEditEventFor(result, personTransactions);
    if (event == null) return;

    final userId = _currentUserId();
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result is DebtTransactionDelete
                ? 'Bạn cần đăng nhập để xóa khoản nợ'
                : 'Bạn cần đăng nhập để chỉnh sửa',
          ),
        ),
      );
      return;
    }
    context.read<TransactionBloc>().add(event);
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
              onEditEntry: _editEntry,
              onSettle: _settle,
              onRepay: _recordRepayment,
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
/// Opens the transaction list for one person card, carrying the raw debt
/// transactions behind it (person = transaction description).
typedef DebtEntryEditor = void Function(
  DebtEntry entry,
  List<TransactionModel> transactions,
);

/// Result returned by the per-person debt transaction list.
sealed class DebtEditResult {
  const DebtEditResult();
}

/// One underlying debt transaction was edited.
class DebtEditUpdate extends DebtEditResult {
  final TransactionModel transaction;
  final double amount;
  final DateTime date;
  final String note;

  const DebtEditUpdate({
    required this.transaction,
    required this.amount,
    required this.date,
    required this.note,
  });
}

/// One underlying debt transaction was deleted.
class DebtTransactionDelete extends DebtEditResult {
  final TransactionModel transaction;

  const DebtTransactionDelete({required this.transaction});
}

/// The person label was changed for every transaction in the group.
class DebtPersonRename extends DebtEditResult {
  final String person;

  const DebtPersonRename({required this.person});
}

/// What the "Đã trả" popup hands back: the amount that was paid back, on
/// which date and an optional note.
class DebtRepayment {
  final double amount;
  final DateTime date;
  final String? note;

  const DebtRepayment({required this.amount, required this.date, this.note});
}

/// Maps a result from the transaction list to the bloc event to dispatch.
/// Returns null when nothing changed or the transaction has no database ID.
TransactionEvent? debtEditEventFor(
  DebtEditResult result,
  List<TransactionModel> personTransactions,
) {
  return switch (result) {
    DebtEditUpdate() => _debtTransactionUpdateEvent(result),
    DebtTransactionDelete() => _debtTransactionDeleteEvent(result),
    DebtPersonRename() => _debtPersonRenameEvent(result, personTransactions),
  };
}

TransactionEvent? _debtTransactionUpdateEvent(DebtEditUpdate result) {
  final transaction = result.transaction;
  final oldNote = (transaction.notes ?? '').trim();
  final newNote = result.note.trim();
  final unchanged =
      result.amount == transaction.amount &&
      result.date == transaction.transactionDate &&
      newNote == oldNote;
  if (unchanged) return null;

  return UpdateTransaction(
    transaction: TransactionModel(
      id: transaction.id,
      userId: transaction.userId,
      amount: result.amount,
      type: transaction.type,
      categoryId: transaction.categoryId,
      description: transaction.description,
      notes: newNote.isEmpty ? null : newNote,
      transactionDate: result.date,
      receiptImageUrl: transaction.receiptImageUrl,
      createdAt: transaction.createdAt,
      updatedAt: transaction.updatedAt,
      category: transaction.category,
    ),
  );
}

TransactionEvent? _debtTransactionDeleteEvent(DebtTransactionDelete result) {
  final id = result.transaction.id;
  if (id == null) return null;
  return DeleteTransaction(id: id);
}

TransactionEvent? _debtPersonRenameEvent(
  DebtPersonRename result,
  List<TransactionModel> personTransactions,
) {
  final person = result.person.trim();
  if (person.isEmpty || personTransactions.isEmpty) return null;
  final unchanged = personTransactions.every(
    (transaction) => debtPersonName(transaction.description) == person,
  );
  if (unchanged) return null;

  return UpdateTransactions(
    transactions: [
      for (final transaction in personTransactions)
        TransactionModel(
          id: transaction.id,
          userId: transaction.userId,
          amount: transaction.amount,
          type: transaction.type,
          categoryId: transaction.categoryId,
          description: person,
          notes: transaction.notes,
          transactionDate: transaction.transactionDate,
          receiptImageUrl: transaction.receiptImageUrl,
          createdAt: transaction.createdAt,
          updatedAt: transaction.updatedAt,
          category: transaction.category,
        ),
    ],
  );
}

class _DebtContent extends StatelessWidget {
  final List<TransactionModel> transactions;
  final bool categoriesReady;
  final _DebtFilter filter;
  final ValueChanged<_DebtFilter> onFilterChanged;
  final DebtEntryEditor onEditEntry;
  final ValueChanged<DebtEntry> onSettle;
  final ValueChanged<DebtEntry> onRepay;

  const _DebtContent({
    required this.transactions,
    required this.categoriesReady,
    required this.filter,
    required this.onFilterChanged,
    required this.onEditEntry,
    required this.onSettle,
    required this.onRepay,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = computeDebts(transactions);

    final lendEntries = entries.where((e) => e.isLend).toList();
    final borrowEntries = entries.where((e) => e.isBorrow).toList();
    final lendTotal = lendEntries.fold(0.0, (sum, e) => sum + e.amount);
    final borrowTotal = borrowEntries.fold(0.0, (sum, e) => sum + e.amount);

    final visibleEntries = switch (filter) {
      _DebtFilter.all => entries,
      _DebtFilter.lend => lendEntries,
      _DebtFilter.borrow => borrowEntries,
      _DebtFilter.settled => entries.where((e) => e.settled).toList(),
    };

    final dateFormat = DateFormat('dd/MM');
    final transactionsByPerson = groupDebtTransactionsByPerson(transactions);

    return RefreshIndicator(
      color: theme.colorScheme.primary,
      onRefresh: () async {
        context.read<TransactionBloc>().add(const LoadTransactions());
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ShellHeader(
            title: 'Sổ nợ',
            trailing: _AddDebtButton(enabled: categoriesReady),
          ),
          const SizedBox(height: 16),
          // Summary pair — Cho vay vs Đi vay (IntrinsicHeight keeps both
          // cards equally tall without forcing an infinite height). Both
          // cards double as filter selectors with an animated selection.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SummaryCard(
                    key: const Key('debt-summary-lend'),
                    icon: Icons.call_received,
                    label: 'Cho vay',
                    amountLabel: '+${formatCurrency(lendTotal)}',
                    amountColor: theme.colorScheme.secondary,
                    detail: '${lendEntries.length} người chưa trả',
                    avatarBackground: theme.colorScheme.surfaceContainerLow,
                    iconColor: theme.colorScheme.secondary,
                    selected: filter == _DebtFilter.lend,
                    onTap: () => onFilterChanged(
                      filter == _DebtFilter.lend
                          ? _DebtFilter.all
                          : _DebtFilter.lend,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryCard(
                    key: const Key('debt-summary-borrow'),
                    icon: Icons.call_made,
                    label: 'Đi vay',
                    amountLabel: '-${formatCurrency(borrowTotal)}',
                    amountColor: theme.colorScheme.primary,
                    detail: '${borrowEntries.length} khoản cần trả',
                    avatarBackground: DesignTokens.of(context).surfaceVariant,
                    iconColor: theme.colorScheme.primary,
                    selected: filter == _DebtFilter.borrow,
                    onTap: () => onFilterChanged(
                      filter == _DebtFilter.borrow
                          ? _DebtFilter.all
                          : _DebtFilter.borrow,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // People overview — who still owes what, and how much was paid
          // back already (netted when the same person is on both sides).
          _DebtPeopleOverview(entries: entries),
          const SizedBox(height: 24),
          // Section header
          Text('Chi tiết công nợ', style: theme.textTheme.titleMedium),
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
                onEdit: () => onEditEntry(
                  entry,
                  transactionsByPerson[entry.person] ?? const [],
                ),
                onSettle: () => onSettle(entry),
                onRepay: () => onRepay(entry),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Summary card + people overview
// ----------------------------------------------------------------------
/// Cho vay / Đi vay summary tile. Doubles as a filter selector: tapping it
/// picks the matching filter, tapping it again returns to "Tất cả". The
/// selection animates (border + surface + scale) so the state change is
/// visible without a separate control.
class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String amountLabel;
  final Color amountColor;
  final String detail;
  final Color avatarBackground;
  final Color iconColor;
  final bool selected;
  final VoidCallback onTap;

  const _SummaryCard({
    super.key,
    required this.icon,
    required this.label,
    required this.amountLabel,
    required this.amountColor,
    required this.detail,
    required this.avatarBackground,
    required this.iconColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: 'Lọc $label: $amountLabel, $detail',
      child: AnimatedScale(
        scale: selected ? 1.03 : 1,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: selected ? tokens.surfaceVariant : tokens.surfaceLowest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? amountColor : colorScheme.outlineVariant,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      style: theme.textTheme.titleLarge!.copyWith(
                        color: amountColor,
                        fontWeight: FontWeight.w700,
                      ),
                      child: Text(amountLabel),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(detail, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Per-person overview — replaces the net balance banner. Each row shows
/// what the person still owes (or what I still owe them) and how much has
/// already been paid back. A person appearing on both sides of the ledger
/// is netted by [computeDebts], so the row shows the remaining amount.
class _DebtPeopleOverview extends StatelessWidget {
  final List<DebtEntry> entries;

  const _DebtPeopleOverview({required this.entries});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (entries.isEmpty) {
      return DesignCard(
        child: Row(
          children: [
            Icon(
              Icons.people_outline,
              size: 20,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Chưa có người liên quan nào',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }

    return DesignCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.people_outline,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text('Người liên quan', style: theme.textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0)
              Divider(height: 1, color: theme.colorScheme.outlineVariant),
            _DebtPersonRow(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

/// One person in the overview — name, outstanding balance and the amount
/// already paid in each direction.
class _DebtPersonRow extends StatelessWidget {
  final DebtEntry entry;

  const _DebtPersonRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    final settled = entry.settled;
    final isLend = entry.isLend;
    final isBorrow = entry.isBorrow;
    final accent = settled
        ? colorScheme.onSurfaceVariant
        : (isLend ? colorScheme.secondary : colorScheme.primary);

    final outstandingLabel = settled
        ? formatCurrency(0)
        : '${isLend ? '+' : '-'}${formatCurrency(entry.amount)}';
    final repaymentSummaries = <({String label, double amount})>[];

    // The current net direction is always explicit, including a zero
    // repayment. The opposite direction only appears when it has activity.
    if (isLend) {
      repaymentSummaries.add((
        label: 'Họ đã trả tôi',
        amount: entry.repaidToMe,
      ));
      if (entry.repaidByMe > 0) {
        repaymentSummaries.add((
          label: 'Tôi đã trả họ',
          amount: entry.repaidByMe,
        ));
      }
    } else if (isBorrow) {
      repaymentSummaries.add((
        label: 'Tôi đã trả họ',
        amount: entry.repaidByMe,
      ));
      if (entry.repaidToMe > 0) {
        repaymentSummaries.add((
          label: 'Họ đã trả tôi',
          amount: entry.repaidToMe,
        ));
      }
    } else {
      if (entry.repaidToMe > 0) {
        repaymentSummaries.add((
          label: 'Họ đã trả tôi',
          amount: entry.repaidToMe,
        ));
      }
      if (entry.repaidByMe > 0) {
        repaymentSummaries.add((
          label: 'Tôi đã trả họ',
          amount: entry.repaidByMe,
        ));
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: settled
                      ? tokens.surfaceContainer
                      : tokens.surfaceVariant,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  entry.person.isEmpty ? '?' : entry.person[0].toUpperCase(),
                  style: theme.textTheme.labelLarge!.copyWith(color: accent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.person,
                      style: theme.textTheme.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      settled
                          ? 'Đã tất toán'
                          : (isLend ? 'Còn nợ tôi' : 'Tôi còn nợ'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: '${entry.person} còn nợ $outstandingLabel',
                child: Text(
                  outstandingLabel,
                  style: monoStyle(context, 14).copyWith(color: accent),
                ),
              ),
            ],
          ),
          if (repaymentSummaries.isNotEmpty) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 42),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (final summary in repaymentSummaries)
                    _DebtRepaymentSummary(
                      person: entry.person,
                      label: summary.label,
                      amount: summary.amount,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Direction-specific repayment total shown under a person in the overview.
class _DebtRepaymentSummary extends StatelessWidget {
  final String person;
  final String label;
  final double amount;

  const _DebtRepaymentSummary({
    required this.person,
    required this.label,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    final amountLabel = formatCurrency(amount);
    return Semantics(
      label: '$person, $label $amountLabel',
      excludeSemantics: true,
      child: Text(
        '$label: $amountLabel',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Add button + filter chips
// ----------------------------------------------------------------------
/// Top-bar action — adds a new debt (same role as "Ghi chi tiêu" on the
/// other tab screens).
class _AddDebtButton extends StatelessWidget {
  final bool enabled;

  const _AddDebtButton({required this.enabled});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Thêm khoản nợ',
      child: FilledButton.icon(
        onPressed: enabled ? () => context.push('/add-debt') : null,
        icon: const Icon(Icons.person_add, size: 18),
        label: const Text('Thêm khoản nợ'),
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
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? tokens.surfaceVariant : tokens.surfaceLowest,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              style: theme.textTheme.labelMedium!.copyWith(
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
              child: Text(label),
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
  final VoidCallback onEdit;
  final VoidCallback onSettle;
  final VoidCallback onRepay;

  const _DebtCard({
    required this.entry,
    required this.dateFormat,
    required this.onEdit,
    required this.onSettle,
    required this.onRepay,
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

    // The whole card opens the person's transaction list; the settle button
    // inside wins its own taps (nested gesture arena).
    return Semantics(
      button: true,
      label: 'Xem khoản nợ của ${entry.person}',
      child: DesignCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.all(16),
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
                        entry.person.isEmpty
                            ? '?'
                            : entry.person[0].toUpperCase(),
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
                            key: Key('debt-card-person-${entry.person}'),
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
                          decoration: settled
                              ? TextDecoration.lineThrough
                              : null,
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: settled
                            ? tokens.surfaceLowest
                            : tokens.surfaceVariant,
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
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _SettleButton(label: 'Tất toán', onTap: onSettle),
                          const SizedBox(width: 8),
                          _SettleButton(
                            label: 'Đã trả',
                            icon: Icons.payments,
                            onTap: onRepay,
                          ),
                        ],
                      ),
                  ],
                ),
                if (!settled && entry.repaid > 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.history,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Đã trả ${formatCurrency(entry.repaid)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettleButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _SettleButton({
    required this.label,
    this.icon = Icons.check_circle,
    required this.onTap,
  });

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
              Icon(icon, size: 16, color: theme.colorScheme.onSurface),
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

// ----------------------------------------------------------------------
// Per-person debt transaction list — every underlying row can be edited
// or deleted independently. Group-level deletion is intentionally absent.
// ----------------------------------------------------------------------
class _DebtTransactionsDialog extends StatelessWidget {
  final DebtEntry entry;
  final List<TransactionModel> transactions;

  const _DebtTransactionsDialog({
    required this.entry,
    required this.transactions,
  });

  Future<void> _editTransaction(
    BuildContext context,
    TransactionModel transaction,
  ) async {
    final result = await showDialog<DebtEditUpdate>(
      context: context,
      builder: (_) => _EditDebtTransactionDialog(
        transaction: transaction,
        person: entry.person,
      ),
    );
    if (result == null || !context.mounted) return;
    Navigator.of(context).pop(result);
  }

  Future<void> _deleteTransaction(
    BuildContext context,
    TransactionModel transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteDebtTransactionDialog(
        transaction: transaction,
        person: entry.person,
      ),
    );
    if (confirmed != true || !context.mounted) return;
    Navigator.of(context).pop(DebtTransactionDelete(transaction: transaction));
  }

  Future<void> _renamePerson(BuildContext context) async {
    final person = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDebtPersonDialog(initialPerson: entry.person),
    );
    if (person == null || !context.mounted) return;
    Navigator.of(context).pop(DebtPersonRename(person: person));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final sortedTransactions = [...transactions]
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    return Dialog(
      backgroundColor: tokens.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                          'Khoản nợ của ${entry.person}',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${transactions.length} khoản',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _renamePerson(context),
                    style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                    child: const Text('Đổi tên'),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Divider(color: colorScheme.outlineVariant),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: sortedTransactions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final transaction = sortedTransactions[index];
                    return _DebtTransactionRow(
                      key: Key(
                        'debt-transaction-row-${transaction.id ?? index}',
                      ),
                      transaction: transaction,
                      onEdit: () => _editTransaction(context, transaction),
                      onDelete: () => _deleteTransaction(context, transaction),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebtTransactionRow extends StatelessWidget {
  final TransactionModel transaction;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DebtTransactionRow({
    super.key,
    required this.transaction,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final kind = debtRecordKindForCategory(transaction.category?.name);
    final label = kind == null ? 'Khoản nợ' : debtKindLabels[kind]!;
    final moneyIn =
        kind != null && debtMoneyFlow(kind) == DebtMoneyFlow.moneyIn;
    final amountColor = moneyIn ? colorScheme.secondary : colorScheme.primary;
    final amountPrefix = moneyIn ? '+' : '-';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.surfaceLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: moneyIn ? tokens.surfaceLowest : tokens.surfaceVariant,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: amountColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
              const SizedBox(width: 8),
              Text(
                '$amountPrefix${formatCurrency(transaction.amount)}',
                style: monoStyle(
                  context,
                  14,
                ).copyWith(color: amountColor, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            DateFormat('dd/MM/yyyy').format(transaction.transactionDate),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if ((transaction.notes ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(transaction.notes!.trim(), style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Sửa'),
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Xóa'),
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.error,
                  minimumSize: const Size(0, 44),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditDebtTransactionDialog extends StatefulWidget {
  final TransactionModel transaction;
  final String person;

  const _EditDebtTransactionDialog({
    required this.transaction,
    required this.person,
  });

  @override
  State<_EditDebtTransactionDialog> createState() =>
      _EditDebtTransactionDialogState();
}

class _EditDebtTransactionDialogState
    extends State<_EditDebtTransactionDialog> {
  static final NumberFormat _vnd = NumberFormat.decimalPattern('vi');

  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: _vnd.format(widget.transaction.amount.round()),
    );
    _noteController = TextEditingController(
      text: widget.transaction.notes ?? '',
    );
    _date = widget.transaction.transactionDate;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double get _amount {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : double.parse(digits);
  }

  bool get _canSave => _amount > 0;

  void _onAmountChanged(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final formatted = digits.isEmpty ? '' : _vnd.format(int.parse(digits));
    if (formatted != raw) {
      _amountController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    setState(() {});
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(context, initialDate: _date);
    if (picked == null) return;
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
        _date.second,
      );
    });
  }

  void _save() {
    if (!_canSave) return;
    Navigator.of(context).pop(
      DebtEditUpdate(
        transaction: widget.transaction,
        amount: _amount,
        date: _date,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final kind = debtRecordKindForCategory(widget.transaction.category?.name);
    final label = kind == null ? 'Khoản nợ' : debtKindLabels[kind]!;

    return Dialog(
      backgroundColor: tokens.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 358),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sửa khoản nợ',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens.surfaceLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: theme.textTheme.labelLarge),
                      const SizedBox(height: 2),
                      Text(
                        widget.person,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text('Số tiền', style: theme.textTheme.labelMedium),
                const SizedBox(height: 4),
                TextField(
                  key: const Key('debt-transaction-edit-amount'),
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  style: theme.textTheme.titleLarge,
                  decoration: const InputDecoration(
                    suffixText: '₫',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: _onAmountChanged,
                ),
                const SizedBox(height: 12),
                Text('Ngày ghi nợ', style: theme.textTheme.labelMedium),
                const SizedBox(height: 4),
                InkWell(
                  key: const Key('debt-transaction-edit-date'),
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surfaceLow,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Text(
                      DateFormat('dd/MM/yyyy').format(_date),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Ghi chú', style: theme.textTheme.labelMedium),
                const SizedBox(height: 4),
                TextField(
                  key: const Key('debt-transaction-edit-note'),
                  controller: _noteController,
                  maxLines: 3,
                  style: theme.textTheme.bodyMedium,
                  decoration: const InputDecoration(
                    hintText: 'Ghi chú khoản nợ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('Hủy'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _canSave ? _save : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('Lưu'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RenameDebtPersonDialog extends StatefulWidget {
  final String initialPerson;

  const _RenameDebtPersonDialog({required this.initialPerson});

  @override
  State<_RenameDebtPersonDialog> createState() =>
      _RenameDebtPersonDialogState();
}

class _RenameDebtPersonDialogState extends State<_RenameDebtPersonDialog> {
  late final TextEditingController _personController;

  @override
  void initState() {
    super.initState();
    _personController = TextEditingController(text: widget.initialPerson);
  }

  @override
  void dispose() {
    _personController.dispose();
    super.dispose();
  }

  bool get _canSave => _personController.text.trim().isNotEmpty;

  void _save() {
    if (!_canSave) return;
    Navigator.of(context).pop(_personController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return AlertDialog(
      backgroundColor: tokens.surfaceLowest,
      title: const Text('Đổi tên người'),
      content: TextField(
        key: const Key('debt-rename-person'),
        controller: _personController,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Tên người',
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _canSave ? _save : null,
          style: FilledButton.styleFrom(
            foregroundColor: colorScheme.onPrimary,
            backgroundColor: colorScheme.primary,
          ),
          child: const Text('Đổi tên'),
        ),
      ],
    );
  }
}

class _DeleteDebtTransactionDialog extends StatelessWidget {
  final TransactionModel transaction;
  final String person;

  const _DeleteDebtTransactionDialog({
    required this.transaction,
    required this.person,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final kind = debtRecordKindForCategory(transaction.category?.name);
    final label = kind == null ? 'Khoản nợ' : debtKindLabels[kind]!;

    return AlertDialog(
      backgroundColor: tokens.surfaceLowest,
      title: const Text('Xóa khoản nợ này?'),
      content: Text(
        '$label • ${formatCurrency(transaction.amount)} với $person '
        'sẽ bị xóa vĩnh viễn.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Giữ lại'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            foregroundColor: colorScheme.onError,
            backgroundColor: colorScheme.error,
          ),
          child: const Text('Xóa khoản nợ'),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Repayment popup — records what the other person paid back (or what I
// paid back): amount, date and an optional note.
// ----------------------------------------------------------------------
class _RepayDebtDialog extends StatefulWidget {
  final DebtEntry entry;

  const _RepayDebtDialog({required this.entry});

  @override
  State<_RepayDebtDialog> createState() => _RepayDebtDialogState();
}

class _RepayDebtDialogState extends State<_RepayDebtDialog> {
  static final NumberFormat _vnd = NumberFormat.decimalPattern('vi');

  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: _vnd.format(widget.entry.amount.round()),
    );
    _noteController = TextEditingController();
    _date = DateTime.now();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double get _amount {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : double.parse(digits);
  }

  /// The amount must be positive and cannot exceed the open debt.
  bool get _canSave {
    final amount = _amount;
    return amount > 0 && amount <= widget.entry.amount + 0.5;
  }

  /// Live-groups the typed digits (vi_VN) so the field reads `500.000`.
  void _onAmountChanged(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final formatted = digits.isEmpty ? '' : _vnd.format(int.parse(digits));
    if (formatted != raw) {
      _amountController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    setState(() {});
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(context, initialDate: _date);
    if (picked != null) {
      setState(() {
        // showDatePicker returns midnight — keep the recorded hour instead.
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
          _date.second,
        );
      });
    }
  }

  void _save() {
    if (!_canSave) return;
    final note = _noteController.text.trim();
    Navigator.of(context).pop(
      DebtRepayment(
        amount: _amount,
        date: _date,
        note: note.isEmpty ? null : note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final isLend = widget.entry.kind == DebtKind.lend;
    final accent = isLend ? colorScheme.secondary : colorScheme.primary;

    return Dialog(
      backgroundColor: tokens.surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 358),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ghi nhận đã trả', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  isLend
                      ? '${widget.entry.person} đã trả lại bạn'
                      : 'Bạn đã trả lại cho ${widget.entry.person}',
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                _buildAmountField(theme, accent),
                const SizedBox(height: 12),
                _buildDateField(theme),
                const SizedBox(height: 12),
                _buildNoteField(theme),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.onSurface,
                          backgroundColor: tokens.surfaceLowest,
                          side: BorderSide(color: colorScheme.outlineVariant),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('Hủy'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _canSave ? _save : null,
                        style: FilledButton.styleFrom(
                          foregroundColor: colorScheme.onPrimary,
                          backgroundColor: colorScheme.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('Lưu'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Amount — big numeric input, pre-filled with the open debt.
  Widget _buildAmountField(ThemeData theme, Color accent) {
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Số tiền đã trả',
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Còn nợ ${formatCurrency(widget.entry.amount)}',
                  style: theme.textTheme.bodySmall!.copyWith(color: accent),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          Semantics(
            label: 'Số tiền đã trả: ${_vnd.format(_amount.round())} đồng',
            child: TextField(
              key: const Key('debt-repay-amount'),
              controller: _amountController,
              keyboardType: TextInputType.number,
              style: theme.textTheme.displayMedium!.copyWith(color: accent),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                suffixText: '₫',
                suffixStyle: theme.textTheme.titleMedium!.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              onChanged: _onAmountChanged,
            ),
          ),
          if (_amount > widget.entry.amount + 0.5)
            Text(
              'Số tiền không được vượt quá số đang còn nợ',
              style: theme.textTheme.bodySmall!.copyWith(
                color: colorScheme.error,
              ),
            ),
        ],
      ),
    );
  }

  // Date — the day the money changed hands.
  Widget _buildDateField(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ngày trả',
          style: theme.textTheme.labelMedium!.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        InkWell(
          key: const Key('debt-repay-date'),
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Text(
              DateFormat('dd/MM/yyyy').format(_date),
              style: theme.textTheme.bodySmall!.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Note — optional context for the repayment.
  Widget _buildNoteField(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ghi chú',
          style: theme.textTheme.labelMedium!.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          key: const Key('debt-repay-note'),
          controller: _noteController,
          style: theme.textTheme.bodyMedium,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: colorScheme.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.primary),
            ),
          ),
        ),
      ],
    );
  }
}
