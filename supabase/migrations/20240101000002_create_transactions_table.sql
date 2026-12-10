-- ============================================================
-- Create transactions table
-- ============================================================
-- This table stores all income and expense transactions
-- Each transaction belongs to a user and optionally a category
-- ============================================================

CREATE TABLE IF NOT EXISTS public.transactions (
    -- Primary key
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Foreign keys
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    category_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,

    -- Transaction details
    amount DECIMAL(15, 2) NOT NULL CHECK (amount > 0),
    type VARCHAR(20) NOT NULL CHECK (type IN ('income', 'expense')),
    description TEXT,

    -- Date and location
    transaction_date DATE NOT NULL DEFAULT CURRENT_DATE,
    transaction_time TIME,

    -- Attachments
    receipt_image_url TEXT,
    notes TEXT,

    -- Metadata
    tags TEXT[], -- Array of tags for flexible categorization
    location VARCHAR(255),

    -- Flags
    is_recurring BOOLEAN DEFAULT FALSE,
    recurring_rule JSONB, -- For recurring transactions

    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON public.transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_category_id ON public.transactions(category_id);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON public.transactions(type);
CREATE INDEX IF NOT EXISTS idx_transactions_date ON public.transactions(transaction_date);
CREATE INDEX IF NOT EXISTS idx_transactions_user_date ON public.transactions(user_id, transaction_date);
CREATE INDEX IF NOT EXISTS idx_transactions_user_type ON public.transactions(user_id, type);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON public.transactions(created_at);

-- Create updated_at trigger
CREATE TRIGGER set_transactions_updated_at
    BEFORE UPDATE ON public.transactions
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_updated_at();

-- ============================================================
-- Row Level Security (RLS) Policies
-- ============================================================
-- Users can only view and manage their own transactions
-- ============================================================

ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;

-- Policy: Users can view their own transactions
CREATE POLICY "Users can view own transactions"
    ON public.transactions
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

-- Policy: Users can create their own transactions
CREATE POLICY "Users can create own transactions"
    ON public.transactions
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

-- Policy: Users can update their own transactions
CREATE POLICY "Users can update own transactions"
    ON public.transactions
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

-- Policy: Users can delete their own transactions
CREATE POLICY "Users can delete own transactions"
    ON public.transactions
    FOR DELETE
    TO authenticated
    USING (auth.uid() = user_id);

-- ============================================================
-- Views for common queries
-- ============================================================

-- View: Monthly summary by user
CREATE OR REPLACE VIEW public.monthly_summary AS
SELECT
    user_id,
    DATE_TRUNC('month', transaction_date) AS month,
    type,
    SUM(amount) AS total_amount,
    COUNT(*) AS transaction_count
FROM public.transactions
GROUP BY user_id, DATE_TRUNC('month', transaction_date), type;

-- View: Category summary by user
CREATE OR REPLACE VIEW public.category_summary AS
SELECT
    t.user_id,
    t.category_id,
    c.name AS category_name,
    c.icon AS category_icon,
    c.color AS category_color,
    t.type,
    SUM(t.amount) AS total_amount,
    COUNT(*) AS transaction_count
FROM public.transactions t
LEFT JOIN public.categories c ON t.category_id = c.id
GROUP BY t.user_id, t.category_id, c.name, c.icon, c.color, t.type;

-- View: Daily summary by user
CREATE OR REPLACE VIEW public.daily_summary AS
SELECT
    user_id,
    transaction_date,
    SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END) AS total_income,
    SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END) AS total_expense,
    SUM(CASE WHEN type = 'income' THEN amount ELSE -amount END) AS net_amount
FROM public.transactions
GROUP BY user_id, transaction_date;

-- ============================================================
-- Functions for common operations
-- ============================================================

-- Function: Get monthly income and expense for a user
CREATE OR REPLACE FUNCTION public.get_monthly_totals(
    p_user_id UUID,
    p_year INTEGER,
    p_month INTEGER
)
RETURNS TABLE (
    total_income DECIMAL(15, 2),
    total_expense DECIMAL(15, 2),
    net_amount DECIMAL(15, 2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS total_income,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS total_expense,
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE -amount END), 0) AS net_amount
    FROM public.transactions
    WHERE user_id = p_user_id
        AND EXTRACT(YEAR FROM transaction_date) = p_year
        AND EXTRACT(MONTH FROM transaction_date) = p_month;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function: Get category totals for a user in a date range
CREATE OR REPLACE FUNCTION public.get_category_totals(
    p_user_id UUID,
    p_start_date DATE,
    p_end_date DATE,
    p_type VARCHAR(20) DEFAULT NULL
)
RETURNS TABLE (
    category_id UUID,
    category_name VARCHAR(100),
    category_icon VARCHAR(50),
    category_color VARCHAR(20),
    total_amount DECIMAL(15, 2),
    transaction_count BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        t.category_id,
        c.name AS category_name,
        c.icon AS category_icon,
        c.color AS category_color,
        SUM(t.amount) AS total_amount,
        COUNT(*) AS transaction_count
    FROM public.transactions t
    LEFT JOIN public.categories c ON t.category_id = c.id
    WHERE t.user_id = p_user_id
        AND t.transaction_date >= p_start_date
        AND t.transaction_date <= p_end_date
        AND (p_type IS NULL OR t.type = p_type)
    GROUP BY t.category_id, c.name, c.icon, c.color
    ORDER BY total_amount DESC;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- Comments
-- ============================================================

COMMENT ON TABLE public.transactions IS 'Income and expense transactions';
COMMENT ON COLUMN public.transactions.id IS 'Unique transaction identifier';
COMMENT ON COLUMN public.transactions.user_id IS 'Owner user ID';
COMMENT ON COLUMN public.transactions.category_id IS 'Category ID (nullable)';
COMMENT ON COLUMN public.transactions.amount IS 'Transaction amount (always positive)';
COMMENT ON COLUMN public.transactions.type IS 'Transaction type: income or expense';
COMMENT ON COLUMN public.transactions.description IS 'Transaction description';
COMMENT ON COLUMN public.transactions.transaction_date IS 'Date of transaction';
COMMENT ON COLUMN public.transactions.transaction_time IS 'Time of transaction (optional)';
COMMENT ON COLUMN public.transactions.receipt_image_url IS 'URL to receipt image';
COMMENT ON COLUMN public.transactions.notes IS 'Additional notes';
COMMENT ON COLUMN public.transactions.tags IS 'Array of tags for flexible categorization';
COMMENT ON COLUMN public.transactions.location IS 'Transaction location';
COMMENT ON COLUMN public.transactions.is_recurring IS 'Whether transaction is recurring';
COMMENT ON COLUMN public.transactions.recurring_rule IS 'Recurring rule in JSON format';