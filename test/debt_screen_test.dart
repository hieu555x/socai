import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:socai/core/blocs/transaction/transaction_bloc.dart';
import 'package:socai/core/models/category_model.dart';
import 'package:socai/core/models/transaction_model.dart';
import 'package:socai/core/services/debt_service.dart';
import 'package:socai/core/widgets/shell_header.dart';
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
  String? notes,
}) {
  return TransactionModel(
    id: 't-$description-$amount',
    userId: 'user',
    amount: amount,
    type: type,
    categoryId: category.id,
    description: description,
    notes: notes,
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
    registerFallbackValue(const DeleteTransaction(id: null));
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
    // The top bar follows the shell pattern: greeting + title + the add
    // action on the right.
    expect(find.byType(ShellHeader), findsOneWidget);
    expect(find.text('Chào bạn'), findsOneWidget);
    expect(find.text('Thêm khoản nợ'), findsOneWidget);
    // The net banner became a per-person overview.
    expect(find.text('Người liên quan'), findsOneWidget);
    expect(find.text('Chênh lệch ròng'), findsNothing);
    expect(find.text('Còn nợ tôi'), findsOneWidget);
    // The person shows up in the overview and on the card.
    expect(find.text('Nam'), findsNWidgets(2));
    // The lend amount appears three times: the Cho vay summary, the
    // people overview and the card itself.
    expect(find.textContaining('850.000'), findsNWidgets(3));
    // Settle + repayment affordances for an active lend entry.
    expect(find.text('Tất toán'), findsOneWidget);
    expect(find.text('Đã trả'), findsOneWidget);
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

    await tester.tap(find.text('Tất toán'));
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
    expect(find.text('Nam'), findsNWidgets(2));
    expect(find.text('Vy'), findsNWidgets(2));

    await tester.tap(find.text('Cho vay (2)'));
    await tester.pump();
    expect(find.text('Nam'), findsNWidgets(2));

    await tester.tap(find.text('Đã tất toán (0)'));
    await tester.pump();
    // The overview always lists every person; only the cards are filtered.
    expect(find.text('Nam'), findsOneWidget);
    expect(find.textContaining('phù hợp bộ lọc'), findsOneWidget);
  });

  testWidgets('the summary tiles select the matching filter with an animated '
      'selection', (tester) async {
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
            type: 'income',
            amount: 400000,
            description: 'Vy',
            category: _category('c3', kDebtBorrowedCategoryName, 'income'),
          ),
        ],
      ),
    );

    await tester.pumpWidget(wrap(const DebtScreen()));
    await tester.pump();

    // Nothing is selected initially — both tiles sit at rest.
    expect(
      tester
          .widget<AnimatedScale>(
            find.descendant(
              of: find.byKey(const Key('debt-summary-lend')),
              matching: find.byType(AnimatedScale),
            ),
          )
          .scale,
      1,
    );

    // Tapping the Cho vay tile selects it (and filters the borrow card out).
    await tester.tap(find.byKey(const Key('debt-summary-lend')));
    await tester.pump();
    expect(
      tester
          .widget<AnimatedScale>(
            find.descendant(
              of: find.byKey(const Key('debt-summary-lend')),
              matching: find.byType(AnimatedScale),
            ),
          )
          .scale,
      1.03,
    );
    expect(
      tester
          .widget<AnimatedScale>(
            find.descendant(
              of: find.byKey(const Key('debt-summary-borrow')),
              matching: find.byType(AnimatedScale),
            ),
          )
          .scale,
      1,
    );
    expect(find.byKey(const Key('debt-card-person-Vy')), findsNothing);
    expect(find.byKey(const Key('debt-card-person-Nam')), findsOneWidget);

    // Tapping it again returns to "Tất cả".
    await tester.tap(find.byKey(const Key('debt-summary-lend')));
    await tester.pump();
    expect(
      tester
          .widget<AnimatedScale>(
            find.descendant(
              of: find.byKey(const Key('debt-summary-lend')),
              matching: find.byType(AnimatedScale),
            ),
          )
          .scale,
      1,
    );
    expect(find.byKey(const Key('debt-card-person-Vy')), findsOneWidget);
  });

  testWidgets('the people overview nets what is owed and what was paid', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final returned = _category('c2', kDebtReturnedCategoryName, 'income');
    when(() => bloc.state).thenReturn(
      TransactionLoaded(
        transactions: [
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
        ],
      ),
    );

    await tester.pumpWidget(wrap(const DebtScreen()));
    await tester.pump();

    expect(find.text('Người liên quan'), findsOneWidget);
    // 1.000.000 − 300.000 = 700.000 still owed (summary, overview, card).
    expect(find.text('Còn nợ tôi'), findsOneWidget);
    expect(find.textContaining('700.000'), findsNWidgets(3));
    // The people overview names the repayment direction instead of showing
    // an ambiguous combined "Đã trả" total.
    expect(find.text('Họ đã trả tôi: 300.000 ₫'), findsOneWidget);
    expect(find.text('Đã trả 300.000 ₫'), findsOneWidget);
  });

  testWidgets('people overview shows repayment totals by direction', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final returned = _category('c2', kDebtReturnedCategoryName, 'income');
    final borrowed = _category('c3', kDebtBorrowedCategoryName, 'income');
    final repaid = _category('c4', kDebtRepaidCategoryName, 'expense');
    when(() => bloc.state).thenReturn(
      TransactionLoaded(
        transactions: [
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
            amount: 900000,
            description: 'Vy',
            category: borrowed,
          ),
          _tx(
            type: 'expense',
            amount: 400000,
            description: 'Vy',
            category: repaid,
          ),
        ],
      ),
    );

    await tester.pumpWidget(wrap(const DebtScreen()));
    await tester.pump();

    expect(find.text('Họ đã trả tôi: 300.000 ₫'), findsOneWidget);
    expect(find.text('Tôi đã trả họ: 400.000 ₫'), findsOneWidget);
  });

  group('repayment popup', () {
    testWidgets('opens prefilled with the open debt and blocks overpayment', (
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

      await tester.tap(find.text('Đã trả'));
      await tester.pumpAndSettle();

      expect(find.text('Ghi nhận đã trả'), findsOneWidget);
      expect(find.text('Nam đã trả lại bạn'), findsOneWidget);
      final amountField = tester.widget<TextField>(
        find.byKey(const Key('debt-repay-amount')),
      );
      expect(amountField.controller!.text, '850.000');

      // Saving is blocked until the amount is valid again.
      await tester.enterText(
        find.byKey(const Key('debt-repay-amount')),
        '900.000',
      );
      await tester.pump();
      expect(
        find.text('Số tiền không được vượt quá số đang còn nợ'),
        findsOneWidget,
      );
      final saveButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Lưu'),
      );
      expect(saveButton.onPressed, isNull);

      // Back to a valid amount → the popup can be saved. Without a session
      // nothing is dispatched, only the login snackbar shows.
      await tester.enterText(
        find.byKey(const Key('debt-repay-amount')),
        '200.000',
      );
      await tester.pump();
      final enabledSave = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Lưu'),
      );
      expect(enabledSave.onPressed, isNotNull);

      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      expect(find.text('Ghi nhận đã trả'), findsNothing);
      verifyNever(() => bloc.add(any()));
      expect(find.textContaining('đăng nhập'), findsOneWidget);
    });
  });

  group('debt transaction list', () {
    testWidgets('lists every debt transaction behind the person card', (
      tester,
    ) async {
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
              date: DateTime(2026, 12, 5, 10, 30),
            ),
            _tx(
              type: 'income',
              amount: 30000,
              description: 'Nam',
              category: returned,
              notes: 'Trả phần đầu',
              date: DateTime(2026, 12, 6, 10, 30),
            ),
          ],
        ),
      );

      await tester.pumpWidget(wrap(const DebtScreen()));
      await tester.pump();

      await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
      await tester.pumpAndSettle();

      expect(find.text('Khoản nợ của Nam'), findsOneWidget);
      expect(find.text('2 khoản'), findsOneWidget);
      expect(find.text('Tôi cho vay'), findsOneWidget);
      expect(find.text('Họ trả lại tôi'), findsOneWidget);
      expect(find.text('-100.000 ₫'), findsOneWidget);
      expect(find.text('+30.000 ₫'), findsOneWidget);
      expect(find.text('Trả phần đầu'), findsOneWidget);
      expect(find.text('Sửa'), findsNWidgets(2));
      expect(find.text('Xóa'), findsNWidgets(2));

      // Deleting the whole group is no longer exposed from the list.
      expect(find.byTooltip('Xóa khoản nợ'), findsNothing);
      expect(find.textContaining('Toàn bộ'), findsNothing);
    });

    testWidgets('edits one row with that row amount and note', (tester) async {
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
              date: DateTime(2026, 12, 5, 10, 30),
            ),
            _tx(
              type: 'income',
              amount: 30000,
              description: 'Nam',
              category: returned,
              notes: 'Trả phần đầu',
              date: DateTime(2026, 12, 6, 10, 30),
            ),
          ],
        ),
      );

      await tester.pumpWidget(wrap(const DebtScreen()));
      await tester.pump();

      await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sửa').first);
      await tester.pumpAndSettle();

      expect(find.text('Sửa khoản nợ'), findsOneWidget);
      final amountField = tester.widget<TextField>(
        find.byKey(const Key('debt-transaction-edit-amount')),
      );
      expect(amountField.controller!.text, '30.000');
      final noteField = tester.widget<TextField>(
        find.byKey(const Key('debt-transaction-edit-note')),
      );
      expect(noteField.controller!.text, 'Trả phần đầu');

      await tester.enterText(
        find.byKey(const Key('debt-transaction-edit-amount')),
        '35.000',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
      await tester.pumpAndSettle();

      // The list closes after the action. Without a session the action is
      // guarded and nothing is dispatched.
      expect(find.text('Khoản nợ của Nam'), findsNothing);
      expect(find.textContaining('đăng nhập'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('deletes one row after a single-row confirmation', (
      tester,
    ) async {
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
              date: DateTime(2026, 12, 5, 10, 30),
            ),
            _tx(
              type: 'income',
              amount: 30000,
              description: 'Nam',
              category: returned,
              date: DateTime(2026, 12, 6, 10, 30),
            ),
          ],
        ),
      );

      await tester.pumpWidget(wrap(const DebtScreen()));
      await tester.pump();

      await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa').first);
      await tester.pumpAndSettle();

      expect(find.text('Xóa khoản nợ này?'), findsOneWidget);
      expect(
        find.textContaining('Họ trả lại tôi • 30.000 ₫ với Nam'),
        findsOneWidget,
      );
      expect(find.textContaining('Toàn bộ'), findsNothing);

      // Cancelling keeps the list and every row intact.
      await tester.tap(find.text('Giữ lại'));
      await tester.pumpAndSettle();
      expect(find.text('Khoản nợ của Nam'), findsOneWidget);
      expect(find.text('Sửa'), findsNWidgets(2));

      await tester.tap(find.text('Xóa').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa khoản nợ'));
      await tester.pumpAndSettle();

      expect(find.text('Khoản nợ của Nam'), findsNothing);
      expect(find.textContaining('đăng nhập'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });

    testWidgets('renames the person as a separate group action', (
      tester,
    ) async {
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
          ],
        ),
      );

      await tester.pumpWidget(wrap(const DebtScreen()));
      await tester.pump();

      await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đổi tên'));
      await tester.pumpAndSettle();

      final personField = tester.widget<TextField>(
        find.byKey(const Key('debt-rename-person')),
      );
      expect(personField.controller!.text, 'Nam');
      await tester.enterText(
        find.byKey(const Key('debt-rename-person')),
        'Nam mới',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Đổi tên'));
      await tester.pumpAndSettle();

      expect(find.text('Khoản nợ của Nam'), findsNothing);
      expect(find.textContaining('đăng nhập'), findsOneWidget);
      verifyNever(() => bloc.add(any()));
    });
  });
  group('debtEditEventFor', () {
    final transaction = _tx(
      type: 'expense',
      amount: 850000,
      description: 'Nam',
      category: lend,
      notes: 'Tiền mượn',
    );

    test('row update builds UpdateTransaction with new values', () {
      final date = DateTime(2026, 12, 1, 9, 30);
      final event = debtEditEventFor(
        DebtEditUpdate(
          transaction: transaction,
          amount: 900000,
          date: date,
          note: 'Ăn trưa tuần trước',
        ),
        [transaction],
      );

      expect(event, isA<UpdateTransaction>());
      final update = event! as UpdateTransaction;
      expect(update.transaction.id, 't-Nam-850000.0');
      expect(update.transaction.description, 'Nam');
      expect(update.transaction.amount, 900000);
      expect(update.transaction.transactionDate, date);
      expect(update.transaction.notes, 'Ăn trưa tuần trước');
      // Kind-defining fields stay untouched.
      expect(update.transaction.type, 'expense');
      expect(update.transaction.categoryId, 'c1');
    });

    test('row update returns null when nothing changed', () {
      final event = debtEditEventFor(
        DebtEditUpdate(
          transaction: transaction,
          amount: transaction.amount,
          date: transaction.transactionDate,
          note: transaction.notes!,
        ),
        [transaction],
      );
      expect(event, isNull);
    });

    test('row update clears the note with an empty value', () {
      final event = debtEditEventFor(
        DebtEditUpdate(
          transaction: transaction,
          amount: transaction.amount,
          date: transaction.transactionDate,
          note: '',
        ),
        [transaction],
      );

      expect(event, isA<UpdateTransaction>());
      expect((event! as UpdateTransaction).transaction.notes, isNull);
    });

    test('row delete builds DeleteTransaction for that row only', () {
      final event = debtEditEventFor(
        DebtTransactionDelete(transaction: transaction),
        [transaction],
      );

      expect(event, isA<DeleteTransaction>());
      expect((event! as DeleteTransaction).id, 't-Nam-850000.0');
    });

    test('person rename updates every transaction in one bulk event', () {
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

      final event = debtEditEventFor(
        const DebtPersonRename(person: 'Nam mới'),
        personTransactions,
      );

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

    test('person rename returns null when the person is unchanged', () {
      final event = debtEditEventFor(const DebtPersonRename(person: 'Nam'), [
        transaction,
      ]);
      expect(event, isNull);
    });

    test('unknown person rename stays a no-op when unchanged', () {
      final unknown = _tx(
        type: 'expense',
        amount: 850000,
        description: '',
        category: lend,
      );
      final event = debtEditEventFor(
        const DebtPersonRename(person: kUnknownDebtPerson),
        [unknown],
      );
      expect(event, isNull);
    });

    test('person rename carries each transaction note through', () {
      final returned = _category('c2', kDebtReturnedCategoryName, 'income');
      final personTransactions = [
        _tx(
          type: 'expense',
          amount: 100000,
          description: 'Nam',
          category: lend,
          notes: 'Tiền cọc',
        ),
        _tx(
          type: 'income',
          amount: 30000,
          description: 'Nam',
          category: returned,
          notes: 'Trả phần đầu',
        ),
      ];

      final event = debtEditEventFor(
        const DebtPersonRename(person: 'Nam mới'),
        personTransactions,
      );

      final update = event! as UpdateTransactions;
      expect(update.transactions.map((t) => t.notes).toList(), [
        'Tiền cọc',
        'Trả phần đầu',
      ]);
    });
  });
}
