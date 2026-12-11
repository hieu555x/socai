part of 'transaction_bloc.dart';

abstract class TransactionState extends Equatable {
  const TransactionState();

  @override
  List<Object?> get props => [];
}

class TransactionInitial extends TransactionState {
  const TransactionInitial();
}

class TransactionLoading extends TransactionState {
  const TransactionLoading();
}

class TransactionLoaded extends TransactionState {
  final List<TransactionModel> transactions;

  /// Month used to display transaction data across tab screens. Null means
  /// the current month. Ignored while [showAllTime] is true.
  final DateTime? selectedMonth;

  /// True when the "Tất cả giao dịch" filter is active — screens show every
  /// transaction instead of a single month.
  final bool showAllTime;

  const TransactionLoaded({
    required this.transactions,
    this.selectedMonth,
    this.showAllTime = false,
  });

  @override
  List<Object?> get props => [transactions, selectedMonth, showAllTime];
}

class TransactionOperationSuccess extends TransactionState {
  final String message;

  const TransactionOperationSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}

class TransactionFailure extends TransactionState {
  final String error;

  const TransactionFailure({required this.error});

  @override
  List<Object?> get props => [error];
}
