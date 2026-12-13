import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:socai/core/blocs/transaction/transaction_bloc.dart';
import 'package:socai/core/models/transaction_model.dart';
import 'package:socai/core/services/debt_service.dart';
import 'package:socai/core/theme/app_theme.dart';
import 'package:socai/features/debt/add_debt_screen.dart';

class MockTransactionBloc extends Mock implements TransactionBloc {}

void main() {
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
  });

  setUp(() {
    bloc = MockTransactionBloc();
    when(() => bloc.state)
        .thenReturn(const TransactionLoaded(transactions: []));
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

  testWidgets('renders the entry form with every tag on screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    expect(find.text('Thêm khoản nợ'), findsOneWidget); // header title
    expect(find.text('Số tiền'), findsOneWidget);
    expect(find.text('Người liên quan'), findsOneWidget);
    expect(find.text('Ngày ghi nợ'), findsOneWidget);
    expect(find.text('Ngày hẹn trả'), findsOneWidget);
    expect(find.text('Ghi chú'), findsOneWidget);
    expect(find.text('Nhắc khi đến hạn trả'), findsOneWidget);

    // All four entries stay visible in one grouped selector.
    final kindGroup = find.byKey(const Key('add-debt-kind-group'));
    expect(kindGroup, findsOneWidget);
    for (final label in [
      'Tôi cho vay',
      'Tôi đi vay',
      'Họ trả lại tôi',
      'Tôi trả lại họ',
    ]) {
      expect(
        find.descendant(of: kindGroup, matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }

    // Cho vay is the default mode.
    expect(find.text('Tiền đi từ tôi'), findsOneWidget);
    expect(find.text('Nhập tên người vay'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the amount direction hint sits at the top right of the amount card',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrap(const AddDebtScreen()));
      await tester.pump();

      final cardRect = tester.getRect(
        find.byKey(const Key('add-debt-amount-card')),
      );
      final amountRect = tester.getRect(
        find.byKey(const Key('add-debt-amount')),
      );
      final hintRect = tester.getRect(
        find.byKey(const Key('add-debt-amount-hint')),
      );

      // The hint shares the card's top row and sits only 8 px from the
      // right border instead of inheriting the card's 16 px content padding.
      expect(hintRect.bottom, lessThan(amountRect.top));
      expect(hintRect.right, closeTo(cardRect.right - 8, 0.5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the selector has no separate Vay or Trả row', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    expect(find.text('Vay'), findsNothing);
    expect(find.text('Trả'), findsNothing);
    expect(find.byKey(const Key('add-debt-kind-group')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('picking a repayment entry updates the form direction', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    await tester.tap(find.text('Tôi trả lại họ'));
    await tester.pump();

    expect(find.text('Tiền đi từ tôi'), findsOneWidget);
    expect(find.text('Lưu khoản đã trả'), findsOneWidget);

    await tester.tap(find.text('Tôi đi vay'));
    await tester.pump();
    expect(find.text('Tiền đến từ họ'), findsOneWidget);
    expect(find.text('Nhập tên người cho vay'), findsOneWidget);
    expect(find.text('Lưu khoản nợ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'picking an entry updates the direction hint and the save label',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrap(const AddDebtScreen()));
      await tester.pump();

      await tester.tap(find.text('Tôi đi vay'));
      await tester.pump();
      expect(find.text('Tiền đến từ họ'), findsOneWidget);
      expect(find.text('Tiền đi từ tôi'), findsNothing);
      expect(find.text('Lưu khoản nợ'), findsOneWidget);

      // A repayment entry switches the save label and the hint.
      await tester.tap(find.text('Tôi trả lại họ'));
      await tester.pump();
      expect(find.text('Tiền đi từ tôi'), findsOneWidget);
      expect(find.text('Lưu khoản đã trả'), findsOneWidget);
      expect(find.text('Lưu khoản nợ'), findsNothing);

      await tester.tap(find.text('Họ trả lại tôi'));
      await tester.pump();
      expect(find.text('Tiền đến từ họ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('only one entry is selected at a time', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    // The selected entry sits on the variant surface, the others on the
    // plain one.
    Color backgroundOf(String label) {
      final container = tester.widget<AnimatedContainer>(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return (container.decoration as BoxDecoration).color!;
    }

    final selected = DesignTokens.fallback.surfaceVariant;
    final unselected = DesignTokens.fallback.surfaceLowest;

    expect(backgroundOf('Tôi cho vay'), selected);
    expect(backgroundOf('Tôi đi vay'), unselected);

    await tester.tap(find.text('Tôi trả lại họ'));
    await tester.pump();

    expect(backgroundOf('Tôi trả lại họ'), selected);
    expect(backgroundOf('Họ trả lại tôi'), unselected);
  });

  testWidgets('every tag fits on a narrow phone without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    // All four tags are on screen at once, even on the smallest phone.
    expect(find.text('Tôi cho vay'), findsOneWidget);
    expect(find.text('Tôi đi vay'), findsOneWidget);
    expect(find.text('Họ trả lại tôi'), findsOneWidget);
    expect(find.text('Tôi trả lại họ'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Every pill still leaves room for its label.
    for (final label in [
      'Tôi cho vay',
      'Tôi đi vay',
      'Họ trả lại tôi',
      'Tôi trả lại họ',
    ]) {
      final pill = tester.getSize(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(pill.width - 44, greaterThan(60), reason: label);
    }
  });

  testWidgets('the kind selector stays compact and keeps every label '
      'readable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    // The grouped selector (two rows of entry pills) must not eat the
    // screen.
    final selectorTop = tester
        .getRect(find.byKey(const Key('add-debt-kind-group')))
        .top;
    final amountTop = tester.getRect(find.text('Số tiền')).top;
    expect(amountTop - selectorTop, lessThan(140));

    // Each pair shares one row. Compare the pills rather than the text
    // baselines because a longer label may wrap to two lines.
    double pillTop(String label) => tester
        .getRect(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        )
        .top;
    expect(pillTop('Tôi cho vay'), closeTo(pillTop('Tôi đi vay'), 1));
    expect(pillTop('Họ trả lại tôi'), closeTo(pillTop('Tôi trả lại họ'), 1));

    // Nothing overflows the screen.
    expect(tester.takeException(), isNull);

    // No label is cut with an ellipsis; longer labels may use two lines.
    for (final label in [
      'Tôi cho vay',
      'Tôi đi vay',
      'Họ trả lại tôi',
      'Tôi trả lại họ',
    ]) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text(label).first,
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
    }

    // The long labels cannot be measured with the test font (it draws
    // every glyph as a full-width square), so the pill's width is checked
    // instead: 44px of chrome (2×12 padding + 16 icon + 4 gap) must leave
    // room for the label — "Trả lại tôi" needs ~65px in Be Vietnam Pro.
    for (final label in [
      'Tôi cho vay',
      'Tôi đi vay',
      'Họ trả lại tôi',
      'Tôi trả lại họ',
    ]) {
      final pill = tester.getSize(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(pill.width - 44, greaterThan(70), reason: label);
    }
  });

  testWidgets('save stays disabled until person and amount are filled', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    final saveButton = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Lưu khoản nợ').last,
        matching: find.byType(FilledButton),
      ),
    );
    expect(saveButton.onPressed, isNull);

    final personField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Nhập tên người vay',
    );
    await tester.enterText(personField, 'Nam');
    await tester.pump();

    final stillDisabled = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Lưu khoản nợ').last,
        matching: find.byType(FilledButton),
      ),
    );
    expect(stillDisabled.onPressed, isNull);
  });

  test('debt category names are the ledger trio', () {
    expect(kDebtLendCategoryName, 'Cho mượn');
    expect(kDebtReturnedCategoryName, 'Được trả');
    expect(kDebtBorrowedCategoryName, 'Được mượn');
    expect(kDebtRepaidCategoryName, 'Trả nợ');
  });
}
