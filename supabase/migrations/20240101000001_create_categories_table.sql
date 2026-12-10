-- ============================================================
-- Create categories table
-- ============================================================
-- This table stores income and expense categories
-- Categories can be system-defined (default) or user-defined
-- ============================================================

CREATE TABLE IF NOT EXISTS public.categories (
    -- Primary key
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Category information
    name VARCHAR(100) NOT NULL,
    type VARCHAR(20) NOT NULL CHECK (type IN ('income', 'expense')),

    -- Display properties
    icon VARCHAR(50) NOT NULL DEFAULT 'category',
    color VARCHAR(20) NOT NULL DEFAULT '#2196F3',

    -- Ownership (NULL = system default, otherwise user-specific)
    user_id UUID REFERENCES public.users(id) ON DELETE CASCADE,

    -- Flags
    is_default BOOLEAN DEFAULT FALSE,
    is_active BOOLEAN DEFAULT TRUE,

    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),

    -- Constraints
    CONSTRAINT unique_user_category UNIQUE (user_id, name, type)
);

-- Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_categories_user_id ON public.categories(user_id);
CREATE INDEX IF NOT EXISTS idx_categories_type ON public.categories(type);
CREATE INDEX IF NOT EXISTS idx_categories_is_default ON public.categories(is_default);
CREATE INDEX IF NOT EXISTS idx_categories_user_type ON public.categories(user_id, type);

-- Create updated_at trigger
CREATE TRIGGER set_categories_updated_at
    BEFORE UPDATE ON public.categories
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_updated_at();

-- ============================================================
-- Row Level Security (RLS) Policies
-- ============================================================
-- Users can view system defaults and their own categories
-- Users can only create/edit/delete their own categories
-- ============================================================

ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;

-- Policy: Anyone can view default categories
CREATE POLICY "Anyone can view default categories"
    ON public.categories
    FOR SELECT
    TO authenticated
    USING (is_default = TRUE);

-- Policy: Users can view their own categories
CREATE POLICY "Users can view own categories"
    ON public.categories
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

-- Policy: Users can create their own categories
CREATE POLICY "Users can create own categories"
    ON public.categories
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id AND is_default = FALSE);

-- Policy: Users can update their own categories
CREATE POLICY "Users can update own categories"
    ON public.categories
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = user_id AND is_default = FALSE)
    WITH CHECK (auth.uid() = user_id AND is_default = FALSE);

-- Policy: Users can delete their own categories
CREATE POLICY "Users can delete own categories"
    ON public.categories
    FOR DELETE
    TO authenticated
    USING (auth.uid() = user_id AND is_default = FALSE);

-- ============================================================
-- Insert default categories
-- ============================================================

-- Default expense categories
INSERT INTO public.categories (name, type, icon, color, is_default) VALUES
    ('Ăn uống', 'expense', 'restaurant', '#F44336', TRUE),
    ('Nhà ở', 'expense', 'home', '#2196F3', TRUE),
    ('Di chuyển', 'expense', 'directions_car', '#FF9800', TRUE),
    ('Mua sắm', 'expense', 'shopping_cart', '#9C27B0', TRUE),
    ('Giải trí', 'expense', 'movie', '#E91E63', TRUE),
    ('Sức khỏe', 'expense', 'local_hospital', '#00BCD4', TRUE),
    ('Giáo dục', 'expense', 'school', '#3F51B5', TRUE),
    ('Hóa đơn', 'expense', 'receipt', '#795548', TRUE),
    ('Khác', 'expense', 'more_horiz', '#607D8B', TRUE)
ON CONFLICT DO NOTHING;

-- Default income categories
INSERT INTO public.categories (name, type, icon, color, is_default) VALUES
    ('Lương', 'income', 'monetization_on', '#4CAF50', TRUE),
    ('Thưởng', 'income', 'card_giftcard', '#8BC34A', TRUE),
    ('Đầu tư', 'income', 'trending_up', '#009688', TRUE),
    ('Kinh doanh', 'income', 'business', '#00BCD4', TRUE),
    ('Cho thuê', 'income', 'home_work', '#03A9F4', TRUE),
    ('Khác', 'income', 'add_circle', '#607D8B', TRUE)
ON CONFLICT DO NOTHING;

-- ============================================================
-- Comments
-- ============================================================

COMMENT ON TABLE public.categories IS 'Income and expense categories';
COMMENT ON COLUMN public.categories.id IS 'Unique category identifier';
COMMENT ON COLUMN public.categories.name IS 'Category name (Vietnamese)';
COMMENT ON COLUMN public.categories.type IS 'Category type: income or expense';
COMMENT ON COLUMN public.categories.icon IS 'Material icon name';
COMMENT ON COLUMN public.categories.color IS 'Hex color code';
COMMENT ON COLUMN public.categories.user_id IS 'Owner user ID (NULL for system defaults)';
COMMENT ON COLUMN public.categories.is_default IS 'Whether this is a system default category';
COMMENT ON COLUMN public.categories.is_active IS 'Whether category is active';