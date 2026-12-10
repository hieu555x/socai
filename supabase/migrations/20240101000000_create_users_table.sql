-- ============================================================
-- Create users table
-- ============================================================
-- This table stores user profile information
-- Note: Supabase Auth handles authentication separately in auth.users
-- This table extends auth.users with additional profile data
-- ============================================================

CREATE TABLE IF NOT EXISTS public.users (
    -- Primary key references auth.users(id)
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,

    -- Profile information
    email VARCHAR(255) UNIQUE NOT NULL,
    phone VARCHAR(20),
    full_name VARCHAR(255),
    avatar_url TEXT,

    -- Account status
    is_email_verified BOOLEAN DEFAULT FALSE,
    is_phone_verified BOOLEAN DEFAULT FALSE,

    -- Preferences
    currency VARCHAR(3) DEFAULT 'VND',
    locale VARCHAR(10) DEFAULT 'vi_VN',
    timezone VARCHAR(50) DEFAULT 'Asia/Ho_Chi_Minh',

    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_phone ON public.users(phone);

-- Create updated_at trigger
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER set_users_updated_at
    BEFORE UPDATE ON public.users
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_updated_at();

-- ============================================================
-- Row Level Security (RLS) Policies
-- ============================================================
-- Users can only view and edit their own profile
-- ============================================================

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

-- Policy: Users can view their own profile
CREATE POLICY "Users can view own profile"
    ON public.users
    FOR SELECT
    TO authenticated
    USING (auth.uid() = id);

-- Policy: Users can update their own profile
CREATE POLICY "Users can update own profile"
    ON public.users
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

-- Policy: Users can insert their own profile (on signup)
CREATE POLICY "Users can insert own profile"
    ON public.users
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = id);

-- ============================================================
-- Comments
-- ============================================================

COMMENT ON TABLE public.users IS 'User profiles extending Supabase auth.users';
COMMENT ON COLUMN public.users.id IS 'References auth.users(id)';
COMMENT ON COLUMN public.users.email IS 'User email address';
COMMENT ON COLUMN public.users.phone IS 'User phone number (Vietnamese format)';
COMMENT ON COLUMN public.users.full_name IS 'User full name';
COMMENT ON COLUMN public.users.avatar_url IS 'URL to user avatar image';
COMMENT ON COLUMN public.users.is_email_verified IS 'Whether email is verified';
COMMENT ON COLUMN public.users.is_phone_verified IS 'Whether phone is verified';
COMMENT ON COLUMN public.users.currency IS 'Preferred currency (default: VND)';
COMMENT ON COLUMN public.users.locale IS 'User locale (default: vi_VN)';
COMMENT ON COLUMN public.users.timezone IS 'User timezone (default: Asia/Ho_Chi_Minh)';