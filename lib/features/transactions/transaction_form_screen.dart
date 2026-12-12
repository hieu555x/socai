import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/category/category_cubit.dart';
import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/services/debt_service.dart' show isDebtCategoryName;
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart' show DesignCard, monoStyle;

/// Quick-pick amounts shown as chips under the amount display (design:
/// 50.000 / 100.000 / 200.000 / 500.000).
const _kQuickAmounts = [50000, 100000, 200000, 500000];

/// Transaction entry screen — "Ghi giao dịch nhanh" (design code.html).
///
/// Layout per design: circular back button + centered title, segmented
/// Chi tiêu / Thu nhập toggle, outlined amount card with quick-amount
/// chips, 3-column category grid, note + date row, custom numeric keypad,
/// full-width save button. No system keyboard is shown for the amount —
/// entry happens through the keypad.
/// Resolves the description saved with a transaction: the typed note when
/// present (trimmed), otherwise the selected category's name — an empty
/// note with no category selected stays null.
String? resolveDescription({
  required String note,
  required String? selectedCategoryId,
  required List<CategoryModel> categories,
}) {
  final trimmed = note.trim();
  if (trimmed.isNotEmpty) return trimmed;
  if (selectedCategoryId == null || selectedCategoryId.isEmpty) return null;
  for (final category in categories) {
    if (category.id == selectedCategoryId) return category.name;
  }
  return null;
}

/// Merges a picked calendar day with the currently recorded time-of-day so
/// changing the date in the picker does not reset the hour to 00:00.
DateTime mergeDateKeepingTime({
  required DateTime picked,
  required DateTime current,
}) {
  return DateTime(
    picked.year,
    picked.month,
    picked.day,
    current.hour,
    current.minute,
    current.second,
    current.millisecond,
    current.microsecond,
  );
}

class TransactionFormScreen extends StatelessWidget {
  final TransactionModel? transaction;

  /// Optional preset ('income'/'expense') from the route — applied in
  /// initState so the matching category set loads on the first try.
  final String? initialType;

  const TransactionFormScreen({super.key, this.transaction, this.initialType});

  @override
  Widget build(BuildContext context) {
    return _TransactionFormView(
      transaction: transaction,
      initialType: initialType,
    );
  }
}

class _TransactionFormView extends StatefulWidget {
  final TransactionModel? transaction;
  final String? initialType;

  const _TransactionFormView({this.transaction, this.initialType});

  @override
  State<_TransactionFormView> createState() => _TransactionFormViewState();
}

class _TransactionFormViewState extends State<_TransactionFormView> {
  final _descriptionController = TextEditingController();

  /// Amount as a raw digit string — the source of truth for the keypad.
  String _amountRaw = '0';
  String _selectedType = 'expense';
  String _selectedCategory = '';
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;

  final NumberFormat _vnd = NumberFormat('#,##0', 'vi_VN');

