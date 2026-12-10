-- ============================================================
-- Enable Supabase Realtime for all app tables
-- ============================================================
-- Realtime must be explicitly enabled per-table via the
-- supabase_realtime publication. Without this, any attempt
-- to subscribe to table changes (e.g. TransactionBloc) will
-- throw a RealtimeSubscribeException.
-- ============================================================

-- Enable realtime for transactions
ALTER PUBLICATION supabase_realtime ADD TABLE public.transactions;

-- Enable realtime for categories
ALTER PUBLICATION supabase_realtime ADD TABLE public.categories;

-- Enable realtime for budgets
ALTER PUBLICATION supabase_realtime ADD TABLE public.budgets;

-- Enable realtime for users (optional — useful if you add profile sync later)
ALTER PUBLICATION supabase_realtime ADD TABLE public.users;
