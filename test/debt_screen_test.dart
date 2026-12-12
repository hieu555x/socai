import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:socai/core/blocs/transaction/transaction_bloc.dart';
import 'package:socai/core/models/category_model.dart';
import 'package:socai/core/models/transaction_model.dart';
import 'package:socai/core/services/debt_service.dart';
import 'package:socai/features/debt/debt_screen.dart';

class MockTransactionBloc extends Mock implements TransactionBloc {}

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
  required String description,
  required CategoryModel category,
  DateTime? date,
}) {
  return TransactionModel(
    id: 't-$description-$amount',
    userId: 'user',
    amount: amount,
    type: type,
    categoryId: category.id,
    description: description,
    transactionDate: date ?? DateTime(2026, 12, 5, 10, 30),
    createdAt: DateTime(2026, 12, 5, 10, 30),
    updatedAt: DateTime(2026, 12, 5, 10, 30),
    category: category,
  );
}

void main() {
  final lend = _category('c1', kDebtLendCategoryName, 'expense');

  late MockTransactionBloc bloc;

  setUpAll(() {
    registerFallbackValue(const LoadTransactions());
    registerFallbackValue(
      AddTransaction(
        transaction: TransactionModel(
          userId: 'user',
          amount: 1,
          type: 'income',
          transactionDate: DateTime(2026),
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ),
    );
    registerFallbackValue(
      UpdateTransaction(
        transaction: TransactionModel(
          userId: 'user',
          amount: 1,
          type: 'income',
          transactionDate: DateTime(2026),
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ),
    );
    registerFallbackValue(const UpdateTransactions(transactions: []));
  });

  setUp(() {
    bloc = MockTransactionBloc();
    when(() => bloc.state)
        .thenReturn(TransactionLoaded(transactions: const []));
    when(() => bloc.add(any())).thenReturn(null);
    when(() => bloc.stream)
        .thenAnswer((_) => const Stream<TransactionState>.empty());
  });

  Widget wrap(Widget child) {
    return BlocProvider<TransactionBloc>.value(
      value: bloc,
      child: MaterialApp(home: child),
    );
  }

  testWidgets('renders the summary, filter chips and one card per person', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    when(() => bloc.state).thenReturn(
      TransactionLoaded(
        transactions: [
          _tx(
            type: 'expense',
            amount: 850000,
            description: 'Nam',
            category: lend,
          ),
        ],
      ),
    );

    await tester.pumpWidget(wrap(const DebtScreen()));
    await tester.pump();

    expect(find.text('Sổ nợ'), findsOneWidget);
    expect(find.text('Chi tiết công nợ'), findsOneWidget);
    expect(find.text('Chênh lệch ròng'), findsOneWidget);
    expect(find.text('Nam'), findsOneWidget);
    // The lend amount appears three times: the Cho vay summary, the net
    // banner and the card itself.
    expect(find.textContaining('850.000'), findsNWidgets(3));
    // Settle affordance for an active lend entry.
    expect(find.text('Đã thu'), findsOneWidget);
  });

  testWidgets('settle without a session shows a login snackbar instead of '
      'dispatching', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    when(() => bloc.state).thenReturn(
      TransactionLoaded(
        transactions: [
          _tx(
            type: 'expense',
            amount: 850000,
            description: 'Nam',
            category: lend,
          ),
        ],
      ),
    );

    await tester.pumpWidget(wrap(const DebtScreen()));
    await tester.pump();

    await tester.tap(find.text('Đã thu'));
    await tester.pump();

    // No Supabase session in widget tests → guarded, nothing dispatched.
    verifyNever(() => bloc.add(any()));
    expect(find.textContaining('đăng nhập'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no debt transactions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const DebtScreen()));
    await tester.pump();

    expect(find.text('Chưa có khoản nợ nào'), findsOneWidget);
    // The add action is present (it enables once the debt categories
    // finish seeding).
    expect(find.text('Thêm khoản nợ'), findsOneWidget);
  });

  testWidgets('filter chips narrow the visible cards', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    when(() => bloc.state).thenReturn(
      TransactionLoaded(
        transactions: [
          _tx(
            type: 'expense',
            amount: 100000,
            description: 'Nam',
            category: lend,
          ),
          _tx(
            type: 'expense',
            amount: 200000,
            description: 'Vy',
            category: lend,
            date: DateTime(2026, 12, 6, 10, 30),
          ),
        ],
      ),
    );

    await tester.pumpWidget(wrap(const DebtScreen()));
    await tester.pump();
    expect(find.text('Nam'), findsOneWidget);
    expect(find.text('Vy'), findsOneWidget);

    await tester.tap(find.text('Cho vay (2)'));
    await tester.pump();
    expect(find.text('Nam'), findsOneWidget);

    await tester.tap(find.text('Đã tất toán (0)'));
    await tester.pump();
    expect(find.text('Nam'), findsNothing);
    expect(find.textContaining('phù hợp bộ lọc'), findsOneWidget);
  });

  group('edit dialog', () {
    testWidgets('opens prefilled and dispatches nothing when unchanged', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(640, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => bloc.state).thenReturn(
        TransactionLoaded(
          transactions: [
            _tx(
              type: 'expense',
              amount: 850000,
              description: 'Nam',
              category: lend,
            ),
          ],
        ),
      );

      await tester.pumpWidget(wrap(const DebtScreen()));
      await tester.pump();

      await tester.tap(find.text('Nam'));
      await tester.pumpAndSettle();

      expect(find.text('Sửa khoản nợ'), findsOneWidget);
      final personField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Người'),
      );
      expect(personField.controller!.text, 'Nam');
      final amountField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Số tiền'),
      );
      expect(amountField.enabled, isTrue);
      expect(amountField.controller!.text, '850.000');

      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      // Nothing changed → no event, dialog closed.
      verifyNever(() => bloc.add(any()));
      expect(find.text('Sửa khoản nợ'), findsNothing);
    });

    testWidgets('saving a change closes the dialog and flags the update', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(640, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => bloc.state).thenReturn(
        TransactionLoaded(
          transactions: [
            _tx(
              type: 'expense',
              amount: 850000,
              description: 'Nam',
              category: lend,
            ),
          ],
        ),
      );

      await tester.pumpWidget(wrap(const DebtScreen()));
      await tester.pump();

      await tester.tap(find.text('Nam'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Người'),
        'Nam Đặng',
      );
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      // The event mapping is covered by the debtEditEventFor unit tests;
      // without a session nothing is dispatched.
      expect(find.text('Sửa khoản nợ'), findsNothing);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets(
      'aggregated entries lock amount/date and rename every transaction',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(640, 1600));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final returned = _category('c2', kDebtReturnedCategoryName, 'income');
        when(() => bloc.state).thenReturn(
          TransactionLoaded(
            transactions: [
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
            ],
          ),
        );

        await tester.pumpWidget(wrap(const DebtScreen()));
        await tester.pump();

        await tester.tap(find.text('Nam'));
        await tester.pumpAndSettle();

        final amountField = tester.widget<TextField>(
          find.widgetWithText(TextField, 'Số tiền'),
        );
        expect(amountField.enabled, isFalse);
        expect(find.textContaining('chỉ đổi được tên người'), findsOneWidget);

        // The person field stays editable and saves.
        await tester.enterText(
          find.widgetWithText(TextField, 'Người'),
          'Nam mới',
        );
        await tester.tap(find.text('Lưu'));
        await tester.pumpAndSettle();

        expect(find.text('Sửa khoản nợ'), findsNothing);
        verifyNever(() => bloc.add(any()));
      },
    );
  });

  group('debtEditEventFor', () {
    final single = [
      _tx(type: 'expense', amount: 850000, description: 'Nam', category: lend),
    ];
    final singleEntry = computeDebts(single).single;

    test('single transaction builds UpdateTransaction with new values', () {
      final date = DateTime(2026, 12, 1, 9, 30);
      final event = debtEditEventFor(singleEntry, single, (
        person: 'Nam Đặng',
        amount: 900000,
        date: date,
      ));

      expect(event, isA<UpdateTransaction>());
      final update = event! as UpdateTransaction;
      expect(update.transaction.id, 't-Nam-850000.0');
      expect(update.transaction.description, 'Nam Đặng');
      expect(update.transaction.amount, 900000);
      expect(update.transaction.transactionDate, date);
      // Kind-defining fields stay untouched.
      expect(update.transaction.type, 'expense');
      expect(update.transaction.categoryId, 'c1');
    });

    test('single transaction returns null when nothing changed', () {
      final event = debtEditEventFor(singleEntry, single, (
        person: 'Nam',
        amount: 850000,
        date: single.single.transactionDate,
      ));
      expect(event, isNull);
    });

    test('aggregated card renames every transaction in one bulk event', () {
      final returned = _category('c2', kDebtReturnedCategoryName, 'income');
      final personTransactions = [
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
      ];
      final entry = computeDebts(personTransactions).single;

      final event = debtEditEventFor(entry, personTransactions, (
        person: 'Nam mới',
        amount: null,
        date: null,
      ));

      expect(event, isA<UpdateTransactions>());
      final update = event! as UpdateTransactions;
      expect(update.transactions, hasLength(2));
      expect(
        update.transactions.every((t) => t.description == 'Nam mới'),
        isTrue,
      );
      // Amounts, kinds and dates stay untouched on a rename.
      expect(update.transactions.map((t) => t.amount).toList(), [
        100000,
        30000,
      ]);
      expect(update.transactions.map((t) => t.type).toList(), [
        'expense',
        'income',
      ]);
    });

    test('aggregated card returns null when the person is unchanged', () {
      final returned = _category('c2', kDebtReturnedCategoryName, 'income');
      final personTransactions = [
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
      ];
      final entry = computeDebts(personTransactions).single;

      final event = debtEditEventFor(entry, personTransactions, (
        person: 'Nam',
        amount: null,
        date: null,
      ));
      expect(event, isNull);
    });
  });
}
