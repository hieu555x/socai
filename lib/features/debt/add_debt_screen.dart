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

/// "Thêm khoản nợ" screen (design themkhoanno.html) — pushed from the
/// Sổ nợ screen.
///
/// The form shows two big groups side by side in the design language of
/// cards: VAY (Cho vay / Đi vay) and TRẢ (Trả lại tôi / Trả lại họ). Each
/// entry maps to one debt category — 'Cho mượn' expense, 'Được mượn'
/// income, 'Được trả' income or 'Trả nợ' expense. The person goes into
/// the transaction description — that is how the ledger groups debts.
class AddDebtScreen extends StatelessWidget {
  const AddDebtScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _AddDebtView();
  }
}

/// Titles of the two big groups.
const Map<DebtRecordGroup, String> _groupLabels = {
  DebtRecordGroup.lending: 'Vay',
  DebtRecordGroup.repayment: 'Trả',
};

const Map<DebtRecordKind, String> _kindLabels = {
  DebtRecordKind.lend: 'Cho vay',
  DebtRecordKind.borrow: 'Đi vay',
  DebtRecordKind.repaidToMe: 'Trả lại tôi',
  DebtRecordKind.repaidByMe: 'Trả lại họ',
};

const Map<DebtRecordKind, IconData> _kindIcons = {
  DebtRecordKind.lend: Icons.call_made,
  DebtRecordKind.borrow: Icons.call_received,
  DebtRecordKind.repaidToMe: Icons.savings,
  DebtRecordKind.repaidByMe: Icons.payments,
};

/// Direction hints — the group prefix keeps the flow readable next to the
/// amount.
const Map<DebtRecordKind, String> _amountHints = {
  DebtRecordKind.lend: 'Vay • Bạn đưa tiền cho họ',
  DebtRecordKind.borrow: 'Vay • Bạn mượn tiền từ họ',
  DebtRecordKind.repaidToMe: 'Trả • Họ trả lại tiền cho bạn',
  DebtRecordKind.repaidByMe: 'Trả • Bạn trả lại tiền cho họ',
};

/// Vertical gap between a field label and its input.
const double _kFieldLabelGap = 16;

const Map<DebtRecordKind, String> _personHints = {
  DebtRecordKind.lend: 'Nhập tên người vay hoặc cho vay',
  DebtRecordKind.borrow: 'Nhập tên người vay hoặc cho vay',
  DebtRecordKind.repaidToMe: 'Nhập tên người đã trả bạn',
  DebtRecordKind.repaidByMe: 'Nhập tên người bạn đã trả',
};

class _AddDebtView extends StatefulWidget {
  const _AddDebtView();

  @override
  State<_AddDebtView> createState() => _AddDebtViewState();
}

class _AddDebtViewState extends State<_AddDebtView> {
  static final NumberFormat _vnd = NumberFormat.decimalPattern('vi');

  DebtRecordKind _kind = DebtRecordKind.lend;
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _personController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  DateTime _date = DateTime.now();

  /// The seeded debt categories; null until [DebtCategoryService] answers.
  List<CategoryModel>? _debtCategories;

