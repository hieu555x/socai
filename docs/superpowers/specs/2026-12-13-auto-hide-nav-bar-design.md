# Auto-hiding tab bar — design

**Date:** 2026-12-13
**Status:** approved (approach A)

## Intent

When the user opens a focused sub page — add debt, add expense, edit
expense, transaction detail — the floating tab bar should leave the screen
by itself and come back when the user returns. The bar currently just gets
covered by the incoming page, which reads as a glitch rather than an
intentional move.

## Goals

- The nav bar slides out while a full-screen sub page is on top of the tab
  shell, and slides back in on the way out.
- The behaviour is automatic: any future sub page gets it without extra
  wiring.
- Dialogs and bottom sheets keep the bar — they are short tasks that leave
  the tab context visible behind the scrim.

## Non-goals

- No change to the bar's look, size or hit targets.
- No change to the route tree: sub pages stay full-screen routes outside
  the `StatefulShellRoute`.
- No new package.

## How it works today

Sub pages (`/add-transaction`, `/edit-transaction`, `/add-debt`,
`/transaction-detail`) are top-level `GoRoute`s, but they were pushed from
inside a shell branch. go_router hosts an imperatively pushed route in the
navigator of the *current* nesting level, so the pages landed in the
**branch navigator** — not the root one. The tab shell (and its
`PillNavBar`) therefore stayed on screen underneath, and the sub page only
covered the branch content. That is why the nav bar never disappeared.

## Approaches considered

1. **Root-navigator hosting + animated hide (chosen).**
   The sub routes get `parentNavigatorKey: rootNavigatorKey`, so go_router
   hosts them in the root navigator — they cover the whole screen, the tab
   bar included. A `NavigatorObserver` on the root navigator then tells the
   shell when a full-screen page is stacked above it, and the nav bar
   slides away instead of being cut off abruptly.
2. **Hide the bar by route inspection.** The shell would check the current
   route name and hide for an allowlist. Less animation, and every new sub
   page has to be added to the list. It also does not fix the layout: the
   sub page would still share the screen with the shell.
3. **Do nothing.** The bar is already covered; only the motion is missing.

## Design

- **Root hosting** — `AppRouter.rootNavigatorKey` is the `GoRouter`'s
  `navigatorKey`. The four sub-page routes declare
  `parentNavigatorKey: rootNavigatorKey`, so go_router puts their pages in
  the root navigator, on top of the shell page. They now cover the whole
  screen, the nav bar included, and `context.pop()` returns to the shell
  with its tab state intact.
- **Route lifecycle, not route counting** — `shellRouteObserver` is a
  `RouteObserver<PageRoute<void>>` attached to the root navigator. The nav
  bar subscribes to the shell's route through it:
  - `didPushNext()` — a full-screen page was pushed on top of the shell →
    the bar leaves.
  - `didPopNext()` — that page was popped and the shell is current again →
    the bar returns.
  - Because the observer is typed to `PageRoute`, dialogs and bottom sheets
    (`PopupRoute`) never trigger it: the bar stays put for short tasks.
  - Counting pushed/popped routes was the first attempt and it was wrong:
    the declarative `Navigator(pages:)` removes a page without firing
    `didPop`, so a stale route (the splash screen) stayed in the count and
    the bar never came back. The route lifecycle is the reliable signal.
- `ShellNavBar` (in `lib/core/widgets/dashboard_widgets.dart`) is the shell's
  `bottomNavigationBar`:
  - subscribes to the shell's route and reacts to the lifecycle callbacks;
  - renders the `PillNavBar` inside `AnimatedSlide` (offset `Offset(0, 1)`
    when covered) + `AnimatedOpacity` (0 when covered), 240ms `easeOutCubic`.
  - Reduced motion (`MediaQuery.disableAnimations`) makes the change
    instant, matching the tab-switch transition already in the shell.

## Scope

The bar hides for **every** full-screen page pushed above the shell:
add expense, edit expense, add debt and transaction detail. This matches
the iOS behaviour of a tab bar leaving the screen for a pushed detail
view, and it keeps one rule instead of a list of exceptions.

## Follow-ups (not implemented)

- "Ngày hẹn trả" + "Nhắc khi đến hạn trả" still need a `due_date` column
  and a notification package.
