import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({SupabaseClient? client}) : super(const AuthInitial()) {
    // Restore auth state from persisted session on startup
    _restoreAuthState();

    on<SignInRequested>(_onSignInRequested);
    on<SignUpRequested>(_onSignUpRequested);
    on<SignOutRequested>(_onSignOutRequested);
    on<PasswordResetRequested>(_onPasswordResetRequested);
    on<AuthStateChanged>(_onAuthStateChanged);
    on<_AuthSessionRestored>(_onAuthSessionRestored);
  }

  void _restoreAuthState() {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) add(_AuthSessionRestored(session));
    } catch (_) {
      // Supabase not initialized (e.g. in tests) — stay at AuthInitial
    }
  }

  SupabaseClient get _client => Supabase.instance.client;

  void _onSignInRequested(
    SignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _client.auth.signInWithPassword(
        password: event.password,
        email: event.email,
      );
      emit(const AuthSuccess());
    } catch (error) {
      emit(AuthFailure(error: error.toString()));
    }
  }

  void _onSignUpRequested(
    SignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final user = await _client.auth.signUp(
        password: event.password,
        email: event.email,
        // Persist the name in auth metadata (survives email confirmation
        // flows where no session exists yet) ...
        data: {
          if (event.fullName != null) 'full_name': event.fullName,
          if (event.fullName != null) 'display_name': event.fullName,
        },
      );
      // ... and create the public.users row with full_name for joins.
      if (user.user != null) {
        await _ensureUserRecord(
          user.user!.id,
          event.email,
          fullName: event.fullName,
        );
      }
      emit(const AuthSuccess());
    } catch (error) {
      emit(AuthFailure(error: error.toString()));
    }
  }

  /// Ensures a row exists in public.users for the given auth user.
  /// Tries multiple approaches to work around RLS restrictions.
  ///
  /// [fullName] is written to the users.full_name column when provided and
  /// the row does not exist yet; for existing rows the name lives in the
  /// auth metadata written at signup.
  Future<void> _ensureUserRecord(
    String userId,
    String email, {
    String? fullName,
  }) async {
    // First check if row already exists
    final existing = await _client
        .from('users')
        .select('id')
        .eq('id', userId)
        .limit(1);

    if (existing.isNotEmpty) return; // Already exists

    // Try direct insert (works if user is authenticated)
    try {
      await _client.from('users').insert({
        'id': userId,
        'email': email,
        'full_name': ?fullName,
      });
      return;
    } catch (e) {
      debugPrint('Direct insert failed: $e');
    }

    // Try upsert with ON CONFLICT (handles race conditions)
    try {
      await _client.from('users').upsert({
        'id': userId,
        'email': email,
        'full_name': ?fullName,
      }, onConflict: 'id');
      return;
    } catch (e) {
      debugPrint('Upsert failed: $e');
    }

    // If all else fails, log but don't block — DB trigger should handle it
    debugPrint(
      'Warning: Could not create users row for $userId. '
      'Run the auth_users_trigger SQL on Supabase.',
    );
  }

  void _onSignOutRequested(
    SignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _client.auth.signOut();
      emit(const AuthSuccess());
    } catch (error) {
      emit(AuthFailure(error: error.toString()));
    }
  }

  void _onPasswordResetRequested(
    PasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _client.auth.resetPasswordForEmail(event.email);
      emit(const AuthSuccess());
    } catch (error) {
      emit(AuthFailure(error: error.toString()));
    }
  }

  void _onAuthStateChanged(AuthStateChanged event, Emitter<AuthState> emit) {
    if (event.session == null) {
      emit(const AuthSuccess());
    } else {
      emit(const AuthSuccess());
    }
  }

  void _onAuthSessionRestored(
    _AuthSessionRestored event,
    Emitter<AuthState> emit,
  ) {
    // Ensure user exists in custom users table
    final userId = event.session.user.id;
    _ensureUserRecord(userId, event.session.user.email!);
    emit(const AuthSuccess());
  }
}

class _AuthSessionRestored extends AuthEvent {
  final Session session;
  const _AuthSessionRestored(this.session);

  @override
  List<Object?> get props => [session];
}
