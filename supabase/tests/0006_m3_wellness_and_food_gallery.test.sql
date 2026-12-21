-- =============================================================================
-- Test Suite: 0006_m3_wellness_and_food_gallery.test.sql
-- Purpose:    Verify M3 Daily Wellness Tracker (OD-08), Private Food Gallery
--             (OD-09: 5/day, <=8 MB, JPEG/PNG/WebP, ZERO admin/owner access),
--             Coach Feedback integrity (OD-04, OD-09), and offline sync RPC
--             (OD-15: dedup, tombstone-wins, LWW skew clamp, WINDOW_EXPIRED).
-- Run:        supabase test db
-- =============================================================================

BEGIN;

SELECT plan(34);

-- 1. All 7 M3 tables have RLS enabled
SELECT is(
  (
    SELECT count(*)::int
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname IN (
        'daily_wellness_logs',
        'wellness_hydration_entries',
        'wellness_activity_entries',
        'wellness_habits',
        'wellness_habit_completions',
        'food_gallery_entries',
        'coach_feedback'
      )
      AND c.relrowsecurity = true
  ),
  7,
  'All 7 M3 tables must have RLS enabled'
);

-- 2. food-gallery-private bucket configuration (OD-09)
SELECT is(
  (SELECT public FROM storage.buckets WHERE id = 'food-gallery-private'),
  false,
  'food-gallery-private bucket must be private (public = false)'
);
SELECT is(
  (SELECT file_size_limit FROM storage.buckets WHERE id = 'food-gallery-private'),
  8388608::bigint,
  'food-gallery-private file_size_limit must be 8 MB (8388608 bytes)'
);
SELECT is(
  (SELECT allowed_mime_types FROM storage.buckets WHERE id = 'food-gallery-private'),
  ARRAY['image/jpeg', 'image/png', 'image/webp'],
  'food-gallery-private allows only JPEG, PNG, and WebP'
);

-- 3. Authenticated clients cannot directly write food_gallery_entries or call service_role RPCs
SELECT ok(
  NOT has_table_privilege('authenticated', 'public.food_gallery_entries', 'INSERT'),
  'authenticated role cannot INSERT food_gallery_entries directly'
);
SELECT ok(
  NOT has_table_privilege('authenticated', 'public.food_gallery_entries', 'UPDATE'),
  'authenticated role cannot UPDATE food_gallery_entries directly'
);
SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.fn_reserve_food_gallery_slot(uuid,public.meal_type,text,text,bigint)',
    'EXECUTE'
  ),
  'authenticated role cannot call fn_reserve_food_gallery_slot directly'
);
SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.fn_sync_wellness_batch(uuid,jsonb)',
    'EXECUTE'
  ),
  'authenticated role cannot call fn_sync_wellness_batch directly'
);

-- 4. v_daily_wellness_summary aggregates accurately (excluding soft-deleted hydration)
SELECT is(
  (
    SELECT hydration_ml
    FROM public.v_daily_wellness_summary
    WHERE customer_id = '00000000-0000-4000-8000-000000001007'
      AND log_date = (now() AT TIME ZONE 'Asia/Kolkata')::date
  ),
  1250,
  'v_daily_wellness_summary sums active hydration (500 + 750 = 1250 ml) excluding soft-deleted 300 ml'
);
SELECT is(
  (
    SELECT activity_minutes || ':' || COALESCE(total_steps, 0) || ':' || habits_completed_count || '/' || habits_total_count
    FROM public.v_daily_wellness_summary
    WHERE customer_id = '00000000-0000-4000-8000-000000001007'
      AND log_date = (now() AT TIME ZONE 'Asia/Kolkata')::date
  ),
  '50:4500:1/2',
  'v_daily_wellness_summary computes activity minutes, steps, and habit completions'
);

-- 5. Zero public storage policies on food-gallery-private
SELECT is(
  (
    SELECT count(*)::int
    FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename = 'objects'
      AND (qual LIKE '%food-gallery-private%' OR with_check LIKE '%food-gallery-private%')
  ),
  0,
  'food-gallery-private has zero direct client storage.objects policies'
);

