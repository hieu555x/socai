<div align="center">

# Socai · MyFinances

A personal finance tracker for everyday money decisions — log income and
expenses, plan category budgets, and see where every đồng goes.

**Flutter · BLoC · Supabase**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL%20·%20Auth%20·%20Realtime-3ECF8E?logo=supabase&logoColor=white)
![Tests](https://img.shields.io/badge/tests-45%20passing-brightgreen)

</div>

## Features

- **Authentication** — email/phone sign-up, email verification, password reset, powered by Supabase Auth
- **Transactions** — quick income/expense entry with categories, receipts, and notes (auto-filled from the category when left empty)
- **Month filtering** — a custom month picker with an *All transactions* mode, kept in sync across dashboard, history, reports, and budgets
- **Budgets** — a total limit with automatic redistribution: edited category limits are preserved, the remainder is split evenly across untouched ones; categories with no spending stay out of the split
- **Dashboard & reports** — cash-flow charts, category donut, monthly trends, and a daily allowance estimate (VND formatting throughout)
- **Realtime sync** — inserts and updates from other devices appear live via Supabase Realtime
- **Light & dark mode** — semantic Material 3 theme with a persisted toggle
- **Row Level Security** — every table is scoped so users can only read and write their own data

## Tech stack

| Layer | Choice |
| --- | --- |
| UI | Flutter (Material 3), `fl_chart`, `google_fonts` |
| State | `flutter_bloc` (BLoC for flows, Cubit for simple ones), `Equatable` |
| Navigation | `go_router` |
| Backend | Supabase — PostgreSQL, Auth, Realtime, RLS |
| Formatting | `intl` (`vi_VN`, VND currency) |
| Codegen | `json_serializable` + `build_runner` |

## Project structure

```
lib/
├── core/
│   ├── blocs/        # auth, category, theme, transaction
│   ├── config/       # Supabase credentials loaded from .env
│   ├── models/       # Transaction, Category, Budget (json_serializable)
│   ├── routing/      # go_router configuration
│   ├── services/     # Budget service
│   ├── theme/        # App theme (light/dark)
│   └── widgets/      # Month picker, skeleton loaders, shared widgets
├── features/
│   ├── auth/         # Login, register, forgot password
│   ├── budget/       # Budget overview, set-limit screen
│   ├── dashboard/    # Monthly overview
│   ├── reports/      # Charts and trends
│   ├── settings/     # Profile and appearance
│   └── transactions/ # List, form, detail
└── main.dart
```

SQL migrations for the database live in [`supabase/migrations/`](supabase/README.md),
and HTML design mockups for each screen live in `giaodien/`.

## Getting started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable, Dart ^3.13)
- A [Supabase](https://supabase.com) project

### 1. Install dependencies

```bash
git clone https://github.com/yourusername/socai.git
cd socai
flutter pub get
```

### 2. Set up the database

Run the migrations against your Supabase project — either through the CLI:

```bash
supabase link --project-ref your-project-ref
supabase db push
```

…or by pasting each file from `supabase/migrations/` into the Supabase SQL
Editor, in filename order. The migrations create the `users`, `categories`,
`transactions`, and `budgets` tables, summary views, helper functions,
realtime publication, and RLS policies, and seed the default Vietnamese
categories. Full details: [`supabase/README.md`](supabase/README.md).

### 3. Configure the app

Create a `.env` file in the project root:

```ini
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key
```

> [!WARNING]
> `.env` is declared as a Flutter asset in `pubspec.yaml`, so builds fail
> until the file exists. The app also guards at startup and shows a setup
> error screen if either value is missing. Never commit real keys — the
> anon key is a publishable key, but your database still relies on RLS.

### 4. Run

```bash
flutter run
```

## Testing

```bash
flutter test                # unit + widget tests (bloc_test, mocktail)
dart run build_runner build -d   # regenerate json_serializable code after model changes
```

The suite covers auth screens, the transaction bloc and month filter, the
budget auto-redistribution logic, the month picker, and the transaction form.

## Building for release

```bash
flutter build web --release
flutter build apk --release
flutter build ios --release
```

## Roadmap

Phase 1 (core app) is complete. Planned next: multi-currency support,
data import/export, push notifications for budget alerts, and server-side
date filtering for large transaction histories. See [`PROJECT-PLAN.md`](PROJECT-PLAN.md).
