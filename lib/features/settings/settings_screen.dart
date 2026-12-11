import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/theme/theme_bloc.dart';
import '../../core/blocs/theme/theme_event.dart';
import '../../core/blocs/theme/theme_state.dart';
import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';

/// Settings tab — "Cài đặt" (design caidat.html).
///
/// Layout per design: shared shell header, identity card (letter avatar +
/// name + "Chi tiêu cá nhân • VND (₫)"), "Giao diện ứng dụng" card with a
/// 3-choice theme segmented control and a live status line, "Màu sắc chủ
/// đạo" card with 4 accent swatches (recolors the whole app instantly),
/// and a "Tùy chọn chung" list (currency, reminder switch, backup row).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
          children: [
            const _ShellHeader(),
            const SizedBox(height: 16),
            const _IdentityCard(),
            const SizedBox(height: 24),
            Text('Giao diện ứng dụng', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const _ThemeCard(),
            const SizedBox(height: 24),
            const _AccentCard(),
            const SizedBox(height: 24),
            Text('Tùy chọn chung', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const _PreferencesList(),
            const SizedBox(height: 16),
            // Full-width sign-out action at the bottom (account zone).
            _SignOutButton(),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Shell header — greeting + month + "Ghi chi tiêu"
// ----------------------------------------------------------------------
class _ShellHeader extends StatelessWidget {
  const _ShellHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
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
              BlocBuilder<TransactionBloc, TransactionState>(
                builder: (context, state) {
                  final selectedMonth = state is TransactionLoaded
                      ? state.selectedMonth
                      : null;
                  final showAllTime = state is TransactionLoaded
                      ? state.showAllTime
                      : false;
                  final month = selectedMonth ?? DateTime(now.year, now.month);
                  return MonthPickerLabel(
                    label: showAllTime
                        ? 'Tất cả giao dịch'
                        : 'Tháng ${month.month}, ${month.year}',
                    initialAllTime: showAllTime,
                    onPicked: (result) => dispatchMonthFilter(context, result),
                  );
                },
              ),
            ],
          ),
        ),
        // Sign out instead of the "Ghi chi tiêu" quick action — settings
        // is the natural home for account actions.
        _SignOutButton(compact: true),
      ],
    );
  }
}

/// Sign-out button used in the settings header (icon + label pill).
class _SignOutButton extends StatelessWidget {
  final bool compact;