-- 6. Food Gallery 5/day quota & validation enforced by fn_reserve_food_gallery_slot (seed already has 1 today)
SELECT throws_ok(
  $$SELECT public.fn_reserve_food_gallery_slot(
    '00000000-0000-4000-8000-000000001007', 'snack', 'svg test', 'image/svg+xml', 1024
  )$$,
  '22023',
  NULL,
  'SVG MIME type is rejected'
);
SELECT throws_ok(
  $$SELECT public.fn_reserve_food_gallery_slot(
    '00000000-0000-4000-8000-000000001007', 'snack', 'too big', 'image/jpeg', 8388609
  )$$,
  '22023',
  NULL,
  'File size > 8 MB is rejected'
);
SELECT is(
  (public.fn_reserve_food_gallery_slot(
    '00000000-0000-4000-8000-000000001007', 'breakfast', 'slot 2', 'image/png', 1024
  ) ->> 'remaining_today')::int,
  3,
  '2nd photo slot succeeds with remaining_today = 3'
);
SELECT ok((public.fn_reserve_food_gallery_slot('00000000-0000-4000-8000-000000001007', 'snack', 'slot 3', 'image/webp', 1024)) ? 'entry_id', '3rd photo slot succeeds');
SELECT ok((public.fn_reserve_food_gallery_slot('00000000-0000-4000-8000-000000001007', 'dinner', 'slot 4', 'image/jpeg', 1024)) ? 'entry_id', '4th photo slot succeeds');
SELECT ok((public.fn_reserve_food_gallery_slot('00000000-0000-4000-8000-000000001007', 'beverage', 'slot 5', 'image/jpeg', 1024)) ? 'entry_id', '5th photo slot succeeds');
SELECT throws_ok(
  $$SELECT public.fn_reserve_food_gallery_slot(
    '00000000-0000-4000-8000-000000001007', 'other', 'slot 6', 'image/jpeg', 1024
  )$$,
  'P0001',
  'FOOD_QUOTA_EXCEEDED: Maximum 5 food gallery photos per day.',
  '6th photo on same day is blocked by FOOD_QUOTA_EXCEEDED'
);

-- 7. Offline sync RPC: dedup, tombstone-wins, LWW, clock-skew clamp, WINDOW_EXPIRED
SELECT is(
  (
    SELECT (r ->> 'status') || ':' || COALESCE(r ->> 'error_code', '')
    FROM jsonb_array_elements(
      public.fn_sync_wellness_batch(
        '00000000-0000-4000-8000-000000001007',
        jsonb_build_array(
          jsonb_build_object(
            'local_id', '00000000-0000-4000-8000-000000008103',
            'entity_type', 'hydration',
            'operation', 'upsert',
            'client_created_at', now(),
            'client_updated_at', now() + interval '1 hour',
            'payload', jsonb_build_object('log_date', (now() AT TIME ZONE 'Asia/Kolkata')::date, 'amount_ml', 999)
          )
        )
      ) -> 'results'
    ) r
  ),
  'duplicate_ignored:',
  'Soft-deleted hydration tombstone always wins over incoming upsert'
);
SELECT is(
  (SELECT deleted_at IS NOT NULL FROM public.wellness_hydration_entries WHERE id = '00000000-0000-4000-8000-000000008103'),
  true,
  'Soft-deleted hydration row remains tombstoned'
);
SELECT is(
  (
    SELECT jsonb_agg((r ->> 'status') || ':' || COALESCE(r ->> 'error_code', '') ORDER BY (r ->> 'local_id'))
    FROM jsonb_array_elements(
      public.fn_sync_wellness_batch(
        '00000000-0000-4000-8000-000000001007',
        jsonb_build_array(
          jsonb_build_object(
            'local_id', '00000000-0000-4000-8000-000000008901',
            'entity_type', 'hydration',
            'operation', 'upsert',
            'client_created_at', now(),
            'client_updated_at', now(),
            'payload', jsonb_build_object('log_date', (now() AT TIME ZONE 'Asia/Kolkata')::date - 7, 'amount_ml', 250)
          ),
          jsonb_build_object(
            'local_id', '00000000-0000-4000-8000-000000008902',
            'entity_type', 'hydration',
            'operation', 'upsert',
            'client_created_at', now(),
            'client_updated_at', now(),
            'payload', jsonb_build_object('log_date', (now() AT TIME ZONE 'Asia/Kolkata')::date - 8, 'amount_ml', 250)
          )
        )
      ) -> 'results'
    ) r
  ),
  '["synced:","failed:WINDOW_EXPIRED"]'::jsonb,
  'fn_sync_wellness_batch syncs today-7 and rejects today-8 per-item with WINDOW_EXPIRED'
);

