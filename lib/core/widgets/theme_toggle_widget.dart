import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/blocs/theme/theme_bloc.dart';
import '../../core/blocs/theme/theme_event.dart';
import '../../core/blocs/theme/theme_state.dart';

class ThemeToggleWidget extends StatelessWidget {
  const ThemeToggleWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        final isDark = state is ThemeInitial
            ? state.themeMode == ThemeMode.dark
            : Theme.of(context).brightness == Brightness.dark;
        final icon = isDark
            ? Icons.light_mode_outlined
            : Icons.dark_mode_outlined;
        final tooltip = isDark ? 'Switch to light mode' : 'Switch to dark mode';
        return Tooltip(
          message: tooltip,
          child: IconButton(
            icon: Icon(icon),
            onPressed: () => context.read<ThemeBloc>().add(const ToggleTheme()),
            // 44pt touch target per HIG accessibility
            padding: const EdgeInsets.all(12),
          ),
        );
      },
    );
  }
}
