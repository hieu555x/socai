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

  testWidgets('renders the entry form with both groups visible', (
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

    // Both groups are on screen at the same time, each with its two
    // entries. The group subtitles were dropped to keep the section
    // compact — the amount card carries the direction hint instead.
    expect(find.text('Vay'), findsOneWidget);
    expect(find.text('Trả'), findsOneWidget);
    expect(find.text('Cho vay'), findsOneWidget);
    expect(find.text('Đi vay'), findsOneWidget);
    expect(find.text('Trả lại tôi'), findsOneWidget);
    expect(find.text('Trả lại họ'), findsOneWidget);

    // Cho vay is the default mode.
    expect(find.text('Vay • Bạn đưa tiền cho họ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'picking an entry updates the direction hint and the save label',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrap(const AddDebtScreen()));
      await tester.pump();

      await tester.tap(find.text('Đi vay'));
      await tester.pump();
      expect(find.text('Vay • Bạn mượn tiền từ họ'), findsOneWidget);
      expect(find.text('Vay • Bạn đưa tiền cho họ'), findsNothing);
      expect(find.text('Lưu khoản nợ'), findsOneWidget);

      // A repayment entry switches the save label and the hint.
      await tester.tap(find.text('Trả lại tôi'));
      await tester.pump();
      expect(find.text('Trả • Họ trả lại tiền cho bạn'), findsOneWidget);
      expect(find.text('Lưu khoản đã trả'), findsOneWidget);
      expect(find.text('Lưu khoản nợ'), findsNothing);

      await tester.tap(find.text('Trả lại họ'));
      await tester.pump();
      expect(find.text('Trả • Bạn trả lại tiền cho họ'), findsOneWidget);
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
    final unselected = Theme.of(tester.element(find.text('Cho vay')))
        .colorScheme
        .surface;

    expect(backgroundOf('Cho vay'), selected);
    expect(backgroundOf('Đi vay'), unselected);

    await tester.tap(find.text('Trả lại họ'));
    await tester.pump();

    expect(backgroundOf('Trả lại họ'), selected);
    expect(backgroundOf('Cho vay'), unselected);
    expect(backgroundOf('Trả lại tôi'), unselected);
  });

  testWidgets('the Trả group fits on a narrow phone without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    expect(find.text('Trả lại tôi'), findsOneWidget);
    expect(find.text('Trả lại họ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Vay / Trả section stays compact and keeps every label '
      'readable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const AddDebtScreen()));
    await tester.pump();

    // The section (group labels + entry chips) must not eat the screen.
    final vayTop = tester.getRect(find.text('Vay')).top;
    final amountTop = tester.getRect(find.text('Số tiền')).top;
    // Budget: the compact layout sits around 210px; the old two-card
    // layout needed ~290px.
    expect(amountTop - vayTop, lessThan(230));

    // The Vay pair always shares one row.
    expect(
      tester.getRect(find.text('Cho vay')).top,
      tester.getRect(find.text('Đi vay')).top,
    );

    // Nothing overflows the screen.
    expect(tester.takeException(), isNull);

    // No label is cut with an ellipsis.
    for (final label in ['Cho vay', 'Đi vay', 'Trả lại tôi', 'Trả lại họ']) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text(label).first,
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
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
      (w) =>
          w is TextField &&
          w.decoration?.hintText == 'Nhập tên người vay hoặc cho vay',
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
