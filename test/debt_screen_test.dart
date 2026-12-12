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
    registerFallbackValue(const DeleteTransactions(transactions: []));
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
    expect(find.text('Đã trả 300.000 ₫'), findsNWidgets(2));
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

      await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
      await tester.pumpAndSettle();

      expect(find.text('Chỉnh sửa khoản nợ'), findsOneWidget);
      final personField = tester.widget<TextField>(
        find.byKey(const Key('debt-edit-person')),
      );
      expect(personField.controller!.text, 'Nam');
      final amountField = tester.widget<TextField>(
        find.byKey(const Key('debt-edit-amount')),
      );
      expect(amountField.enabled, isTrue);
      expect(amountField.controller!.text, '850.000');
      final noteField = tester.widget<TextField>(
        find.byKey(const Key('debt-edit-note')),
      );
      expect(noteField.enabled, isTrue);
      expect(noteField.controller!.text, '');
      // Direction is displayed, not editable; the reminder switch is a
      // design-only placeholder until notifications ship.
      expect(find.text('Bạn đưa tiền'), findsOneWidget);
      final reminder = tester.widget<Switch>(find.byType(Switch));
      expect(reminder.onChanged, isNull);

      await tester.tap(find.text('Cập nhật'));
      await tester.pumpAndSettle();

      // Nothing changed → no event, dialog closed.
      verifyNever(() => bloc.add(any()));
      expect(find.text('Chỉnh sửa khoản nợ'), findsNothing);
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

      await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('debt-edit-person')),
        'Nam Đặng',
      );
      await tester.tap(find.text('Cập nhật'));
      await tester.pumpAndSettle();

      // The event mapping is covered by the debtEditEventFor unit tests;
      // without a session nothing is dispatched.
      expect(find.text('Chỉnh sửa khoản nợ'), findsNothing);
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

        await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
        await tester.pumpAndSettle();

        final amountField = tester.widget<TextField>(
          find.byKey(const Key('debt-edit-amount')),
        );
        expect(amountField.enabled, isFalse);
        final noteField = tester.widget<TextField>(
          find.byKey(const Key('debt-edit-note')),
        );
        expect(noteField.enabled, isFalse);
        expect(find.textContaining('chỉ đổi được tên người'), findsOneWidget);

        // The person field stays editable and saves.
        await tester.enterText(
          find.byKey(const Key('debt-edit-person')),
          'Nam mới',
        );
        await tester.tap(find.text('Cập nhật'));
        await tester.pumpAndSettle();

        expect(find.text('Chỉnh sửa khoản nợ'), findsNothing);
        verifyNever(() => bloc.add(any()));
      },
    );

    testWidgets(
      'delete confirm popup stacks over the dialog and closes with a request',
      (tester) async {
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

        await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
        await tester.pumpAndSettle();

        // The confirm popup is hidden until the trash button is tapped.
        expect(find.text('Giữ lại'), findsNothing);
        await tester.tap(find.byTooltip('Xóa khoản nợ'));
        await tester.pumpAndSettle();

        // Two popups are stacked: the edit dialog stays open underneath.
        expect(find.text('Chỉnh sửa khoản nợ'), findsOneWidget);
        expect(find.textContaining('sẽ bị xóa vĩnh viễn'), findsOneWidget);
        expect(find.textContaining('giao dịch của khoản này'), findsNothing);

        // Giữ lại closes only the confirm popup — editing continues.
        await tester.tap(find.text('Giữ lại'));
        await tester.pumpAndSettle();
        expect(find.text('Giữ lại'), findsNothing);
        expect(find.text('Chỉnh sửa khoản nợ'), findsOneWidget);

        // Confirming closes both popups; without a session only the login
        // snackbar shows and nothing is dispatched.
        await tester.tap(find.byTooltip('Xóa khoản nợ'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xác nhận xóa'));
        await tester.pumpAndSettle();

        expect(find.text('Chỉnh sửa khoản nợ'), findsNothing);
        expect(find.textContaining('đăng nhập'), findsOneWidget);
        verifyNever(() => bloc.add(any()));
      },
    );

    testWidgets(
      'delete popup lists the transaction count on aggregated cards',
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

        await tester.tap(find.byKey(const Key('debt-card-person-Nam')));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Xóa khoản nợ'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Toàn bộ 2 giao dịch'), findsOneWidget);

        await tester.tap(find.text('Giữ lại'));
        await tester.pumpAndSettle();
        expect(find.text('Chỉnh sửa khoản nợ'), findsOneWidget);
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
      final event = debtEditEventFor(
        singleEntry,
        single,
        DebtEditUpdate(person: 'Nam Đặng', amount: 900000, date: date),
      );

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
      final event = debtEditEventFor(
        singleEntry,
        single,
        DebtEditUpdate(
          person: 'Nam',
          amount: 850000,
          date: single.single.transactionDate,
        ),
      );
      expect(event, isNull);
    });

    test('single transaction carries a new note through the update', () {
      final event = debtEditEventFor(
        singleEntry,
        single,
        DebtEditUpdate(
          person: 'Nam',
          amount: 850000,
          date: single.single.transactionDate,
          note: 'Ăn trưa tuần trước',
        ),
      );

      expect(event, isA<UpdateTransaction>());
      final update = event! as UpdateTransaction;
      expect(update.transaction.notes, 'Ăn trưa tuần trước');
      // Everything else stays untouched.
      expect(update.transaction.description, 'Nam');
      expect(update.transaction.amount, 850000);
    });

    test('single transaction clears the note with an empty value', () {
      final noted = [
        _tx(
          type: 'expense',
          amount: 850000,
          description: 'Nam',
          category: lend,
          notes: 'Ăn trưa tuần trước',
        ),
      ];
      final notedEntry = computeDebts(noted).single;

      final event = debtEditEventFor(
        notedEntry,
        noted,
        DebtEditUpdate(
          person: 'Nam',
          amount: 850000,
          date: noted.single.transactionDate,
          note: '',
        ),
      );

      expect(event, isA<UpdateTransaction>());
      expect((event! as UpdateTransaction).transaction.notes, isNull);
    });

    test('unchanged note alone keeps the event null', () {
      final noted = [
        _tx(
          type: 'expense',
          amount: 850000,
          description: 'Nam',
          category: lend,
          notes: 'Ăn trưa tuần trước',
        ),
      ];
      final notedEntry = computeDebts(noted).single;

      final event = debtEditEventFor(
        notedEntry,
        noted,
        DebtEditUpdate(
          person: 'Nam',
          amount: 850000,
          date: noted.single.transactionDate,
          note: 'Ăn trưa tuần trước',
        ),
      );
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

      final event = debtEditEventFor(
        entry,
        personTransactions,
        const DebtEditUpdate(person: 'Nam mới'),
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

      final event = debtEditEventFor(
        entry,
        personTransactions,
        const DebtEditUpdate(person: 'Nam'),
      );
      expect(event, isNull);
    });

    test(
      'aggregated card carries each transaction note through the rename',
      () {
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
        final entry = computeDebts(personTransactions).single;

        final event = debtEditEventFor(
          entry,
          personTransactions,
          const DebtEditUpdate(person: 'Nam mới'),
        );

        final update = event! as UpdateTransactions;
        expect(update.transactions.map((t) => t.notes).toList(), [
          'Tiền cọc',
          'Trả phần đầu',
        ]);
      },
    );
  });
}
