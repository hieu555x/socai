import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socai/core/widgets/shell_header.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('renders the greeting and the title', (tester) async {
    await tester.pumpWidget(wrap(const ShellHeader(title: 'Sổ nợ')));

    expect(find.text('Chào bạn'), findsOneWidget);
    expect(find.text('Sổ nợ'), findsOneWidget);
  });

  testWidgets('renders the optional trailing action', (tester) async {
    await tester.pumpWidget(
      wrap(
        ShellHeader(
          title: 'Sổ nợ',
          trailing: FilledButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.person_add, size: 18),
            label: const Text('Thêm khoản nợ'),
          ),
        ),
      ),
    );

    expect(find.text('Thêm khoản nợ'), findsOneWidget);
    expect(find.byIcon(Icons.person_add), findsOneWidget);
  });

  testWidgets('omits the trailing slot when no action is given', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const ShellHeader(title: 'Cài đặt')));

    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });
}
