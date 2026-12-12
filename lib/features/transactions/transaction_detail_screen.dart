import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/blocs/category/category_cubit.dart';
import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart'
    show DesignCard, DesignIconAvatar, formatCurrency;

/// Transaction detail screen — "Chi tiết giao dịch" (design chitietgiaodich.html).
///
/// Layout per design: contextual header (circular back + centered title +
/// circular edit), centered hero card (56px avatar, title, datetime, big
/// signed amount, category badge), attributes card with divided rows
/// (Danh mục / Nguồn tiền / Ghi chú / Trạng thái), full-width edit + delete
/// actions. Delete uses the design's two-step confirm ("Bấm lần nữa để
/// xác nhận xóa"). Realtime refresh via TransactionBloc is preserved.
class TransactionDetailScreen extends StatelessWidget {
  final TransactionModel initialTransaction;

  const TransactionDetailScreen({super.key, required this.initialTransaction});

  @override
  Widget build(BuildContext context) {
    return _TransactionDetailView(initialTransaction: initialTransaction);
  }
}

class _TransactionDetailView extends StatefulWidget {
  final TransactionModel initialTransaction;

  const _TransactionDetailView({required this.initialTransaction});

  @override
  State<_TransactionDetailView> createState() => _TransactionDetailState();
}

class _TransactionDetailState extends State<_TransactionDetailView> {
  /// Two-step delete (design JS): first tap arms the button, second tap
  /// within the timeout performs the delete.
  bool _deleteArmed = false;

  /// True while our own DeleteTransaction is in flight. Drives the loading
  /// overlay; the screen pops only after the bloc confirms the delete.
  bool _deleting = false;

  /// Auto-disarms the armed delete button after a moment (design's two-tap
  /// pattern). Canceled on dispose/confirm so it never leaks.
  Timer? _disarmTimer;

  @override
  void dispose() {
    _disarmTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    context.read<CategoryCubit>().loadByType(widget.initialTransaction.type);
  }

