import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../blocs/transaction/transaction_bloc.dart';
import '../models/transaction_model.dart';
import '../theme/app_theme.dart';
import 'month_picker_dialog.dart';

/// Number formatting — `14.850.000 ₫` (vi_VN grouping + ₫ suffix),
/// matching design.html's tabular-nums amounts.
final NumberFormat _vnd = NumberFormat.decimalPattern('vi');

String formatCurrency(double amount) => '${_vnd.format(amount.round())} ₫';

/// Source Code Pro style for numeric amounts (design token `mono-*`).
TextStyle monoStyle(BuildContext context, double fontSize) {
  final theme = Theme.of(context);
  return GoogleFonts.sourceCodePro(
    fontSize: fontSize,
    height: 22 / 16,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w600,
    color: theme.colorScheme.onSurface,
  );
}

/// Tappable "Tháng M, YYYY" (or "Tất cả giao dịch") header control. Opens
/// the shared month picker designed in `giaodien/chonthang.html`, so month
/// filtering has one interaction pattern across all tab screens.
///
/// When [onPicked] is null, a placeholder snackbar tells the user that
/// filtering is not wired up yet.
class MonthPickerLabel extends StatelessWidget {
  final String label;

  /// Whether the dialog opens in all-time mode ("Tất cả giao dịch" active).
  final bool initialAllTime;
  final ValueChanged<MonthPickerResult>? onPicked;

  const MonthPickerLabel({
    super.key,
    required this.label,
    this.initialAllTime = false,
    this.onPicked,
  });

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showMonthPickerDialog(
      context: context,
      initialMonth: DateTime(now.year, now.month),
      initialAllTime: initialAllTime,
    );
    if (picked == null || !context.mounted) return;

    final callback = onPicked;
    if (callback != null) {
      callback(picked);
      return;
    }

    final message = switch (picked) {
      MonthPickerAllTime() => 'Đã chọn Tất cả giao dịch — bộ lọc sẽ sớm ra mắt',
      MonthPickerMonth(:final month) =>
        'Đã chọn Tháng ${month.month}, ${month.year} — '
            'bộ lọc theo tháng sẽ sớm ra mắt',
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => _pick(context),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Truncate instead of overflowing the header row at large
              // accessibility text scales (layout.md: survive the largest
              // sizes with hierarchy intact).
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.headlineMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.expand_more,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Maps a [MonthPickerResult] onto the shared transaction filter: a month
/// selects it, "Tất cả giao dịch" clears the month filter.
void dispatchMonthFilter(BuildContext context, MonthPickerResult result) {
  final bloc = context.read<TransactionBloc>();
  switch (result) {
    case MonthPickerAllTime():
      bloc.add(const SelectAllTransactions());
    case MonthPickerMonth(:final month):
      bloc.add(SelectTransactionMonth(month: month));
  }
}

/// Small leading avatar: 28–36px circle on surfaceContainerLow with an icon
/// tinted by [color] (design's income/expense transaction icons).
class DesignIconAvatar extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const DesignIconAvatar({
    super.key,
    required this.icon,
    required this.color,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tokens.surfaceLow,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size * 0.55, color: color),
    );
  }
}

/// Base outlined card — design component `card-outlined`:
/// surfaceContainerLowest fill + 1px outlineVariant border + 12px radius.
class DesignCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const DesignCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DesignTokens.of(context).surfaceLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Hero balance card — "Số dư khả dụng" + optional daily-spend pill
/// + display amount (28px Plus Jakarta Sans).
class BalanceCard extends StatelessWidget {
  final String userName;
  final double balance;
  final double? dailyAllowance;

