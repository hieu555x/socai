-- ============================================================
-- Create budgets table
-- ============================================================
-- This table stores budget plans for users
-- Budgets can be set per category or overall spending
-- ============================================================

CREATE TABLE IF NOT EXISTS public.budgets (
    -- Primary key
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Foreign keys
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    category_id UUID REFERENCES public.categories(id) ON DELETE CASCADE,

    -- Budget details
    name VARCHAR(100) NOT NULL,
    amount DECIMAL(15, 2) NOT NULL CHECK (amount > 0),
    period VARCHAR(20) NOT NULL CHECK (period IN ('daily', 'weekly', 'monthly', 'yearly')),

    -- Date range
    start_date DATE NOT NULL,
    end_date DATE,

    -- Alert settings
    alert_threshold DECIMAL(5, 2) DEFAULT 80.00 CHECK (alert_threshold >= 0 AND alert_threshold <= 100),
    alert_enabled BOOLEAN DEFAULT TRUE,

    -- Flags
    is_active BOOLEAN DEFAULT TRUE,
    rollover_unused BOOLEAN DEFAULT FALSE,

    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_budgets_user_id ON public.budgets(user_id);
CREATE INDEX IF NOT EXISTS idx_budgets_category_id ON public.budgets(category_id);
CREATE INDEX IF NOT EXISTS idx_budgets_period ON public.budgets(period);
CREATE INDEX IF NOT EXISTS idx_budgets_dates ON public.budgets(start_date, end_date);
CREATE INDEX IF NOT EXISTS idx_budgets_user_active ON public.budgets(user_id, is_active);

-- Create updated_at trigger
CREATE TRIGGER set_budgets_updated_at
    BEFORE UPDATE ON public.budgets
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_updated_at();

-- ============================================================
-- Row Level Security (RLS) Policies
-- ============================================================
-- Users can only view and manage their own budgets
-- ============================================================

ALTER TABLE public.budgets ENABLE ROW LEVEL SECURITY;

-- Policy: Users can view their own budgets
CREATE POLICY "Users can view own budgets"
    ON public.budgets
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

-- Policy: Users can create their own budgets
CREATE POLICY "Users can create own budgets"
    ON public.budgets
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

-- Policy: Users can update their own budgets
CREATE POLICY "Users can update own budgets"
    ON public.budgets
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

-- Policy: Users can delete their own budgets
CREATE POLICY "Users can delete own budgets"
    ON public.budgets
    FOR DELETE
    TO authenticated
    USING (auth.uid() = user_id);

-- ============================================================
-- Views for budget tracking
-- ============================================================

-- View: Budget progress
CREATE OR REPLACE VIEW public.budget_progress AS
SELECT
    b.id AS budget_id,
    b.user_id,
    b.name AS budget_name,
    b.amount AS budget_amount,
    b.period,
    b.start_date,
    b.end_date,
    b.alert_threshold,
    b.alert_enabled,
    b.is_active,
    c.name AS category_name,
    c.icon AS category_icon,
    c.color AS category_color,
    COALESCE(spent.total_spent, 0) AS total_spent,
    b.amount - COALESCE(spent.total_spent, 0) AS remaining_amount,
    CASE
        WHEN b.amount > 0 THEN (COALESCE(spent.total_spent, 0) / b.amount * 100)
        ELSE 0
    END AS spent_percentage,
    CASE
        WHEN COALESCE(spent.total_spent, 0) >= b.amount THEN 'exceeded'
        WHEN b.amount > 0 AND (COALESCE(spent.total_spent, 0) / b.amount * 100) >= b.alert_threshold THEN 'warning'
        ELSE 'ok'
    END AS status
FROM public.budgets b
LEFT JOIN public.categories c ON b.category_id = c.id
LEFT JOIN (
    SELECT
        t.user_id,
        t.category_id,
        SUM(t.amount) AS total_spent
    FROM public.transactions t
    WHERE t.type = 'expense'
    GROUP BY t.user_id, t.category_id
) spent ON b.user_id = spent.user_id
    AND (b.category_id = spent.category_id OR (b.category_id IS NULL AND spent.category_id IS NULL))
WHERE b.is_active = TRUE;

-- ============================================================
-- Functions for budget operations
-- ============================================================

-- Function: Check if user has exceeded budget
CREATE OR REPLACE FUNCTION public.check_budget_exceeded(
    p_user_id UUID,
    p_category_id UUID DEFAULT NULL
)
RETURNS TABLE (
    budget_id UUID,
    budget_name VARCHAR(100),
    budget_amount DECIMAL(15, 2),
    total_spent DECIMAL(15, 2),
    spent_percentage DECIMAL(5, 2),
    status VARCHAR(20)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        bp.budget_id,
        bp.budget_name,
        bp.budget_amount,
        bp.total_spent,
        bp.spent_percentage,
        bp.status
    FROM public.budget_progress bp
    WHERE bp.user_id = p_user_id
        AND (p_category_id IS NULL OR bp.category_name = (
            SELECT name FROM public.categories WHERE id = p_category_id
        ))
        AND bp.status IN ('warning', 'exceeded')
    ORDER BY bp.spent_percentage DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function: Get budget summary for a user
CREATE OR REPLACE FUNCTION public.get_budget_summary(
    p_user_id UUID
)
RETURNS TABLE (
    total_budgets BIGINT,
    active_budgets BIGINT,
    exceeded_budgets BIGINT,
    warning_budgets BIGINT,
    total_budget_amount DECIMAL(15, 2),
    total_spent DECIMAL(15, 2),
    total_remaining DECIMAL(15, 2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        COUNT(*) AS total_budgets,
        COUNT(*) FILTER (WHERE is_active = TRUE) AS active_budgets,
        COUNT(*) FILTER (WHERE status = 'exceeded') AS exceeded_budgets,
        COUNT(*) FILTER (WHERE status = 'warning') AS warning_budgets,
        SUM(budget_amount) AS total_budget_amount,
        SUM(total_spent) AS total_spent,
        SUM(remaining_amount) AS total_remaining
    FROM public.budget_progress
    WHERE user_id = p_user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- Comments
-- ============================================================

COMMENT ON TABLE public.budgets IS 'Budget plans for users';
COMMENT ON COLUMN public.budgets.id IS 'Unique budget identifier';
COMMENT ON COLUMN public.budgets.user_id IS 'Owner user ID';
COMMENT ON COLUMN public.budgets.category_id IS 'Category ID (NULL for overall budget)';
COMMENT ON COLUMN public.budgets.name IS 'Budget name';
COMMENT ON COLUMN public.budgets.amount IS 'Budget amount limit';
COMMENT ON COLUMN public.budgets.period IS 'Budget period: daily, weekly, monthly, yearly';
COMMENT ON COLUMN public.budgets.start_date IS 'Budget start date';
COMMENT ON COLUMN public.budgets.end_date IS 'Budget end date (NULL for ongoing)';
COMMENT ON COLUMN public.budgets.alert_threshold IS 'Alert threshold percentage (0-100)';
COMMENT ON COLUMN public.budgets.alert_enabled IS 'Whether alerts are enabled';
COMMENT ON COLUMN public.budgets.is_active IS 'Whether budget is active';
COMMENT ON COLUMN public.budgets.rollover_unused IS 'Whether unused budget rolls over to next period';