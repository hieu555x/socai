import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/transaction_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/month_picker_dialog.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Fallback segment colors for donut segments without a category color
/// (design palette). Slot 0 is filled dynamically with the active accent.
Color _segmentColor(BuildContext context, int index) {
  const statics = [
    Color(0xFF0F6A65), // secondary teal
    Color(0xFFB45309), // warning amber
    Color(0xFF8A716D), // outline gray
  ];
  if (index == 0) {
    // First (largest) segment takes the active accent color.
    return Theme.of(context).colorScheme.primary;
  }
  return statics[(index - 1).clamp(0, statics.length - 1)];
}

/// Reports screen — "Báo cáo chi tiêu" (design code.html).
///
/// Layout per design: shared shell header, Chi tiêu/Thu nhập toggle with a
/// month-over-month delta badge, donut "Cơ cấu chi tiêu" with center total
/// and per-category percentage rows, weekly "Chi tiêu theo ngày" bar chart
/// with per-day average, pill nav with the Reports tab active.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ReportsView();
  }
}

class _ReportsView extends StatefulWidget {
  const _ReportsView();

  @override
  State<_ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<_ReportsView> {
  /// Last state carrying data/error, so a bare [TransactionLoading] never
  /// blanks the reports.
  TransactionState? _lastRelevantState;
  String _type = 'expense'; // 'expense' | 'income'

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            BlocBuilder<TransactionBloc, TransactionState>(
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
                  return _ReportsError(error: error);
                }

                return _ReportsContent(
                  transactions: transactions,
                  selectedMonth: selectedMonth,
                  showAllTime: showAllTime,
                  type: _type,
                  onTypeChanged: (t) => setState(() => _type = t),
                  onMonthPicked: (result) =>
                      dispatchMonthFilter(context, result),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Content
// ----------------------------------------------------------------------
class _ReportsContent extends StatelessWidget {
  final List<TransactionModel> transactions;
  final DateTime? selectedMonth;

  /// True when the "Tất cả giao dịch" filter is active — the charts cover
  /// every transaction and the month-over-month delta badge is hidden.
  final bool showAllTime;
  final String type;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<MonthPickerResult> onMonthPicked;

  const _ReportsContent({
    required this.transactions,
    required this.selectedMonth,
    required this.showAllTime,
    required this.type,
    required this.onTypeChanged,
    required this.onMonthPicked,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final month = selectedMonth ?? DateTime(now.year, now.month);
    final monthLabel = showAllTime
        ? 'Tất cả giao dịch'
        : 'Tháng ${month.month}, ${month.year}';

    // Selected month + previous month figures for the delta badge.
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 1);
    final prevStart = DateTime(month.year, month.month - 1, 1);

    double totalIn(DateTime from, DateTime to) => transactions
        .where(
          (t) =>
              t.type == type &&
              !t.transactionDate.isBefore(from) &&
              t.transactionDate.isBefore(to),
        )
        .fold(0.0, (sum, t) => sum + t.amount);

    // The month-over-month delta only makes sense for a single month.
    String? deltaLabel;
    if (!showAllTime) {
      final current = totalIn(monthStart, monthEnd);
      final previous = totalIn(prevStart, monthStart);
      final delta = previous > 0
          ? ((current - previous) / previous * 100).round()
          : null;
      final prevMonthName = 'T${month.month - 1 == 0 ? 12 : month.month - 1}';
      deltaLabel = delta == null
          ? '— so với $prevMonthName'
          : '${delta >= 0 ? '+' : ''}$delta% so với $prevMonthName';
    }

    final monthTransactions = showAllTime
        ? transactions.where((t) => t.type == type).toList()
        : transactions
              .where(
                (t) =>
                    t.type == type &&
                    !t.transactionDate.isBefore(monthStart) &&
                    t.transactionDate.isBefore(monthEnd),
              )
              .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
      children: [
        _ShellHeader(
          monthLabel: monthLabel,
          initialAllTime: showAllTime,
          onMonthPicked: onMonthPicked,
        ),
        const SizedBox(height: 16),
        // Period & type toggle + MoM delta badge
        Row(
          children: [
            Semantics(
              label: 'Loại báo cáo',
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: DesignTokens.of(context).surfaceLowest,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TypeChip(
                      label: 'Chi tiêu',
                      selected: type == 'expense',
                      onTap: () => onTypeChanged('expense'),
                    ),
                    _TypeChip(
                      label: 'Thu nhập',
                      selected: type == 'income',
                      onTap: () => onTypeChanged('income'),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            if (deltaLabel != null)
              Text(
                deltaLabel,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _DonutCard(
          title: type == 'expense' ? 'Cơ cấu chi tiêu' : 'Cơ cấu thu nhập',
          transactions: monthTransactions,
          accent: type == 'expense'
              ? theme.colorScheme.primary
              : theme.colorScheme.secondary,
          emptyText: showAllTime
              ? 'Chưa có giao dịch nào'
              : 'Chưa có giao dịch nào trong tháng này',
        ),
        const SizedBox(height: 16),
        _WeeklyTrendCard(
          title: type == 'expense'
              ? 'Chi tiêu theo ngày'
              : 'Thu nhập theo ngày',
          transactions: monthTransactions,
          accent: type == 'expense'
              ? theme.colorScheme.primary
              : theme.colorScheme.secondary,
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Shell header (same language as the history screen)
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
// Type chip — single-select pill (design toggle)
// ----------------------------------------------------------------------
class _TypeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TypeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? tokens.surfaceVariant : tokens.surfaceLowest,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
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
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Donut card — donut + center total + percentage rows
// ----------------------------------------------------------------------
class _DonutCard extends StatelessWidget {
  final String title;
  final List<TransactionModel> transactions;
  final Color accent;

  /// Empty-state copy; differs between month scope and all-time scope.
  final String emptyText;

  const _DonutCard({
    required this.title,
    required this.transactions,
    required this.accent,
    this.emptyText = 'Chưa có giao dịch nào trong tháng này',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final byCategory = <String, (double, CategoryInfo)>{};
    for (final t in transactions) {
      final key = t.categoryId ?? 'other';
      final info = CategoryInfo(
        name: t.category?.name ?? (key == 'other' ? 'Khác' : 'Danh mục'),
        color: t.category?.colorValue,
      );
      final existing = byCategory[key];
      byCategory[key] = existing == null
          ? (t.amount, info)
          : (existing.$1 + t.amount, existing.$2);
    }
    final entries = byCategory.entries.toList()
      ..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    final total = entries.fold(0.0, (s, e) => s + e.value.$1);

    final shortTotal = total >= 1e9
        ? '${(total / 1e9).toStringAsFixed(1)} tỷ'
        : total >= 1e6
        ? '${(total / 1e6).toStringAsFixed(2)} tr'
        : formatCurrency(total);

    final segments = <_Segment>[
      for (var i = 0; i < entries.length; i++)
        _Segment(
          value: entries[i].value.$1,
          color: entries[i].value.$2.color ?? _segmentColor(context, i),
        ),
    ];

    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              Text(
                '-${formatCurrency(total)}',
                style: monoStyle(context, 14).copyWith(color: accent),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              width: 176,
              height: 176,
              child: Semantics(
                label: total > 0
                    ? 'Biểu đồ tròn $title, tổng ${formatCurrency(total)} đồng'
                    : 'Chưa có dữ liệu cho $title trong tháng này',
                excludeSemantics: true,
                child: total > 0
                    ? CustomPaint(
                        painter: _DonutPainter(segments: segments),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Tổng chi',
                                style: theme.textTheme.bodySmall,
                              ),
                              Text(shortTotal, style: monoStyle(context, 16)),
                            ],
                          ),
                        ),
                      )
                    : const _EmptyDonut(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (entries.isNotEmpty)
            Column(
              children: [
                for (var i = 0; i < entries.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: segments[i].color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entries[i].value.$2.name,
                            style: theme.textTheme.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(entries[i].value.$1 / total * 100).round()}%',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          formatCurrency(entries[i].value.$1),
                          style: monoStyle(context, 13),
                        ),
                      ],
                    ),
                  ),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(emptyText, style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// Name + optional brand color of a category, carried alongside its total.
class CategoryInfo {
  final String name;
  final Color? color;

  const CategoryInfo({required this.name, this.color});
}

class _Segment {
  final double value;
  final Color color;

  const _Segment({required this.value, required this.color});
}

class _DonutPainter extends CustomPainter {
  final List<_Segment> segments;

  _DonutPainter({required this.segments});

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.segments != segments;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final stroke = 14.0 * (size.width / 176); // scale stroke with size

    final trackPaint = Paint()
      ..color = DesignTokens.fallback.surfaceContainer
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius - stroke / 2, trackPaint);

    final total = segments.fold(0.0, (s, e) => s + e.value);
    var start = -math.pi / 2; // 12 o'clock, like the design's -rotate-90
    const gap = 0.02; // radians between segments
    for (final seg in segments) {
      if (seg.value <= 0) continue;
      final sweep = 2 * math.pi * (seg.value / total);
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - stroke / 2),
        start + gap / 2,
        math.max(0.0, sweep - gap),
        false,
        paint,
      );
      start += sweep;
    }
  }
}

// ----------------------------------------------------------------------
// Weekly trend — 7 columns, max day highlighted in accent
// ----------------------------------------------------------------------
class _WeeklyTrendCard extends StatelessWidget {
  final String title;
  final List<TransactionModel> transactions;
  final Color accent;

  const _WeeklyTrendCard({
    required this.title,
    required this.transactions,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);

    // Last 7 days, oldest → newest; labels derived from real dates.
    final now = DateTime.now();
    final days = List.generate(7, (i) {
      final d = now.subtract(Duration(days: 6 - i));
      return DateTime(d.year, d.month, d.day);
    });
    final perDay = List.filled(7, 0.0);
    for (final t in transactions) {
      final d = t.transactionDate;
      final day = DateTime(d.year, d.month, d.day);
      final index = days.indexOf(day);
      if (index >= 0) perDay[index] += t.amount;
    }
    final max = perDay.fold(0.0, math.max);
    final activeDays = perDay.where((v) => v > 0).length;
    final average = activeDays == 0
        ? 0.0
        : perDay.fold(0.0, (s, v) => s + v) / activeDays;

    const labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              Text(
                'TB ${formatCurrency(average)}/ngày',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 128,
            child: Semantics(
              label:
                  'Biểu đồ chi tiêu 7 ngày gần nhất, '
                  'trung bình ${formatCurrency(average)} mỗi ngày',
              excludeSemantics: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: _TrendBar(
                        heightFraction: max > 0 ? perDay[i] / max : 0,
                        label: labels[days[i].weekday - 1],
                        highlighted: perDay[i] > 0 && perDay[i] == max,
                        barColor: accent,
                        trackColor: tokens.surfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendBar extends StatelessWidget {
  final double heightFraction;
  final String label;
  final bool highlighted;
  final Color barColor;
  final Color trackColor;

  const _TrendBar({
    required this.heightFraction,
    required this.label,
    required this.highlighted,
    required this.barColor,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: heightFraction.clamp(0.0, 1.0),
                child: Container(
                  width: 20,
                  decoration: BoxDecoration(
                    color: highlighted ? barColor : trackColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: theme.textTheme.bodySmall!.copyWith(
              color: highlighted
                  ? theme.colorScheme.onSurface
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: highlighted ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Empty donut placeholder
// ----------------------------------------------------------------------
class _EmptyDonut extends StatelessWidget {
  const _EmptyDonut();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: DesignTokens.of(context).surfaceHigh,
          width: 14,
        ),
      ),
      child: Center(child: Text('—', style: monoStyle(context, 16))),
    );
  }
}

// ----------------------------------------------------------------------
// Error view
// ----------------------------------------------------------------------
class _ReportsError extends StatelessWidget {
  final String error;

  const _ReportsError({required this.error});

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
              'Không thể tải báo cáo',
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
