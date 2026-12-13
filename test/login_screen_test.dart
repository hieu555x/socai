import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socai/features/auth/login_screen.dart';
import 'package:socai/core/blocs/auth/auth_bloc.dart';
import 'package:socai/core/config/app_config.dart';
import 'package:socai/core/theme/app_theme.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.light,
    home: BlocProvider.value(value: AuthBloc(), child: child),
  );

  testWidgets('AuthScreen renders login form correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(wrap(const AuthScreen(initialMode: 'login')));
    await tester.pump();

    // Brand + welcome (design dangnhap.html)
    expect(find.text(AppConfig.appName), findsOneWidget);
    expect(find.text('Chào mừng trở lại'), findsOneWidget);

    // Login form fields
    expect(find.text('Ghi nhớ đăng nhập'), findsOneWidget);
    expect(find.text('Quên mật khẩu?'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsWidgets); // segment + submit button

    // Footer link
    expect(find.textContaining('Chưa có tài khoản?'), findsOneWidget);
  });

  testWidgets('AuthScreen switches to register form via toggle', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(wrap(const AuthScreen(initialMode: 'login')));
    await tester.pump();

    // Tap the "Đăng ký" segment.
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();

    // Register form fields appear; login-only rows disappear.
    expect(find.text('Tạo tài khoản mới'), findsOneWidget);
    expect(find.text('Họ và tên'), findsOneWidget);
    // Label + hint both render "Nhập lại mật khẩu".
    expect(find.text('Nhập lại mật khẩu'), findsNWidgets(2));
    expect(find.text('Ghi nhớ đăng nhập'), findsNothing);

    // Footer link flips too.
    expect(find.textContaining('Đã có tài khoản?'), findsOneWidget);
  });

  testWidgets('Login validation shows errors on empty submit', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(wrap(const AuthScreen(initialMode: 'login')));
    await tester.pump();

    // Tap the SUBMIT button (FilledButton labeled Đăng nhập) — not the
    // mode-toggle segment which shares the same label. ensureVisible
    // scrolls it into view inside the card's inner scroll view first.
    final submitFinder = find.widgetWithText(FilledButton, 'Đăng nhập');
    await tester.ensureVisible(submitFinder);
    await tester.pumpAndSettle();
    await tester.tap(submitFinder);
    await tester.pump();

    expect(find.text('Vui lòng nhập email'), findsOneWidget);
    expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);
  });
}