  @override
  void initState() {
    super.initState();
    _ensureCategories();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _personController.dispose();
    _noteController.dispose();
    super.dispose();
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

  double get _amount {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : double.parse(digits);
  }

  bool get _canSave => _amount > 0 && _personController.text.trim().isNotEmpty;

  /// Money in → secondary (teal), money out → primary (red). Mirrors the
  /// design: the amount and its hint carry the direction.
  Color get _flowColor => debtMoneyFlow(_kind) == DebtMoneyFlow.moneyIn
      ? Theme.of(context).colorScheme.secondary
      : Theme.of(context).colorScheme.primary;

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
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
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
    final userId = _currentUserId();
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn cần đăng nhập để ghi khoản nợ')),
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
    final category = debtCategoryFor(kind: _kind, categories: debtCategories);
    if (category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không tìm thấy danh mục nợ — vui lòng thử lại'),
        ),
      );
      return;
    }

    // Lending = money leaves ('Cho mượn' expense); borrowing = money
    // arrives ('Được mượn' income); a repayment flips the direction. The
    // person is the description so the ledger can group by them.
    final spec = debtRecordSpec(_kind);
    final now = DateTime.now();
    final note = _noteController.text.trim();
    context.read<TransactionBloc>().add(
      AddTransaction(
        transaction: TransactionModel(
          userId: userId,
          amount: _amount,
          type: spec.type,
          categoryId: category.id,
          description: _personController.text.trim(),
          notes: note.isEmpty ? null : note,
          transactionDate: _date,
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              current is TransactionOperationSuccess ||
              current is TransactionFailure,
          listener: (context, state) {
            // Success → pop back to the Sổ nợ (its own listener reports
            // the snackbar). Failure → stay and surface the error.
            if (state is TransactionOperationSuccess) {
              context.pop();
            } else if (state is TransactionFailure) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.error),
                  backgroundColor: colorScheme.error,
                ),
              );
            }
          },
          builder: (context, state) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _buildHeader(context, theme),
                const SizedBox(height: 16),
                _buildKindCard(context, theme, tokens),
                const SizedBox(height: 12),
                _buildAmountCard(context, theme, tokens),
                const SizedBox(height: 12),
                _buildPersonCard(context, theme),
                const SizedBox(height: 12),
                _buildDetailsCard(context, theme, tokens),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _canSave ? _save : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Text(
                    _kind.group == DebtRecordGroup.repayment
                        ? 'Lưu khoản đã trả'
                        : 'Lưu khoản nợ',
                    style: theme.textTheme.labelLarge!.copyWith(
                      color: colorScheme.onPrimary,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Header — circular back + centered title + spacer (design pattern)
  // ------------------------------------------------------------------
  Widget _buildHeader(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    return Row(
      children: [
        Tooltip(
          message: 'Quay lại Sổ nợ',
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
            'Thêm khoản nợ',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: 40),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Kind card — one card holding both groups (Vay / Trả). The four
  // entries are mutually exclusive, so the two groups share a single
  // card instead of stacking two full-width cards.
  // ------------------------------------------------------------------
  Widget _buildKindCard(
    BuildContext context,
    ThemeData theme,
    DesignTokens tokens,
  ) {
    final colorScheme = theme.colorScheme;
    return DesignCard(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildGroupRow(
            context,
            theme,
            tokens,
            group: DebtRecordGroup.lending,
            entries: const [DebtRecordKind.lend, DebtRecordKind.borrow],
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 6),
          _buildGroupRow(
            context,
            theme,
            tokens,
            group: DebtRecordGroup.repayment,
            entries: const [
              DebtRecordKind.repaidToMe,
              DebtRecordKind.repaidByMe,
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Group row — group label + its two options. The chips size to their
  // content so long labels ("Trả lại tôi") are never cut; when the pair
  // does not fit the available width the second chip wraps below.
  // ------------------------------------------------------------------
  Widget _buildGroupRow(
    BuildContext context,
    ThemeData theme,
    DesignTokens tokens, {
    required DebtRecordGroup group,
    required List<DebtRecordKind> entries,
  }) {
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _groupLabels[group]!,
          style: theme.textTheme.labelLarge!.copyWith(
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final kind in entries)
              _buildEntryButton(context, theme, tokens, kind),
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Entry button — icon in a circle + label; selected = filled surface
  // ------------------------------------------------------------------
  Widget _buildEntryButton(
    BuildContext context,
    ThemeData theme,
    DesignTokens tokens,
    DebtRecordKind kind,
  ) {
    final colorScheme = theme.colorScheme;
    final selected = _kind == kind;
    final flowColor = debtMoneyFlow(kind) == DebtMoneyFlow.moneyIn
        ? colorScheme.secondary
        : colorScheme.primary;

    return Semantics(
      button: true,
      selected: selected,
      label: _kindLabels[kind],
      child: InkWell(
        onTap: () => setState(() => _kind = kind),
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: selected ? tokens.surfaceVariant : colorScheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: selected
                      ? colorScheme.primary
                      : tokens.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _kindIcons[kind],
                  size: 14,
                  color: selected ? colorScheme.onPrimary : flowColor,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                _kindLabels[kind]!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: selected
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Amount card — label + direction hint + big input + quick chips
  // ------------------------------------------------------------------
  Widget _buildAmountCard(
    BuildContext context,
    ThemeData theme,
    DesignTokens tokens,
  ) {
    final colorScheme = theme.colorScheme;
    final flowColor = _flowColor;

    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Số tiền',
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _amountHints[_kind]!,
                  style: theme.textTheme.bodySmall!.copyWith(color: flowColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: _kFieldLabelGap),
          Semantics(
            label: 'Số tiền khoản nợ: ${_vnd.format(_amount.round())} đồng',
            child: TextField(
              key: const Key('add-debt-amount'),
              controller: _amountController,
              onChanged: _onAmountChanged,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              textAlign: TextAlign.left,
              style: theme.textTheme.displayMedium!.copyWith(color: flowColor),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: '0',
                hintStyle: theme.textTheme.displayMedium!.copyWith(
                  color: flowColor.withValues(alpha: 0.4),
                ),
                suffixText: '₫',
                suffixStyle: theme.textTheme.titleMedium!.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in const [100000, 200000, 500000, 1000000])
                ActionChip(
                  label: Text(
                    _vnd.format(value),
                    style: theme.textTheme.labelMedium,
                  ),
                  side: BorderSide(color: colorScheme.outlineVariant),
                  backgroundColor: _amount == value
                      ? tokens.surfaceVariant
                      : tokens.surfaceLow,
                  onPressed: () {
                    _amountController.text = _vnd.format(value);
                    setState(() {});
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Person card
  // ------------------------------------------------------------------
  Widget _buildPersonCard(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Người liên quan',
            style: theme.textTheme.labelMedium!.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: _kFieldLabelGap),
          TextField(
            key: const Key('add-debt-person'),
            controller: _personController,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              prefixIcon: Icon(
                Icons.person,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
              prefixIconConstraints: const BoxConstraints.tightFor(
                width: 24,
                height: 24,
              ),
              hintText: _personHints[_kind],
              filled: true,
              fillColor: colorScheme.surface,
              isDense: true,
              constraints: const BoxConstraints(minHeight: 36),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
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
      ),
    );
  }

  // ------------------------------------------------------------------
  // Details card — dates, note and the reminder placeholder
  // ------------------------------------------------------------------
  Widget _buildDetailsCard(
    BuildContext context,
    ThemeData theme,
    DesignTokens tokens,
  ) {
    final colorScheme = theme.colorScheme;
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildDateField(
                  theme,
                  label: 'Ngày ghi nợ',
                  value: DateFormat('dd/MM/yyyy').format(_date),
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 12),
              // Due date is a design-only placeholder until the column ships.
              Expanded(
                child: _buildDateField(
                  theme,
                  label: 'Ngày hẹn trả',
                  value: '—',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ghi chú',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: _kFieldLabelGap),
              TextField(
                key: const Key('add-debt-note'),
                controller: _noteController,
                style: theme.textTheme.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Thêm lý do hoặc ghi chú...',
                  isDense: true,
                  filled: true,
                  fillColor: colorScheme.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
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
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 8),
          // Reminder is a design-only switch until notifications ship.
          Row(
            children: [
              Icon(
                Icons.notifications_active,
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Nhắc khi đến hạn trả',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const Switch(value: false, onChanged: null),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Date field — label + bordered value (tappable when editable)
  // ------------------------------------------------------------------
  Widget _buildDateField(
    ThemeData theme, {
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium!.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: _kFieldLabelGap),
        InkWell(
          onTap: onTap,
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
              value,
              style: theme.textTheme.bodySmall!.copyWith(
                color: onTap == null
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
