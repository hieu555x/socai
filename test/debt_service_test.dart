import 'package:flutter_test/flutter_test.dart';
import 'package:socai/core/models/category_model.dart';
import 'package:socai/core/models/transaction_model.dart';
import 'package:socai/core/services/debt_service.dart';

CategoryModel _category(String id, String name, String type) => CategoryModel(
  id: id,
  name: name,
  type: type,
  icon: 'category',
  color: '#2196F3',
);

TransactionModel _tx({
  required String type,
  required double amount,
  String? description,
  DateTime? date,
  CategoryModel? category,
}) {
  return TransactionModel(
    id: 't${description ?? ''}${amount.toInt()}',
    userId: 'user',
    amount: amount,
    type: type,
    categoryId: category?.id,
    description: description,
    transactionDate: date ?? DateTime(2026, 12, 5, 10, 30),
    createdAt: DateTime(2026, 12, 5, 10, 30),
    updatedAt: DateTime(2026, 12, 5, 10, 30),
    category: category,
  );
}

void main() {
  final lend = _category('c1', kDebtLendCategoryName, 'expense');
  final returned = _category('c2', kDebtReturnedCategoryName, 'income');
  final borrowed = _category('c3', kDebtBorrowedCategoryName, 'income');
  final repaid = _category('c4', kDebtRepaidCategoryName, 'expense');

  group('computeDebts', () {
    test('ignores transactions without a debt category', () {
      final food = _category('c9', 'Ăn uống', 'expense');
      final entries = computeDebts([
        _tx(type: 'expense', amount: 50000, description: 'Nam', category: food),
      ]);
      expect(entries, isEmpty);
    });

    test('a single lend expense becomes an active lend entry', () {
      final entries = computeDebts([
        _tx(
          type: 'expense',
          amount: 850000,
          description: 'Nam',
          category: lend,
        ),
      ]);
      expect(entries, hasLength(1));
      expect(entries.first.person, 'Nam');
      expect(entries.first.isLend, isTrue);
      expect(entries.first.amount, 850000);
      expect(entries.first.settled, isFalse);
    });

    test('returns the money nets across transactions of one person', () {
      final entries = computeDebts([
        _tx(
          type: 'expense',
          amount: 1000000,
          description: 'Nam',
          category: lend,
        ),
        _tx(
          type: 'income',
          amount: 400000,
          description: 'Nam',
          category: returned,
        ),
      ]);
      expect(entries, hasLength(1));
      expect(entries.first.isLend, isTrue);
      expect(entries.first.amount, 600000);
      expect(entries.first.transactionCount, 2);
    });

    test('a borrow income becomes an active borrow entry', () {
      final entries = computeDebts([
        _tx(
          type: 'income',
          amount: 1200000,
          description: 'Tuấn',
          category: borrowed,
        ),
      ]);
      expect(entries, hasLength(1));
      expect(entries.first.isBorrow, isTrue);
      expect(entries.first.amount, 1200000);
    });

    test('a repayment of a borrow nets against the borrowed amount', () {
      final entries = computeDebts([
        _tx(
          type: 'income',
          amount: 1200000,
          description: 'Tuấn',
          category: borrowed,
        ),
        _tx(
          type: 'expense',
          amount: 400000,
          description: 'Tuấn',
          category: repaid,
        ),
      ]);
      expect(entries, hasLength(1));
      expect(entries.first.isBorrow, isTrue);
      expect(entries.first.amount, 800000);
      expect(entries.first.borrowed, 1200000);
      expect(entries.first.repaidByMe, 400000);
      expect(entries.first.repaid, 400000);
    });

    test('a person on both sides of the ledger is netted', () {
      final entries = computeDebts([
        _tx(
          type: 'expense',
          amount: 1000000,
          description: 'Nam',
          category: lend,
        ),
        _tx(
          type: 'income',
          amount: 300000,
          description: 'Nam',
          category: returned,
        ),
        _tx(
          type: 'income',
          amount: 500000,
          description: 'Nam',
          category: borrowed,
        ),
      ]);

      expect(entries, hasLength(1));
      final entry = entries.first;
      // They still owe me 1.000.000 − 300.000 = 700.000, I owe them
      // 500.000 → net 200.000 in their favour.
      expect(entry.isLend, isTrue);
      expect(entry.amount, 200000);
      expect(entry.lent, 1000000);
      expect(entry.borrowed, 500000);
      expect(entry.repaidToMe, 300000);
      expect(entry.repaid, 300000);
    });

    test('a person on both sides can flip to the borrow direction', () {
      final entries = computeDebts([
        _tx(
          type: 'expense',
          amount: 100000,
          description: 'Nam',
          category: lend,
        ),
        _tx(
          type: 'income',
          amount: 900000,
          description: 'Nam',
          category: borrowed,
        ),
      ]);

      expect(entries, hasLength(1));
      expect(entries.first.isBorrow, isTrue);
      expect(entries.first.amount, 800000);
    });

    test('a repayment in the other direction nets the same person', () {
      final entries = computeDebts([
        _tx(
          type: 'income',
          amount: 900000,
          description: 'Nam',
          category: borrowed,
        ),
        _tx(
          type: 'expense',
          amount: 200000,
          description: 'Nam',
          category: repaid,
        ),
        _tx(
          type: 'expense',
          amount: 500000,
          description: 'Nam',
          category: lend,
        ),
      ]);

      expect(entries, hasLength(1));
      final entry = entries.first;
      // They owe me 500.000, I owe them 900.000 − 200.000 = 700.000
      // → net 200.000 in my favour.
      expect(entry.isBorrow, isTrue);
      expect(entry.amount, 200000);
      expect(entry.repaidByMe, 200000);
      expect(entry.repaid, 200000);
    });

    test('fully repaid debts become settled entries', () {
      final entries = computeDebts([
        _tx(
          type: 'expense',
          amount: 450000,
          description: 'Đăng',
          category: lend,
        ),
        _tx(
          type: 'income',
          amount: 450000,
          description: 'Đăng',
          category: returned,
        ),
      ]);
      expect(entries, hasLength(1));
      expect(entries.first.settled, isTrue);
      expect(entries.first.kind, isNull);
      expect(entries.first.amount, 450000);
    });

    test('groups by description and falls back to a placeholder', () {
      final entries = computeDebts([
        _tx(
          type: 'expense',
          amount: 100000,
          description: 'Nam',
          category: lend,
        ),
        _tx(
          type: 'expense',
          amount: 200000,
          description: 'Nam',
          category: lend,
        ),
        _tx(type: 'expense', amount: 300000, description: '', category: lend),
      ]);
      expect(
        entries.map((e) => e.person),
        containsAll(['Nam', kUnknownDebtPerson]),
      );
      expect(entries, hasLength(2));
    });

    test('active debts come first (largest first), settled last', () {
      final entries = computeDebts([
        _tx(
          type: 'expense',
          amount: 500000,
          description: 'Settled',
          date: DateTime(2026, 12, 10, 9),
          category: lend,
        ),
        _tx(
          type: 'income',
          amount: 500000,
          description: 'Settled',
          date: DateTime(2026, 12, 11, 9),
          category: returned,
        ),
        _tx(
          type: 'expense',
          amount: 100000,
          description: 'Small',
          category: lend,
        ),
        _tx(
          type: 'expense',
          amount: 900000,
          description: 'Big',
          category: lend,
        ),
      ]);
      expect(entries.map((e) => e.person).toList(), [
        'Big',
        'Small',
        'Settled',
      ]);
      expect(entries.last.settled, isTrue);
    });
  });

  group('groupDebtTransactionsByPerson', () {
    test('groups debt transactions by person and skips other categories', () {
      final food = _category('c9', 'Ăn uống', 'expense');
      final byPerson = groupDebtTransactionsByPerson([
        _tx(
          type: 'expense',
          amount: 100000,
          description: 'Nam',
          category: lend,
        ),
        _tx(
          type: 'income',
          amount: 30000,
          description: 'Nam',
          category: returned,
        ),
        _tx(type: 'expense', amount: 50000, description: 'Vy', category: lend),
        _tx(type: 'expense', amount: 10000, description: 'Nam', category: food),
      ]);
      expect(byPerson.keys, ['Nam', 'Vy']);
      expect(byPerson['Nam'], hasLength(2));
      expect(byPerson['Vy'], hasLength(1));
    });

    test('falls back to the placeholder for empty descriptions', () {
      final byPerson = groupDebtTransactionsByPerson([
        _tx(type: 'expense', amount: 100000, description: '', category: lend),
        _tx(type: 'expense', amount: 50000, description: '  ', category: lend),
      ]);
      expect(byPerson.keys, [kUnknownDebtPerson]);
      expect(byPerson[kUnknownDebtPerson], hasLength(2));
    });
  });

  group('debtRecordSpec / debtCategoryFor', () {
    test('each entry maps to its category and money direction', () {
      expect(
        debtRecordSpec(DebtRecordKind.lend).categoryName,
        kDebtLendCategoryName,
      );
      expect(debtRecordSpec(DebtRecordKind.lend).type, 'expense');
      expect(
        debtRecordSpec(DebtRecordKind.borrow).categoryName,
        kDebtBorrowedCategoryName,
      );
      expect(debtRecordSpec(DebtRecordKind.borrow).type, 'income');
      expect(
        debtRecordSpec(DebtRecordKind.repaidToMe).categoryName,
        kDebtReturnedCategoryName,
      );
      expect(debtRecordSpec(DebtRecordKind.repaidToMe).type, 'income');
      expect(
        debtRecordSpec(DebtRecordKind.repaidByMe).categoryName,
        kDebtRepaidCategoryName,
      );
      expect(debtRecordSpec(DebtRecordKind.repaidByMe).type, 'expense');
    });

    test('the entries split into the Vay and Trả groups', () {
      expect(DebtRecordKind.lend.group, DebtRecordGroup.lending);
      expect(DebtRecordKind.borrow.group, DebtRecordGroup.lending);
      expect(DebtRecordKind.repaidToMe.group, DebtRecordGroup.repayment);
      expect(DebtRecordKind.repaidByMe.group, DebtRecordGroup.repayment);
    });

    test('the money flow follows the direction of the entry', () {
      expect(debtMoneyFlow(DebtRecordKind.lend), DebtMoneyFlow.moneyOut);
      expect(debtMoneyFlow(DebtRecordKind.borrow), DebtMoneyFlow.moneyIn);
      expect(debtMoneyFlow(DebtRecordKind.repaidToMe), DebtMoneyFlow.moneyIn);
      expect(debtMoneyFlow(DebtRecordKind.repaidByMe), DebtMoneyFlow.moneyOut);
    });

    test('picks the matching category for every entry', () {
      final categories = [lend, returned, borrowed, repaid];
      expect(
        debtCategoryFor(
          kind: DebtRecordKind.lend,
          categories: categories,
        )?.name,
        kDebtLendCategoryName,
      );
      expect(
        debtCategoryFor(
          kind: DebtRecordKind.borrow,
          categories: categories,
        )?.name,
        kDebtBorrowedCategoryName,
      );
      expect(
        debtCategoryFor(
          kind: DebtRecordKind.repaidToMe,
          categories: categories,
        )?.name,
        kDebtReturnedCategoryName,
      );
      expect(
        debtCategoryFor(
          kind: DebtRecordKind.repaidByMe,
          categories: categories,
        )?.name,
        kDebtRepaidCategoryName,
      );
    });

    test('returns null when the category is missing', () {
      expect(
        debtCategoryFor(kind: DebtRecordKind.repaidByMe, categories: []),
        isNull,
      );
    });
  });

  group('settlementCategoryFor / debtCreationCategoryFor', () {
    test('settling a lend records a Được trả income', () {
      final category = settlementCategoryFor(
        kind: DebtKind.lend,
        categories: [lend, returned, borrowed],
      );
      expect(category?.name, kDebtReturnedCategoryName);
      expect(category?.type, 'income');
    });

    test('settling a borrow records a Trả nợ expense', () {
      final category = settlementCategoryFor(
        kind: DebtKind.borrow,
        categories: [lend, returned, borrowed, repaid],
      );
      expect(category?.name, kDebtRepaidCategoryName);
      expect(category?.type, 'expense');
    });

    test('a repayment uses the same categories as a settlement', () {
      final lendCategory = repaymentCategoryFor(
        kind: DebtKind.lend,
        categories: [lend, returned, borrowed, repaid],
      );
      final borrowCategory = repaymentCategoryFor(
        kind: DebtKind.borrow,
        categories: [lend, returned, borrowed, repaid],
      );
      expect(lendCategory?.name, kDebtReturnedCategoryName);
      expect(lendCategory?.type, 'income');
      expect(borrowCategory?.name, kDebtRepaidCategoryName);
      expect(borrowCategory?.type, 'expense');
    });

    test(
      'a new lend records a Cho mượn expense, a borrow a Được mượn income',
      () {
        final lendCategory = debtCreationCategoryFor(
          kind: DebtKind.lend,
          categories: [lend, returned, borrowed],
        );
        final borrowCategory = debtCreationCategoryFor(
          kind: DebtKind.borrow,
          categories: [lend, returned, borrowed],
        );
        expect(lendCategory?.name, kDebtLendCategoryName);
        expect(lendCategory?.type, 'expense');
        expect(borrowCategory?.name, kDebtBorrowedCategoryName);
        expect(borrowCategory?.type, 'income');
      },
    );

    test('returns null when the trio is missing', () {
      expect(
        settlementCategoryFor(kind: DebtKind.lend, categories: []),
        isNull,
      );
      expect(
        debtCreationCategoryFor(kind: DebtKind.borrow, categories: []),
        isNull,
      );
    });
  });
}
