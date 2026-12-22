-- =============================================================================
-- Migration: 20261223002200_m4_content_libraries.sql
-- Purpose:   Curated Exercise & Yoga Library, Healthy Recipes, and private
--            `content-media-private` storage bucket.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. exercise_library_items (branch_id NULL = org-wide)
-- -----------------------------------------------------------------------------
CREATE TABLE public.exercise_library_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  category public.exercise_category NOT NULL,
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 160),
  slug TEXT NOT NULL CHECK (char_length(trim(slug)) BETWEEN 1 AND 160),
  summary TEXT NULL CHECK (char_length(summary) <= 500),
  instructions TEXT NOT NULL CHECK (char_length(trim(instructions)) > 0),
  difficulty public.difficulty_level NULL,
  duration_seconds INTEGER NULL CHECK (duration_seconds IS NULL OR duration_seconds > 0),
  media_storage_path TEXT NULL,
  thumbnail_storage_path TEXT NULL,
  status public.content_status NOT NULL DEFAULT 'draft',
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  published_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT exercise_items_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT uq_exercise_org_slug UNIQUE (organization_id, slug)
);

CREATE INDEX idx_exercise_library_published
  ON public.exercise_library_items (organization_id, status, category);

CREATE TRIGGER trg_exercise_library_updated_at
  BEFORE UPDATE ON public.exercise_library_items
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.exercise_library_items ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 2. healthy_recipes (branch_id NULL = org-wide)
-- -----------------------------------------------------------------------------
CREATE TABLE public.healthy_recipes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id UUID NOT NULL REFERENCES public.organizations(id) ON DELETE RESTRICT,
  branch_id UUID NULL,
  title TEXT NOT NULL CHECK (char_length(trim(title)) BETWEEN 1 AND 160),
  slug TEXT NOT NULL CHECK (char_length(trim(slug)) BETWEEN 1 AND 160),
  summary TEXT NULL CHECK (char_length(summary) <= 500),
  ingredients_jsonb JSONB NOT NULL DEFAULT '[]'::jsonb,
  instructions_jsonb JSONB NOT NULL DEFAULT '[]'::jsonb,
  prep_time_minutes INTEGER NULL CHECK (prep_time_minutes IS NULL OR prep_time_minutes >= 0),
  cook_time_minutes INTEGER NULL CHECK (cook_time_minutes IS NULL OR cook_time_minutes >= 0),
  servings INTEGER NULL CHECK (servings IS NULL OR servings > 0),
  dietary_tags TEXT[] NOT NULL DEFAULT '{}'::text[],
  image_storage_path TEXT NULL,
  status public.content_status NOT NULL DEFAULT 'draft',
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  published_at TIMESTAMPTZ NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT healthy_recipes_branch_fk
    FOREIGN KEY (organization_id, branch_id)
    REFERENCES public.branches(organization_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT uq_recipe_org_slug UNIQUE (organization_id, slug)
);

CREATE INDEX idx_healthy_recipes_published
  ON public.healthy_recipes (organization_id, status);

CREATE INDEX idx_healthy_recipes_dietary_tags
  ON public.healthy_recipes USING GIN (dietary_tags);

CREATE TRIGGER trg_healthy_recipes_updated_at
  BEFORE UPDATE ON public.healthy_recipes
  FOR EACH ROW EXECUTE FUNCTION app_private.set_updated_at();

ALTER TABLE public.healthy_recipes ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 3. Private storage bucket for curated library & event cover media
-- -----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'content-media-private',
  'content-media-private',
  false,
  10485760,
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'video/mp4']
)
ON CONFLICT (id) DO UPDATE
  SET public = false,
      file_size_limit = EXCLUDED.file_size_limit,
      allowed_mime_types = EXCLUDED.allowed_mime_types;
