import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart' show DesignCard;

/// Key used to persist the "Ghi nhớ đăng nhập" checkbox (design).
const kRememberLoginKey = 'remember_login';

/// Auth screen — combined "Đăng nhập" + "Đăng ký" in ONE screen
/// (designs dangnhap.html + dangky.html).
///
/// A segmented toggle at the top of the card switches between the two
/// forms in place — no navigation, no scroll. Layout is fixed: brand
/// header on top, card centered, footer link at the bottom.
class AuthScreen extends StatefulWidget {
  /// Which form is shown first: 'login' (default) or 'register'.
  final String initialMode;

  const AuthScreen({super.key, this.initialMode = 'login'});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _confirmController = TextEditingController();

  late String _mode = widget.initialMode; // 'login' | 'register'
  bool _obscureLogin = true;
  bool _obscureRegister = true;
  bool _obscureConfirm = true;
  bool _rememberLogin = true;

  @override
  void initState() {
    super.initState();
    _loadRemember();
  }

  Future<void> _loadRemember() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _rememberLogin = prefs.getBool(kRememberLoginKey) ?? true);
  }

  Future<void> _saveRemember() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kRememberLoginKey, _rememberLogin);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submitLogin() {
    if (!_loginFormKey.currentState!.validate()) return;
    _saveRemember();
    context.read<AuthBloc>().add(
      SignInRequested(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );
  }

  void _submitRegister() {
    if (!_registerFormKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      SignUpRequested(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        fullName: _nameController.text.trim(),
      ),
    );
  }

  void _switchMode(String mode) {
    if (_mode == mode) return;
    setState(() => _mode = mode);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Keyboard open? Then the screen becomes scrollable (so every field
    // stays reachable); keyboard closed → fixed layout, no scrolling.
    final keyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthSuccess) {
          context.go('/dashboard');
        } else if (state is AuthFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Lỗi: ${state.error}'),
              backgroundColor: colorScheme.error,
            ),
          );
        }
      },
      child: Scaffold(
        // resizeToAvoidBottomInset shrinks the available height while the
        // keyboard is open — combined with the conditional scroll view this
        // makes the screen scrollable ONLY when typing.
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          // Scroll gate: keyboard open → SingleChildScrollView (reach the
          // hidden fields); keyboard closed → plain Column (fixed, cannot
          // scroll). Full-size fields are kept in BOTH states.
          child: keyboardVisible
              ? SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  child: _buildContent(context, scrollable: true),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  child: _buildContent(context, scrollable: false),
                ),
        ),
      ),
    );
  }

  /// The whole auth content (brand, card, footer) — shared by both the
  /// scrollable (keyboard open) and fixed (keyboard closed) layouts.
  ///
  /// [scrollable] switches the two Spacers to fixed-height gaps: a Spacer
  /// (flex) cannot lay out inside a SingleChildScrollView (unbounded
  /// height), which is exactly the crash we just fixed.
  Widget _buildContent(BuildContext context, {required bool scrollable}) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLogin = _mode == 'login';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ----------------------------------------------------------
        // Brand row + welcome (design header)
        // ----------------------------------------------------------
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.account_balance_wallet,
                size: 22,
                color: colorScheme.onPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Text(AppConfig.appName, style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Column(
            key: ValueKey(_mode),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isLogin ? 'Chào mừng trở lại' : 'Tạo tài khoản mới',
                style: theme.textTheme.displaySmall,
              ),
              const SizedBox(height: 4),
              Text(
                isLogin
                    ? 'Đăng nhập để tiếp tục theo dõi thu chi và ngân sách '
                          'hàng ngày.'
                    : 'Bắt đầu ghi chép thu chi và kiểm soát ngân sách chỉ '
                          'trong 1 phút.',
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),

        // Centering spacer — a fixed gap in scroll mode (Spacer/flex
        // cannot live inside an unbounded-height scroll view).
        scrollable ? const SizedBox(height: 24) : const Spacer(),

        // ----------------------------------------------------------
        // Auth card — mode toggle + active form (full-size fields)
        // ----------------------------------------------------------
        DesignCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Mode toggle — segmented pill (design language)
              _ModeToggle(mode: _mode, onSelected: _switchMode),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: isLogin
                    ? _LoginForm(
                        key: const ValueKey('login'),
                        formKey: _loginFormKey,
                        emailController: _emailController,
                        passwordController: _passwordController,
                        obscure: _obscureLogin,
                        onToggleObscure: () =>
                            setState(() => _obscureLogin = !_obscureLogin),
                        rememberLogin: _rememberLogin,
                        onToggleRemember: () =>
                            setState(() => _rememberLogin = !_rememberLogin),
                        onSubmit: _submitLogin,
                      )
                    : _RegisterForm(
                        key: const ValueKey('register'),
                        formKey: _registerFormKey,
                        nameController: _nameController,
                        emailController: _emailController,
                        passwordController: _passwordController,
                        confirmController: _confirmController,
                        obscure: _obscureRegister,
                        obscureConfirm: _obscureConfirm,
                        onToggleObscure: () => setState(
                          () => _obscureRegister = !_obscureRegister,
                        ),
                        onToggleObscureConfirm: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                        onSubmit: _submitRegister,
                      ),
              ),
            ],
          ),
        ),

        // Bottom spacer — fixed gap in scroll mode (see note above).
        scrollable ? const SizedBox(height: 24) : const Spacer(),

        // ----------------------------------------------------------
        // Footer link — switches mode in place (design footer)
        // ----------------------------------------------------------
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Center(
            child: Text.rich(
              TextSpan(
                text: isLogin ? 'Chưa có tài khoản? ' : 'Đã có tài khoản? ',
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                children: [
                  TextSpan(
                    text: isLogin ? 'Đăng ký ngay' : 'Đăng nhập',
                    style: theme.textTheme.labelLarge!.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () =>
                          _switchMode(isLogin ? 'register' : 'login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Mode toggle — 2 equal segments in a pill container
// ----------------------------------------------------------------------
class _ModeToggle extends StatelessWidget {
  final String mode;
  final ValueChanged<String> onSelected;

  const _ModeToggle({required this.mode, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    return Semantics(
      label: 'Chọn chế độ đăng nhập hoặc đăng ký',
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: tokens.surfaceLow,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Expanded(
              child: _Segment(
                label: 'Đăng nhập',
                selected: mode == 'login',
                onTap: () => onSelected('login'),
              ),
            ),
            Expanded(
              child: _Segment(
                label: 'Đăng ký',
                selected: mode == 'register',
                onTap: () => onSelected('register'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = selected
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium!.copyWith(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Login form (design dangnhap.html)
// ----------------------------------------------------------------------
class _LoginForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscure;
  final VoidCallback onToggleObscure;
  final bool rememberLogin;
  final VoidCallback onToggleRemember;
  final VoidCallback onSubmit;

  const _LoginForm({
    super.key,
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.obscure,
    required this.onToggleObscure,
    required this.rememberLogin,
    required this.onToggleRemember,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = 16.0;
    final colorScheme = theme.colorScheme;

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            // Realtime validation (entering-data.md): show format errors as
            // soon as the user edits the field, not only on submit.
            autovalidateMode: AutovalidateMode.onUserInteraction,
            decoration: InputDecoration(
              labelText: 'Email',
              hintText: 'ban@example.com',
            ),
            style: theme.textTheme.bodyMedium,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập email';
              }
              final regex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
              if (!regex.hasMatch(value.trim())) {
                return 'Email không hợp lệ';
              }
              return null;
            },
          ),
          SizedBox(height: gap),
          TextFormField(
            controller: passwordController,
            obscureText: obscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              labelText: 'Mật khẩu',
              hintText: 'Nhập mật khẩu',
              suffixIcon: IconButton(
                icon: Icon(
                  obscure ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                ),
                tooltip: obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                onPressed: onToggleObscure,
              ),
            ),
            style: theme.textTheme.bodyMedium,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Vui lòng nhập mật khẩu';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 36,
                height: 24,
                child: Checkbox(
                  value: rememberLogin,
                  onChanged: (_) => onToggleRemember(),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: onToggleRemember,
                  behavior: HitTestBehavior.opaque,
                  child: Text(
                    'Ghi nhớ đăng nhập',
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => context.go('/forgot-password'),
                child: Text(
                  'Quên mật khẩu?',
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: gap),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final isLoading = state is AuthLoading;
              return SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: isLoading ? null : onSubmit,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: isLoading
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : Text(
                          'Đăng nhập',
                          style: theme.textTheme.labelLarge!.copyWith(
                            color: colorScheme.onPrimary,
                          ),
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Register form (design dangky.html)
// ----------------------------------------------------------------------
class _RegisterForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final bool obscure;
  final bool obscureConfirm;
  final VoidCallback onToggleObscure;
  final VoidCallback onToggleObscureConfirm;
  final VoidCallback onSubmit;

  const _RegisterForm({
    super.key,
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmController,
    required this.obscure,
    required this.obscureConfirm,
    required this.onToggleObscure,
    required this.onToggleObscureConfirm,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = 12.0;
    final colorScheme = theme.colorScheme;

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: nameController,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Họ và tên',
              hintText: 'Nhập họ và tên',
            ),
            style: theme.textTheme.bodyMedium,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập họ tên';
              }
              if (value.trim().length < 2) {
                return 'Họ tên phải có ít nhất 2 ký tự';
              }
              return null;
            },
          ),
          SizedBox(height: gap),
          TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            // Realtime validation (entering-data.md): show format errors as
            // soon as the user edits the field, not only on submit.
            autovalidateMode: AutovalidateMode.onUserInteraction,
            decoration: InputDecoration(
              labelText: 'Email',
              hintText: 'ban@example.com',
            ),
            style: theme.textTheme.bodyMedium,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Vui lòng nhập email';
              }
              final regex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
              if (!regex.hasMatch(value.trim())) {
                return 'Email không hợp lệ';
              }
              return null;
            },
          ),
          SizedBox(height: gap),
          TextFormField(
            controller: passwordController,
            obscureText: obscure,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Mật khẩu',
              hintText: 'Tối thiểu 8 ký tự',
              suffixIcon: IconButton(
                icon: Icon(
                  obscure ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                ),
                tooltip: obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                onPressed: onToggleObscure,
              ),
            ),
            style: theme.textTheme.bodyMedium,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Vui lòng nhập mật khẩu';
              }
              if (value.length < 8) {
                return 'Mật khẩu tối thiểu 8 ký tự';
              }
              return null;
            },
          ),
          SizedBox(height: gap),
          TextFormField(
            controller: confirmController,
            obscureText: obscureConfirm,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              labelText: 'Nhập lại mật khẩu',
              hintText: 'Nhập lại mật khẩu',
              suffixIcon: IconButton(
                icon: Icon(
                  obscureConfirm ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                ),
                tooltip: obscureConfirm ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                onPressed: onToggleObscureConfirm,
              ),
            ),
            style: theme.textTheme.bodyMedium,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Vui lòng xác nhận mật khẩu';
              }
              if (value != passwordController.text) {
                return 'Mật khẩu không khớp';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final isLoading = state is AuthLoading;
              return SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: isLoading ? null : onSubmit,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: isLoading
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : Text(
                          'Tạo tài khoản',
                          style: theme.textTheme.labelLarge!.copyWith(
                            color: colorScheme.onPrimary,
                          ),
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