-- 8. Coach feedback polymorphic check rejects invalid link combinations
SELECT throws_ok(
  $$INSERT INTO public.coach_feedback (
      organization_id, branch_id, customer_id, coach_id, feedback_type, message
    ) VALUES (
      '00000000-0000-4000-8000-000000000001',
      '00000000-0000-4000-8000-000000000101',
      '00000000-0000-4000-8000-000000001007',
      '00000000-0000-4000-8000-000000001005',
      'food_entry',
      'Missing food_entry_id should fail'
    )$$,
  '23514',
  NULL,
  'coach_feedback polymorphic CHECK rejects food_entry without food_entry_id'
);

-- 9. Switch to authenticated role and verify STRICT RLS isolation
SET LOCAL ROLE authenticated;

-- Customer A1: can read own records, cannot insert future or >7d old entries, cannot edit feedback message
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001007","role":"authenticated","aal":"aal1"}', true);

SELECT is((SELECT count(*)::int FROM public.daily_wellness_logs), 1, 'Customer A1 reads own wellness log');
SELECT is((SELECT count(*)::int FROM public.food_gallery_entries), 5, 'Customer A1 reads own food gallery entries');
SELECT throws_ok(
  $$INSERT INTO public.wellness_hydration_entries (organization_id, branch_id, customer_id, log_date, amount_ml)
    VALUES ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000001007', (now() AT TIME ZONE 'Asia/Kolkata')::date + 1, 200)$$,
  '23514',
  NULL,
  'Future wellness entry is blocked by trigger'
);
SELECT throws_ok(
  $$UPDATE public.coach_feedback SET message = 'tampered' WHERE id = '00000000-0000-4000-8000-000000009101'$$,
  '42501',
  NULL,
  'Customer cannot alter coach_feedback message text'
);
SELECT lives_ok(
  $$UPDATE public.coach_feedback SET read_at = now() WHERE id = '00000000-0000-4000-8000-000000009101'$$,
  'Customer can mark own coach_feedback as read'
);

-- Assigned Coach A1: reads wellness log, validated food metadata (1, NOT 4 pending_upload), and feedback
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001005","role":"authenticated","aal":"aal1"}', true);

SELECT is((SELECT count(*)::int FROM public.daily_wellness_logs), 1, 'Assigned Coach A1 reads Customer A1 wellness log');
SELECT is((SELECT count(*)::int FROM public.food_gallery_entries), 1, 'Assigned Coach A1 reads only validated food gallery metadata');
SELECT is((SELECT count(*)::int FROM public.coach_feedback), 1, 'Assigned Coach A1 reads Customer A1 coach feedback');

-- Unassigned Coach A2 (same branch): reads ZERO rows (OD-04)
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001006","role":"authenticated","aal":"aal1"}', true);

SELECT is(
  (SELECT count(*)::int FROM public.daily_wellness_logs)
  + (SELECT count(*)::int FROM public.food_gallery_entries)
  + (SELECT count(*)::int FROM public.coach_feedback),
  0,
  'Unassigned Coach A2 reads ZERO wellness, food gallery, or feedback rows'
);

-- Branch Admin A (aal2): ZERO access (OD-09)
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001003","role":"authenticated","aal":"aal2"}', true);

SELECT is(
  (SELECT count(*)::int FROM public.daily_wellness_logs)
  + (SELECT count(*)::int FROM public.wellness_hydration_entries)
  + (SELECT count(*)::int FROM public.food_gallery_entries)
  + (SELECT count(*)::int FROM public.coach_feedback),
  0,
  'Branch Admin A (aal2) has ZERO access to wellness, food gallery, and coach feedback'
);

-- Org Admin (aal2): ZERO access (OD-09)
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001002","role":"authenticated","aal":"aal2"}', true);

SELECT is(
  (SELECT count(*)::int FROM public.daily_wellness_logs)
  + (SELECT count(*)::int FROM public.food_gallery_entries)
  + (SELECT count(*)::int FROM public.coach_feedback),
  0,
  'Org Admin (aal2) has ZERO access to wellness, food gallery, and coach feedback'
);

-- Org Owner (aal2): ZERO access by default (OD-09)
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-4000-8000-000000001001","role":"authenticated","aal":"aal2"}', true);

SELECT is(
  (SELECT count(*)::int FROM public.daily_wellness_logs)
  + (SELECT count(*)::int FROM public.food_gallery_entries)
  + (SELECT count(*)::int FROM public.coach_feedback),
  0,
  'Org Owner (aal2) has ZERO access to wellness, food gallery, and coach feedback by default'
);

SELECT * FROM finish();

ROLLBACK;
