import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// Which seed color the whole app uses for the primary/accent role
/// (design caidat.html "Màu sắc chủ đạo": 4 named choices).
enum AccentColor {
  terracotta(0xFF983224, 'Đất nung'),
  jade(0xFF0F6A65, 'Ngọc bích'),
  cobalt(0xFF1E40AF, 'Xanh coban'),
  olive(0xFF4A6741, 'Ô liu');

  const AccentColor(this.seed, this.label);

  final int seed;
  final String label;

  Color get color => Color(seed);

  static AccentColor fromName(String? name) {
    for (final a in AccentColor.values) {
      if (a.name == name) return a;
    }
    return AccentColor.terracotta;
  }
}

/// Theme states for [ThemeBloc].
abstract class ThemeState extends Equatable {
  const ThemeState();

  @override
  List<Object> get props => [];
}

/// Initial state: loaded preferences from storage.
class ThemeInitial extends ThemeState {
  final ThemeMode themeMode;
  final AccentColor accent;

  const ThemeInitial(this.themeMode, {this.accent = AccentColor.terracotta});

  @override
  List<Object> get props => [themeMode, accent];
}

/// Loading state while reading preferences from storage.
class ThemeLoading extends ThemeState {}

/// Error state when theme preferences could not be loaded.
class ThemeError extends ThemeState {
  final String message;

  const ThemeError(this.message);

  @override
  List<Object> get props => [message];
}
