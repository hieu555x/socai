# Supabase Database Setup

This directory contains SQL migration scripts for setting up the Supabase database for the Socai Expense Tracker application.

## Database Schema

The database consists of the following tables:

### 1. `users` - User Profiles
- Extends Supabase `auth.users` with additional profile information
- Stores email, phone, full name, avatar, preferences (currency, locale, timezone)
- Row Level Security (RLS) enabled - users can only access their own profile

### 2. `categories` - Transaction Categories
- Income and expense categories (Ăn uống, Nhà ở, Lương, etc.)
- System default categories + user-defined categories
- Each category has icon, color, and type (income/expense)
- RLS enabled - users can view defaults and manage their own categories

### 3. `transactions` - Income/Expense Transactions
- All financial transactions (income and expenses)
- Links to users and categories
- Supports receipts, notes, tags, location, recurring rules
- RLS enabled - users can only access their own transactions

### 4. `budgets` - Budget Plans
- Budget limits per category or overall spending
- Period-based budgets (daily, weekly, monthly, yearly)
- Alert thresholds and notifications
- RLS enabled - users can only access their own budgets

## Views

The following views are available for common queries:

- `monthly_summary` - Monthly income/expense totals by user
- `category_summary` - Category totals by user
- `daily_summary` - Daily income/expense/net by user
- `budget_progress` - Budget progress with spent amounts and status

## Functions

Helper functions for common operations:

- `get_monthly_totals(user_id, year, month)` - Get monthly income/expense totals
- `get_category_totals(user_id, start_date, end_date, type)` - Get category totals in date range
- `check_budget_exceeded(user_id, category_id)` - Check if budgets are exceeded
- `get_budget_summary(user_id)` - Get budget summary for a user

## Setup Instructions

### Option 1: Using Supabase Dashboard (Recommended for beginners)

1. Go to https://app.supabase.com and create a new project
2. Go to the **SQL Editor** in the left sidebar
3. Copy and paste the contents of **each migration file in
   `supabase/migrations/`, in filename order** (new ones are added as the
   schema evolves — e.g. `20240101000008_transaction_date_timestamp.sql`
   widens `transaction_date` from `DATE` to a full timestamp so the
   recorded hour is kept)
4. Click **Run** to execute each script

### Option 2: Using Supabase CLI (Recommended for developers)

1. Install Supabase CLI:
   ```bash
   npm install -g supabase
   ```

2. Link to your project:
   ```bash
   supabase link --project-ref your-project-ref
   ```

3. Push migrations:
   ```bash
   supabase db push
   ```

### Option 3: Using psql (For advanced users)

```bash
psql -h db.your-project.supabase.co -U postgres -d postgres -f supabase/migrations/20240101000000_create_users_table.sql
psql -h db.your-project.supabase.co -U postgres -d postgres -f supabase/migrations/20240101000001_create_categories_table.sql
psql -h db.your-project.supabase.co -U postgres -d postgres -f supabase/migrations/20240101000002_create_transactions_table.sql
psql -h db.your-project.supabase.co -U postgres -d postgres -f supabase/migrations/20240101000003_create_budgets_table.sql
```

## Row Level Security (RLS)

All tables have RLS enabled with the following policies:

- **Users**: Can only view/edit their own profile
- **Categories**: Can view defaults, manage their own categories
- **Transactions**: Can only view/create/edit/delete their own transactions
- **Budgets**: Can only view/create/edit/delete their own budgets

## Default Data

The migrations include default categories:

**Expense Categories:**
- Ăn uống (Food & Dining)
- Nhà ở (Housing)
- Di chuyển (Transportation)
- Mua sắm (Shopping)
- Giải trí (Entertainment)
- Sức khỏe (Healthcare)
- Giáo dục (Education)
- Hóa đơn (Bills)
- Khác (Other)

**Income Categories:**
- Lương (Salary)
- Thưởng (Bonus)
- Đầu tư (Investment)
- Kinh doanh (Business)
- Cho thuê (Rental)
- Khác (Other)

## Troubleshooting

### Error: "relation already exists"
If you get this error, the tables already exist. You can either:
1. Drop the existing tables and re-run the migrations
2. Skip the `CREATE TABLE IF NOT EXISTS` statements

### Error: "permission denied"
Make sure you're using the service role key or running as the postgres user.

### RLS not working
Make sure you've enabled RLS on all tables and created the policies. Check with:
```sql
SELECT tablename, rowsecurity FROM pg_tables WHERE schemaname = 'public';
```

## Next Steps

After setting up the database:

1. Update `lib/core/config/supabase_config.dart` with your Supabase URL and anon key
2. Test the connection by running the app
3. Create your first user account through the app's sign-up flow

For more information, see the main [README.md](../README.md) file.