  @override
  void initState() {
    super.initState();
    if (widget.transaction != null) {
      _amountRaw = widget.transaction!.amount.toStringAsFixed(0);
      _descriptionController.text = widget.transaction!.description ?? '';
      _selectedType = widget.transaction!.type;
      _selectedCategory = widget.transaction!.categoryId ?? '';
      _selectedDate = widget.transaction!.transactionDate;
    }
    // Apply the route's type hint (income/expense) BEFORE loading, so the
    // income form loads income categories — not the 'expense' default.
    if (widget.transaction == null && widget.initialType != null) {
      _selectedType = widget.initialType!;
    }
    // Load default categories for the initially selected type.
    context.read<CategoryCubit>().loadByType(_selectedType);
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Keypad logic — mirrors the design's JS: digits append (max 10 chars),
  // 000 appends only when non-zero, backspace pops down to '0'.
  // ------------------------------------------------------------------
  void _onKey(String key) {
    setState(() {
      if (key == 'back') {
        _amountRaw = _amountRaw.length > 1
            ? _amountRaw.substring(0, _amountRaw.length - 1)
            : '0';
      } else if (_amountRaw == '0') {
        _amountRaw = key == '000' ? '0' : key;
      } else {
        _amountRaw = (_amountRaw + key).substring(
          0,
          10.clamp(0, _amountRaw.length + key.length),
        );
      }
      if (_amountRaw.length > 10) _amountRaw = _amountRaw.substring(0, 10);
    });
  }

  double get _amount => double.tryParse(_amountRaw) ?? 0;
  bool get _canSave => _amount > 0 && !_isLoading;

  String get _amountLabel => '${_vnd.format(_amount)} ₫';

  // ------------------------------------------------------------------
  // Type / category
  // ------------------------------------------------------------------
  void _switchType(String type) {
    if (_selectedType == type) return;
    setState(() {
      _selectedType = type;
      _selectedCategory = '';
    });
    context.read<CategoryCubit>().loadByType(type);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        // showDatePicker returns midnight — keep the recorded hour instead.
        _selectedDate = mergeDateKeepingTime(
          picked: picked,
          current: _selectedDate,
        );
      });
    }
  }

  // ------------------------------------------------------------------
  // Save — same Supabase/Bloc flow as before, UI-only redesign
  // ------------------------------------------------------------------
  void _save() {
    if (!_canSave) return;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng đăng nhập để thêm giao dịch')),
      );
      return;
    }
    final categoryState = context.read<CategoryCubit>().state;
    final categories = categoryState is CategoryLoaded
        ? categoryState.categories
        : const <CategoryModel>[];
    final transaction = TransactionModel(
      id: widget.transaction?.id,
      userId: userId,
      amount: _amount,
      type: _selectedType,
      categoryId: _selectedCategory.isEmpty ? null : _selectedCategory,
      // Empty note falls back to the selected category's name.
      description: resolveDescription(
        note: _descriptionController.text,
        selectedCategoryId: _selectedCategory.isEmpty
            ? null
            : _selectedCategory,
        categories: categories,
      ),
      transactionDate: _selectedDate,
      receiptImageUrl: widget.transaction?.receiptImageUrl,
      createdAt: widget.transaction?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    if (widget.transaction == null) {
      context.read<TransactionBloc>().add(
        AddTransaction(transaction: transaction),
      );
    } else {
      context.read<TransactionBloc>().add(
        UpdateTransaction(transaction: transaction),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isIncome = _selectedType == 'income';
    final amountColor = isIncome ? colorScheme.secondary : colorScheme.primary;

    return Scaffold(
      body: BlocConsumer<TransactionBloc, TransactionState>(
        listener: (context, state) {
          if (state is TransactionOperationSuccess) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.message)));
            if (context.mounted) context.pop();
          } else if (state is TransactionFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Lỗi: ${state.error}'),
                backgroundColor: colorScheme.error,
              ),
            );
          }
        },
        builder: (context, state) {
          _isLoading = state is TransactionLoading;
          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    children: [
                      _buildHeader(context, theme),
                      const SizedBox(height: 16),
                      _buildTypeToggle(context, theme),
                      const SizedBox(height: 12),
                      _buildAmountCard(context, theme, amountColor),
                      const SizedBox(height: 16),
                      // Note + date sit above the category grid so the
                      // entry flow reads top-down: amount → note → category.
                      _buildNoteAndDateRow(context, theme),
                      const SizedBox(height: 16),
                      _buildCategorySection(context, theme),
                    ],
                  ),
                ),
                _buildKeypad(context, theme),
                _buildSaveButton(context, theme),
              ],
            ),
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------------
  // Header — circular back button + centered title + spacer
  // ------------------------------------------------------------------
  Widget _buildHeader(BuildContext context, ThemeData theme) {
    return Row(
      children: [
        _RoundIconButton(
          icon: Icons.arrow_back,
          tooltip: 'Quay lại',
          // Guard: when the form is the only route in the stack (deep link
          // or restored state), pop() has nothing to pop — go back to the
          // dashboard tab instead of leaving the app.
          onTap: () =>
              context.canPop() ? context.pop() : context.go('/dashboard'),
        ),
        Expanded(
          child: Text(
            widget.transaction == null ? 'Ghi giao dịch mới' : 'Sửa giao dịch',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: 40),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Segmented type toggle — 2 equal segments in a pill container
  // (segmented-controls.md: equal width, single choice, text-only)
  // ------------------------------------------------------------------
  Widget _buildTypeToggle(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Semantics(
      label: 'Loại giao dịch',
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: DesignTokens.of(context).surfaceLow,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Expanded(
              child: _TypeSegment(
                label: 'Chi tiêu',
                selected: _selectedType == 'expense',
                selectedColor: colorScheme.primary,
                onTap: () => _switchType('expense'),
              ),
            ),
            Expanded(
              child: _TypeSegment(
                label: 'Thu nhập',
                selected: _selectedType == 'income',
                selectedColor: colorScheme.secondary,
                onTap: () => _switchType('income'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Amount card — label row, display amount, quick-amount chips
  // ------------------------------------------------------------------
  Widget _buildAmountCard(
    BuildContext context,
    ThemeData theme,
    Color amountColor,
  ) {
    final tokens = DesignTokens.of(context);
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Số tiền',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text('Tiền mặt', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'Số tiền nhập: $_amountLabel',
            child: Text(
              _amountLabel,
              style: theme.textTheme.displayMedium!.copyWith(
                color: amountColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _kQuickAmounts.map((value) {
              return ActionChip(
                label: Text(
                  _vnd.format(value),
                  style: theme.textTheme.labelMedium,
                ),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                backgroundColor: tokens.surfaceLow,
                onPressed: () => setState(() => _amountRaw = value.toString()),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Category grid — 3 columns, icon + label, selected = surfaceVariant
  // ------------------------------------------------------------------
  Widget _buildCategorySection(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(
            'Danh mục',
            style: theme.textTheme.labelMedium!.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        BlocBuilder<CategoryCubit, CategoryState>(
          builder: (context, state) {
            if (state is CategoryFailure) {
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      'Không tải được danh mục',
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: colorScheme.error,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        context.read<CategoryCubit>().loadByType(_selectedType),
                    child: const Text('Thử lại'),
                  ),
                ],
              );
            }
            if (state is CategoryLoading) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            }
            final allCategories = state is CategoryLoaded
                ? state.categories
                : <CategoryModel>[];
            // Debt-ledger categories are handled in the dedicated Sổ nợ
            // screen — hide them from the regular picker, but keep the
            // current selection visible when editing a debt transaction.
            final categories = allCategories
                .where(
                  (c) =>
                      c.id == _selectedCategory || !isDebtCategoryName(c.name),
                )
                .toList();
            if (categories.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Không có danh mục',
                  style: theme.textTheme.bodySmall,
                ),
              );
            }
            return GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.55,
              children: categories.map((category) {
                final selected = _selectedCategory == category.id;
                return _CategoryTile(
                  category: category,
                  selected: selected,
                  onTap: () => setState(() => _selectedCategory = category.id),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Note + date row — 2:1 split (design grid-cols-3)
  // ------------------------------------------------------------------
  Widget _buildNoteAndDateRow(BuildContext context, ThemeData theme) {
    final tokens = DesignTokens.of(context);
    final now = DateTime.now();
    final isToday =
        _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
    final dateLabel = isToday
        ? 'Hôm nay'
        : DateFormat('dd/MM').format(_selectedDate);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: TextField(
            controller: _descriptionController,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: 'Thêm ghi chú...',
              prefixIcon: Icon(
                Icons.edit_note,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              isDense: true,
              fillColor: tokens.surfaceLowest,
            ),
            style: theme.textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _pickDate,
            icon: Icon(
              Icons.calendar_today,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            label: Text(dateLabel),
            style: OutlinedButton.styleFrom(
              backgroundColor: tokens.surfaceLowest,
              padding: const EdgeInsets.symmetric(vertical: 14),
              minimumSize: const Size(0, 44),
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Numeric keypad — 3×4 grid, mono digits, backspace key
  // ------------------------------------------------------------------
  Widget _buildKeypad(BuildContext context, ThemeData theme) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['000', '0', 'back'],
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  for (final key in row) ...[
                    Expanded(
                      child: _KeypadKey(label: key, onTap: () => _onKey(key)),
                    ),
                    if (key != row.last) const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Save — full-width primary button; enabled only when amount > 0
  // (entering-data.md: proceed only after required data is entered)
  // ------------------------------------------------------------------
  Widget _buildSaveButton(BuildContext context, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton(
          onPressed: _canSave ? _save : null,
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: _isLoading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.colorScheme.onPrimary,
                  ),
                )
              : Text(
                  widget.transaction == null ? 'Lưu giao dịch' : 'Cập nhật',
                  style: theme.textTheme.labelLarge!.copyWith(
                    color: theme.colorScheme.onPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Header icon button — 40px circle, outlined (design `button-icon`)
// ----------------------------------------------------------------------
class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = DesignTokens.of(context);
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
}

// ----------------------------------------------------------------------
// Type segment — filled pill when selected, quiet text when not
// ----------------------------------------------------------------------
class _TypeSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  const _TypeSegment({
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? selectedColor : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium!.copyWith(
                color: selected
                    ? (selectedColor == colorScheme.primary
                          ? colorScheme.onPrimary
                          : colorScheme.onSecondary)
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Category tile — icon + label; selected = surfaceVariant background
// ----------------------------------------------------------------------
class _CategoryTile extends StatelessWidget {
  final CategoryModel category;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryTile({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    // Brand color: accent (category tiles are selection UI, not money).
    final iconColor = selected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tokens.surfaceVariant : tokens.surfaceLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(category.iconData, size: 20, color: iconColor),
                const SizedBox(height: 4),
                Text(
                  category.name,
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: selected
                        ? colorScheme.onSurface
                        : colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
// Keypad key — 44pt+ hit target, mono digits, backspace icon
// ----------------------------------------------------------------------
class _KeypadKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeypadKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final isBackspace = label == 'back';
    final isFillKey = isBackspace; // backspace key uses the low surface

    return Semantics(
      button: true,
      label: isBackspace ? 'Xóa số' : 'Số $label',
      child: Material(
        color: isFillKey ? tokens.surfaceLow : tokens.surfaceLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 48,
            child: Center(
              child: isBackspace
                  ? Icon(
                      Icons.backspace_outlined,
                      size: 20,
                      color: colorScheme.onSurface,
                    )
                  : Text(label, style: monoStyle(context, 16)),
            ),
          ),
        ),
      ),
    );
  }
}
