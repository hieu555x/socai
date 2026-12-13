import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/blocs/auth/auth_bloc.dart';
import 'core/blocs/category/category_cubit.dart';
import 'core/blocs/theme/theme_bloc.dart';
import 'core/blocs/theme/theme_state.dart';
import 'core/blocs/transaction/transaction_bloc.dart';
import 'core/config/app_config.dart';
import 'core/config/supabase_config.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables from .env file
  await dotenv.load(fileName: '.env');

  // Guard: exit if Supabase is not configured
  if (!SupabaseConfig.isConfigured) {
    debugPrint(
      'ERROR: Supabase not configured. '
      'Set SUPABASE_URL and SUPABASE_ANON_KEY in .env',
    );
    runApp(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Text(
              'THIẾU CẤU HÌNH SUPABASE\n'
              'Vui lòng đặt SUPABASE_URL và SUPABASE_ANON_KEY trong file .env',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.red),
            ),
          ),
        ),
      ),
    );
    return;
  }

  // Initialize Supabase — must complete before any Bloc accesses the client
  await Supabase.initialize(
    url: SupabaseConfig.supabaseUrl,
    publishableKey: SupabaseConfig.supabaseAnonKey,
  );

  // Shared blocs — created once at app level so all screens share state
  final authBloc = AuthBloc();
  final transactionBloc = TransactionBloc()..add(const LoadTransactions());
  final themeBloc = ThemeBloc();
  final categoryCubit = CategoryCubit();

  runApp(
    MyApp(
      authBloc: authBloc,
      transactionBloc: transactionBloc,
      themeBloc: themeBloc,
      categoryCubit: categoryCubit,
    ),
  );
}

class MyApp extends StatelessWidget {
  final AuthBloc authBloc;
  final TransactionBloc transactionBloc;
  final ThemeBloc themeBloc;
  final CategoryCubit categoryCubit;

  const MyApp({
    super.key,
    required this.authBloc,
    required this.transactionBloc,
    required this.themeBloc,
    required this.categoryCubit,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: authBloc),
        BlocProvider.value(value: transactionBloc),
        BlocProvider.value(value: themeBloc),
        BlocProvider.value(value: categoryCubit),
      ],
      child: BlocBuilder<ThemeBloc, ThemeState>(
        builder: (context, state) {
          final themeMode = state is ThemeInitial
              ? state.themeMode
              : ThemeMode.system;
          final accent = state is ThemeInitial
              ? state.accent
              : AccentColor.terracotta;
          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            title: AppConfig.appName,
            // Accent-aware themes — switching "Màu sắc chủ đạo" in
            // Settings recolors every screen instantly.
            theme: AppTheme.forAccent(accent, Brightness.light),
            darkTheme: AppTheme.forAccent(accent, Brightness.dark),
            themeMode: themeMode,
            routerConfig: AppRouter.router,
          );
        },
      ),
    );
  }
}
