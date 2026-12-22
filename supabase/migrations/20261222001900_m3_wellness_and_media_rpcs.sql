-- =============================================================================
-- Migration: 20261222001900_m3_wellness_and_media_rpcs.sql
-- Purpose:   service_role-only transactional RPCs for:
--              1. Serialized 5/day Food Gallery upload slot reservation (OD-09)
--              2. Batched offline wellness sync with dedup, tombstone-wins,
--                 LWW clock-skew protection, and per-item 7-day window errors (OD-15)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. fn_reserve_food_gallery_slot (serialized per customer row lock)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_reserve_food_gallery_slot(
  p_customer_id UUID,
  p_meal_type public.meal_type,
  p_caption TEXT,
  p_declared_mime_type TEXT,
  p_declared_size_bytes BIGINT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_org_id UUID;
  v_branch_id UUID;
  v_photo_date DATE;
  v_count INTEGER;
  v_ext TEXT;
  v_entry_id UUID := gen_random_uuid();
  v_storage_path TEXT;
  v_expires_at TIMESTAMPTZ := now() + interval '90 days';
BEGIN
  IF p_declared_mime_type NOT IN ('image/jpeg', 'image/png', 'image/webp') THEN
    RAISE EXCEPTION 'INVALID_MIME_TYPE: Only JPEG, PNG, and WebP images are permitted.'
      USING ERRCODE = '22023';
  END IF;

  IF p_declared_size_bytes IS NULL OR p_declared_size_bytes <= 0 OR p_declared_size_bytes > 8388608 THEN
    RAISE EXCEPTION 'INVALID_FILE_SIZE: File size must be between 1 byte and 8 MB.'
      USING ERRCODE = '22023';
  END IF;

  -- Serialize concurrent quota checks for this customer
  SELECT p.organization_id, p.home_branch_id
    INTO v_org_id, v_branch_id
  FROM public.profiles p
  WHERE p.id = p_customer_id
    AND p.status = 'active'
  FOR UPDATE;

  IF v_org_id IS NULL OR v_branch_id IS NULL THEN
    RAISE EXCEPTION 'CUSTOMER_NOT_ACTIVE: Active customer profile with branch is required.'
      USING ERRCODE = '42501';
  END IF;

  v_photo_date := app_private.branch_local_today(v_branch_id);

  SELECT COUNT(*)::INTEGER
    INTO v_count
  FROM public.food_gallery_entries fge
  WHERE fge.customer_id = p_customer_id
    AND fge.photo_date = v_photo_date
    AND fge.upload_status IN ('pending_upload', 'uploaded', 'validated');

  IF v_count >= 5 THEN
    RAISE EXCEPTION 'FOOD_QUOTA_EXCEEDED: Maximum 5 food gallery photos per day.'
      USING ERRCODE = 'P0001';
  END IF;

  v_ext := CASE p_declared_mime_type
    WHEN 'image/jpeg' THEN 'jpg'
    WHEN 'image/png' THEN 'png'
    WHEN 'image/webp' THEN 'webp'
  END;

  v_storage_path := format(
    '%s/%s/%s/%s/%s.%s',
    v_org_id, v_branch_id, p_customer_id, v_entry_id, gen_random_uuid(), v_ext
  );

  INSERT INTO public.food_gallery_entries (
    id, organization_id, branch_id, customer_id,
    meal_type, photo_date, caption,
    storage_bucket, storage_path,
    declared_mime_type, file_size_bytes,
    upload_status, expires_at
  ) VALUES (
    v_entry_id, v_org_id, v_branch_id, p_customer_id,
    COALESCE(p_meal_type, 'other'), v_photo_date,
    CASE WHEN p_caption IS NULL THEN NULL ELSE left(trim(p_caption), 500) END,
    'food-gallery-private', v_storage_path,
    p_declared_mime_type, p_declared_size_bytes,
    'pending_upload', v_expires_at
  );

  RETURN jsonb_build_object(
    'entry_id', v_entry_id,
    'photo_date', v_photo_date,
    'storage_path', v_storage_path,
    'expires_at', v_expires_at,
    'remaining_today', (4 - v_count)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.fn_reserve_food_gallery_slot(UUID, public.meal_type, TEXT, TEXT, BIGINT)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_reserve_food_gallery_slot(UUID, public.meal_type, TEXT, TEXT, BIGINT)
  TO service_role;

-- -----------------------------------------------------------------------------
-- 2. fn_sync_wellness_batch (per-item isolated sync with conflict resolution)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_sync_wellness_batch(
  p_customer_id UUID,
  p_items JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_org_id UUID;
  v_branch_id UUID;
  v_now TIMESTAMPTZ := now();
  v_skew_cap TIMESTAMPTZ := now() + interval '5 minutes';
  v_item JSONB;
  v_results JSONB := '[]'::jsonb;
  v_local_id TEXT;
  v_id UUID;
  v_entity TEXT;
  v_op TEXT;
  v_payload JSONB;
  v_client_created TIMESTAMPTZ;
  v_client_updated TIMESTAMPTZ;
  v_existing_updated TIMESTAMPTZ;
  v_existing_deleted TIMESTAMPTZ;
  v_existing_row RECORD;
  v_status TEXT;
  v_err_code TEXT;
  v_err_msg TEXT;
  v_habit_id UUID;
  v_log_date DATE;
  v_deleted_at TIMESTAMPTZ;
BEGIN
  SELECT p.organization_id, p.home_branch_id
    INTO v_org_id, v_branch_id
  FROM public.profiles p
  WHERE p.id = p_customer_id
    AND p.status = 'active';

  IF v_org_id IS NULL OR v_branch_id IS NULL THEN
    RAISE EXCEPTION 'CUSTOMER_NOT_ACTIVE: Active customer profile with branch is required.'
      USING ERRCODE = '42501';
  END IF;

  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' THEN
    RAISE EXCEPTION 'VALIDATION_ERROR: items must be a JSON array.'
      USING ERRCODE = '22023';
  END IF;

  IF jsonb_array_length(p_items) > 50 THEN
    RAISE EXCEPTION 'VALIDATION_ERROR: Maximum 50 items per sync batch.'
      USING ERRCODE = '22023';
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_local_id := v_item ->> 'local_id';
    v_entity := v_item ->> 'entity_type';
    v_op := COALESCE(v_item ->> 'operation', 'upsert');
    v_payload := COALESCE(v_item -> 'payload', '{}'::jsonb);
    v_status := 'synced';
    v_err_code := NULL;
    v_err_msg := NULL;

    BEGIN
      v_id := (v_item ->> 'local_id')::uuid;
      v_client_created := COALESCE((v_item ->> 'client_created_at')::timestamptz, v_now);
      v_client_updated := LEAST(
        COALESCE((v_item ->> 'client_updated_at')::timestamptz, v_now),
        v_skew_cap
      );

      IF v_entity = 'daily_log' THEN
        v_log_date := (v_payload ->> 'log_date')::date;

        SELECT l.client_updated_at
          INTO v_existing_updated
        FROM public.daily_wellness_logs l
        WHERE l.customer_id = p_customer_id
          AND l.log_date = v_log_date;

        IF FOUND AND v_client_updated <= v_existing_updated THEN
          v_status := 'duplicate_ignored';
        ELSE
          INSERT INTO public.daily_wellness_logs (
            id, organization_id, branch_id, customer_id, log_date,
            sleep_minutes, checkin_status, personal_reflection,
            client_created_at, client_updated_at, synced_at
          ) VALUES (
            v_id, v_org_id, v_branch_id, p_customer_id, v_log_date,
            (v_payload ->> 'sleep_minutes')::integer,
            NULLIF(v_payload ->> 'checkin_status', '')::public.wellness_checkin_status,
            v_payload ->> 'personal_reflection',
            v_client_created, v_client_updated, v_now
          )
          ON CONFLICT (customer_id, log_date) DO UPDATE
            SET sleep_minutes = COALESCE(EXCLUDED.sleep_minutes, public.daily_wellness_logs.sleep_minutes),
                checkin_status = COALESCE(EXCLUDED.checkin_status, public.daily_wellness_logs.checkin_status),
                personal_reflection = COALESCE(EXCLUDED.personal_reflection, public.daily_wellness_logs.personal_reflection),
                client_updated_at = EXCLUDED.client_updated_at,
                synced_at = v_now
            WHERE EXCLUDED.client_updated_at > public.daily_wellness_logs.client_updated_at;
        END IF;

      ELSIF v_entity = 'hydration' THEN
        SELECT h.deleted_at, h.client_updated_at
          INTO v_existing_deleted, v_existing_updated
        FROM public.wellness_hydration_entries h
        WHERE h.id = v_id AND h.customer_id = p_customer_id;

        IF v_op = 'soft_delete' THEN
          v_deleted_at := COALESCE((v_payload ->> 'deleted_at')::timestamptz, v_now);
          IF NOT FOUND THEN
            INSERT INTO public.wellness_hydration_entries (
              id, organization_id, branch_id, customer_id, log_date,
              amount_ml, logged_at, deleted_at,
              client_created_at, client_updated_at, synced_at
            ) VALUES (
              v_id, v_org_id, v_branch_id, p_customer_id,
              (v_payload ->> 'log_date')::date,
              COALESCE((v_payload ->> 'amount_ml')::integer, 1),
              COALESCE((v_payload ->> 'logged_at')::timestamptz, v_client_created),
              v_deleted_at, v_client_created, v_client_updated, v_now
            );
          ELSIF v_existing_deleted IS NOT NULL THEN
            v_status := 'duplicate_ignored';
          ELSE
            UPDATE public.wellness_hydration_entries
               SET deleted_at = v_deleted_at,
                   client_updated_at = GREATEST(client_updated_at, v_client_updated),
                   synced_at = v_now
             WHERE id = v_id AND customer_id = p_customer_id;
          END IF;
        ELSE
          IF FOUND THEN
            -- Soft-delete tombstone ALWAYS wins; duplicate UUID ignored
            v_status := 'duplicate_ignored';
          ELSE
            INSERT INTO public.wellness_hydration_entries (
              id, organization_id, branch_id, customer_id, log_date,
              amount_ml, logged_at, deleted_at,
              client_created_at, client_updated_at, synced_at
            ) VALUES (
              v_id, v_org_id, v_branch_id, p_customer_id,
              (v_payload ->> 'log_date')::date,
              (v_payload ->> 'amount_ml')::integer,
              COALESCE((v_payload ->> 'logged_at')::timestamptz, v_client_created),
              NULL, v_client_created, v_client_updated, v_now
            );
          END IF;
        END IF;

      ELSIF v_entity = 'activity' THEN
        SELECT a.deleted_at, a.client_updated_at
          INTO v_existing_deleted, v_existing_updated
        FROM public.wellness_activity_entries a
        WHERE a.id = v_id AND a.customer_id = p_customer_id;

        IF v_op = 'soft_delete' THEN
          v_deleted_at := COALESCE((v_payload ->> 'deleted_at')::timestamptz, v_now);
          IF NOT FOUND THEN
            INSERT INTO public.wellness_activity_entries (
              id, organization_id, branch_id, customer_id, log_date,
              activity_type, duration_minutes, step_count, logged_at, deleted_at,
              client_created_at, client_updated_at, synced_at
            ) VALUES (
              v_id, v_org_id, v_branch_id, p_customer_id,
              (v_payload ->> 'log_date')::date,
              COALESCE(NULLIF(trim(v_payload ->> 'activity_type'), ''), 'Activity'),
              COALESCE((v_payload ->> 'duration_minutes')::integer, 1),
              (v_payload ->> 'step_count')::integer,
              COALESCE((v_payload ->> 'logged_at')::timestamptz, v_client_created),
              v_deleted_at, v_client_created, v_client_updated, v_now
            );
          ELSIF v_existing_deleted IS NOT NULL THEN
            v_status := 'duplicate_ignored';
          ELSE
            UPDATE public.wellness_activity_entries
               SET deleted_at = v_deleted_at,
                   client_updated_at = GREATEST(client_updated_at, v_client_updated),
                   synced_at = v_now
             WHERE id = v_id AND customer_id = p_customer_id;
          END IF;
        ELSE
          IF FOUND THEN
            -- Soft-delete tombstone ALWAYS wins; duplicate UUID ignored
            v_status := 'duplicate_ignored';
          ELSE
            INSERT INTO public.wellness_activity_entries (
              id, organization_id, branch_id, customer_id, log_date,
              activity_type, duration_minutes, step_count, logged_at, deleted_at,
              client_created_at, client_updated_at, synced_at
            ) VALUES (
              v_id, v_org_id, v_branch_id, p_customer_id,
              (v_payload ->> 'log_date')::date,
              v_payload ->> 'activity_type',
              (v_payload ->> 'duration_minutes')::integer,
              (v_payload ->> 'step_count')::integer,
              COALESCE((v_payload ->> 'logged_at')::timestamptz, v_client_created),
              NULL, v_client_created, v_client_updated, v_now
            );
          END IF;
        END IF;

      ELSIF v_entity = 'habit' THEN
        SELECT hb.client_updated_at
          INTO v_existing_updated
        FROM public.wellness_habits hb
        WHERE hb.id = v_id AND hb.customer_id = p_customer_id;

        IF FOUND AND v_client_updated <= v_existing_updated THEN
          v_status := 'duplicate_ignored';
        ELSE
          INSERT INTO public.wellness_habits (
            id, organization_id, branch_id, customer_id,
            title, sort_order, is_archived,
            client_created_at, client_updated_at, synced_at
          ) VALUES (
            v_id, v_org_id, v_branch_id, p_customer_id,
            v_payload ->> 'title',
            COALESCE((v_payload ->> 'sort_order')::integer, 0),
            COALESCE((v_payload ->> 'is_archived')::boolean, false),
            v_client_created, v_client_updated, v_now
          )
          ON CONFLICT (id) DO UPDATE
            SET title = EXCLUDED.title,
                sort_order = EXCLUDED.sort_order,
                is_archived = EXCLUDED.is_archived,
                client_updated_at = EXCLUDED.client_updated_at,
                synced_at = v_now
            WHERE public.wellness_habits.customer_id = p_customer_id
              AND EXCLUDED.client_updated_at > public.wellness_habits.client_updated_at;
        END IF;

      ELSIF v_entity = 'habit_completion' THEN
        v_habit_id := (v_payload ->> 'habit_id')::uuid;
        v_log_date := (v_payload ->> 'log_date')::date;

        SELECT hc.client_updated_at
          INTO v_existing_updated
        FROM public.wellness_habit_completions hc
        WHERE hc.habit_id = v_habit_id
          AND hc.log_date = v_log_date
          AND hc.customer_id = p_customer_id;

        IF FOUND AND v_client_updated <= v_existing_updated THEN
          v_status := 'duplicate_ignored';
        ELSE
          INSERT INTO public.wellness_habit_completions (
            id, organization_id, branch_id, customer_id,
            habit_id, log_date, is_completed,
            client_created_at, client_updated_at, synced_at
          ) VALUES (
            v_id, v_org_id, v_branch_id, p_customer_id,
            v_habit_id, v_log_date,
            COALESCE((v_payload ->> 'is_completed')::boolean, false),
            v_client_created, v_client_updated, v_now
          )
          ON CONFLICT (habit_id, log_date) DO UPDATE
            SET is_completed = EXCLUDED.is_completed,
                client_updated_at = EXCLUDED.client_updated_at,
                synced_at = v_now
            WHERE public.wellness_habit_completions.customer_id = p_customer_id
              AND EXCLUDED.client_updated_at > public.wellness_habit_completions.client_updated_at;
        END IF;

      ELSE
        RAISE EXCEPTION 'VALIDATION_ERROR: Unsupported entity_type %', COALESCE(v_entity, '<null>')
          USING ERRCODE = '22023';
      END IF;

    EXCEPTION WHEN OTHERS THEN
      v_status := 'failed';
      v_err_msg := SQLERRM;
      IF SQLERRM LIKE 'WELLNESS_WINDOW_EXPIRED%' THEN
        v_err_code := 'WINDOW_EXPIRED';
      ELSIF SQLERRM LIKE 'WELLNESS_FUTURE_DATE_NOT_ALLOWED%' THEN
        v_err_code := 'FUTURE_DATE_NOT_ALLOWED';
      ELSE
        v_err_code := 'VALIDATION_ERROR';
      END IF;
    END;

    v_results := v_results || jsonb_build_array(
      jsonb_build_object(
        'local_id', v_local_id,
        'entity_type', v_entity,
        'status', v_status,
        'synced_at', v_now,
        'error_code', v_err_code,
        'error_message', v_err_msg
      )
    );
  END LOOP;

  RETURN jsonb_build_object(
    'synced_at', v_now,
    'results', v_results
  );
END;
$$;

REVOKE ALL ON FUNCTION public.fn_sync_wellness_batch(UUID, JSONB)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_sync_wellness_batch(UUID, JSONB)
  TO service_role;