  const BalanceCard({
    super.key,
    required this.userName,
    required this.balance,
    this.dailyAllowance,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Số dư khả dụng',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (dailyAllowance != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surfaceLow,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '~${formatCurrency(dailyAllowance!)}/ngày',
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Semantics(
            label: 'Số dư khả dụng $userName: ${formatCurrency(balance)} đồng',
            child: Text(
              formatCurrency(balance),
              style: theme.textTheme.displayMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Two-column income / expense summary (design cards `card-income`
/// and `card-expense`).
class IncomeExpenseSummary extends StatelessWidget {
  final double income;
  final double expense;

  const IncomeExpenseSummary({
    super.key,
    required this.income,
    required this.expense,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    // IntrinsicHeight: both cards match the tallest one's height; plain
    // CrossAxisAlignment.stretch would pass infinite height constraints
    // when this Row sits inside a ListView (unbounded height).
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _SummaryCard(
              label: 'Thu nhập',
              amount: income,
              color: theme.colorScheme.secondary,
              icon: Icons.arrow_downward,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _SummaryCard(
              label: 'Chi tiêu',
              amount: expense,
              // Money color: fixed design red, NOT the accent — negative
              // amounts always read as red (user rule).
              color: tokens.expense,
              icon: Icons.arrow_upward,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  const _SummaryCard({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesignCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              DesignIconAvatar(icon: icon, color: color, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${amount >= 0 ? '+' : '-'}${formatCurrency(amount.abs())}',
              style: monoStyle(context, 16).copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Budget progress card — "Ngân sách tháng 12 · 62% đã dùng" + track bar
/// + spent/limit row (design `card-budget`).
class BudgetCard extends StatelessWidget {
  final double spent;
  final double limit;
  final VoidCallback? onTap;

  const BudgetCard({
    super.key,
    required this.spent,
    required this.limit,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final percent = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
    final percentLabel = limit > 0 ? (spent / limit * 100).round() : 0;
    final now = DateTime.now();
    final monthLabel = 'Tháng ${now.month}';

    return DesignCard(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Ngân sách $monthLabel',
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  '$percentLabel% đã dùng',
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(
              label:
                  'Ngân sách $monthLabel đã dùng $percentLabel%, '
                  'chi ${formatCurrency(spent)} trên hạn mức '
                  '${formatCurrency(limit)}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: percent,
                  minHeight: 8,
                  backgroundColor: tokens.surfaceHigh,
                  valueColor: AlwaysStoppedAnimation(theme.colorScheme.primary),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Đã chi ${formatCurrency(spent)}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  'Hạn mức ${formatCurrency(limit)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Section header with optional trailing action — "Giao dịch gần đây /
/// Xem tất cả".
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: theme.textTheme.titleMedium),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel!,
              style: theme.textTheme.labelMedium!.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
      ],
    );
  }
}

/// Transaction tile inside the two-line list card — leading category avatar,
/// description + "DanhMục • Thời gian" subline, mono signed amount.
class TransactionTile extends StatelessWidget {
  final TransactionModel transaction;
  final VoidCallback onTap;

  /// Overrides the subline text (e.g. 'Ăn uống • 08:15'). When null, falls
  /// back to the type + time subline used on the dashboard.
  final String? subtitle;

  /// Overrides the leading icon (e.g. the category's icon).
  final IconData? icon;

  /// Overrides the leading icon tint (e.g. the category's color).
  final Color? iconColor;

  const TransactionTile({
    super.key,
    required this.transaction,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final isIncome = transaction.type == 'income';
    final color = isIncome ? tokens.income : tokens.expense;
    final amountText = isIncome
        ? '+${formatCurrency(transaction.amount)}'
        : '-${formatCurrency(transaction.amount)}';
    final subline =
        subtitle ??
        '${isIncome ? 'Thu nhập' : 'Chi tiêu'} • '
            '${_formatTime(transaction.transactionDate)}';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            DesignIconAvatar(
              icon: icon ?? (isIncome ? Icons.payments : Icons.local_cafe),
              color: iconColor ?? color,
              size: 36,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.description ?? 'Không có mô tả',
                    style: theme.textTheme.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subline,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountText,
              style: monoStyle(context, 14).copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return DateFormat('HH:mm').format(date);
    final yesterday = today.subtract(const Duration(days: 1));
    if (day == yesterday) return 'Hôm qua';
    return '${date.day}/${date.month}';
  }
}

/// Filter chip row — design `chip-filter` / `chip-filter-selected`:
/// selected chip uses surfaceVariant background, unselected is white with a
/// border; no checkmarks.
class FilterChipRow extends StatelessWidget {
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  const FilterChipRow({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  static const labels = {
    'all': 'Tất cả',
    'expense': 'Chi tiêu',
    'income': 'Thu nhập',
  };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: labels.entries.map((entry) {
        final value = entry.key;
        final isSelected = selected.contains(value);
        return FilterChip(
          label: Text(entry.value),
          selected: isSelected,
          onSelected: (_) => onToggle(value),
          showCheckmark: false,
          labelPadding: const EdgeInsets.symmetric(horizontal: 12),
          visualDensity: VisualDensity.compact,
        );
      }).toList(),
    );
  }
}

/// Destination of the floating pill nav (design `list-interactive`).
enum NavDestination { transactions, reports, home, budget, settings }

/// Floating pill bottom navigation — 5 items in a rounded-full outlined
/// container (design `list-interactive`, revised): collapsed 40×52 icon
/// targets (the 40pt slot keeps five destinations on 360dp screens), an
/// expanded pill (icon + label, surfaceVariant background, primary tint)
/// marks the active tab, and a Settings item on the right.
///
/// Mounted ONCE in the router's app shell (StatefulShellRoute) — it never
/// remounts or re-animates when switching tabs. The shell supplies the
/// current destination and handles the tap.
class PillNavBar extends StatelessWidget {
  static const Map<NavDestination, (IconData, String)> _destinations = {
    NavDestination.transactions: (Icons.receipt_long, 'Giao dịch'),
    NavDestination.reports: (Icons.pie_chart, 'Báo cáo'),
    NavDestination.home: (Icons.home, 'Tổng quan'),
    NavDestination.budget: (Icons.account_balance_wallet, 'Ngân sách'),
    NavDestination.settings: (Icons.settings_outlined, 'Cài đặt'),
  };

  final NavDestination current;
  final ValueChanged<NavDestination> onDestinationSelected;

  const PillNavBar({
    super.key,
    required this.current,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: tokens.surfaceLowest,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        // justify-between (design): items keep their natural size —
        // 40px icon slots, one expanded pill — and the Row spreads the
        // LEFTOVER space evenly between them. The active pill therefore has
        // room to grow without being squeezed (no Expanded → no overflow).
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // The active item is the only flexible child, so it can shrink
            // on narrow screens while the collapsed icons keep their fixed
            // 40pt slots (no RenderFlex overflow at 360dp).
            for (final entry in _destinations.entries)
              if (entry.key == current)
                Flexible(
                  child: _NavItem(
                    icon: entry.value.$1,
                    label: entry.value.$2,
                    selected: true,
                    onTap: () => onDestinationSelected(entry.key),
                  ),
                )
              else
                _NavItem(
                  icon: entry.value.$1,
                  label: entry.value.$2,
                  selected: false,
                  onTap: () => onDestinationSelected(entry.key),
                ),
          ],
        ),
      ),
    );
  }
}

/// One nav tab. The SELECTED tab expands into the center pill (icon +
/// label on surfaceVariant, primary tint); unselected tabs collapse to a
/// 40×52 icon target — whichever tab is active, it always sits in the
/// middle of the bar with its name visible (design `list-interactive`).
class _NavItem extends StatelessWidget {
  /// The 52pt item height makes the bar substantially larger while the
  /// 40pt icon slot preserves the existing five-item layout on 360dp
  /// screens. This stays above HIG's 28pt minimum control size.
  static const double _itemHeight = 52;
  static const double _iconSlotSize = 40;
  static const double _iconSize = 24;

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);
    // Brand color: the accent (colorScheme.primary), NOT the money-red
    // token — nav tabs recolor with "Màu sắc chủ đạo".
    final color = selected ? colorScheme.primary : colorScheme.onSurfaceVariant;

    // NOTE: no Center wrapper here — with MainAxisAlignment.spaceBetween
    // each item sizes to its content; a Center inside the loose
    // bottomNavigationBar constraints would expand to full screen height.
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: _itemHeight,
          padding: EdgeInsets.only(left: 0, right: selected ? 12 : 0),
          decoration: BoxDecoration(
            color: selected ? tokens.surfaceVariant : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon centered inside its fixed 40px slot; the label
              // expands to its right.
              SizedBox(
                width: _iconSlotSize,
                height: _iconSlotSize,
                child: Center(
                  child: Icon(icon, size: _iconSize, color: color),
                ),
              ),
              // The label expands/collapses with the pill; AnimatedSize
              // slides it in and out instead of popping. The active item is
              // flexible, so a very narrow layout or large text scale will
              // ellipsize instead of overflowing the bar.
              Flexible(
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  alignment: Alignment.centerLeft,
                  child: selected
                      ? Text(
                          label,
                          style: theme.textTheme.labelLarge!.copyWith(
                            color: color,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
