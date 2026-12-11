part of 'transaction_bloc.dart';

abstract class TransactionEvent extends Equatable {
  const TransactionEvent();

  @override
  List<Object?> get props => [];
}

class LoadTransactions extends TransactionEvent {
  const LoadTransactions();

  @override
  List<Object?> get props => [];
}

/// Selects the month used to display transactions across tab screens.
class SelectTransactionMonth extends TransactionEvent {
  final DateTime month;

  const SelectTransactionMonth({required this.month});

  @override
  List<Object?> get props => [month];
}

/// Shows every transaction, ignoring the month filter
/// ("Tất cả giao dịch" in the month picker).
class SelectAllTransactions extends TransactionEvent {
  const SelectAllTransactions();

  @override
  List<Object?> get props => [];
}

class AddTransaction extends TransactionEvent {
  final TransactionModel transaction;

  const AddTransaction({required this.transaction});

  @override
  List<Object?> get props => [transaction];
}

class UpdateTransaction extends TransactionEvent {
  final TransactionModel transaction;

  const UpdateTransaction({required this.transaction});

  @override
  List<Object?> get props => [transaction];
}

class DeleteTransaction extends TransactionEvent {
  final String? id;

  const DeleteTransaction({required this.id});

  @override
  List<Object?> get props => [id];
}
