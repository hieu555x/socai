import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socai/features/auth/forgot_password_screen.dart';
import 'package:socai/core/blocs/auth/auth_bloc.dart';
import 'package:socai/core/theme/app_theme.dart';

void main() {
  testWidgets('ForgotPasswordScreen renders correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(
          value: AuthBloc(),
          child: const ForgotPasswordScreen(),
        ),
      ),
    );

    // Title
    expect(find.text('Đặt lại mật khẩu'), findsOneWidget);
    expect(
      find.text('Nhập email của bạn để nhận liên kết đặt lại mật khẩu'),
      findsOneWidget,
    );

    // Email field
    expect(find.text('Email'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);

    // Submit button
    expect(find.text('Gửi liên kết'), findsOneWidget);

    // Back to login link
    expect(find.textContaining('Nhớ mật khẩu?'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);
  });

  testWidgets('ForgotPasswordScreen validates empty email', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(
          value: AuthBloc(),
          child: const ForgotPasswordScreen(),
        ),
      ),
    );

    await tester.tap(find.text('Gửi liên kết'));
    await tester.pump();

    expect(find.text('Vui lòng nhập email'), findsOneWidget);
  });
}
