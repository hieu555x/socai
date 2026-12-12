import 'package:flutter/material.dart';

/// The observer the tab shell subscribes to.
///
/// It only tracks full-screen pages ([PageRoute]): a dialog or a bottom
/// sheet is a short task that keeps the tab context visible behind its
/// scrim, so the nav bar must stay in place for it.
final RouteObserver<PageRoute<void>> shellRouteObserver =
    RouteObserver<PageRoute<void>>();
