import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';

/// Branded launch screen ("Màn hình chờ"), built from giaodien/loader.html.
///
/// Shows while the startup sync runs: brand pill on top, logo + tagline in
/// the middle, an indeterminate slide bar with cycling status lines at the
/// bottom, and the app version. Every color comes from the active
/// ColorScheme / DesignTokens, so the screen follows light/dark and the
/// accent setting automatically.
///
/// Leaving: waits for [minDisplay] AND the first transaction sync result
/// (Loaded/Failure), guarded by a [maxWait] timeout, then routes to
/// '/dashboard' — the router's redirect decides dashboard vs login from the
/// session, so this screen never touches Supabase itself.
///
/// The bar is static under the OS reduce-motion setting
/// (`MediaQuery.disableAnimations`); the status text swap is content, not
/// motion, and stays a live region for screen readers.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  /// Shortest branded moment — tunable; keep under the design's full
  /// 1.8s bar cycle so launch still feels immediate.
  static const _minDisplay = Duration(milliseconds: 1200);

  /// Safety net: a stalled network must never trap the user here.
  static const _maxWait = Duration(seconds: 4);

  /// Design cadence: bar sweep and status steps share the same 1.8s cycle.
  static const _cycle = Duration(milliseconds: 1800);

  // loader.html geometry: w-48 × h-1.5 track, w-20 bar.
  static const _trackWidth = 192.0;
  static const _trackHeight = 6.0;
  static const _barWidth = 80.0;

  late final AnimationController _barController = AnimationController(
    vsync: this,
    duration: _cycle,
  );

  /// translateX of the bar as a fraction of its own width, mirroring the
  /// design's `loading-slide` keyframes (-100% → 65% → 220%).
  late final Animation<double> _barSlide = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: -1.0,
        end: 0.65,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 50,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.65,
        end: 2.2,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 50,
    ),
  ]).animate(_barController);

  Timer? _minTimer;
  Timer? _maxTimer;
  Timer? _stepTimer;
  StreamSubscription<TransactionState>? _txSubscription;
  bool _animationsStarted = false;
  bool _minElapsed = false;
  bool _syncDone = false;
  bool _left = false;
  int _step = 0;

  List<String> get _statusSteps => [
    'Đang đồng bộ dữ liệu...',
    'Đang kiểm tra ngân sách...',
    'Sẵn sàng mở sổ chi tiêu!',
  ];

  @override
  void initState() {
    super.initState();
    _minTimer = Timer(_minDisplay, () {
      _minElapsed = true;
      _tryLeave();
    });
    _maxTimer = Timer(_maxWait, _leave);
    _stepTimer = Timer.periodic(_cycle, (_) {
      if (!mounted) return;
      setState(() => _step = (_step + 1) % _statusSteps.length);
    });

    // The transaction sync already started in main(); if it finished before
    // this screen mounted, the current state already carries the answer.
    final bloc = context.read<TransactionBloc>();
    if (bloc.state is TransactionLoaded || bloc.state is TransactionFailure) {
      _syncDone = true;
      _tryLeave();
    } else {
      _txSubscription = bloc.stream.listen((state) {
        if (state is TransactionLoaded || state is TransactionFailure) {
          _syncDone = true;
          _tryLeave();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animationsStarted) return;
    _animationsStarted = true;
    // Reduced motion: the bar stays parked mid-track, no repeat.
    if (!MediaQuery.of(context).disableAnimations) {
      _barController.repeat();
    }
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _maxTimer?.cancel();
    _stepTimer?.cancel();
    _txSubscription?.cancel();
    _barController.dispose();
    super.dispose();
  }

  void _tryLeave() {
    if (_minElapsed && _syncDone) _leave();
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    _minTimer?.cancel();
    _maxTimer?.cancel();
    _txSubscription?.cancel();
    context.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = DesignTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        // The design centers a max-390px column (`max-w-[390px] mx-auto`).
        // Center + infinite sizes force the block to fill that frame no
        // matter what constraints an ancestor hands down — the content can
        // never shrink-to-fit and anchor to the left edge.
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: SizedBox(
              width: double.infinity,
              height: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // ---- Top brand pill --------------------------------
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 18,
                              color: scheme.onPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(AppConfig.appName, style: textTheme.titleMedium),
                        ],
                      ),
                    ),

                    // ---- Center logo + tagline --------------------------
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 208,
                          height: 208,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: tokens.surfaceLowest,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Image.asset(
                            'assets/icon/app_icon.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          AppConfig.appName,
                          style: textTheme.headlineLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: Text(
                            'Ghi chép gọn gàng, kiểm soát thu chi và ngân sách mỗi ngày.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),

                    // ---- Bottom progress + status + version -------------
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        children: [
                          Semantics(
                            label: 'Đang tải dữ liệu ứng dụng',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: SizedBox(
                                width: _trackWidth,
                                height: _trackHeight,
                                child: Stack(
                                  alignment: Alignment.centerLeft,
                                  children: [
                                    Positioned.fill(
                                      child: ColoredBox(
                                        color: tokens.surfaceHigh,
                                      ),
                                    ),
                                    AnimatedBuilder(
                                      animation: _barSlide,
                                      builder: (context, _) {
                                        final fraction = reduceMotion
                                            ? 0.65
                                            : _barSlide.value;
                                        return Transform.translate(
                                          offset: Offset(
                                            fraction * _barWidth,
                                            0,
                                          ),
                                          child: Container(
                                            width: _barWidth,
                                            height: _trackHeight,
                                            decoration: BoxDecoration(
                                              color: scheme.primary,
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _statusSteps[_step],
                              key: ValueKey(_step),
                              style: textTheme.bodySmall,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            // Keep in sync with the pubspec version.
                            'Phiên bản 1.0.0',
                            style: textTheme.bodySmall?.copyWith(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
