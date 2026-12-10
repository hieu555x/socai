import 'package:equatable/equatable.dart';

import 'theme_state.dart';

/// Theme events for [ThemeBloc].
abstract class ThemeEvent extends Equatable {
  const ThemeEvent();

  @override
  List<Object?> get props => [];
}

/// Event to toggle between light and dark theme.
class ToggleTheme extends ThemeEvent {
  const ToggleTheme();
}

/// Event to set theme mode explicitly ('light' | 'dark' | 'system').
class SetThemeMode extends ThemeEvent {
  final String mode;

  const SetThemeMode(this.mode);

  @override
  List<Object?> get props => [mode];
}

/// Event to set the app-wide accent color (design "Màu sắc chủ đạo").
class SetAccentColor extends ThemeEvent {
  final AccentColor accent;

  const SetAccentColor(this.accent);

  @override
  List<Object?> get props => [accent];
}
