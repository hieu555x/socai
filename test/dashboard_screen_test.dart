import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:socai/core/blocs/transaction/transaction_bloc.dart';
import 'package:socai/core/models/transaction_model.dart';
import 'package:socai/features/dashboard/dashboard_screen.dart';

class MockTransactionBloc extends Mock implements TransactionBloc {}

void main() {
  late MockTransactionBloc bloc;

  setUp(() {
    bloc = MockTransactionBloc();
    registerFallbackValue(const LoadTransactions());
    when(() => bloc.stream).thenAnswer((_) => const Stream.empty());
    when(() => bloc.state).thenReturn(const TransactionInitial());
    when(() => bloc.close()).thenAnswer((_) async {});
  });

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: ThemeData(colorSchemeSeed: Colors.red, useMaterial3: true),
      home: BlocProvider<TransactionBloc>.value(value: bloc, child: child),
    );
  }

  group('DashboardScreen', () {
    testWidgets('renders greeting and add button', (tester) async {
      await tester.pumpWidget(wrap(const DashboardScreen()));
      await tester.pump();

      expect(find.textContaining('Chào'), findsOneWidget);
      // "Ghi chi tiêu" appears in the header action; use findsWidgets since
      // the empty-state screen may also render its own button.
      expect(find.text('Ghi chi tiêu'), findsWidgets);
      // The pill nav lives in the router's app shell (StatefulShellRoute),
      // not inside the dashboard itself — its labels assert there instead.
    });

    testWidgets('shows empty state when no transactions', (tester) async {
      when(() => bloc.state)
          .thenReturn(const TransactionLoaded(transactions: []));
      await tester.pumpWidget(wrap(const DashboardScreen()));
      await tester.pump();

      expect(find.text('Chưa có giao dịch nào'), findsOneWidget);
      expect(find.text('Ghi chi tiêu'), findsWidgets);
    });

    testWidgets('shows balance and income/expense cards', (tester) async {
      final now = DateTime.now();
      when(() => bloc.state).thenReturn(
        TransactionLoaded(
          transactions: [
            TransactionModel(
              id: '1',
              userId: 'u1',
              amount: 500000,
              type: 'income',
              transactionDate: now,
              createdAt: now,
              updatedAt: now,
            ),
            TransactionModel(
              id: '2',
              userId: 'u1',
              amount: 120000,
              type: 'expense',
              transactionDate: now,
              createdAt: now,
              updatedAt: now,
            ),
          ],
        ),
      );
      await tester.pumpWidget(wrap(const DashboardScreen()));
      await tester.pump();

      expect(find.text('Số dư khả dụng'), findsOneWidget);
      // "Thu nhập"/"Chi tiêu" each appear once in the summary cards and
      // once as filter chips — hence findsWidgets.
      expect(find.text('Thu nhập'), findsWidgets);
      expect(find.text('Chi tiêu'), findsWidgets);
      // Budget card title — the budget now equals the recorded income.
      expect(find.text('Tổng ngân sách'), findsOneWidget);
    });
    testWidgets('filters transactions with chips', (tester) async {
      final now = DateTime.now();
      when(() => bloc.state).thenReturn(
        TransactionLoaded(
          transactions: [
            TransactionModel(
              id: '1',
              userId: 'u1',
              amount: 500000,
              type: 'income',
              description: 'Lương tháng',
              transactionDate: now,
              createdAt: now,
              updatedAt: now,
            ),
            TransactionModel(
              id: '2',
              userId: 'u1',
              amount: 55000,
              type: 'expense',
              description: 'Cà phê sáng',
              transactionDate: now,
              createdAt: now,
              updatedAt: now,
            ),
          ],
        ),
      );
      await tester.pumpWidget(wrap(const DashboardScreen()));
      await tester.pump();

      // Both transactions visible with the "Tất cả" chip selected.
      expect(find.text('Lương tháng'), findsOneWidget);
      expect(find.text('Cà phê sáng'), findsOneWidget);

      // Tap the "Chi tiêu" FILTER CHIP (distinguish from the expense
      // summary card with the same label).
      Future<void> tapChip(String label) => tester.tap(
        find.byWidgetPredicate(
          (w) => w is FilterChip && ((w.label as Text?)?.data == label),
        ),
      );

      await tapChip('Chi tiêu');
      await tester.pump();

      expect(find.text('Cà phê sáng'), findsOneWidget);
      expect(find.text('Lương tháng'), findsNothing);

      // Single select: choosing "Thu nhập" replaces "Chi tiêu" — both can
      // never be active at once.
      await tapChip('Thu nhập');
      await tester.pump();

      expect(find.text('Lương tháng'), findsOneWidget);
      expect(find.text('Cà phê sáng'), findsNothing);

      // "Tất cả" brings both back.
      await tapChip('Tất cả');
      await tester.pump();

      expect(find.text('Cà phê sáng'), findsOneWidget);
      expect(find.text('Lương tháng'), findsOneWidget);
    });

    testWidgets('shows error banner on failure with retry', (tester) async {
      when(() => bloc.state)
          .thenReturn(const TransactionFailure(error: 'Network error'));
      await tester.pumpWidget(wrap(const DashboardScreen()));
      await tester.pump();

      expect(find.text('Không thể tải giao dịch'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });
}
