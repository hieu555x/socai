import '../../core/services/debt_service.dart';

/// User-facing labels for the four debt record kinds.
///
/// The labels keep the actor explicit so "borrowing" and "repayment" cannot
/// be confused when the four choices are shown together.
const Map<DebtRecordKind, String> debtKindLabels = {
  DebtRecordKind.lend: 'Tôi cho vay',
  DebtRecordKind.borrow: 'Tôi đi vay',
  DebtRecordKind.repaidToMe: 'Họ trả lại tôi',
  DebtRecordKind.repaidByMe: 'Tôi trả lại họ',
};

/// Short direction hints shown beside the amount input.
const Map<DebtRecordKind, String> debtAmountHints = {
  DebtRecordKind.lend: 'Tiền đi từ tôi',
  DebtRecordKind.borrow: 'Tiền đến từ họ',
  DebtRecordKind.repaidToMe: 'Tiền đến từ họ',
  DebtRecordKind.repaidByMe: 'Tiền đi từ tôi',
};

/// Hints that explain whose name belongs in the person field.
const Map<DebtRecordKind, String> debtPersonHints = {
  DebtRecordKind.lend: 'Nhập tên người vay',
  DebtRecordKind.borrow: 'Nhập tên người cho vay',
  DebtRecordKind.repaidToMe: 'Nhập tên người đã trả tôi',
  DebtRecordKind.repaidByMe: 'Nhập tên người tôi đã trả lại',
};

/// Resolves a stored debt category back to the record kind used by the UI.
DebtRecordKind? debtRecordKindForCategory(String? categoryName) =>
    switch (categoryName) {
      kDebtLendCategoryName => DebtRecordKind.lend,
      kDebtBorrowedCategoryName => DebtRecordKind.borrow,
      kDebtReturnedCategoryName => DebtRecordKind.repaidToMe,
      kDebtRepaidCategoryName => DebtRecordKind.repaidByMe,
      _ => null,
    };

/// User-facing label for a stored debt category.
String debtLabelForCategory(String? categoryName) {
  final kind = debtRecordKindForCategory(categoryName);
  return kind == null ? 'Khoản nợ' : debtKindLabels[kind]!;
}
