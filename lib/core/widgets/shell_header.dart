import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shell header — the greeting + page title every tab screen opens with.
///
/// The greeting comes from the signed-in user (full name from the auth
/// metadata, falling back to the email prefix). When Supabase is not
/// initialized — widget tests, platform shells — it falls back to a
/// generic greeting instead of throwing.
class ShellHeader extends StatelessWidget {
  final String title;

  /// Optional action on the right (e.g. the "Ghi chi tiêu" quick action).
  final Widget? trailing;

  const ShellHeader({super.key, required this.title, this.trailing});

  /// Reads the display name of the signed-in user, or a generic greeting
  /// when there is no session.
  static String displayName() {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final metaName = user?.userMetadata?['full_name'] as String?;
      return (metaName != null && metaName.isNotEmpty)
          ? metaName
          : user?.email?.split('@').first ?? 'bạn';
    } catch (_) {
      // Supabase not initialized (widget tests) — keep default greeting.
      return 'bạn';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Local copy so the null check promotes it (field promotion is not
    // available on widget fields).
    final action = trailing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Chào ${displayName()}', style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(title, style: theme.textTheme.headlineMedium),
            ],
          ),
        ),
        ?action,
      ],
    );
  }
}
