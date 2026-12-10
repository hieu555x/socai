import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'dashboard_widgets.dart';

/// Branded skeleton loading views.
///
/// Per HIG `loading.md › Best practices`: "Show something as soon as
/// possible... showing placeholder text, graphics, or animations as content
/// loads, replacing these elements as content becomes available". Skeletons
/// mirror the real layout so the page appears to assemble itself instead of
/// swapping in from a bare spinner.
///
/// Animations respect the OS reduce-motion setting
/// (`MediaQuery.disableAnimations`) — boxes render static when it is on.

/// Repeating fade pulse wrapper shared by every skeleton screen.
class SkeletonPulse extends StatefulWidget {
  final WidgetBuilder builder;

  const SkeletonPulse({super.key, required this.builder});

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reduced motion: render the static placeholder, no pulse.
    if (MediaQuery.of(context).disableAnimations) {
      return widget.builder(context);
    }
    return FadeTransition(
      opacity: Tween<double>(
        begin: 0.45,
        end: 0.95,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: widget.builder(context),
    );
  }
}

/// A rounded placeholder block on the high container surface.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: DesignTokens.of(context).surfaceHigh,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// A circle avatar placeholder.
class SkeletonCircle extends StatelessWidget {
  final double size;

  const SkeletonCircle({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return SkeletonBox(width: size, height: size, radius: size / 2);
  }
}

/// Full dashboard-shaped skeleton: greeting, balance card, two summary
/// cards, budget bar, filter chips and three transaction rows.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải tổng quan, vui lòng chờ',
      excludeSemantics: true,
      child: SkeletonPulse(
        builder: (context) => ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
          children: [
            // Greeting row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SkeletonBox(width: 90, height: 12, radius: 6),
                      SizedBox(height: 8),
                      SkeletonBox(width: 160, height: 22, radius: 8),
                    ],
                  ),
                ),
                SkeletonBox(width: 110, height: 34, radius: 999),
              ],
            ),
            const SizedBox(height: 16),
            // Balance card
            DesignCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  SkeletonBox(width: 110, height: 12, radius: 6),
                  SizedBox(height: 10),
                  SkeletonBox(width: 200, height: 30, radius: 8),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Income / expense pair
            Row(
              children: [
                Expanded(child: _SummarySkeleton()),
                const SizedBox(width: 12),
                Expanded(child: _SummarySkeleton()),
              ],
            ),
            const SizedBox(height: 12),
            // Budget progress
            DesignCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  SkeletonBox(width: 150, height: 14, radius: 6),
                  SizedBox(height: 12),
                  SkeletonBox(height: 8, radius: 999),
                  SizedBox(height: 12),
                  SkeletonBox(width: 220, height: 12, radius: 6),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Filter chips
            Row(
              children: const [
                SkeletonBox(width: 64, height: 30, radius: 999),
                SizedBox(width: 8),
                SkeletonBox(width: 76, height: 30, radius: 999),
                SizedBox(width: 8),
                SkeletonBox(width: 76, height: 30, radius: 999),
              ],
            ),
            const SizedBox(height: 12),
            // Transaction rows
            DesignCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _TxRowSkeleton(),
                  _divider(context),
                  _TxRowSkeleton(),
                  _divider(context),
                  _TxRowSkeleton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: Theme.of(context).colorScheme.outlineVariant,
  );
}

class _SummarySkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DesignCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Row(
            children: [
              SkeletonCircle(size: 28),
              SizedBox(width: 8),
              SkeletonBox(width: 64, height: 12, radius: 6),
            ],
          ),
          SizedBox(height: 14),
          SkeletonBox(width: 110, height: 16, radius: 6),
        ],
      ),
    );
  }
}

class _TxRowSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const SkeletonCircle(size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SkeletonBox(width: 150, height: 13, radius: 6),
                SizedBox(height: 6),
                SkeletonBox(width: 90, height: 11, radius: 6),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const SkeletonBox(width: 64, height: 14, radius: 6),
        ],
      ),
    );
  }
}

/// Transaction-list-shaped skeleton: header line plus five rows.
class TransactionListSkeleton extends StatelessWidget {
  const TransactionListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải giao dịch, vui lòng chờ',
      excludeSemantics: true,
      child: SkeletonPulse(
        builder: (context) => ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 72, 16, 112),
          children: [
            DesignCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < 5; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    _TxRowSkeleton(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
