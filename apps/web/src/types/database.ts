
export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "public": {
          Tables: {
            "audit_logs": {
                  Row: {
                    "action": string,"actor_id": string | null,"actor_role": Database["public"]['Enums']["app_role"] | null,"after_state_jsonb": Json | null,"before_state_jsonb": Json | null,"branch_id": string | null,"created_at": string,"entity_id": string | null,"entity_type": string,"id": string,"ip_hash": string | null,"log_category": Database["public"]['Enums']["audit_log_category"],"metadata_jsonb": NonNullable<Json>,"organization_id": string,"request_id": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "action": string,"actor_id"?: string | null,"actor_role"?: Database["public"]['Enums']["app_role"] | null,"after_state_jsonb"?: Json | null,"before_state_jsonb"?: Json | null,"branch_id"?: string | null,"created_at"?: string,"entity_id"?: string | null,"entity_type": string,"id"?: string,"ip_hash"?: string | null,"log_category": Database["public"]['Enums']["audit_log_category"],"metadata_jsonb"?: NonNullable<Json>,"organization_id": string,"request_id"?: string | null
                  }
                  Update: {
                    "action"?: string,"actor_id"?: string | null,"actor_role"?: Database["public"]['Enums']["app_role"] | null,"after_state_jsonb"?: Json | null,"before_state_jsonb"?: Json | null,"branch_id"?: string | null,"created_at"?: string,"entity_id"?: string | null,"entity_type"?: string,"id"?: string,"ip_hash"?: string | null,"log_category"?: Database["public"]['Enums']["audit_log_category"],"metadata_jsonb"?: NonNullable<Json>,"organization_id"?: string,"request_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "audit_logs_actor_id_fkey"
      columns: ["actor_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "audit_logs_actor_id_fkey"
      columns: ["actor_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "audit_logs_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "fk_audit_logs_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    }
                  ]
                },"branches": {
                  Row: {
                    "address_line1": string | null,"address_line2": string | null,"city": string,"code": string,"country_code": string,"created_at": string,"email": string | null,"id": string,"name": string,"organization_id": string,"phone": string | null,"postal_code": string | null,"state": string | null,"status": Database["public"]['Enums']["record_status"],"timezone": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "address_line1"?: string | null,"address_line2"?: string | null,"city": string,"code": string,"country_code"?: string,"created_at"?: string,"email"?: string | null,"id"?: string,"name": string,"organization_id": string,"phone"?: string | null,"postal_code"?: string | null,"state"?: string | null,"status"?: Database["public"]['Enums']["record_status"],"timezone"?: string,"updated_at"?: string
                  }
                  Update: {
                    "address_line1"?: string | null,"address_line2"?: string | null,"city"?: string,"code"?: string,"country_code"?: string,"created_at"?: string,"email"?: string | null,"id"?: string,"name"?: string,"organization_id"?: string,"phone"?: string | null,"postal_code"?: string | null,"state"?: string | null,"status"?: Database["public"]['Enums']["record_status"],"timezone"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "branches_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"coach_customer_assignments": {
                  Row: {
                    "assigned_at": string,"assigned_by": string,"branch_id": string,"coach_id": string,"customer_id": string,"id": string,"is_active": boolean,"organization_id": string,"reason": string | null,"unassigned_at": string | null,"unassigned_by": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "assigned_at"?: string,"assigned_by": string,"branch_id": string,"coach_id": string,"customer_id": string,"id"?: string,"is_active"?: boolean,"organization_id": string,"reason"?: string | null,"unassigned_at"?: string | null,"unassigned_by"?: string | null
                  }
                  Update: {
                    "assigned_at"?: string,"assigned_by"?: string,"branch_id"?: string,"coach_id"?: string,"customer_id"?: string,"id"?: string,"is_active"?: boolean,"organization_id"?: string,"reason"?: string | null,"unassigned_at"?: string | null,"unassigned_by"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "coach_customer_assignments_assigned_by_fkey"
      columns: ["assigned_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_customer_assignments_assigned_by_fkey"
      columns: ["assigned_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "coach_customer_assignments_coach_id_fkey"
      columns: ["coach_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_customer_assignments_coach_id_fkey"
      columns: ["coach_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "coach_customer_assignments_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_customer_assignments_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "coach_customer_assignments_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_customer_assignments_unassigned_by_fkey"
      columns: ["unassigned_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_customer_assignments_unassigned_by_fkey"
      columns: ["unassigned_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "fk_cca_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    }
                  ]
                },"coach_feedback": {
                  Row: {
                    "branch_id": string,"coach_id": string,"created_at": string,"customer_id": string,"feedback_type": Database["public"]['Enums']["feedback_type"],"food_entry_id": string | null,"id": string,"message": string,"organization_id": string,"read_at": string | null,"updated_at": string,"wellness_log_id": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id": string,"coach_id": string,"created_at"?: string,"customer_id": string,"feedback_type": Database["public"]['Enums']["feedback_type"],"food_entry_id"?: string | null,"id"?: string,"message": string,"organization_id": string,"read_at"?: string | null,"updated_at"?: string,"wellness_log_id"?: string | null
                  }
                  Update: {
                    "branch_id"?: string,"coach_id"?: string,"created_at"?: string,"customer_id"?: string,"feedback_type"?: Database["public"]['Enums']["feedback_type"],"food_entry_id"?: string | null,"id"?: string,"message"?: string,"organization_id"?: string,"read_at"?: string | null,"updated_at"?: string,"wellness_log_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "coach_feedback_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "coach_feedback_coach_id_fkey"
      columns: ["coach_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_feedback_coach_id_fkey"
      columns: ["coach_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "coach_feedback_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_feedback_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "coach_feedback_food_entry_id_fkey"
      columns: ["food_entry_id"]
isOneToOne: false
      referencedRelation: "food_gallery_entries"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_feedback_wellness_log_id_fkey"
      columns: ["wellness_log_id"]
isOneToOne: false
      referencedRelation: "daily_wellness_logs"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "coach_feedback_wellness_log_id_fkey"
      columns: ["wellness_log_id"]
isOneToOne: false
      referencedRelation: "v_daily_wellness_summary"
      referencedColumns: ["wellness_log_id"]
    }
                  ]
                },"daily_wellness_logs": {
                  Row: {
                    "branch_id": string,"checkin_status": Database["public"]['Enums']["wellness_checkin_status"] | null,"client_created_at": string,"client_updated_at": string,"created_at": string,"customer_id": string,"id": string,"log_date": string,"organization_id": string,"personal_reflection": string | null,"sleep_minutes": number | null,"synced_at": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id": string,"checkin_status"?: Database["public"]['Enums']["wellness_checkin_status"] | null,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id": string,"id"?: string,"log_date": string,"organization_id": string,"personal_reflection"?: string | null,"sleep_minutes"?: number | null,"synced_at"?: string,"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string,"checkin_status"?: Database["public"]['Enums']["wellness_checkin_status"] | null,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id"?: string,"id"?: string,"log_date"?: string,"organization_id"?: string,"personal_reflection"?: string | null,"sleep_minutes"?: number | null,"synced_at"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "daily_wellness_logs_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "daily_wellness_logs_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "daily_wellness_logs_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"food_gallery_entries": {
                  Row: {
                    "branch_id": string,"caption": string | null,"created_at": string,"customer_id": string,"declared_mime_type": string,"deleted_at": string | null,"deletion_reason": string | null,"expires_at": string,"file_size_bytes": number | null,"id": string,"logged_at": string,"meal_type": Database["public"]['Enums']["meal_type"],"organization_id": string,"photo_date": string,"rejection_reason": string | null,"sha256_checksum": string | null,"storage_bucket": string,"storage_path": string | null,"updated_at": string,"upload_status": Database["public"]['Enums']["upload_status"],"verified_mime_type": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id": string,"caption"?: string | null,"created_at"?: string,"customer_id": string,"declared_mime_type": string,"deleted_at"?: string | null,"deletion_reason"?: string | null,"expires_at"?: string,"file_size_bytes"?: number | null,"id"?: string,"logged_at"?: string,"meal_type"?: Database["public"]['Enums']["meal_type"],"organization_id": string,"photo_date": string,"rejection_reason"?: string | null,"sha256_checksum"?: string | null,"storage_bucket"?: string,"storage_path"?: string | null,"updated_at"?: string,"upload_status"?: Database["public"]['Enums']["upload_status"],"verified_mime_type"?: string | null
                  }
                  Update: {
                    "branch_id"?: string,"caption"?: string | null,"created_at"?: string,"customer_id"?: string,"declared_mime_type"?: string,"deleted_at"?: string | null,"deletion_reason"?: string | null,"expires_at"?: string,"file_size_bytes"?: number | null,"id"?: string,"logged_at"?: string,"meal_type"?: Database["public"]['Enums']["meal_type"],"organization_id"?: string,"photo_date"?: string,"rejection_reason"?: string | null,"sha256_checksum"?: string | null,"storage_bucket"?: string,"storage_path"?: string | null,"updated_at"?: string,"upload_status"?: Database["public"]['Enums']["upload_status"],"verified_mime_type"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "food_gallery_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "food_gallery_entries_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "food_gallery_entries_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"invoice_sequences": {
                  Row: {
                    "document_type": Database["public"]['Enums']["tax_document_type"],"financial_year": string,"last_value": number,"organization_id": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "document_type": Database["public"]['Enums']["tax_document_type"],"financial_year": string,"last_value"?: number,"organization_id": string,"updated_at"?: string
                  }
                  Update: {
                    "document_type"?: Database["public"]['Enums']["tax_document_type"],"financial_year"?: string,"last_value"?: number,"organization_id"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "invoice_sequences_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"membership_freeze_requests": {
                  Row: {
                    "approved_by": string | null,"approved_days": number | null,"branch_id": string,"created_at": string,"customer_id": string,"decided_at": string | null,"ended_at": string | null,"id": string,"membership_id": string,"organization_id": string,"reason": string,"requested_by": string,"requested_end_at": string,"requested_start_at": string,"status": Database["public"]['Enums']["membership_freeze_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "approved_by"?: string | null,"approved_days"?: number | null,"branch_id": string,"created_at"?: string,"customer_id": string,"decided_at"?: string | null,"ended_at"?: string | null,"id"?: string,"membership_id": string,"organization_id": string,"reason": string,"requested_by": string,"requested_end_at": string,"requested_start_at": string,"status"?: Database["public"]['Enums']["membership_freeze_status"],"updated_at"?: string
                  }
                  Update: {
                    "approved_by"?: string | null,"approved_days"?: number | null,"branch_id"?: string,"created_at"?: string,"customer_id"?: string,"decided_at"?: string | null,"ended_at"?: string | null,"id"?: string,"membership_id"?: string,"organization_id"?: string,"reason"?: string,"requested_by"?: string,"requested_end_at"?: string,"requested_start_at"?: string,"status"?: Database["public"]['Enums']["membership_freeze_status"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_freeze_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "membership_freeze_requests_approved_by_fkey"
      columns: ["approved_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_freeze_requests_approved_by_fkey"
      columns: ["approved_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "membership_freeze_requests_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_freeze_requests_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "membership_freeze_requests_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "memberships"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_freeze_requests_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "v_coach_customer_membership_status"
      referencedColumns: ["membership_id"]
    },{
      foreignKeyName: "membership_freeze_requests_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_freeze_requests_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_freeze_requests_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"membership_plans": {
                  Row: {
                    "branch_id": string | null,"code": string,"created_at": string,"created_by": string,"currency": string,"description": string | null,"duration_days": number,"id": string,"is_active": boolean,"is_online_purchasable": boolean,"metadata_jsonb": NonNullable<Json>,"name": string,"organization_id": string,"price_minor": number,"tier_rank": number,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"code": string,"created_at"?: string,"created_by": string,"currency"?: string,"description"?: string | null,"duration_days": number,"id"?: string,"is_active"?: boolean,"is_online_purchasable"?: boolean,"metadata_jsonb"?: NonNullable<Json>,"name": string,"organization_id": string,"price_minor": number,"tier_rank"?: number,"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string | null,"code"?: string,"created_at"?: string,"created_by"?: string,"currency"?: string,"description"?: string | null,"duration_days"?: number,"id"?: string,"is_active"?: boolean,"is_online_purchasable"?: boolean,"metadata_jsonb"?: NonNullable<Json>,"name"?: string,"organization_id"?: string,"price_minor"?: number,"tier_rank"?: number,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_plans_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "membership_plans_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_plans_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "membership_plans_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"membership_status_history": {
                  Row: {
                    "branch_id": string,"change_source": string,"changed_by": string | null,"created_at": string,"from_status": Database["public"]['Enums']["membership_status"] | null,"id": string,"membership_id": string,"metadata_jsonb": NonNullable<Json>,"organization_id": string,"reason": string | null,"to_status": Database["public"]['Enums']["membership_status"]
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id": string,"change_source": string,"changed_by"?: string | null,"created_at"?: string,"from_status"?: Database["public"]['Enums']["membership_status"] | null,"id"?: string,"membership_id": string,"metadata_jsonb"?: NonNullable<Json>,"organization_id": string,"reason"?: string | null,"to_status": Database["public"]['Enums']["membership_status"]
                  }
                  Update: {
                    "branch_id"?: string,"change_source"?: string,"changed_by"?: string | null,"created_at"?: string,"from_status"?: Database["public"]['Enums']["membership_status"] | null,"id"?: string,"membership_id"?: string,"metadata_jsonb"?: NonNullable<Json>,"organization_id"?: string,"reason"?: string | null,"to_status"?: Database["public"]['Enums']["membership_status"]
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_msh_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "membership_status_history_changed_by_fkey"
      columns: ["changed_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_status_history_changed_by_fkey"
      columns: ["changed_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "membership_status_history_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "memberships"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "membership_status_history_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "v_coach_customer_membership_status"
      referencedColumns: ["membership_id"]
    },{
      foreignKeyName: "membership_status_history_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"memberships": {
                  Row: {
                    "auto_renew_authorized_at": string | null,"auto_renew_consent_ref": string | null,"auto_renew_enabled": boolean,"backdate_approved_by": string | null,"backdate_reason": string | null,"backdated_days": number,"branch_id": string,"created_at": string,"created_by": string,"currency_snapshot": string,"customer_id": string,"duration_days_snapshot": number,"ends_at": string,"frozen_days_used": number,"grace_ends_at": string | null,"id": string,"notes": string | null,"organization_id": string,"plan_id": string,"plan_name_snapshot": string,"price_minor_snapshot": number,"provider_subscription_id": string | null,"renewed_from_membership_id": string | null,"scheduled_change_at": string | null,"scheduled_plan_id": string | null,"source": Database["public"]['Enums']["membership_source"],"starts_at": string,"status": Database["public"]['Enums']["membership_status"],"updated_at": string,"upgraded_from_membership_id": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "auto_renew_authorized_at"?: string | null,"auto_renew_consent_ref"?: string | null,"auto_renew_enabled"?: boolean,"backdate_approved_by"?: string | null,"backdate_reason"?: string | null,"backdated_days"?: number,"branch_id": string,"created_at"?: string,"created_by": string,"currency_snapshot"?: string,"customer_id": string,"duration_days_snapshot": number,"ends_at": string,"frozen_days_used"?: number,"grace_ends_at"?: string | null,"id"?: string,"notes"?: string | null,"organization_id": string,"plan_id": string,"plan_name_snapshot": string,"price_minor_snapshot": number,"provider_subscription_id"?: string | null,"renewed_from_membership_id"?: string | null,"scheduled_change_at"?: string | null,"scheduled_plan_id"?: string | null,"source": Database["public"]['Enums']["membership_source"],"starts_at": string,"status": Database["public"]['Enums']["membership_status"],"updated_at"?: string,"upgraded_from_membership_id"?: string | null
                  }
                  Update: {
                    "auto_renew_authorized_at"?: string | null,"auto_renew_consent_ref"?: string | null,"auto_renew_enabled"?: boolean,"backdate_approved_by"?: string | null,"backdate_reason"?: string | null,"backdated_days"?: number,"branch_id"?: string,"created_at"?: string,"created_by"?: string,"currency_snapshot"?: string,"customer_id"?: string,"duration_days_snapshot"?: number,"ends_at"?: string,"frozen_days_used"?: number,"grace_ends_at"?: string | null,"id"?: string,"notes"?: string | null,"organization_id"?: string,"plan_id"?: string,"plan_name_snapshot"?: string,"price_minor_snapshot"?: number,"provider_subscription_id"?: string | null,"renewed_from_membership_id"?: string | null,"scheduled_change_at"?: string | null,"scheduled_plan_id"?: string | null,"source"?: Database["public"]['Enums']["membership_source"],"starts_at"?: string,"status"?: Database["public"]['Enums']["membership_status"],"updated_at"?: string,"upgraded_from_membership_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_memberships_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "memberships_backdate_approved_by_fkey"
      columns: ["backdate_approved_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_backdate_approved_by_fkey"
      columns: ["backdate_approved_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "memberships_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "memberships_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "memberships_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_plan_id_fkey"
      columns: ["plan_id"]
isOneToOne: false
      referencedRelation: "membership_plans"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_renewed_from_membership_id_fkey"
      columns: ["renewed_from_membership_id"]
isOneToOne: false
      referencedRelation: "memberships"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_renewed_from_membership_id_fkey"
      columns: ["renewed_from_membership_id"]
isOneToOne: false
      referencedRelation: "v_coach_customer_membership_status"
      referencedColumns: ["membership_id"]
    },{
      foreignKeyName: "memberships_scheduled_plan_id_fkey"
      columns: ["scheduled_plan_id"]
isOneToOne: false
      referencedRelation: "membership_plans"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_upgraded_from_membership_id_fkey"
      columns: ["upgraded_from_membership_id"]
isOneToOne: false
      referencedRelation: "memberships"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_upgraded_from_membership_id_fkey"
      columns: ["upgraded_from_membership_id"]
isOneToOne: false
      referencedRelation: "v_coach_customer_membership_status"
      referencedColumns: ["membership_id"]
    }
                  ]
                },"organization_tax_settings": {
                  Row: {
                    "ca_verified_at": string | null,"ca_verified_by": string | null,"created_at": string,"gst_enabled": boolean,"gst_rate_bps": number,"gstin": string | null,"invoice_prefix": string,"legal_name": string | null,"organization_id": string,"receipt_prefix": string,"registered_address": string | null,"sac_code": string | null,"state_code": string | null,"tax_inclusive": boolean,"updated_at": string,"updated_by": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "ca_verified_at"?: string | null,"ca_verified_by"?: string | null,"created_at"?: string,"gst_enabled"?: boolean,"gst_rate_bps"?: number,"gstin"?: string | null,"invoice_prefix"?: string,"legal_name"?: string | null,"organization_id": string,"receipt_prefix"?: string,"registered_address"?: string | null,"sac_code"?: string | null,"state_code"?: string | null,"tax_inclusive"?: boolean,"updated_at"?: string,"updated_by"?: string | null
                  }
                  Update: {
                    "ca_verified_at"?: string | null,"ca_verified_by"?: string | null,"created_at"?: string,"gst_enabled"?: boolean,"gst_rate_bps"?: number,"gstin"?: string | null,"invoice_prefix"?: string,"legal_name"?: string | null,"organization_id"?: string,"receipt_prefix"?: string,"registered_address"?: string | null,"sac_code"?: string | null,"state_code"?: string | null,"tax_inclusive"?: boolean,"updated_at"?: string,"updated_by"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "organization_tax_settings_ca_verified_by_fkey"
      columns: ["ca_verified_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "organization_tax_settings_ca_verified_by_fkey"
      columns: ["ca_verified_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "organization_tax_settings_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: true
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "organization_tax_settings_updated_by_fkey"
      columns: ["updated_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "organization_tax_settings_updated_by_fkey"
      columns: ["updated_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"organizations": {
                  Row: {
                    "created_at": string,"default_currency": string,"default_timezone": string,"id": string,"name": string,"settings_jsonb": NonNullable<Json>,"slug": string,"status": Database["public"]['Enums']["record_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"default_currency"?: string,"default_timezone"?: string,"id"?: string,"name": string,"settings_jsonb"?: NonNullable<Json>,"slug": string,"status"?: Database["public"]['Enums']["record_status"],"updated_at"?: string
                  }
                  Update: {
                    "created_at"?: string,"default_currency"?: string,"default_timezone"?: string,"id"?: string,"name"?: string,"settings_jsonb"?: NonNullable<Json>,"slug"?: string,"status"?: Database["public"]['Enums']["record_status"],"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"payment_orders": {
                  Row: {
                    "amount_minor": number,"branch_id": string,"created_at": string,"currency": string,"customer_id": string,"expires_at": string,"failure_reason": string | null,"id": string,"idempotency_key": string,"membership_id": string,"organization_id": string,"proration_credit_minor": number,"provider": string,"provider_order_id": string | null,"purpose": Database["public"]['Enums']["payment_order_purpose"],"status": Database["public"]['Enums']["payment_order_status"],"subtotal_minor": number,"target_plan_id": string | null,"tax_minor": number,"tax_rate_bps_snapshot": number,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_minor": number,"branch_id": string,"created_at"?: string,"currency"?: string,"customer_id": string,"expires_at": string,"failure_reason"?: string | null,"id"?: string,"idempotency_key": string,"membership_id": string,"organization_id": string,"proration_credit_minor"?: number,"provider"?: string,"provider_order_id"?: string | null,"purpose"?: Database["public"]['Enums']["payment_order_purpose"],"status"?: Database["public"]['Enums']["payment_order_status"],"subtotal_minor": number,"target_plan_id"?: string | null,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"updated_at"?: string
                  }
                  Update: {
                    "amount_minor"?: number,"branch_id"?: string,"created_at"?: string,"currency"?: string,"customer_id"?: string,"expires_at"?: string,"failure_reason"?: string | null,"id"?: string,"idempotency_key"?: string,"membership_id"?: string,"organization_id"?: string,"proration_credit_minor"?: number,"provider"?: string,"provider_order_id"?: string | null,"purpose"?: Database["public"]['Enums']["payment_order_purpose"],"status"?: Database["public"]['Enums']["payment_order_status"],"subtotal_minor"?: number,"target_plan_id"?: string | null,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_payment_orders_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "payment_orders_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payment_orders_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "payment_orders_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "memberships"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payment_orders_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "v_coach_customer_membership_status"
      referencedColumns: ["membership_id"]
    },{
      foreignKeyName: "payment_orders_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payment_orders_target_plan_id_fkey"
      columns: ["target_plan_id"]
isOneToOne: false
      referencedRelation: "membership_plans"
      referencedColumns: ["id"]
    }
                  ]
                },"payment_webhook_events": {
                  Row: {
                    "error_message": string | null,"event_type": string,"id": string,"payload_jsonb": NonNullable<Json>,"processed_at": string | null,"processing_status": Database["public"]['Enums']["webhook_processing_status"],"provider": string,"provider_event_id": string,"received_at": string,"signature_valid": boolean
                  }
                  ComputedFields: never
                  Insert: {
                    "error_message"?: string | null,"event_type": string,"id"?: string,"payload_jsonb": NonNullable<Json>,"processed_at"?: string | null,"processing_status": Database["public"]['Enums']["webhook_processing_status"],"provider": string,"provider_event_id": string,"received_at"?: string,"signature_valid": boolean
                  }
                  Update: {
                    "error_message"?: string | null,"event_type"?: string,"id"?: string,"payload_jsonb"?: NonNullable<Json>,"processed_at"?: string | null,"processing_status"?: Database["public"]['Enums']["webhook_processing_status"],"provider"?: string,"provider_event_id"?: string,"received_at"?: string,"signature_valid"?: boolean
                  }
                  Relationships: [
                    
                  ]
                },"payments": {
                  Row: {
                    "amount_minor": number,"branch_id": string,"created_at": string,"currency": string,"customer_id": string,"document_type": Database["public"]['Enums']["tax_document_type"],"external_reference": string | null,"id": string,"invoice_number": string | null,"membership_id": string,"method": Database["public"]['Enums']["payment_method"],"notes": string | null,"organization_id": string,"payment_order_id": string | null,"provider": string | null,"provider_payment_id": string | null,"provider_signature_verified": boolean,"receipt_number": string,"receipt_storage_path": string | null,"status": Database["public"]['Enums']["payment_status"],"subtotal_minor": number,"tax_breakdown_jsonb": NonNullable<Json>,"tax_minor": number,"tax_rate_bps_snapshot": number,"verified_at": string,"verified_by": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_minor": number,"branch_id": string,"created_at"?: string,"currency"?: string,"customer_id": string,"document_type"?: Database["public"]['Enums']["tax_document_type"],"external_reference"?: string | null,"id"?: string,"invoice_number"?: string | null,"membership_id": string,"method": Database["public"]['Enums']["payment_method"],"notes"?: string | null,"organization_id": string,"payment_order_id"?: string | null,"provider"?: string | null,"provider_payment_id"?: string | null,"provider_signature_verified"?: boolean,"receipt_number": string,"receipt_storage_path"?: string | null,"status"?: Database["public"]['Enums']["payment_status"],"subtotal_minor": number,"tax_breakdown_jsonb"?: NonNullable<Json>,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"verified_at": string,"verified_by"?: string | null
                  }
                  Update: {
                    "amount_minor"?: number,"branch_id"?: string,"created_at"?: string,"currency"?: string,"customer_id"?: string,"document_type"?: Database["public"]['Enums']["tax_document_type"],"external_reference"?: string | null,"id"?: string,"invoice_number"?: string | null,"membership_id"?: string,"method"?: Database["public"]['Enums']["payment_method"],"notes"?: string | null,"organization_id"?: string,"payment_order_id"?: string | null,"provider"?: string | null,"provider_payment_id"?: string | null,"provider_signature_verified"?: boolean,"receipt_number"?: string,"receipt_storage_path"?: string | null,"status"?: Database["public"]['Enums']["payment_status"],"subtotal_minor"?: number,"tax_breakdown_jsonb"?: NonNullable<Json>,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"verified_at"?: string,"verified_by"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_payments_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "payments_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payments_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "payments_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "memberships"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payments_membership_id_fkey"
      columns: ["membership_id"]
isOneToOne: false
      referencedRelation: "v_coach_customer_membership_status"
      referencedColumns: ["membership_id"]
    },{
      foreignKeyName: "payments_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payments_payment_order_id_fkey"
      columns: ["payment_order_id"]
isOneToOne: false
      referencedRelation: "payment_orders"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payments_verified_by_fkey"
      columns: ["verified_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payments_verified_by_fkey"
      columns: ["verified_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"profiles": {
                  Row: {
                    "avatar_storage_path": string | null,"created_at": string,"deleted_at": string | null,"deletion_requested_at": string | null,"email": string | null,"full_name": string,"home_branch_id": string | null,"id": string,"organization_id": string,"phone": string | null,"preferred_language": string,"status": Database["public"]['Enums']["profile_status"],"timezone": string | null,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "avatar_storage_path"?: string | null,"created_at"?: string,"deleted_at"?: string | null,"deletion_requested_at"?: string | null,"email"?: string | null,"full_name": string,"home_branch_id"?: string | null,"id": string,"organization_id": string,"phone"?: string | null,"preferred_language"?: string,"status"?: Database["public"]['Enums']["profile_status"],"timezone"?: string | null,"updated_at"?: string
                  }
                  Update: {
                    "avatar_storage_path"?: string | null,"created_at"?: string,"deleted_at"?: string | null,"deletion_requested_at"?: string | null,"email"?: string | null,"full_name"?: string,"home_branch_id"?: string | null,"id"?: string,"organization_id"?: string,"phone"?: string | null,"preferred_language"?: string,"status"?: Database["public"]['Enums']["profile_status"],"timezone"?: string | null,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_profiles_org_branch"
      columns: ["organization_id","home_branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "profiles_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"user_invitations": {
                  Row: {
                    "accepted_at": string | null,"auth_user_id": string | null,"branch_id": string | null,"created_at": string,"email": string,"expires_at": string,"full_name": string,"id": string,"intended_role": Database["public"]['Enums']["app_role"],"invited_by": string,"organization_id": string,"revoked_at": string | null,"revoked_by": string | null,"status": Database["public"]['Enums']["invitation_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "accepted_at"?: string | null,"auth_user_id"?: string | null,"branch_id"?: string | null,"created_at"?: string,"email": string,"expires_at"?: string,"full_name": string,"id"?: string,"intended_role": Database["public"]['Enums']["app_role"],"invited_by": string,"organization_id": string,"revoked_at"?: string | null,"revoked_by"?: string | null,"status"?: Database["public"]['Enums']["invitation_status"],"updated_at"?: string
                  }
                  Update: {
                    "accepted_at"?: string | null,"auth_user_id"?: string | null,"branch_id"?: string | null,"created_at"?: string,"email"?: string,"expires_at"?: string,"full_name"?: string,"id"?: string,"intended_role"?: Database["public"]['Enums']["app_role"],"invited_by"?: string,"organization_id"?: string,"revoked_at"?: string | null,"revoked_by"?: string | null,"status"?: Database["public"]['Enums']["invitation_status"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_invitations_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "user_invitations_invited_by_fkey"
      columns: ["invited_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_invitations_invited_by_fkey"
      columns: ["invited_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "user_invitations_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_invitations_revoked_by_fkey"
      columns: ["revoked_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_invitations_revoked_by_fkey"
      columns: ["revoked_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"user_role_assignments": {
                  Row: {
                    "branch_id": string | null,"granted_at": string,"granted_by": string | null,"id": string,"is_active": boolean,"organization_id": string,"reason": string | null,"revoked_at": string | null,"revoked_by": string | null,"role": Database["public"]['Enums']["app_role"],"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"granted_at"?: string,"granted_by"?: string | null,"id"?: string,"is_active"?: boolean,"organization_id": string,"reason"?: string | null,"revoked_at"?: string | null,"revoked_by"?: string | null,"role": Database["public"]['Enums']["app_role"],"user_id": string
                  }
                  Update: {
                    "branch_id"?: string | null,"granted_at"?: string,"granted_by"?: string | null,"id"?: string,"is_active"?: boolean,"organization_id"?: string,"reason"?: string | null,"revoked_at"?: string | null,"revoked_by"?: string | null,"role"?: Database["public"]['Enums']["app_role"],"user_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "fk_role_assignments_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "user_role_assignments_granted_by_fkey"
      columns: ["granted_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_role_assignments_granted_by_fkey"
      columns: ["granted_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "user_role_assignments_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_role_assignments_revoked_by_fkey"
      columns: ["revoked_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_role_assignments_revoked_by_fkey"
      columns: ["revoked_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "user_role_assignments_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_role_assignments_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"wellness_activity_entries": {
                  Row: {
                    "activity_type": string,"branch_id": string,"client_created_at": string,"client_updated_at": string,"created_at": string,"customer_id": string,"deleted_at": string | null,"duration_minutes": number,"id": string,"log_date": string,"logged_at": string,"organization_id": string,"step_count": number | null,"synced_at": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "activity_type": string,"branch_id": string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id": string,"deleted_at"?: string | null,"duration_minutes": number,"id"?: string,"log_date": string,"logged_at"?: string,"organization_id": string,"step_count"?: number | null,"synced_at"?: string,"updated_at"?: string
                  }
                  Update: {
                    "activity_type"?: string,"branch_id"?: string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id"?: string,"deleted_at"?: string | null,"duration_minutes"?: number,"id"?: string,"log_date"?: string,"logged_at"?: string,"organization_id"?: string,"step_count"?: number | null,"synced_at"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "wellness_activity_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "wellness_activity_entries_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "wellness_activity_entries_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"wellness_habit_completions": {
                  Row: {
                    "branch_id": string,"client_created_at": string,"client_updated_at": string,"created_at": string,"customer_id": string,"habit_id": string,"id": string,"is_completed": boolean,"log_date": string,"organization_id": string,"synced_at": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id": string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id": string,"habit_id": string,"id"?: string,"is_completed"?: boolean,"log_date": string,"organization_id": string,"synced_at"?: string,"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id"?: string,"habit_id"?: string,"id"?: string,"is_completed"?: boolean,"log_date"?: string,"organization_id"?: string,"synced_at"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "wellness_habit_completions_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "wellness_habit_completions_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "wellness_habit_completions_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "wellness_habit_completions_habit_id_fkey"
      columns: ["habit_id"]
isOneToOne: false
      referencedRelation: "wellness_habits"
      referencedColumns: ["id"]
    }
                  ]
                },"wellness_habits": {
                  Row: {
                    "branch_id": string,"client_created_at": string,"client_updated_at": string,"created_at": string,"customer_id": string,"id": string,"is_archived": boolean,"organization_id": string,"sort_order": number,"synced_at": string,"title": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id": string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id": string,"id"?: string,"is_archived"?: boolean,"organization_id": string,"sort_order"?: number,"synced_at"?: string,"title": string,"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id"?: string,"id"?: string,"is_archived"?: boolean,"organization_id"?: string,"sort_order"?: number,"synced_at"?: string,"title"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "wellness_habits_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "wellness_habits_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "wellness_habits_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"wellness_hydration_entries": {
                  Row: {
                    "amount_ml": number,"branch_id": string,"client_created_at": string,"client_updated_at": string,"created_at": string,"customer_id": string,"deleted_at": string | null,"id": string,"log_date": string,"logged_at": string,"organization_id": string,"synced_at": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_ml": number,"branch_id": string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id": string,"deleted_at"?: string | null,"id"?: string,"log_date": string,"logged_at"?: string,"organization_id": string,"synced_at"?: string,"updated_at"?: string
                  }
                  Update: {
                    "amount_ml"?: number,"branch_id"?: string,"client_created_at"?: string,"client_updated_at"?: string,"created_at"?: string,"customer_id"?: string,"deleted_at"?: string | null,"id"?: string,"log_date"?: string,"logged_at"?: string,"organization_id"?: string,"synced_at"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "wellness_hydration_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "wellness_hydration_entries_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "wellness_hydration_entries_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                }
          }
          Views: {
            "v_coach_assigned_customers": {
                  Row: {
                    "assigned_at": string,"assignment_id": string,"avatar_storage_path": string | null,"branch_id": string | null,"customer_id": string,"full_name": string,"organization_id": string,"preferred_language": string,"status": Database["public"]['Enums']["profile_status"]
                  }
                  ComputedFields: never
                  Relationships: [
                    {
      foreignKeyName: "fk_profiles_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "profiles_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"v_coach_customer_membership_status": {
                  Row: {
                    "branch_id": string,"customer_id": string,"ends_at": string,"frozen_days_used": number,"grace_ends_at": string | null,"membership_id": string,"plan_name_snapshot": string,"starts_at": string,"status": Database["public"]['Enums']["membership_status"]
                  }
                  ComputedFields: never
                  Insert: {
                           "branch_id"?: string | null,"customer_id"?: string | null,"ends_at"?: string | null,"frozen_days_used"?: number | null,"grace_ends_at"?: string | null,"membership_id"?: string | null,"plan_name_snapshot"?: string | null,"starts_at"?: string | null,"status"?: Database["public"]['Enums']["membership_status"] | null
                         }
                        Update: {
                           "branch_id"?: string | null,"customer_id"?: string | null,"ends_at"?: string | null,"frozen_days_used"?: number | null,"grace_ends_at"?: string | null,"membership_id"?: string | null,"plan_name_snapshot"?: string | null,"starts_at"?: string | null,"status"?: Database["public"]['Enums']["membership_status"] | null
                         }
                        Relationships: [
                    {
      foreignKeyName: "memberships_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "memberships_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"v_daily_wellness_summary": {
                  Row: {
                    "activity_entry_count": number,"activity_minutes": number,"checkin_status": Database["public"]['Enums']["wellness_checkin_status"] | null,"customer_id": string | null,"habits_completed_count": number,"habits_total_count": number,"hydration_entry_count": number,"hydration_ml": number,"log_date": string | null,"personal_reflection": string | null,"sleep_minutes": number | null,"total_steps": number | null,"updated_at": string | null,"wellness_log_id": string | null
                  }
                  ComputedFields: never
                  Relationships: [
                    
                  ]
                }
          }
          Functions: {
            "fn_approve_membership_freeze":
{ Args: { "p_actor_id": string,"p_actor_role": Database["public"]['Enums']["app_role"],"p_branch_id": string,"p_days": number,"p_membership_id": string,"p_organization_id": string,"p_reason": string,"p_request_id"?: string }; Returns: Json
                           },
"fn_assign_or_reassign_coach":
{ Args: { "p_actor_id": string,"p_actor_role": Database["public"]['Enums']["app_role"],"p_branch_id": string,"p_coach_id": string,"p_customer_id": string,"p_organization_id": string,"p_reason"?: string,"p_request_id"?: string }; Returns: Json
                           },
"fn_create_manual_membership":
{ Args: { "p_actor_id": string,"p_actor_role": Database["public"]['Enums']["app_role"],"p_backdate_reason"?: string,"p_branch_id": string,"p_customer_id": string,"p_external_reference": string,"p_notes"?: string,"p_organization_id": string,"p_payment_method": Database["public"]['Enums']["payment_method"],"p_plan_id": string,"p_request_id"?: string,"p_starts_at": string }; Returns: Json
                           },
"fn_next_document_number":
{ Args: { "p_document_type": Database["public"]['Enums']["tax_document_type"],"p_organization_id": string,"p_prefix"?: string }; Returns: string
                           },
"fn_reserve_food_gallery_slot":
{ Args: { "p_caption": string,"p_customer_id": string,"p_declared_mime_type": string,"p_declared_size_bytes": number,"p_meal_type": Database["public"]['Enums']["meal_type"] }; Returns: Json
                           },
"fn_run_membership_expiry_sweep":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"fn_settle_verified_payment":
{ Args: { "p_paid_amount_minor": number,"p_paid_currency": string,"p_provider": string,"p_provider_order_id": string,"p_provider_payment_id": string,"p_request_id"?: string,"p_tax_breakdown"?: Json }; Returns: Json
                           },
"fn_sync_wellness_batch":
{ Args: { "p_customer_id": string,"p_items": Json }; Returns: Json
                           }
          }
          Enums: {
            "app_role": "customer"|"coach"|"branch_admin"|"org_admin"|"org_owner","audit_log_category": "operational"|"security"|"auth"|"ownership"|"system","feedback_type": "food_entry"|"wellness_log"|"general","invitation_status": "pending"|"accepted"|"revoked"|"expired","meal_type": "breakfast"|"lunch"|"dinner"|"snack"|"beverage"|"other","membership_freeze_status": "requested"|"approved"|"active"|"ended"|"rejected"|"cancelled","membership_source": "manual_admin"|"online_purchase"|"renewal"|"upgrade","membership_status": "pending_payment"|"active"|"grace"|"frozen"|"expired"|"cancelled","payment_method": "online_gateway"|"cash"|"bank_transfer"|"upi_manual"|"card_pos"|"other_manual","payment_order_purpose": "new_membership"|"renewal"|"upgrade_proration"|"auto_renewal","payment_order_status": "created"|"pending"|"paid"|"failed"|"expired"|"cancelled","payment_status": "captured"|"failed","profile_status": "invited"|"active"|"suspended"|"pending_deletion"|"deleted","record_status": "active"|"inactive"|"archived","tax_document_type": "payment_receipt"|"tax_invoice","upload_status": "pending_upload"|"uploaded"|"validated"|"rejected"|"deleted","webhook_processing_status": "received"|"processed"|"ignored_duplicate"|"failed"|"invalid_signature","wellness_checkin_status": "thriving"|"steady"|"tired"|"stressed"|"low_energy"|"unwell"
          }
          CompositeTypes: {
            [_ in never]: never
          }
        }
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
  ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
      Row: infer R
    }
    ? R
    : never
  : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Insert: infer I
    }
    ? I
    : never
  : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Update: infer U
    }
    ? U
    : never
  : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
  ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
  : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
  ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
  : never

export const Constants = {
  "public": {
          Enums: {
            "app_role": ["customer", "coach", "branch_admin", "org_admin", "org_owner"],"audit_log_category": ["operational", "security", "auth", "ownership", "system"],"feedback_type": ["food_entry", "wellness_log", "general"],"invitation_status": ["pending", "accepted", "revoked", "expired"],"meal_type": ["breakfast", "lunch", "dinner", "snack", "beverage", "other"],"membership_freeze_status": ["requested", "approved", "active", "ended", "rejected", "cancelled"],"membership_source": ["manual_admin", "online_purchase", "renewal", "upgrade"],"membership_status": ["pending_payment", "active", "grace", "frozen", "expired", "cancelled"],"payment_method": ["online_gateway", "cash", "bank_transfer", "upi_manual", "card_pos", "other_manual"],"payment_order_purpose": ["new_membership", "renewal", "upgrade_proration", "auto_renewal"],"payment_order_status": ["created", "pending", "paid", "failed", "expired", "cancelled"],"payment_status": ["captured", "failed"],"profile_status": ["invited", "active", "suspended", "pending_deletion", "deleted"],"record_status": ["active", "inactive", "archived"],"tax_document_type": ["payment_receipt", "tax_invoice"],"upload_status": ["pending_upload", "uploaded", "validated", "rejected", "deleted"],"webhook_processing_status": ["received", "processed", "ignored_duplicate", "failed", "invalid_signature"],"wellness_checkin_status": ["thriving", "steady", "tired", "stressed", "low_energy", "unwell"]
          }
        }
} as const