  void _confirmDelete(TransactionModel transaction) {
    setState(() {
      _deleting = true;
      _deleteArmed = false;
    });
    _disarmTimer?.cancel();
    context.read<TransactionBloc>().add(DeleteTransaction(id: transaction.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final initial = widget.initialTransaction;

    return PopScope(
      canPop: !_deleting,
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        body: BlocConsumer<TransactionBloc, TransactionState>(
          listener: (context, state) {
            if (!_deleting) return; // only our own delete flow
            if (state is TransactionOperationSuccess) {
              setState(() => _deleting = false);
              if (context.mounted) context.pop();
            } else if (state is TransactionFailure) {
              setState(() => _deleting = false);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text('Không thể xóa giao dịch: ${state.error}'),
                  ),
                );
            }
          },
          buildWhen: (previous, current) {
            if (current is TransactionOperationSuccess) return false;
            return true;
          },
          builder: (context, state) {
            // Freshest version of this transaction from the bloc stream.
            TransactionModel trans = initial;
            bool deleted = false;
            if (state is TransactionLoaded) {
              final match = state.transactions.where((t) => t.id == initial.id);
              if (match.isEmpty) {
                deleted = true; // removed by another surface (realtime)
              } else {
                trans = match.first;
              }
            }

            final income = trans.type == 'income';
            final categoryState = context.watch<CategoryCubit>().state;
            CategoryModel? category;
            if (categoryState is CategoryLoaded) {
              for (final c in categoryState.categories) {
                if (c.id == trans.categoryId) {
                  category = c;
                  break;
                }
              }
            }

            return Stack(
              children: [
                SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                          children: [
                            _buildHeader(context, theme),
                            const SizedBox(height: 16),
                            if (deleted)
                              _DeletedNotice(initial: initial)
                            else ...[
                              _buildHeroCard(
                                context,
                                theme,
                                trans,
                                income,
                                category,
                              ),
                              const SizedBox(height: 16),
                              _buildAttributesCard(
                                context,
                                theme,
                                trans,
                                category,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (!deleted)
                        _buildBottomActions(context, theme, trans, income),
                    ],
                  ),
                ),
                if (_deleting) const _DeletingOverlay(),
              ],
            );
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Header — circular back + centered title + circular edit
  // ------------------------------------------------------------------
  Widget _buildHeader(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    Widget circleButton({
      required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tokens.surfaceLowest,
              shape: BoxShape.circle,
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Icon(icon, size: 20, color: colorScheme.onSurface),
          ),
        ),
      );
    }

    return Row(
      children: [
        circleButton(
          icon: Icons.arrow_back,
          tooltip: 'Quay lại',
          onTap: () => context.pop(),
        ),
        Expanded(
          child: Text(
            'Chi tiết giao dịch',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        circleButton(
          icon: Icons.edit_outlined,
          tooltip: 'Chỉnh sửa giao dịch',
          onTap: () => context.push(
            '/edit-transaction',
            extra: widget.initialTransaction,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Hero card — avatar, title, datetime, big amount, category badge
  // ------------------------------------------------------------------
  Widget _buildHeroCard(
    BuildContext context,
    ThemeData theme,
    TransactionModel trans,
    bool income,
    CategoryModel? category,
  ) {
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final amountColor = income ? tokens.income : tokens.expense;
    final amountText = '${income ? '+' : '-'}${formatCurrency(trans.amount)}';
    final now = DateTime.now();
    final day = DateTime(
      trans.transactionDate.year,
      trans.transactionDate.month,
      trans.transactionDate.day,
    );
    final today = DateTime(now.year, now.month, now.day);
    final dayLabel = day == today
        ? 'Hôm nay'
        : day == today.subtract(const Duration(days: 1))
        ? 'Hôm qua'
        : DateFormat('dd/MM/yyyy').format(day);
    final datetimeLabel =
        '$dayLabel, ${DateFormat('dd/MM/yyyy').format(trans.transactionDate)} • '
        '${DateFormat('HH:mm').format(trans.transactionDate)}';

    return DesignCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          DesignIconAvatar(
            icon:
                category?.iconData ??
                (income ? Icons.payments : Icons.local_cafe),
            // Brand color follows the accent; only the AMOUNT text below
            // keeps the fixed money red.
            color: theme.colorScheme.primary,
            size: 56,
          ),
          const SizedBox(height: 12),
          Text(
            trans.description ?? 'Không có mô tả',
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(datetimeLabel, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Semantics(
            label:
                '${income ? 'Thu nhập' : 'Chi tiêu'} ${formatCurrency(trans.amount)} đồng',
            child: Text(
              amountText,
              style: theme.textTheme.displayMedium!.copyWith(
                color: amountColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: tokens.surfaceLow,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              category?.name ?? (income ? 'Thu nhập' : 'Chi tiêu cá nhân'),
              style: theme.textTheme.labelMedium!.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Attributes card — divided rows: Danh mục / Nguồn tiền / Ghi chú /
  // Trạng thái (+ thời gian tạo/cập nhật khi có)
  // ------------------------------------------------------------------
  Widget _buildAttributesCard(
    BuildContext context,
    ThemeData theme,
    TransactionModel trans,
    CategoryModel? category,
  ) {
    final colorScheme = theme.colorScheme;

    Widget row(String label, Widget value) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          const SizedBox(width: 12),
          value,
        ],
      ),
    );

    return DesignCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          row(
            'Danh mục',
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  category?.iconData ??
                      (trans.type == 'income'
                          ? Icons.payments
                          : Icons.local_cafe),
                  size: 18,
                  // Brand color follows the accent.
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  category?.name ?? 'Khác',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colorScheme.outlineVariant),
          row(
            'Nguồn tiền',
            Text('Ví tiền mặt', style: theme.textTheme.labelLarge),
          ),
          Divider(height: 1, color: colorScheme.outlineVariant),
          row(
            'Ghi chú',
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                trans.description ?? 'Không có',
                textAlign: TextAlign.right,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          Divider(height: 1, color: colorScheme.outlineVariant),
          row(
            'Trạng thái',
            Text(
              'Đã ghi nhận',
              style: theme.textTheme.labelMedium!.copyWith(
                color: colorScheme.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Divider(height: 1, color: colorScheme.outlineVariant),
          row(
            'Thời gian',
            Text(
              DateFormat('dd/MM/yyyy • HH:mm').format(trans.transactionDate),
              style: theme.textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Bottom actions — primary edit + two-step destructive delete
  // (alerts.md: destructive actions get a warning + explicit confirm)
  // ------------------------------------------------------------------
  Widget _buildBottomActions(
    BuildContext context,
    ThemeData theme,
    TransactionModel trans,
    bool income,
  ) {
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: () => context.push('/edit-transaction', extra: trans),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Chỉnh sửa giao dịch'),
          ),
          const SizedBox(height: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: _deleteArmed
                  ? colorScheme.errorContainer
                  : tokens.surfaceLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _deleteArmed
                    ? colorScheme.error
                    : colorScheme.outlineVariant,
              ),
            ),
            child: TextButton.icon(
              onPressed: () {
                if (!_deleteArmed) {
                  setState(() {
                    _deleteArmed = true;
                  });
                  // Auto-disarm after a moment (design's two-tap pattern).
                  _disarmTimer?.cancel();
                  _disarmTimer = Timer(const Duration(seconds: 4), () {
                    if (mounted && _deleteArmed) {
                      setState(() => _deleteArmed = false);
                    }
                  });
                } else {
                  _confirmDelete(trans);
                }
              },
              icon: Icon(
                Icons.delete_outline,
                size: 18,
                color: colorScheme.error,
              ),
              label: Text(
                _deleteArmed ? 'Bấm lần nữa để xác nhận xóa' : 'Xóa giao dịch',
                style: theme.textTheme.labelLarge!.copyWith(
                  color: colorScheme.error,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Deleting overlay — scrim + loader while the delete is in flight.
// Colors follow the theme (surface container card on a scrim) so both
// light and dark appearances read correctly.
// ----------------------------------------------------------------------
class _DeletingOverlay extends StatelessWidget {
  const _DeletingOverlay();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return ColoredBox(
      color: colorScheme.scrim.withValues(alpha: 0.4),
      child: Center(
        child: Semantics(
          label: 'Đang xóa giao dịch',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: tokens.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(height: 16),
                Text(
                  'Đang xóa giao dịch...',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Deleted notice — shown when the transaction disappears from the stream
// ----------------------------------------------------------------------
class _DeletedNotice extends StatelessWidget {
  final TransactionModel initial;

  const _DeletedNotice({required this.initial});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesignCard(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(
            Icons.delete_outline,
            size: 48,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text('Giao dịch đã bị xóa', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            initial.description ?? 'Không có mô tả',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
