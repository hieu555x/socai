part of 'auth_bloc.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class SignInRequested extends AuthEvent {
  final String email;
  final String password;

  const SignInRequested({required this.email, required this.password});

  @override
  List<Object?> get props => [email, password];
}

class SignUpRequested extends AuthEvent {
  final String email;
  final String password;

  /// The user's display name, written to auth metadata and the
  /// public.users.full_name column on signup.
  final String? fullName;

  const SignUpRequested({
    required this.email,
    required this.password,
    this.fullName,
  });

  @override
  List<Object?> get props => [email, password, fullName];
}

class SignOutRequested extends AuthEvent {
  const SignOutRequested();

  @override
  List<Object?> get props => [];
}

class PasswordResetRequested extends AuthEvent {
  final String email;

  const PasswordResetRequested({required this.email});

  @override
  List<Object?> get props => [email];
}

class AuthStateChanged extends AuthEvent {
  final Session? session;

  const AuthStateChanged({this.session});

  @override
  List<Object?> get props => [session];
}
