import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/blocs/category/category_cubit.dart';
import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import 'budget_screen.dart';

/// Slider bounds/step + preset chips for a SINGLE category (design).
const double _kMinLimit = 1000000;
const double _kMaxLimit = 10000000;
const double _kStep = 250000;
const List<double> _kPresets = [2000000, 3000000, 4000000, 5000000];

/// Wider bounds/presets for the TOTAL monthly budget — a total spans all
/// categories, so 1–30 tr with 500k steps and 5/10/15/20 tr presets is a
/// more sensible scale than the per-category range.
const double _kTotalMinLimit = 1000000;
const double _kTotalMaxLimit = 30000000;
const double _kTotalStep = 500000;
const List<double> _kTotalPresets = [5000000, 10000000, 15000000, 20000000];

/// Alert threshold choices from the design.
const _kThresholdChoices = [0.75, 0.80, 0.90];

/// Default alert threshold when none is set (design shows 80% selected).
/// Threshold keys live in budget_screen.dart alongside the budget keys.

/// "Đặt hạn mức chi tiêu" screen (design dathanmuc.html).
///
/// Layout per design: contextual header (circular back + centered title),
/// 2-column single-select category grid, outlined limit card with the big
/// amount + range slider + preset chips, settings card (monthly cycle +
/// alert threshold 75/80/90%), full-width save button.
class SetBudgetScreen extends StatefulWidget {
  /// Category pre-selected when opened from a specific budget card.
  /// Null → TOTAL budget mode (no category grid, saves the total limit).
  final String? initialCategoryId;

  const SetBudgetScreen({super.key, this.initialCategoryId});

  /// True when this screen edits the total monthly budget.
  bool get _isTotalMode => initialCategoryId == null;

  @override
  State<SetBudgetScreen> createState() => _SetBudgetScreenState();
}

class _SetBudgetScreenState extends State<SetBudgetScreen> {
  String? _selectedCategoryId;
  double _limit = 4000000;
  double _threshold = kDefaultWarnRatio;

  /// vi_VN grouping for the preset chips (design: `2.000.000`, no ₫).
  final NumberFormat _vnd = NumberFormat('#,##0', 'vi_VN');

  Map<String, double>? _limits;
  Map<String, double>? _thresholds;

