import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../models/transaction_model.dart';
import '../routing/shell_nav_observer.dart';
import '../theme/app_theme.dart';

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

/// Hero balance card — "Số dư khả dụng" + display amount (28px Plus
/// Jakarta Sans).
class BalanceCard extends StatelessWidget {
  final String userName;
  final double balance;

  const BalanceCard({super.key, required this.userName, required this.balance});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Số dư khả dụng',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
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
                  // The total budget equals the recorded income — no month
                  // scope anymore.
                  'Tổng ngân sách',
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
                  'Tổng ngân sách đã dùng $percentLabel%, '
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

  /// value → label. Defaults to the dashboard's type filters; other
  /// screens can pass their own map.
  final Map<String, String> labels;

  const FilterChipRow({
    super.key,
    required this.selected,
    required this.onToggle,
    this.labels = defaultLabels,
  });

  static const Map<String, String> defaultLabels = {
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
enum NavDestination { transactions, reports, home, debts, settings }

/// Floating pill bottom navigation — 5 icon-only items in a rounded-full
/// outlined container (design `list-interactive`, revised). The ACTIVE tab
/// is emphasized by SIZE, not a label: a 48pt filled circle with a 28pt
/// primary-tinted icon, while inactive tabs stay at 40pt with a 22pt muted
/// icon. Labels are announced to screen readers via Semantics only.
///
/// Mounted ONCE in the router's app shell (StatefulShellRoute) — it never
/// remounts or re-animates when switching tabs. The shell supplies the
/// current destination and handles the tap.
class PillNavBar extends StatelessWidget {
  static const Map<NavDestination, (IconData, String)> _destinations = {
    NavDestination.transactions: (Icons.receipt_long, 'Giao dịch'),
    NavDestination.reports: (Icons.pie_chart, 'Báo cáo'),
    NavDestination.home: (Icons.home, 'Tổng quan'),
    NavDestination.debts: (Icons.menu_book, 'Sổ nợ'),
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
        // 8pt horizontal inset keeps the end items — and especially the
        // 48pt active circle when the first/last tab is selected — clearly
        // separated from the pill's outline border (6pt vertical + 2pt
        // circle inset gives the circle the same 8pt clearance top/bottom).
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: tokens.surfaceLowest,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        // spaceBetween (design): every item is a fixed icon slot — 40pt
        // inactive, 48pt active — and the Row spreads the leftover space
        // evenly. The active circle therefore grows without squeezing the
        // others (no flexible children → no RenderFlex overflow).
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final entry in _destinations.entries)
              _NavItem(
                icon: entry.value.$1,
                label: entry.value.$2,
                selected: entry.key == current,
                onTap: () => onDestinationSelected(entry.key),
              ),
          ],
        ),
      ),
    );
  }
}

/// The tab bar of the app shell.
///
/// It renders the floating [PillNavBar] and hides it while a full-screen
/// sub page covers the shell — the bar slides down and fades out when the
/// user enters a form (add debt, add expense) and slides back in when they
/// return. The movement is short and purposeful (motion.md) and is skipped
/// when the OS asks for reduced motion.
///
/// The widget listens to the shell's route through [shellRouteObserver]:
/// `didPushNext` fires when a full-screen page is pushed on top of the
/// shell, `didPopNext` when that page is popped and the shell shows up
/// again.
class ShellNavBar extends StatefulWidget {
  final NavDestination current;
  final ValueChanged<NavDestination> onDestinationSelected;

  const ShellNavBar({
    super.key,
    required this.current,
    required this.onDestinationSelected,
  });

  @override
  State<ShellNavBar> createState() => _ShellNavBarState();
}

class _ShellNavBarState extends State<ShellNavBar> with RouteAware {
  /// Whether a full-screen page currently covers the shell.
  bool _covered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell lives in the root navigator — the same one the observer is
    // attached to, so the two talk to each other.
    final route = ModalRoute.of(context);
    if (route is PageRoute<void>) {
      shellRouteObserver.unsubscribe(this);
      shellRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    // A full-screen page was pushed on top of the shell — the bar leaves.
    if (!mounted) return;
    setState(() => _covered = true);
  }

  @override
  void didPopNext() {
    // The page on top was popped — the shell is current again.
    if (!mounted) return;
    setState(() => _covered = false);
  }

  @override
  void dispose() {
    shellRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);
    const curve = Curves.easeOutCubic;

    return AnimatedSlide(
      offset: _covered ? const Offset(0, 1) : Offset.zero,
      duration: duration,
      curve: curve,
      child: AnimatedOpacity(
        opacity: _covered ? 0 : 1,
        duration: duration,
        curve: curve,
        child: PillNavBar(
          current: widget.current,
          onDestinationSelected: widget.onDestinationSelected,
        ),
      ),
    );
  }
}

/// One nav tab — icon-only in both states. The SELECTED tab grows into a
/// 48pt filled circle (28pt icon, primary tint on surfaceVariant); inactive
/// tabs stay at 40pt (22pt icon, muted tint). The label is never drawn —
/// it exists only for screen readers (HIG: icon-only controls need a text
/// label for accessibility).
class _NavItem extends StatelessWidget {
  /// 52pt row keeps the bar's footprint; slots are 40pt (inactive) and
  /// 48pt (active) — both above HIG's 28pt minimum control size.
  static const double _itemHeight = 52;
  static const double _inactiveSlotSize = 40;
  static const double _activeSlotSize = 48;
  static const double _activeIconSize = 28;
  static const double _inactiveIconSize = 22;

  final IconData icon;

  /// Screen-reader label only — never rendered visually.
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

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: selected ? _activeSlotSize : _inactiveSlotSize,
          height: _itemHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? tokens.surfaceVariant : Colors.transparent,
            shape: BoxShape.circle,
          ),
          // One icon drawn at the active size; AnimatedScale shrinks it for
          // the inactive state so the grow/shrink transition is smooth.
          child: AnimatedScale(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            scale: selected ? 1.0 : _inactiveIconSize / _activeIconSize,
            child: Icon(icon, size: _activeIconSize, color: color),
          ),
        ),
      ),
    );
  }
}
