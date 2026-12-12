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

/// Updates several transactions in one pass — one loading state, one
/// success snackbar. Used by the Sổ nợ screen to rename a person across
/// all of their debt transactions at once.
class UpdateTransactions extends TransactionEvent {
  final List<TransactionModel> transactions;

  const UpdateTransactions({required this.transactions});

  @override
  List<Object?> get props => [transactions];
}

class DeleteTransaction extends TransactionEvent {
  final String? id;

  const DeleteTransaction({required this.id});

  @override
  List<Object?> get props => [id];
}

/// Deletes several transactions in one pass — one loading state, one
/// success snackbar. Used by the Sổ nợ screen to remove every debt
/// transaction behind one aggregated card.
class DeleteTransactions extends TransactionEvent {
  final List<TransactionModel> transactions;

  const DeleteTransactions({required this.transactions});

  @override
  List<Object?> get props => [transactions];
}