  @override
  void initState() {
    super.initState();
    context.read<CategoryCubit>().loadByType('expense');
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    final limitKeys = prefs.getStringList(kCategoryBudgetKeysKey) ?? const [];
    final limits = <String, double>{};
    for (final id in limitKeys) {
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
      _limits = limits;
      _thresholds = thresholds;
      _selectedCategoryId = widget.initialCategoryId;
      if (widget.initialCategoryId != null) {
        _limit = limits[widget.initialCategoryId] ?? _limit;
        _threshold = thresholds[widget.initialCategoryId] ?? kDefaultWarnRatio;
      } else {
        // TOTAL mode: preload the saved total limit and its threshold.
        _limit = prefs.getDouble(kMonthlyBudgetKey) ?? kDefaultMonthlyBudget;
        _threshold = prefs.getDouble(kTotalThresholdKey) ?? kDefaultWarnRatio;
      }
    });
  }

  void _selectCategory(CategoryModel category) {
    setState(() {
      _selectedCategoryId = category.id;
      _limit = _limits?[category.id] ?? _limit;
      _threshold = _thresholds?[category.id] ?? kDefaultWarnRatio;
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();

    if (widget._isTotalMode) {
      // TOTAL mode — persist the total limit and its own threshold.
      await prefs.setDouble(kMonthlyBudgetKey, _limit);
      await prefs.setDouble(kTotalThresholdKey, _threshold);
    } else {
      final categoryId = _selectedCategoryId;
      if (categoryId == null) return;
      await prefs.setDouble(categoryBudgetKey(categoryId), _limit);
      await prefs.setDouble(categoryThresholdKey(categoryId), _threshold);

      final limitKeys = prefs.getStringList(kCategoryBudgetKeysKey) ?? const [];
      if (!limitKeys.contains(categoryId)) {
        await prefs.setStringList(kCategoryBudgetKeysKey, [
          ...limitKeys,
          categoryId,
        ]);
      }
      final thresholdKeys =
          prefs.getStringList(kCategoryThresholdKeysKey) ?? const [];
      if (!thresholdKeys.contains(categoryId)) {
        await prefs.setStringList(kCategoryThresholdKeysKey, [
          ...thresholdKeys,
          categoryId,
        ]);
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã lưu hạn mức ${formatCurrency(_limit)} — '
          'cảnh báo khi đạt ${(_threshold * 100).round()}%',
        ),
      ),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final isTotal = widget._isTotalMode;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _buildHeader(context, theme),
            const SizedBox(height: 16),
            // Category grid only applies when editing a single category —
            // the total budget has no category to pick.
            if (!isTotal) ...[
              _buildCategorySection(context, theme),
              const SizedBox(height: 16),
            ],
            _buildLimitCard(context, theme),
            const SizedBox(height: 16),
            _buildSettingsCard(context, theme),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: (isTotal || _selectedCategoryId != null)
                  ? _save
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Lưu hạn mức',
                style: theme.textTheme.labelLarge!.copyWith(
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ),
          ],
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
            widget._isTotalMode ? 'Đặt hạn mức tổng' : 'Đặt hạn mức chi tiêu',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: 40),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Category grid — 2 columns, single-select, selected = surfaceVariant
  // ------------------------------------------------------------------
  Widget _buildCategorySection(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(
            'Danh mục áp dụng',
            style: theme.textTheme.labelMedium!.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        BlocBuilder<CategoryCubit, CategoryState>(
          builder: (context, state) {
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
                        context.read<CategoryCubit>().loadByType('expense'),
                    child: const Text('Thử lại'),
                  ),
                ],
              );
            }
            final categories = state is CategoryLoaded
                ? state.categories
                : <CategoryModel>[];
            if (categories.isEmpty) {
              return Text('Chưa có danh mục', style: theme.textTheme.bodySmall);
            }
            // Auto-select the first category once categories arrive and the
            // current selection is empty or no longer valid (e.g. a stale
            // initialCategoryId), so Save is never permanently disabled.
            final selectionValid = categories.any(
              (c) => c.id == _selectedCategoryId,
            );
            if (!selectionValid) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !selectionValid) {
                  _selectCategory(categories.first);
                }
              });
            }

            return GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 3.4,
              children: [
                for (final category in categories)
                  _CategorySelectTile(
                    category: category,
                    selected: _selectedCategoryId == category.id,
                    onTap: () => _selectCategory(category),
                    selectedBackground: tokens.surfaceVariant,
                    unselectedBackground: tokens.surfaceLowest,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Limit card — label row, big amount, slider, preset chips
  // ------------------------------------------------------------------
  Widget _buildLimitCard(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    final spent = _selectedSpent;
    final minLimit = widget._isTotalMode ? _kTotalMinLimit : _kMinLimit;
    final maxLimit = widget._isTotalMode ? _kTotalMaxLimit : _kMaxLimit;
    final step = widget._isTotalMode ? _kTotalStep : _kStep;

    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget._isTotalMode
                    ? 'Tổng hạn mức tháng ${DateTime.now().month}'
                    : 'Hạn mức tháng ${DateTime.now().month}',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                'Đã chi: ${formatCurrency(spent)}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'Hạn mức: ${formatCurrency(_limit)} đồng',
            child: Text(
              formatCurrency(_limit),
              style: theme.textTheme.displayMedium,
            ),
          ),
          const SizedBox(height: 8),
          // Thin native-range-style slider (design input[type=range]):
          // 4px track, 10px thumb, no value bubble — the big amount above
          // is the live readout.
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: colorScheme.primary,
              inactiveTrackColor: tokens.surfaceHigh,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
              thumbColor: colorScheme.primary,
              overlayColor: colorScheme.primary.withValues(alpha: 0.12),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
              valueIndicatorColor: Colors.transparent,
            ),
            child: Slider(
              value: _limit.clamp(minLimit, maxLimit),
              min: minLimit,
              max: maxLimit,
              divisions: ((maxLimit - minLimit) / step).round(),
              onChanged: (value) => setState(() => _limit = value),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget._isTotalMode ? '1 tr' : '1 tr',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                widget._isTotalMode ? '30 tr' : '10 tr',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // Design chips show plain grouped numbers, no currency suffix.
              for (final preset
                  in widget._isTotalMode ? _kTotalPresets : _kPresets)
                ActionChip(
                  label: Text(
                    _vnd.format(preset),
                    style: theme.textTheme.labelMedium,
                  ),
                  backgroundColor: _limit == preset
                      ? tokens.surfaceVariant
                      : tokens.surfaceLow,
                  side: BorderSide(color: colorScheme.outlineVariant),
                  onPressed: () => setState(() => _limit = preset),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Settings card — monthly cycle + alert threshold 75/80/90
  // ------------------------------------------------------------------
  Widget _buildSettingsCard(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cycle row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Chu kỳ lặp lại', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Tự động đặt lại vào ngày 1',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: tokens.surfaceLow,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Text('Hàng tháng', style: theme.textTheme.labelMedium),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 12),
          // Alert threshold
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Cảnh báo khi đạt ngưỡng',
                style: theme.textTheme.labelLarge,
              ),
              Text(
                '${(_threshold * 100).round()}%',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final choice in _kThresholdChoices) ...[
                Expanded(
                  child: _ThresholdButton(
                    label: '${(choice * 100).round()}%',
                    selected: _threshold == choice,
                    selectedBackground: tokens.surfaceVariant,
                    unselectedBackground: tokens.surfaceLow,
                    onTap: () => setState(() => _threshold = choice),
                  ),
                ),
                if (choice != _kThresholdChoices.last) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  double get _selectedSpent {
    final state = context.watch<TransactionBloc>().state;
    if (state is! TransactionLoaded) return 0;
    return _spentFor(state.transactions, _selectedCategoryId);
  }

  static double _spentFor(
    List<TransactionModel> transactions,
    String? categoryId,
  ) {
    if (categoryId == null) return 0;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 1);
    return transactions
        .where(
          (t) =>
              t.type == 'expense' &&
              t.categoryId == categoryId &&
              !t.transactionDate.isBefore(start) &&
              t.transactionDate.isBefore(end),
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }
}

// ----------------------------------------------------------------------
// Category select tile — icon + label, selected = surfaceVariant
// ----------------------------------------------------------------------
class _CategorySelectTile extends StatelessWidget {
  final CategoryModel category;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedBackground;
  final Color unselectedBackground;

  const _CategorySelectTile({
    required this.category,
    required this.selected,
    required this.onTap,
    required this.selectedBackground,
    required this.unselectedBackground,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? selectedBackground : unselectedBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  category.iconData,
                  size: 20,
                  color: selected
                      ? tokens.expense
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    category.name,
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: selected
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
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
// Threshold button — 75% / 80% / 90% single-select
// ----------------------------------------------------------------------
class _ThresholdButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color selectedBackground;
  final Color unselectedBackground;
  final VoidCallback onTap;

  const _ThresholdButton({
    required this.label,
    required this.selected,
    required this.selectedBackground,
    required this.unselectedBackground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? selectedBackground : unselectedBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: Text(
                label,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: selected
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
