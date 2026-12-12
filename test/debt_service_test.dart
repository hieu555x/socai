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

  group('settlementCategoryFor / debtCreationCategoryFor', () {
    test('settling a lend records a Được trả income', () {
      final category = settlementCategoryFor(
        kind: DebtKind.lend,
        categories: [lend, returned, borrowed],
      );
      expect(category?.name, kDebtReturnedCategoryName);
      expect(category?.type, 'income');
    });

    test('settling a borrow records a Cho mượn expense', () {
      final category = settlementCategoryFor(
        kind: DebtKind.borrow,
        categories: [lend, returned, borrowed],
      );
      expect(category?.name, kDebtLendCategoryName);
      expect(category?.type, 'expense');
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
