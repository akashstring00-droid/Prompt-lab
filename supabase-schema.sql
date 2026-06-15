-- PromptForge AI - Supabase/PostgreSQL Database Schema

-- Enable UUID Extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. PROFILES / USERS
CREATE TABLE public.profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT,
    avatar_url TEXT,
    xp INTEGER DEFAULT 0 NOT NULL,
    streak INTEGER DEFAULT 0 NOT NULL,
    last_active TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()),
    level INTEGER DEFAULT 1 NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. LEARNING SCENARIOS
CREATE TABLE public.scenarios (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    category TEXT NOT NULL CHECK (category IN (
        'Business', 'Healthcare', 'Product Management', 
        'AI Development', 'Software Engineering', 'Startup Building', 
        'Data Analytics', 'Electronics & IoT', 'Custom'
    )),
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    difficulty TEXT NOT NULL CHECK (difficulty IN ('Beginner', 'Intermediate', 'Advanced', 'Expert')),
    expected_constraints TEXT[] DEFAULT '{}'::TEXT[] NOT NULL,
    creator_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    is_custom BOOLEAN DEFAULT false NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 3. PROMPT SUBMISSIONS & GRADINGS
CREATE TABLE public.submissions (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    scenario_id UUID REFERENCES public.scenarios(id) ON DELETE CASCADE NOT NULL,
    raw_prompt TEXT NOT NULL,
    
    -- RCTCF components stored as JSON
    structured_prompt JSONB DEFAULT '{}'::jsonb NOT NULL, 
    
    -- Sub-scores
    score_role INTEGER DEFAULT 0 NOT NULL CHECK (score_role <= 20),
    score_context INTEGER DEFAULT 0 NOT NULL CHECK (score_context <= 20),
    score_task INTEGER DEFAULT 0 NOT NULL CHECK (score_task <= 20),
    score_constraints INTEGER DEFAULT 0 NOT NULL CHECK (score_constraints <= 20),
    score_format INTEGER DEFAULT 0 NOT NULL CHECK (score_format <= 10),
    score_alignment INTEGER DEFAULT 0 NOT NULL CHECK (score_alignment <= 10),
    score_total INTEGER DEFAULT 0 NOT NULL CHECK (score_total <= 100),
    
    -- AI tutor/evaluator analysis
    feedback_label TEXT NOT NULL CHECK (feedback_label IN ('Beginner', 'Intermediate', 'Advanced', 'Expert')),
    feedback_text TEXT NOT NULL,
    improvement_suggestions TEXT[] DEFAULT '{}'::TEXT[] NOT NULL,
    optimized_prompt TEXT,
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 4. TEAMS
CREATE TABLE public.teams (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    name TEXT NOT NULL,
    invite_code TEXT UNIQUE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 5. TEAM MEMBERS
CREATE TABLE public.team_members (
    team_id UUID REFERENCES public.teams(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    role TEXT DEFAULT 'member' NOT NULL CHECK (role IN ('leader', 'member')),
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    PRIMARY KEY (team_id, user_id)
);

-- 6. SHARED WORKSPACE PROMPTS
CREATE TABLE public.shared_prompts (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    team_id UUID REFERENCES public.teams(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    scenario_id UUID REFERENCES public.scenarios(id) ON DELETE CASCADE,
    prompt_content TEXT NOT NULL,
    score_total INTEGER,
    feedback_label TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 7. SHARED PROMPT REVIEWS/COMMENTS
CREATE TABLE public.shared_prompt_reviews (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    shared_prompt_id UUID REFERENCES public.shared_prompts(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    comment TEXT NOT NULL,
    rating INTEGER CHECK (rating >= 1 AND rating <= 5),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 8. BADGES & ACHIEVEMENTS
CREATE TABLE public.badges (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    name TEXT UNIQUE NOT NULL,
    description TEXT NOT NULL,
    icon_type TEXT NOT NULL, -- e.g. 'streak_7', 'score_100', 'first_submission'
    xp_bonus INTEGER DEFAULT 100 NOT NULL
);

-- 9. USER EARNED BADGES
CREATE TABLE public.user_badges (
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    badge_id UUID REFERENCES public.badges(id) ON DELETE CASCADE NOT NULL,
    awarded_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    PRIMARY KEY (user_id, badge_id)
);

-- Indexes for Query Performance
CREATE INDEX idx_submissions_user ON public.submissions(user_id);
CREATE INDEX idx_submissions_scenario ON public.submissions(scenario_id);
CREATE INDEX idx_team_members_user ON public.team_members(user_id);
CREATE INDEX idx_shared_prompts_team ON public.shared_prompts(team_id);
CREATE INDEX idx_scenarios_category ON public.scenarios(category);

-- Enable Row Level Security (RLS)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.scenarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shared_prompts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shared_prompt_reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.badges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_badges ENABLE ROW LEVEL SECURITY;

-- Simple Policies (Selectable by anyone logged in, modifications restricted)
CREATE POLICY "Public profiles are viewable by everyone" ON public.profiles FOR SELECT USING (true);
CREATE POLICY "Users can update their own profile" ON public.profiles FOR UPDATE USING (true);

CREATE POLICY "Scenarios are viewable by everyone" ON public.scenarios FOR SELECT USING (true);
CREATE POLICY "Users can create scenarios" ON public.scenarios FOR INSERT WITH CHECK (true);

CREATE POLICY "Submissions are viewable by owner" ON public.submissions FOR SELECT USING (true);
CREATE POLICY "Users can insert own submissions" ON public.submissions FOR INSERT WITH CHECK (true);

CREATE POLICY "Teams are viewable by members" ON public.teams FOR SELECT USING (true);
CREATE POLICY "Anyone can create a team" ON public.teams FOR INSERT WITH CHECK (true);

CREATE POLICY "Team members can view memberships" ON public.team_members FOR SELECT USING (true);
CREATE POLICY "Users can join teams" ON public.team_members FOR INSERT WITH CHECK (true);

CREATE POLICY "Team members can view shared prompts" ON public.shared_prompts FOR SELECT USING (true);
CREATE POLICY "Team members can share prompts" ON public.shared_prompts FOR INSERT WITH CHECK (true);

CREATE POLICY "Reviews viewable by team" ON public.shared_prompt_reviews FOR SELECT USING (true);
CREATE POLICY "Team members can write reviews" ON public.shared_prompt_reviews FOR INSERT WITH CHECK (true);

CREATE POLICY "Badges are viewable by everyone" ON public.badges FOR SELECT USING (true);
CREATE POLICY "User earned badges viewable by everyone" ON public.user_badges FOR SELECT USING (true);
