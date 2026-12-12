import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/transaction_model.dart';

part 'transaction_event.dart';
part 'transaction_state.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  TransactionBloc() : super(const TransactionInitial()) {
    print('[TransactionBloc] Created, initial state: TransactionInitial');
    on<LoadTransactions>(_onLoadTransactions);
    on<AddTransaction>(_onAddTransaction);
    on<UpdateTransaction>(_onUpdateTransaction);
    on<UpdateTransactions>(_onUpdateTransactions);
    on<DeleteTransaction>(_onDeleteTransaction);
    on<DeleteTransactions>(_onDeleteTransactions);

    // React to auth state changes instead of subscribing once at startup:
    // - signedIn / initialSession / tokenRefreshed → (re)subscribe realtime
    // - signedOut → cancel subscription
    // This fixes RealtimeSubscribeException("InvalidJWTToken: Token has
    // expired") caused by subscribing with a stale persisted session.
    _authStateSubscription = _supabase.auth.onAuthStateChange.listen((data) {
      switch (data.event) {
        case AuthChangeEvent.signedOut:
          _cancelRealtime();
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.initialSession:
        case AuthChangeEvent.tokenRefreshed:
          _realtimeRetried = false; // fresh session → allow one retry
          _subscribeToTransactionsRealtime();
        default:
          break;
      }
    });
  }

  SupabaseClient get _supabase => Supabase.instance.client;

  StreamSubscription<AuthState>? _authStateSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _realtimeSubscription;
  bool _realtimeRetried = false;

  /// True when the session's access-token expiry is in the past.
  bool _isSessionExpired(Session session) {
    final expiresAt = session.expiresAt; // epoch seconds, may be null
    if (expiresAt == null) return false;
    return expiresAt * 1000 <= DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> _subscribeToTransactionsRealtime() async {
    await _realtimeSubscription?.cancel();
    _realtimeSubscription = null;

    var session = _supabase.auth.currentSession;
    if (session == null) return;

    // The access token lives ~1 hour. If the persisted session expired while
    // the app was closed or offline, refresh it BEFORE opening the realtime
    // channel — otherwise the channel fails with
    // RealtimeSubscribeException: InvalidJWTToken ("Token has expired").
    if (_isSessionExpired(session)) {
      print(
        '[TransactionBloc] Session expired — refreshing before subscribing',
      );
      try {
        final response = await _supabase.auth.refreshSession();
        session = response.session;
      } catch (e) {
        // Refresh failed (e.g. refresh token revoked). Do not subscribe with
        // a dead token; the router/auth flow will send the user to login.
        print('[TransactionBloc] Session refresh failed (non-fatal): $e');
        return;
      }
      if (session == null) return;
    }

    final userId = session.user.id;
    print('[TransactionBloc] Subscribing to realtime for user: $userId');
    _realtimeSubscription = _supabase
        .from('transactions')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .listen(
          (event) {
            // Any insert/update/delete → reload the current user's transactions.
            print('[TransactionBloc] Realtime event received: $event');
            add(const LoadTransactions());
          },
          onError: (Object error) {
            // RealtimeSubscribeException surfaces here asynchronously —
            // a try/catch around .listen() never sees it. Retry once with a
            // refreshed session; further failures stay non-fatal and the
            // app keeps working via manual reloads.
            print('[TransactionBloc] Realtime error (non-fatal): $error');
            if (!_realtimeRetried) {
              _realtimeRetried = true;
              _subscribeToTransactionsRealtime();
            }
          },
        );
  }

  void _cancelRealtime() {
    print('[TransactionBloc] Canceling realtime subscription');
    _realtimeSubscription?.cancel();
    _realtimeSubscription = null;
  }

  @override
  Future<void> close() {
    print('[TransactionBloc] Closing, canceling subscriptions');
    _authStateSubscription?.cancel();
    _realtimeSubscription?.cancel();
    return super.close();
  }

  /// Validates that a string is a valid UUID.
  static bool _isValidUuid(String value) => RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  ).hasMatch(value);

  void _onLoadTransactions(
    LoadTransactions event,
    Emitter<TransactionState> emit,
  ) async {
    print('[TransactionBloc] LoadTransactions event received');
    await _fetchTransactions(emit, silent: false);
  }

  /// Fetches the current user's transactions and emits the result.
  ///
  /// [silent] keeps the previous list on screen while refetching (used
  /// right after add/update/delete) instead of blanking it with a
  /// full-screen spinner.
  Future<void> _fetchTransactions(
    Emitter<TransactionState> emit, {
    bool silent = false,
  }) async {
    if (!silent) emit(const TransactionLoading());
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        emit(
          const TransactionFailure(error: 'Bạn cần đăng nhập để xem giao dịch'),
        );
        return;
      }
      final response = await _supabase
          .from('transactions')
          .select('*, category:categories(*)')
          .eq('user_id', userId)
          .order('transaction_date', ascending: false);

      final transactions = (response as List).map((json) {
        return TransactionModel.fromJson(json);
      }).toList();

      print(
        '[TransactionBloc] LoadTransactions completed: ${transactions.length} transactions',
      );
      emit(TransactionLoaded(transactions: transactions));
    } catch (error) {
      emit(TransactionFailure(error: error.toString()));
    }
  }

  void _onAddTransaction(
    AddTransaction event,
    Emitter<TransactionState> emit,
  ) async {
    print('[TransactionBloc] AddTransaction event received');
    emit(const TransactionLoading());
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        emit(
          const TransactionFailure(
            error: 'Bạn cần đăng nhập để thêm giao dịch',
          ),
        );
        return;
      }
      final transactionData = event.transaction.toJson();

      transactionData.remove('id'); // DB generates UUID
      transactionData['user_id'] = userId;
      // Let DB handle timestamps via DEFAULT NOW()
      transactionData.remove('created_at');
      transactionData.remove('updated_at');
      await _supabase
          .from('transactions')
          .insert(transactionData)
          .select()
          .single();

      print(
        '[TransactionBloc] AddTransaction done, emitting success + fresh list',
      );
      emit(
        const TransactionOperationSuccess(message: 'Thêm giao dịch thành công'),
      );
      // Refetch immediately so every screen shows the new list even when
      // the Supabase realtime channel is slow or disconnected. Silent: the
      // previous list stays visible while refetching.
      await _fetchTransactions(emit, silent: true);
    } catch (error) {
      emit(TransactionFailure(error: error.toString()));
    }
  }

  void _onUpdateTransaction(
    UpdateTransaction event,
    Emitter<TransactionState> emit,
  ) async {
    print('[TransactionBloc] UpdateTransaction event received');
    emit(const TransactionLoading());
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        emit(
          const TransactionFailure(
            error: 'Bạn cần đăng nhập để cập nhật giao dịch',
          ),
        );
        return;
      }
      // Validate UUID before update
      if (event.transaction.id == null ||
          !_isValidUuid(event.transaction.id!)) {
        emit(TransactionFailure(error: 'ID giao dịch không hợp lệ'));
        return;
      }
      await _updateTransactionRow(event.transaction, userId);

      print(
        '[TransactionBloc] UpdateTransaction done, emitting success + fresh list',
      );
      emit(
        const TransactionOperationSuccess(
          message: 'Cập nhật giao dịch thành công',
        ),
      );
      // Refetch silently so the list reflects the edit without blanking.
      await _fetchTransactions(emit, silent: true);
    } catch (error) {
      emit(TransactionFailure(error: error.toString()));
    }
  }

  /// Applies several row updates in one pass — one loading state, one
  /// success emit, one silent refetch (each row follows the exact same
  /// mapping as a single [UpdateTransaction]).
  void _onUpdateTransactions(
    UpdateTransactions event,
    Emitter<TransactionState> emit,
  ) async {
    emit(const TransactionLoading());
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        emit(
          const TransactionFailure(
            error: 'Bạn cần đăng nhập để cập nhật giao dịch',
          ),
        );
        return;
      }
      // Validate every UUID before writing anything.
      for (final transaction in event.transactions) {
        if (transaction.id == null || !_isValidUuid(transaction.id!)) {
          emit(TransactionFailure(error: 'ID giao dịch không hợp lệ'));
          return;
        }
      }
      for (final transaction in event.transactions) {
        await _updateTransactionRow(transaction, userId);
      }

      emit(
        const TransactionOperationSuccess(
          message: 'Cập nhật khoản nợ thành công',
        ),
      );
      await _fetchTransactions(emit, silent: true);
    } catch (error) {
      emit(TransactionFailure(error: error.toString()));
    }
  }

  /// Writes one transaction row. `id` is only the filter, `user_id` is
  /// forced to the session user, and the DB owns `updated_at` (trigger).
  Future<void> _updateTransactionRow(
    TransactionModel transaction,
    String userId,
  ) async {
    final transactionData = transaction.toJson();

    transactionData.remove('id'); // UUID cannot be updated
    transactionData['user_id'] = userId;
    // Let DB handle updated_at via trigger
    transactionData.remove('updated_at');
    await _supabase
        .from('transactions')
        .update(transactionData)
        .eq('id', transaction.id!)
        .eq('user_id', userId)
        .select()
        .single();
  }

  void _onDeleteTransaction(
    DeleteTransaction event,
    Emitter<TransactionState> emit,
  ) async {
    print(
      '[TransactionBloc] DeleteTransaction event received, id: ${event.id}',
    );
    emit(const TransactionLoading());
    try {
      // (delete flow) — silent refetch happens after the delete completes.
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        emit(
          const TransactionFailure(error: 'Bạn cần đăng nhập để xóa giao dịch'),
        );
        return;
      }
      // Validate UUID before delete
      if (event.id == null || !_isValidUuid(event.id!)) {
        emit(TransactionFailure(error: 'ID giao dịch không hợp lệ'));
        return;
      }
      await _supabase
          .from('transactions')
          .delete()
          .eq('id', event.id!)
          .eq('user_id', userId);

      print(
        '[TransactionBloc] DeleteTransaction done, emitting success + fresh list',
      );
      emit(TransactionOperationSuccess(message: 'Đã xóa giao dịch'));
      // Refetch silently so every screen drops the deleted row even when
      // realtime is slow/disconnected — fixes 'quay về màn hình chính
      // thì không còn gì cả'.
      await _fetchTransactions(emit, silent: true);
    } catch (error) {
      emit(TransactionFailure(error: error.toString()));
    }
  }

  /// Deletes several rows in one pass — one loading state, one success
  /// emit, one silent refetch (same delete mapping per row as a single
  /// [DeleteTransaction]). Used by the Sổ nợ screen to remove every debt
  /// transaction behind one aggregated card.
  void _onDeleteTransactions(
    DeleteTransactions event,
    Emitter<TransactionState> emit,
  ) async {
    emit(const TransactionLoading());
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        emit(
          const TransactionFailure(error: 'Bạn cần đăng nhập để xóa giao dịch'),
        );
        return;
      }
      // Validate every UUID before writing anything.
      for (final transaction in event.transactions) {
        if (transaction.id == null || !_isValidUuid(transaction.id!)) {
          emit(TransactionFailure(error: 'ID giao dịch không hợp lệ'));
          return;
        }
      }
      for (final transaction in event.transactions) {
        await _supabase
            .from('transactions')
            .delete()
            .eq('id', transaction.id!)
            .eq('user_id', userId);
      }

      emit(const TransactionOperationSuccess(message: 'Đã xóa khoản nợ'));
      // Refetch silently so the ledger card disappears immediately even
      // when realtime is slow/disconnected.
      await _fetchTransactions(emit, silent: true);
    } catch (error) {
      emit(TransactionFailure(error: error.toString()));
    }
  }
}
