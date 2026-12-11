import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// What the user confirmed in the custom month picker
/// (`giaodien/chonthang.html`).
sealed class MonthPickerResult {
  const MonthPickerResult();
}

/// A specific month was confirmed — [month] is the first day of it.
class MonthPickerMonth extends MonthPickerResult {
  final DateTime month;

  const MonthPickerMonth(this.month);

  @override
  bool operator ==(Object other) =>
      other is MonthPickerMonth && other.month == month;

  @override
  int get hashCode => month.hashCode;
}

/// "Tất cả giao dịch" was confirmed — show every transaction, ignoring the
/// month filter.
class MonthPickerAllTime extends MonthPickerResult {
  const MonthPickerAllTime();

  @override
  bool operator ==(Object other) => other is MonthPickerAllTime;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// Opens the custom month picker designed in `giaodien/chonthang.html`.
///
/// Returns the confirmed [MonthPickerResult], or `null` when dismissed.
Future<MonthPickerResult?> showMonthPickerDialog({
  required BuildContext context,
  required DateTime initialMonth,
  bool initialAllTime = false,
}) {
  return showDialog<MonthPickerResult>(
    context: context,
    builder: (_) => MonthPickerDialog(
      initialMonth: initialMonth,
      initialAllTime: initialAllTime,
    ),
  );
}

/// Modal month picker — `COMPONENT: modal-month-picker`.
///
/// Layout per design: 358px dialog, header with title + close, year
/// switcher, 3-column month grid, the full-width "Tất cả giao dịch"
/// all-time option, quick-jump row with the selected preview, and a
/// two-action footer. Selecting the all-time option clears the month
/// highlight; picking a month, changing the year or jumping to the current
/// month leaves all-time mode again.
class MonthPickerDialog extends StatefulWidget {
  final DateTime initialMonth;
  final bool initialAllTime;

  const MonthPickerDialog({
    super.key,
    required this.initialMonth,
    this.initialAllTime = false,
  });

  @override
  State<MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<MonthPickerDialog> {
  late int _selectedMonth = widget.initialMonth.month;
  late int _selectedYear = widget.initialMonth.year;
  late bool _isAllTime = widget.initialAllTime;

  void _changeYear(int delta) {
    setState(() {
      _selectedYear += delta;
      _isAllTime = false;
    });
  }

  void _jumpToCurrentMonth() {
    final now = DateTime.now();
    setState(() {
      _selectedMonth = now.month;
      _selectedYear = now.year;
      _isAllTime = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: double.maxFinite,
        constraints: const BoxConstraints(maxWidth: 358),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.surfaceLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context),
            const SizedBox(height: 16),
            _buildYearSwitcher(context),
            const SizedBox(height: 16),
            _buildMonthGrid(context),
            const SizedBox(height: 16),
            _buildAllTimeButton(context),
            const SizedBox(height: 16),
            _buildQuickJumpRow(context),
            const SizedBox(height: 16),
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Row(
      children: [
        Expanded(child: Text('Chọn tháng', style: theme.textTheme.titleMedium)),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close, size: 18),
          tooltip: 'Đóng',
          style: IconButton.styleFrom(
            backgroundColor: tokens.surfaceLow,
            foregroundColor: colorScheme.onSurfaceVariant,
            fixedSize: const Size(32, 32),
            minimumSize: const Size(32, 32),
            maximumSize: const Size(32, 32),
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
          ),
        ),
      ],
    );
  }

  Widget _buildYearSwitcher(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tokens.surfaceLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          _IconPickerButton(
            icon: Icons.chevron_left,
            semanticLabel: 'Năm trước',
            onPressed: () => _changeYear(-1),
          ),
          Expanded(
            child: Center(
              child: Text(
                '$_selectedYear',
                style: theme.textTheme.headlineMedium!.copyWith(
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          _IconPickerButton(
            icon: Icons.chevron_right,
            semanticLabel: 'Năm sau',
            onPressed: () => _changeYear(1),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthGrid(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.4,
      children: [
        for (var month = 1; month <= 12; month++)
          _MonthCell(
            label: 'Thg $month',
            selected: !_isAllTime && month == _selectedMonth,
            onTap: () => setState(() {
              _isAllTime = false;
              _selectedMonth = month;
            }),
          ),
      ],
    );
  }

  /// Full-width "Tất cả giao dịch" option — `#select-all-time` in the
  /// design. Selected state mirrors the month cells: primary background.
  Widget _buildAllTimeButton(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: _isAllTime,
      child: Material(
        color: _isAllTime ? colorScheme.primary : colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: _isAllTime
                ? colorScheme.primary
                : colorScheme.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: () => setState(() => _isAllTime = true),
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.all_inclusive,
                  size: 18,
                  color: _isAllTime
                      ? colorScheme.onPrimary
                      : colorScheme.onSurface,
                ),
                const SizedBox(width: 4),
                Text(
                  'Tất cả giao dịch',
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: _isAllTime
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickJumpRow(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        _PillButton(
          icon: Icons.today,
          label: 'Tháng hiện tại',
          onTap: _jumpToCurrentMonth,
          foreground: colorScheme.secondary,
        ),
        const Spacer(),
        Flexible(
          child: Text(
            _isAllTime
                ? 'Tất cả giao dịch'
                : 'Tháng $_selectedMonth, $_selectedYear',
            style: theme.textTheme.bodySmall!.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Container(
      padding: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _FooterButton(
              label: 'Hủy',
              onTap: () => Navigator.of(context).pop(),
              background: tokens.surfaceLowest,
              border: colorScheme.outlineVariant,
              foreground: colorScheme.onSurface,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _FooterButton(
              label: 'Chọn tháng',
              onTap: () => Navigator.of(context).pop(
                _isAllTime
                    ? const MonthPickerAllTime()
                    : MonthPickerMonth(DateTime(_selectedYear, _selectedMonth)),
              ),
              background: colorScheme.primary,
              foreground: colorScheme.onPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular 36pt icon button used for the year switcher.
class _IconPickerButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback onPressed;

  const _IconPickerButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: semanticLabel,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        style: IconButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          fixedSize: const Size(36, 36),
          minimumSize: const Size(36, 36),
          maximumSize: const Size(36, 36),
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
        ),
      ),
    );
  }
}

/// A single selectable month tile in the 3-column grid.
class _MonthCell extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MonthCell({
    required this.label,
    required this.selected,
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
        color: selected ? colorScheme.primary : colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: selected ? colorScheme.primary : colorScheme.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact "Tháng hiện tại" action.
class _PillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color foreground;

  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Semantics(
      button: true,
      child: Material(
        color: tokens.surfaceLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: foreground),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: foreground,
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

/// Footer action button used for "Hủy" and "Chọn tháng".
class _FooterButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Color background;
  final Color foreground;
  final Color? border;

  const _FooterButton({
    required this.label,
    required this.onTap,
    required this.background,
    required this.foreground,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: border == null ? BorderSide.none : BorderSide(color: border!),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          child: Text(
            label,
            style: theme.textTheme.labelLarge!.copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}