  const _SignOutButton({this.compact = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Future<void> confirmAndSignOut() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Đăng xuất'),
          content: const Text('Bạn có chắc muốn đăng xuất không?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Đăng xuất'),
            ),
          ],
        ),
      );
      if (confirmed == true && context.mounted) {
        await Supabase.instance.client.auth.signOut();
        if (context.mounted) context.go('/login');
      }
    }

    if (compact) {
      return OutlinedButton.icon(
        onPressed: confirmAndSignOut,
        icon: const Icon(Icons.logout, size: 18),
        label: const Text('Đăng xuất'),
        style: OutlinedButton.styleFrom(
          foregroundColor: theme.colorScheme.error,
          side: BorderSide(color: theme.colorScheme.error),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: confirmAndSignOut,
        icon: const Icon(Icons.logout, size: 18),
        label: const Text('Đăng xuất'),
        style: OutlinedButton.styleFrom(
          foregroundColor: theme.colorScheme.error,
          side: BorderSide(color: theme.colorScheme.error),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Identity card — letter avatar + name + subline + chevron
// ----------------------------------------------------------------------
class _IdentityCard extends StatelessWidget {
  const _IdentityCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);

    var name = 'Người dùng';
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final metaName = user?.userMetadata?['full_name'] as String?;
      name = (metaName != null && metaName.isNotEmpty)
          ? metaName
          : user?.email?.split('@').first ?? name;
    } catch (_) {
      // Supabase not initialized (widget tests).
    }
    final initials = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase())
        .take(2)
        .join();

    return DesignCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.surfaceVariant,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: theme.textTheme.titleMedium!.copyWith(
                // Brand color: accent.
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Chi tiêu cá nhân • VND (₫)',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Theme card — status line + Sáng/Tối/Hệ thống segmented buttons
// ----------------------------------------------------------------------
class _ThemeCard extends StatelessWidget {
  const _ThemeCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        final mode = state is ThemeInitial ? state.themeMode : ThemeMode.system;
        final statusText = switch (mode) {
          ThemeMode.light => 'Đang dùng: Sáng',
          ThemeMode.dark => 'Đang dùng: Tối',
          ThemeMode.system => 'Theo hệ thống',
        };

        return DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Chế độ sáng / tối', style: theme.textTheme.labelLarge),
                  Text(statusText, style: theme.textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _ThemeChoice(
                    icon: Icons.light_mode,
                    label: 'Sáng',
                    selected: mode == ThemeMode.light,
                    onTap: () => context.read<ThemeBloc>().add(
                      const SetThemeMode('light'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ThemeChoice(
                    icon: Icons.dark_mode,
                    label: 'Tối',
                    selected: mode == ThemeMode.dark,
                    onTap: () => context.read<ThemeBloc>().add(
                      const SetThemeMode('dark'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ThemeChoice(
                    icon: Icons.contrast,
                    label: 'Hệ thống',
                    selected: mode == ThemeMode.system,
                    onTap: () => context.read<ThemeBloc>().add(
                      const SetThemeMode('system'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One theme choice — column icon + label; selected uses surfaceVariant +
/// primary tint (design `theme-btn`).
class _ThemeChoice extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeChoice({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    // Brand color: accent (selection UI, not money).
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? tokens.surfaceVariant : tokens.surfaceLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: theme.textTheme.labelMedium!.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Accent card — 4 swatches, instant whole-app recolor via ThemeBloc
// ----------------------------------------------------------------------
class _AccentCard extends StatelessWidget {
  const _AccentCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        final accent = state is ThemeInitial
            ? state.accent
            : AccentColor.terracotta;

        return DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Màu sắc chủ đạo', style: theme.textTheme.labelLarge),
                  Text(
                    accent.label,
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: accent.color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // 2×2 grid of the design's four named accent colors.
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 3.2,
                children: [
                  for (final a in AccentColor.values)
                    _AccentButton(accent: a, selected: accent == a),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One accent swatch button (design `color-btn`): dot + name; selected
/// gets the surfaceVariant background.
class _AccentButton extends StatelessWidget {
  final AccentColor accent;
  final bool selected;

  const _AccentButton({required this.accent, required this.selected});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tokens.surfaceVariant : tokens.surfaceLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: () => context.read<ThemeBloc>().add(SetAccentColor(accent)),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: accent.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    accent.label,
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: selected
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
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
// Preferences list — currency, reminder switch, backup row
// ----------------------------------------------------------------------
class _PreferencesList extends StatefulWidget {
  const _PreferencesList();

  @override
  State<_PreferencesList> createState() => _PreferencesListState();
}

class _PreferencesListState extends State<_PreferencesList> {
  /// Reminder toggle persisted under its own key (design `reminder-toggle`).
  static const _kReminderKey = 'expense_reminder_enabled';
  bool _reminderOn = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadReminder();
  }

  Future<void> _loadReminder() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _reminderOn = prefs.getBool(_kReminderKey) ?? true;
      _loaded = true;
    });
  }

  Future<void> _toggleReminder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kReminderKey, !_reminderOn);
    if (mounted) {
      setState(() => _reminderOn = !_reminderOn);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget row({
      required IconData icon,
      required String label,
      String? sublabel,
      Widget? trailing,
      VoidCallback? onTap,
    }) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.textTheme.labelLarge),
                    if (sublabel != null)
                      Text(sublabel, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      );
    }

    return DesignCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          row(
            icon: Icons.payments_outlined,
            label: 'Đơn vị tiền tệ',
            trailing: Text(
              'VND (₫)',
              style: theme.textTheme.bodyMedium!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
          row(
            icon: Icons.notifications_active_outlined,
            label: 'Nhắc ghi chi tiêu',
            sublabel: '20:00 hàng ngày',
            trailing: Switch(
              value: _reminderOn,
              onChanged: _loaded ? (_) => _toggleReminder() : null,
              // Brand color: accent.
              activeTrackColor: theme.colorScheme.primary,
            ),
          ),
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
          row(
            icon: Icons.download_outlined,
            label: 'Sao lưu dữ liệu',
            trailing: Icon(
              Icons.chevron_right,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sao lưu dữ liệu sẽ sớm ra mắt')),
              );
            },
          ),
        ],
      ),
    );
  }
}
