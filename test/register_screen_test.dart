import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socai/features/auth/register_screen.dart';
import 'package:socai/core/blocs/auth/auth_bloc.dart';
import 'package:socai/core/theme/app_theme.dart';

void main() {
  testWidgets('RegisterScreen renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(
          value: AuthBloc(),
          child: const RegisterScreen(),
        ),
      ),
    );

    // Title
    expect(find.text('Tạo tài khoản'), findsOneWidget);
    expect(find.text('Bắt đầu quản lý chi tiêu của bạn'), findsOneWidget);

    // Form fields
    expect(find.text('Họ tên'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
    expect(find.text('Xác nhận mật khẩu'), findsOneWidget);

    // Submit button
    expect(find.byType(ElevatedButton), findsOneWidget);

    // Login link
    expect(find.text('Đã có tài khoản?'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);
  });

  testWidgets('RegisterScreen validates empty form', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(
          value: AuthBloc(),
          child: const RegisterScreen(),
        ),
      ),
    );

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();

    expect(find.text('Vui lòng nhập họ tên'), findsOneWidget);
    expect(find.text('Vui lòng nhập email'), findsOneWidget);
    expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);
    expect(find.text('Vui lòng xác nhận mật khẩu'), findsOneWidget);
  });
}
