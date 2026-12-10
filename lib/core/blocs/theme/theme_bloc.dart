import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme_event.dart';
import 'theme_state.dart';

/// Keys used to persist theme preferences in shared preferences.
const _kThemeModeKey = 'theme_mode';
const _kAccentKey = 'accent_color';

/// Bloc that manages the application's theme mode AND accent color.
///
/// Persists both to shared preferences so they survive app restarts. The
/// accent choice rebuilds the whole [ThemeData] via main.dart's
/// BlocBuilder, recoloring every screen instantly.
class ThemeBloc extends Bloc<ThemeEvent, ThemeState> {
  ThemeBloc() : super(ThemeLoading()) {
    // Load saved preferences on startup.
    _load()
        .then((prefs) {
          add(_ThemePrefsLoaded(prefs.$1, prefs.$2));
        })
        .catchError((_) {
          add(ThemeLoadFailed('Failed to load theme preferences'));
        });

    on<ToggleTheme>(_onToggleTheme);
    on<SetThemeMode>(_onSetThemeMode);
    on<SetAccentColor>(_onSetAccentColor);
    on<_ThemePrefsLoaded>(_onPrefsLoaded);
    on<ThemeLoadFailed>(_onThemeLoadFailed);
  }

  /// Returns the current [ThemeMode] based on the latest known state.
  ThemeMode get currentMode {
    if (state is ThemeInitial) {
      return (state as ThemeInitial).themeMode;
    }
    return ThemeMode.system;
  }

  Future<(ThemeMode, AccentColor)> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final mode = _parseThemeMode(prefs.getString(_kThemeModeKey) ?? 'system');
    final accent = AccentColor.fromName(prefs.getString(_kAccentKey));
    return (mode, accent);
  }

  Future<void> _persist(ThemeMode mode, AccentColor accent) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeModeKey, _themeModeToString(mode));
    await prefs.setString(_kAccentKey, accent.name);
  }

  static ThemeMode _parseThemeMode(String value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  static String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  void _onToggleTheme(ToggleTheme event, Emitter<ThemeState> emit) {
    final current = currentMode;
    final next = current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    final accent = state is ThemeInitial
        ? (state as ThemeInitial).accent
        : AccentColor.terracotta;
    _persist(next, accent);
    emit(ThemeInitial(next, accent: accent));
  }

  void _onSetThemeMode(SetThemeMode event, Emitter<ThemeState> emit) {
    final mode = _parseThemeMode(event.mode);
    final accent = state is ThemeInitial
        ? (state as ThemeInitial).accent
        : AccentColor.terracotta;
    _persist(mode, accent);
    emit(ThemeInitial(mode, accent: accent));
  }

  void _onSetAccentColor(SetAccentColor event, Emitter<ThemeState> emit) {
    final mode = currentMode;
    _persist(mode, event.accent);
    emit(ThemeInitial(mode, accent: event.accent));
  }

  void _onPrefsLoaded(_ThemePrefsLoaded event, Emitter<ThemeState> emit) {
    emit(ThemeInitial(event.mode, accent: event.accent));
  }

  void _onThemeLoadFailed(ThemeLoadFailed event, Emitter<ThemeState> emit) {
    emit(ThemeError(event.message));
  }
}

/// Internal event: preferences have been loaded from storage.
class _ThemePrefsLoaded extends ThemeEvent {
  final ThemeMode mode;
  final AccentColor accent;

  const _ThemePrefsLoaded(this.mode, this.accent);

  @override
  List<Object?> get props => [mode, accent];
}

/// Internal event: failed to load preferences.
class ThemeLoadFailed extends ThemeEvent {
  final String message;

  const ThemeLoadFailed(this.message);

  @override
  List<Object?> get props => [message];
}
