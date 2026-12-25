
export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "public": {
          Tables: {
            "account_deletion_requests": {
                  Row: {
                    "completed_at": string | null,"fulfillment_due_at": string,"id": string,"organization_id": string,"reason_category": string | null,"requested_at": string,"retained_categories_jsonb": NonNullable<Json>,"review_due_at": string,"review_notes": string | null,"reviewed_at": string | null,"reviewed_by": string | null,"status": Database["public"]['Enums']["deletion_request_status"],"updated_at": string,"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "completed_at"?: string | null,"fulfillment_due_at"?: string,"id"?: string,"organization_id": string,"reason_category"?: string | null,"requested_at"?: string,"retained_categories_jsonb"?: NonNullable<Json>,"review_due_at"?: string,"review_notes"?: string | null,"reviewed_at"?: string | null,"reviewed_by"?: string | null,"status"?: Database["public"]['Enums']["deletion_request_status"],"updated_at"?: string,"user_id": string
                  }
                  Update: {
                    "completed_at"?: string | null,"fulfillment_due_at"?: string,"id"?: string,"organization_id"?: string,"reason_category"?: string | null,"requested_at"?: string,"retained_categories_jsonb"?: NonNullable<Json>,"review_due_at"?: string,"review_notes"?: string | null,"reviewed_at"?: string | null,"reviewed_by"?: string | null,"status"?: Database["public"]['Enums']["deletion_request_status"],"updated_at"?: string,"user_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "account_deletion_requests_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "account_deletion_requests_reviewed_by_fkey"
      columns: ["reviewed_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "account_deletion_requests_reviewed_by_fkey"
      columns: ["reviewed_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "account_deletion_requests_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "account_deletion_requests_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"age_eligibility_attestations": {
                  Row: {
                    "attested_at": string,"id": string,"is_18_plus_confirmed": boolean,"notice_version_id": string | null,"organization_id": string,"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "attested_at"?: string,"id"?: string,"is_18_plus_confirmed": boolean,"notice_version_id"?: string | null,"organization_id": string,"user_id": string
                  }
                  Update: {
                    "attested_at"?: string,"id"?: string,"is_18_plus_confirmed"?: boolean,"notice_version_id"?: string | null,"organization_id"?: string,"user_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "age_eligibility_attestations_notice_version_id_fkey"
      columns: ["notice_version_id"]
isOneToOne: false
      referencedRelation: "privacy_notice_versions"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "age_eligibility_attestations_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "age_eligibility_attestations_user_id_fkey"
      columns: ["user_id"]
isOneToOne: true
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "age_eligibility_attestations_user_id_fkey"
      columns: ["user_id"]
isOneToOne: true
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"audit_logs": {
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
                },"branch_transfers": {
                  Row: {
                    "approved_by": string | null,"completed_at": string | null,"created_at": string,"customer_id": string,"decided_at": string | null,"decision_notes": string | null,"dest_accepted_at": string | null,"dest_accepted_by": string | null,"effective_at": string | null,"from_branch_id": string,"id": string,"is_owner_override": boolean,"organization_id": string,"override_reason": string | null,"reason": string,"requested_by": string,"source_reviewed_at": string | null,"source_reviewed_by": string | null,"status": Database["public"]['Enums']["transfer_status"],"to_branch_id": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "approved_by"?: string | null,"completed_at"?: string | null,"created_at"?: string,"customer_id": string,"decided_at"?: string | null,"decision_notes"?: string | null,"dest_accepted_at"?: string | null,"dest_accepted_by"?: string | null,"effective_at"?: string | null,"from_branch_id": string,"id"?: string,"is_owner_override"?: boolean,"organization_id": string,"override_reason"?: string | null,"reason": string,"requested_by": string,"source_reviewed_at"?: string | null,"source_reviewed_by"?: string | null,"status"?: Database["public"]['Enums']["transfer_status"],"to_branch_id": string,"updated_at"?: string
                  }
                  Update: {
                    "approved_by"?: string | null,"completed_at"?: string | null,"created_at"?: string,"customer_id"?: string,"decided_at"?: string | null,"decision_notes"?: string | null,"dest_accepted_at"?: string | null,"dest_accepted_by"?: string | null,"effective_at"?: string | null,"from_branch_id"?: string,"id"?: string,"is_owner_override"?: boolean,"organization_id"?: string,"override_reason"?: string | null,"reason"?: string,"requested_by"?: string,"source_reviewed_at"?: string | null,"source_reviewed_by"?: string | null,"status"?: Database["public"]['Enums']["transfer_status"],"to_branch_id"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "branch_transfers_approved_by_fkey"
      columns: ["approved_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "branch_transfers_approved_by_fkey"
      columns: ["approved_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "branch_transfers_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "branch_transfers_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "branch_transfers_dest_accepted_by_fkey"
      columns: ["dest_accepted_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "branch_transfers_dest_accepted_by_fkey"
      columns: ["dest_accepted_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "branch_transfers_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "branch_transfers_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "branch_transfers_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "branch_transfers_source_reviewed_by_fkey"
      columns: ["source_reviewed_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "branch_transfers_source_reviewed_by_fkey"
      columns: ["source_reviewed_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "bt_from_branch_fk"
      columns: ["organization_id","from_branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "bt_to_branch_fk"
      columns: ["organization_id","to_branch_id"]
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
                },"club_sessions": {
                  Row: {
                    "booking_closes_at": string | null,"booking_opens_at": string | null,"branch_id": string,"cancellation_cutoff_hours": number,"capacity": number,"coach_id": string | null,"created_at": string,"created_by": string,"description": string | null,"ends_at": string,"id": string,"location_room": string | null,"organization_id": string,"starts_at": string,"status": Database["public"]['Enums']["session_status"],"title": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "booking_closes_at"?: string | null,"booking_opens_at"?: string | null,"branch_id": string,"cancellation_cutoff_hours"?: number,"capacity": number,"coach_id"?: string | null,"created_at"?: string,"created_by": string,"description"?: string | null,"ends_at": string,"id"?: string,"location_room"?: string | null,"organization_id": string,"starts_at": string,"status"?: Database["public"]['Enums']["session_status"],"title": string,"updated_at"?: string
                  }
                  Update: {
                    "booking_closes_at"?: string | null,"booking_opens_at"?: string | null,"branch_id"?: string,"cancellation_cutoff_hours"?: number,"capacity"?: number,"coach_id"?: string | null,"created_at"?: string,"created_by"?: string,"description"?: string | null,"ends_at"?: string,"id"?: string,"location_room"?: string | null,"organization_id"?: string,"starts_at"?: string,"status"?: Database["public"]['Enums']["session_status"],"title"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "club_sessions_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "club_sessions_coach_id_fkey"
      columns: ["coach_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "club_sessions_coach_id_fkey"
      columns: ["coach_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "club_sessions_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "club_sessions_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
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
                },"data_export_jobs": {
                  Row: {
                    "branch_id": string | null,"completed_at": string | null,"created_at": string,"error_message": string | null,"expires_at": string,"filters_jsonb": NonNullable<Json>,"format": Database["public"]['Enums']["export_format"],"id": string,"organization_id": string,"report_type": string,"requested_by": string,"requested_role": Database["public"]['Enums']["app_role"],"row_count": number | null,"status": Database["public"]['Enums']["export_status"],"storage_path": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"completed_at"?: string | null,"created_at"?: string,"error_message"?: string | null,"expires_at"?: string,"filters_jsonb"?: NonNullable<Json>,"format": Database["public"]['Enums']["export_format"],"id"?: string,"organization_id": string,"report_type": string,"requested_by": string,"requested_role": Database["public"]['Enums']["app_role"],"row_count"?: number | null,"status"?: Database["public"]['Enums']["export_status"],"storage_path"?: string | null
                  }
                  Update: {
                    "branch_id"?: string | null,"completed_at"?: string | null,"created_at"?: string,"error_message"?: string | null,"expires_at"?: string,"filters_jsonb"?: NonNullable<Json>,"format"?: Database["public"]['Enums']["export_format"],"id"?: string,"organization_id"?: string,"report_type"?: string,"requested_by"?: string,"requested_role"?: Database["public"]['Enums']["app_role"],"row_count"?: number | null,"status"?: Database["public"]['Enums']["export_status"],"storage_path"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "data_export_jobs_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "data_export_jobs_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "data_export_jobs_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "dej_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    }
                  ]
                },"data_retention_policies": {
                  Row: {
                    "data_category": Database["public"]['Enums']["retention_data_category"],"description": string,"id": string,"organization_id": string,"requires_legal_ca_review": boolean,"retention_days": number | null,"updated_at": string,"updated_by": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "data_category": Database["public"]['Enums']["retention_data_category"],"description": string,"id"?: string,"organization_id": string,"requires_legal_ca_review"?: boolean,"retention_days"?: number | null,"updated_at"?: string,"updated_by"?: string | null
                  }
                  Update: {
                    "data_category"?: Database["public"]['Enums']["retention_data_category"],"description"?: string,"id"?: string,"organization_id"?: string,"requires_legal_ca_review"?: boolean,"retention_days"?: number | null,"updated_at"?: string,"updated_by"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "data_retention_policies_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "data_retention_policies_updated_by_fkey"
      columns: ["updated_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "data_retention_policies_updated_by_fkey"
      columns: ["updated_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"deletion_tombstone_registry": {
                  Row: {
                    "completed_at": string,"deleted_user_id": string,"deletion_request_id": string,"organization_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "completed_at"?: string,"deleted_user_id": string,"deletion_request_id": string,"organization_id": string
                  }
                  Update: {
                    "completed_at"?: string,"deleted_user_id"?: string,"deletion_request_id"?: string,"organization_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "deletion_tombstone_registry_deletion_request_id_fkey"
      columns: ["deletion_request_id"]
isOneToOne: false
      referencedRelation: "account_deletion_requests"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "deletion_tombstone_registry_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"device_tokens": {
                  Row: {
                    "created_at": string,"device_label": string | null,"fcm_token": string,"id": string,"is_active": boolean,"last_seen_at": string,"organization_id": string,"platform": string,"updated_at": string,"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"device_label"?: string | null,"fcm_token": string,"id"?: string,"is_active"?: boolean,"last_seen_at"?: string,"organization_id": string,"platform": string,"updated_at"?: string,"user_id": string
                  }
                  Update: {
                    "created_at"?: string,"device_label"?: string | null,"fcm_token"?: string,"id"?: string,"is_active"?: boolean,"last_seen_at"?: string,"organization_id"?: string,"platform"?: string,"updated_at"?: string,"user_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "device_tokens_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "device_tokens_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "device_tokens_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"event_cancellation_requests": {
                  Row: {
                    "branch_id": string | null,"created_at": string,"customer_id": string,"decided_at": string | null,"decided_by": string | null,"decision_notes": string | null,"event_id": string,"id": string,"organization_id": string,"reason": string,"registration_id": string,"status": Database["public"]['Enums']["cancellation_request_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"created_at"?: string,"customer_id": string,"decided_at"?: string | null,"decided_by"?: string | null,"decision_notes"?: string | null,"event_id": string,"id"?: string,"organization_id": string,"reason": string,"registration_id": string,"status"?: Database["public"]['Enums']["cancellation_request_status"],"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string | null,"created_at"?: string,"customer_id"?: string,"decided_at"?: string | null,"decided_by"?: string | null,"decision_notes"?: string | null,"event_id"?: string,"id"?: string,"organization_id"?: string,"reason"?: string,"registration_id"?: string,"status"?: Database["public"]['Enums']["cancellation_request_status"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "ecr_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "event_cancellation_requests_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_cancellation_requests_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "event_cancellation_requests_decided_by_fkey"
      columns: ["decided_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_cancellation_requests_decided_by_fkey"
      columns: ["decided_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "event_cancellation_requests_event_id_fkey"
      columns: ["event_id"]
isOneToOne: false
      referencedRelation: "events"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_cancellation_requests_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_cancellation_requests_registration_id_fkey"
      columns: ["registration_id"]
isOneToOne: false
      referencedRelation: "event_registrations"
      referencedColumns: ["id"]
    }
                  ]
                },"event_categories": {
                  Row: {
                    "bib_prefix": string | null,"capacity": number | null,"created_at": string,"description": string | null,"event_id": string,"fee_minor": number,"id": string,"is_active": boolean,"name": string,"organization_id": string,"sort_order": number,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "bib_prefix"?: string | null,"capacity"?: number | null,"created_at"?: string,"description"?: string | null,"event_id": string,"fee_minor"?: number,"id"?: string,"is_active"?: boolean,"name": string,"organization_id": string,"sort_order"?: number,"updated_at"?: string
                  }
                  Update: {
                    "bib_prefix"?: string | null,"capacity"?: number | null,"created_at"?: string,"description"?: string | null,"event_id"?: string,"fee_minor"?: number,"id"?: string,"is_active"?: boolean,"name"?: string,"organization_id"?: string,"sort_order"?: number,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "event_categories_event_id_fkey"
      columns: ["event_id"]
isOneToOne: false
      referencedRelation: "events"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_categories_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"event_registrations": {
                  Row: {
                    "bib_number": string | null,"branch_id": string,"cancelled_at": string | null,"category_id": string | null,"checked_in_at": string | null,"checked_in_by": string | null,"created_at": string,"currency_snapshot": string,"customer_id": string,"event_id": string,"fee_minor_snapshot": number,"id": string,"organization_id": string,"registered_at": string,"result_notes": string | null,"status": Database["public"]['Enums']["event_registration_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "bib_number"?: string | null,"branch_id": string,"cancelled_at"?: string | null,"category_id"?: string | null,"checked_in_at"?: string | null,"checked_in_by"?: string | null,"created_at"?: string,"currency_snapshot"?: string,"customer_id": string,"event_id": string,"fee_minor_snapshot"?: number,"id"?: string,"organization_id": string,"registered_at"?: string,"result_notes"?: string | null,"status": Database["public"]['Enums']["event_registration_status"],"updated_at"?: string
                  }
                  Update: {
                    "bib_number"?: string | null,"branch_id"?: string,"cancelled_at"?: string | null,"category_id"?: string | null,"checked_in_at"?: string | null,"checked_in_by"?: string | null,"created_at"?: string,"currency_snapshot"?: string,"customer_id"?: string,"event_id"?: string,"fee_minor_snapshot"?: number,"id"?: string,"organization_id"?: string,"registered_at"?: string,"result_notes"?: string | null,"status"?: Database["public"]['Enums']["event_registration_status"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "event_registrations_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "event_registrations_category_id_fkey"
      columns: ["category_id"]
isOneToOne: false
      referencedRelation: "event_categories"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_registrations_checked_in_by_fkey"
      columns: ["checked_in_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_registrations_checked_in_by_fkey"
      columns: ["checked_in_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "event_registrations_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "event_registrations_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "event_registrations_event_id_fkey"
      columns: ["event_id"]
isOneToOne: false
      referencedRelation: "events"
      referencedColumns: ["id"]
    }
                  ]
                },"events": {
                  Row: {
                    "bib_numbers_enabled": boolean,"bib_prefix": string | null,"branch_id": string | null,"cancellation_cutoff_hours": number,"cancellation_terms_text": string,"cancelled_reason": string | null,"capacity": number | null,"cover_storage_path": string | null,"created_at": string,"created_by": string,"currency": string,"description": string | null,"ends_at": string,"event_type": Database["public"]['Enums']["event_type"],"id": string,"is_paid": boolean,"location_text": string | null,"next_bib_number": number,"organization_id": string,"registration_closes_at": string | null,"registration_opens_at": string | null,"starts_at": string,"status": Database["public"]['Enums']["event_status"],"title": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "bib_numbers_enabled"?: boolean,"bib_prefix"?: string | null,"branch_id"?: string | null,"cancellation_cutoff_hours"?: number,"cancellation_terms_text"?: string,"cancelled_reason"?: string | null,"capacity"?: number | null,"cover_storage_path"?: string | null,"created_at"?: string,"created_by": string,"currency"?: string,"description"?: string | null,"ends_at": string,"event_type"?: Database["public"]['Enums']["event_type"],"id"?: string,"is_paid"?: boolean,"location_text"?: string | null,"next_bib_number"?: number,"organization_id": string,"registration_closes_at"?: string | null,"registration_opens_at"?: string | null,"starts_at": string,"status"?: Database["public"]['Enums']["event_status"],"title": string,"updated_at"?: string
                  }
                  Update: {
                    "bib_numbers_enabled"?: boolean,"bib_prefix"?: string | null,"branch_id"?: string | null,"cancellation_cutoff_hours"?: number,"cancellation_terms_text"?: string,"cancelled_reason"?: string | null,"capacity"?: number | null,"cover_storage_path"?: string | null,"created_at"?: string,"created_by"?: string,"currency"?: string,"description"?: string | null,"ends_at"?: string,"event_type"?: Database["public"]['Enums']["event_type"],"id"?: string,"is_paid"?: boolean,"location_text"?: string | null,"next_bib_number"?: number,"organization_id"?: string,"registration_closes_at"?: string | null,"registration_opens_at"?: string | null,"starts_at"?: string,"status"?: Database["public"]['Enums']["event_status"],"title"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "events_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "events_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "events_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "events_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"exercise_library_items": {
                  Row: {
                    "branch_id": string | null,"category": Database["public"]['Enums']["exercise_category"],"created_at": string,"created_by": string,"difficulty": Database["public"]['Enums']["difficulty_level"] | null,"duration_seconds": number | null,"id": string,"instructions": string,"media_storage_path": string | null,"organization_id": string,"published_at": string | null,"slug": string,"status": Database["public"]['Enums']["content_status"],"summary": string | null,"thumbnail_storage_path": string | null,"title": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"category": Database["public"]['Enums']["exercise_category"],"created_at"?: string,"created_by": string,"difficulty"?: Database["public"]['Enums']["difficulty_level"] | null,"duration_seconds"?: number | null,"id"?: string,"instructions": string,"media_storage_path"?: string | null,"organization_id": string,"published_at"?: string | null,"slug": string,"status"?: Database["public"]['Enums']["content_status"],"summary"?: string | null,"thumbnail_storage_path"?: string | null,"title": string,"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string | null,"category"?: Database["public"]['Enums']["exercise_category"],"created_at"?: string,"created_by"?: string,"difficulty"?: Database["public"]['Enums']["difficulty_level"] | null,"duration_seconds"?: number | null,"id"?: string,"instructions"?: string,"media_storage_path"?: string | null,"organization_id"?: string,"published_at"?: string | null,"slug"?: string,"status"?: Database["public"]['Enums']["content_status"],"summary"?: string | null,"thumbnail_storage_path"?: string | null,"title"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "exercise_items_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "exercise_library_items_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "exercise_library_items_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "exercise_library_items_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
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
                },"healthy_recipes": {
                  Row: {
                    "branch_id": string | null,"cook_time_minutes": number | null,"created_at": string,"created_by": string,"dietary_tags": (string)[],"id": string,"image_storage_path": string | null,"ingredients_jsonb": NonNullable<Json>,"instructions_jsonb": NonNullable<Json>,"organization_id": string,"prep_time_minutes": number | null,"published_at": string | null,"servings": number | null,"slug": string,"status": Database["public"]['Enums']["content_status"],"summary": string | null,"title": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"cook_time_minutes"?: number | null,"created_at"?: string,"created_by": string,"dietary_tags"?: (string)[],"id"?: string,"image_storage_path"?: string | null,"ingredients_jsonb"?: NonNullable<Json>,"instructions_jsonb"?: NonNullable<Json>,"organization_id": string,"prep_time_minutes"?: number | null,"published_at"?: string | null,"servings"?: number | null,"slug": string,"status"?: Database["public"]['Enums']["content_status"],"summary"?: string | null,"title": string,"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string | null,"cook_time_minutes"?: number | null,"created_at"?: string,"created_by"?: string,"dietary_tags"?: (string)[],"id"?: string,"image_storage_path"?: string | null,"ingredients_jsonb"?: NonNullable<Json>,"instructions_jsonb"?: NonNullable<Json>,"organization_id"?: string,"prep_time_minutes"?: number | null,"published_at"?: string | null,"servings"?: number | null,"slug"?: string,"status"?: Database["public"]['Enums']["content_status"],"summary"?: string | null,"title"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "healthy_recipes_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "healthy_recipes_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "healthy_recipes_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "healthy_recipes_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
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
                },"legal_holds": {
                  Row: {
                    "counsel_reference": string | null,"customer_id": string,"expires_at": string | null,"hold_scope": string,"id": string,"is_active": boolean,"lifted_at": string | null,"lifted_by": string | null,"organization_id": string,"placed_at": string,"placed_by": string,"reason": string
                  }
                  ComputedFields: never
                  Insert: {
                    "counsel_reference"?: string | null,"customer_id": string,"expires_at"?: string | null,"hold_scope": string,"id"?: string,"is_active"?: boolean,"lifted_at"?: string | null,"lifted_by"?: string | null,"organization_id": string,"placed_at"?: string,"placed_by": string,"reason": string
                  }
                  Update: {
                    "counsel_reference"?: string | null,"customer_id"?: string,"expires_at"?: string | null,"hold_scope"?: string,"id"?: string,"is_active"?: boolean,"lifted_at"?: string | null,"lifted_by"?: string | null,"organization_id"?: string,"placed_at"?: string,"placed_by"?: string,"reason"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "legal_holds_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "legal_holds_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "legal_holds_lifted_by_fkey"
      columns: ["lifted_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "legal_holds_lifted_by_fkey"
      columns: ["lifted_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "legal_holds_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "legal_holds_placed_by_fkey"
      columns: ["placed_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "legal_holds_placed_by_fkey"
      columns: ["placed_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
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
                    "allows_cross_branch_booking": boolean,"branch_id": string | null,"code": string,"created_at": string,"created_by": string,"currency": string,"description": string | null,"duration_days": number,"id": string,"is_active": boolean,"is_online_purchasable": boolean,"metadata_jsonb": NonNullable<Json>,"name": string,"organization_id": string,"price_minor": number,"tier_rank": number,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "allows_cross_branch_booking"?: boolean,"branch_id"?: string | null,"code": string,"created_at"?: string,"created_by": string,"currency"?: string,"description"?: string | null,"duration_days": number,"id"?: string,"is_active"?: boolean,"is_online_purchasable"?: boolean,"metadata_jsonb"?: NonNullable<Json>,"name": string,"organization_id": string,"price_minor": number,"tier_rank"?: number,"updated_at"?: string
                  }
                  Update: {
                    "allows_cross_branch_booking"?: boolean,"branch_id"?: string | null,"code"?: string,"created_at"?: string,"created_by"?: string,"currency"?: string,"description"?: string | null,"duration_days"?: number,"id"?: string,"is_active"?: boolean,"is_online_purchasable"?: boolean,"metadata_jsonb"?: NonNullable<Json>,"name"?: string,"organization_id"?: string,"price_minor"?: number,"tier_rank"?: number,"updated_at"?: string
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
                },"notification_deliveries": {
                  Row: {
                    "attempt_count": number,"attempted_at": string,"device_token_id": string,"error_code": string | null,"id": string,"next_retry_at": string | null,"notification_id": string,"provider": string,"provider_message_id": string | null,"status": string
                  }
                  ComputedFields: never
                  Insert: {
                    "attempt_count"?: number,"attempted_at"?: string,"device_token_id": string,"error_code"?: string | null,"id"?: string,"next_retry_at"?: string | null,"notification_id": string,"provider"?: string,"provider_message_id"?: string | null,"status": string
                  }
                  Update: {
                    "attempt_count"?: number,"attempted_at"?: string,"device_token_id"?: string,"error_code"?: string | null,"id"?: string,"next_retry_at"?: string | null,"notification_id"?: string,"provider"?: string,"provider_message_id"?: string | null,"status"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "notification_deliveries_device_token_id_fkey"
      columns: ["device_token_id"]
isOneToOne: false
      referencedRelation: "device_tokens"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "notification_deliveries_notification_id_fkey"
      columns: ["notification_id"]
isOneToOne: false
      referencedRelation: "notifications"
      referencedColumns: ["id"]
    }
                  ]
                },"notification_preferences": {
                  Row: {
                    "challenge_reward_enabled": boolean,"promotional_enabled": boolean,"quiet_hours_enabled": boolean,"quiet_hours_end": string,"quiet_hours_start": string,"session_event_reminders_enabled": boolean,"updated_at": string,"user_id": string,"wellness_reminders_enabled": boolean
                  }
                  ComputedFields: never
                  Insert: {
                    "challenge_reward_enabled"?: boolean,"promotional_enabled"?: boolean,"quiet_hours_enabled"?: boolean,"quiet_hours_end"?: string,"quiet_hours_start"?: string,"session_event_reminders_enabled"?: boolean,"updated_at"?: string,"user_id": string,"wellness_reminders_enabled"?: boolean
                  }
                  Update: {
                    "challenge_reward_enabled"?: boolean,"promotional_enabled"?: boolean,"quiet_hours_enabled"?: boolean,"quiet_hours_end"?: string,"quiet_hours_start"?: string,"session_event_reminders_enabled"?: boolean,"updated_at"?: string,"user_id"?: string,"wellness_reminders_enabled"?: boolean
                  }
                  Relationships: [
                    {
      foreignKeyName: "notification_preferences_user_id_fkey"
      columns: ["user_id"]
isOneToOne: true
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "notification_preferences_user_id_fkey"
      columns: ["user_id"]
isOneToOne: true
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"notifications": {
                  Row: {
                    "body": string,"branch_id": string | null,"channel": Database["public"]['Enums']["notification_channel"],"created_at": string,"data_jsonb": NonNullable<Json>,"dedupe_key": string | null,"deferred_until": string | null,"id": string,"notification_type": string,"organization_id": string,"priority": Database["public"]['Enums']["notification_priority"],"read_at": string | null,"recipient_id": string,"scheduled_for": string | null,"status": Database["public"]['Enums']["notification_status"],"title": string
                  }
                  ComputedFields: never
                  Insert: {
                    "body": string,"branch_id"?: string | null,"channel"?: Database["public"]['Enums']["notification_channel"],"created_at"?: string,"data_jsonb"?: NonNullable<Json>,"dedupe_key"?: string | null,"deferred_until"?: string | null,"id"?: string,"notification_type": string,"organization_id": string,"priority"?: Database["public"]['Enums']["notification_priority"],"read_at"?: string | null,"recipient_id": string,"scheduled_for"?: string | null,"status"?: Database["public"]['Enums']["notification_status"],"title": string
                  }
                  Update: {
                    "body"?: string,"branch_id"?: string | null,"channel"?: Database["public"]['Enums']["notification_channel"],"created_at"?: string,"data_jsonb"?: NonNullable<Json>,"dedupe_key"?: string | null,"deferred_until"?: string | null,"id"?: string,"notification_type"?: string,"organization_id"?: string,"priority"?: Database["public"]['Enums']["notification_priority"],"read_at"?: string | null,"recipient_id"?: string,"scheduled_for"?: string | null,"status"?: Database["public"]['Enums']["notification_status"],"title"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "notifications_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "notifications_recipient_id_fkey"
      columns: ["recipient_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "notifications_recipient_id_fkey"
      columns: ["recipient_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"organization_reward_settings": {
                  Row: {
                    "default_expiry_months": number,"org_admin_max_adjustment": number,"organization_id": string,"routine_daily_point_cap": number,"updated_at": string,"updated_by": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "default_expiry_months"?: number,"org_admin_max_adjustment"?: number,"organization_id": string,"routine_daily_point_cap"?: number,"updated_at"?: string,"updated_by"?: string | null
                  }
                  Update: {
                    "default_expiry_months"?: number,"org_admin_max_adjustment"?: number,"organization_id"?: string,"routine_daily_point_cap"?: number,"updated_at"?: string,"updated_by"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "organization_reward_settings_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: true
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "organization_reward_settings_updated_by_fkey"
      columns: ["updated_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "organization_reward_settings_updated_by_fkey"
      columns: ["updated_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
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
                    "amount_minor": number,"branch_id": string,"created_at": string,"currency": string,"customer_id": string,"event_registration_id": string | null,"expires_at": string,"failure_reason": string | null,"id": string,"idempotency_key": string,"membership_id": string | null,"organization_id": string,"proration_credit_minor": number,"provider": string,"provider_order_id": string | null,"purpose": Database["public"]['Enums']["payment_order_purpose"],"status": Database["public"]['Enums']["payment_order_status"],"subtotal_minor": number,"target_plan_id": string | null,"tax_minor": number,"tax_rate_bps_snapshot": number,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_minor": number,"branch_id": string,"created_at"?: string,"currency"?: string,"customer_id": string,"event_registration_id"?: string | null,"expires_at": string,"failure_reason"?: string | null,"id"?: string,"idempotency_key": string,"membership_id"?: string | null,"organization_id": string,"proration_credit_minor"?: number,"provider"?: string,"provider_order_id"?: string | null,"purpose"?: Database["public"]['Enums']["payment_order_purpose"],"status"?: Database["public"]['Enums']["payment_order_status"],"subtotal_minor": number,"target_plan_id"?: string | null,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"updated_at"?: string
                  }
                  Update: {
                    "amount_minor"?: number,"branch_id"?: string,"created_at"?: string,"currency"?: string,"customer_id"?: string,"event_registration_id"?: string | null,"expires_at"?: string,"failure_reason"?: string | null,"id"?: string,"idempotency_key"?: string,"membership_id"?: string | null,"organization_id"?: string,"proration_credit_minor"?: number,"provider"?: string,"provider_order_id"?: string | null,"purpose"?: Database["public"]['Enums']["payment_order_purpose"],"status"?: Database["public"]['Enums']["payment_order_status"],"subtotal_minor"?: number,"target_plan_id"?: string | null,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"updated_at"?: string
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
      foreignKeyName: "payment_orders_event_registration_id_fkey"
      columns: ["event_registration_id"]
isOneToOne: false
      referencedRelation: "event_registrations"
      referencedColumns: ["id"]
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
                    "amount_minor": number,"branch_id": string,"created_at": string,"currency": string,"customer_id": string,"document_type": Database["public"]['Enums']["tax_document_type"],"event_registration_id": string | null,"external_reference": string | null,"id": string,"invoice_number": string | null,"membership_id": string | null,"method": Database["public"]['Enums']["payment_method"],"notes": string | null,"organization_id": string,"payment_order_id": string | null,"provider": string | null,"provider_payment_id": string | null,"provider_signature_verified": boolean,"receipt_number": string,"receipt_storage_path": string | null,"status": Database["public"]['Enums']["payment_status"],"subtotal_minor": number,"tax_breakdown_jsonb": NonNullable<Json>,"tax_minor": number,"tax_rate_bps_snapshot": number,"verified_at": string,"verified_by": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "amount_minor": number,"branch_id": string,"created_at"?: string,"currency"?: string,"customer_id": string,"document_type"?: Database["public"]['Enums']["tax_document_type"],"event_registration_id"?: string | null,"external_reference"?: string | null,"id"?: string,"invoice_number"?: string | null,"membership_id"?: string | null,"method": Database["public"]['Enums']["payment_method"],"notes"?: string | null,"organization_id": string,"payment_order_id"?: string | null,"provider"?: string | null,"provider_payment_id"?: string | null,"provider_signature_verified"?: boolean,"receipt_number": string,"receipt_storage_path"?: string | null,"status"?: Database["public"]['Enums']["payment_status"],"subtotal_minor": number,"tax_breakdown_jsonb"?: NonNullable<Json>,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"verified_at": string,"verified_by"?: string | null
                  }
                  Update: {
                    "amount_minor"?: number,"branch_id"?: string,"created_at"?: string,"currency"?: string,"customer_id"?: string,"document_type"?: Database["public"]['Enums']["tax_document_type"],"event_registration_id"?: string | null,"external_reference"?: string | null,"id"?: string,"invoice_number"?: string | null,"membership_id"?: string | null,"method"?: Database["public"]['Enums']["payment_method"],"notes"?: string | null,"organization_id"?: string,"payment_order_id"?: string | null,"provider"?: string | null,"provider_payment_id"?: string | null,"provider_signature_verified"?: boolean,"receipt_number"?: string,"receipt_storage_path"?: string | null,"status"?: Database["public"]['Enums']["payment_status"],"subtotal_minor"?: number,"tax_breakdown_jsonb"?: NonNullable<Json>,"tax_minor"?: number,"tax_rate_bps_snapshot"?: number,"verified_at"?: string,"verified_by"?: string | null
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
      foreignKeyName: "payments_event_registration_id_fkey"
      columns: ["event_registration_id"]
isOneToOne: false
      referencedRelation: "event_registrations"
      referencedColumns: ["id"]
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
                },"point_adjustment_requests": {
                  Row: {
                    "approved_by": string | null,"branch_id": string,"created_at": string,"customer_id": string,"decided_at": string | null,"decision_notes": string | null,"id": string,"ledger_entry_id": string | null,"organization_id": string,"points_delta": number,"reason": string,"requested_by": string,"status": Database["public"]['Enums']["adjustment_request_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "approved_by"?: string | null,"branch_id": string,"created_at"?: string,"customer_id": string,"decided_at"?: string | null,"decision_notes"?: string | null,"id"?: string,"ledger_entry_id"?: string | null,"organization_id": string,"points_delta": number,"reason": string,"requested_by": string,"status"?: Database["public"]['Enums']["adjustment_request_status"],"updated_at"?: string
                  }
                  Update: {
                    "approved_by"?: string | null,"branch_id"?: string,"created_at"?: string,"customer_id"?: string,"decided_at"?: string | null,"decision_notes"?: string | null,"id"?: string,"ledger_entry_id"?: string | null,"organization_id"?: string,"points_delta"?: number,"reason"?: string,"requested_by"?: string,"status"?: Database["public"]['Enums']["adjustment_request_status"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "par_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "point_adjustment_requests_approved_by_fkey"
      columns: ["approved_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_adjustment_requests_approved_by_fkey"
      columns: ["approved_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "point_adjustment_requests_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_adjustment_requests_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "point_adjustment_requests_ledger_entry_id_fkey"
      columns: ["ledger_entry_id"]
isOneToOne: false
      referencedRelation: "point_ledger"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_adjustment_requests_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_adjustment_requests_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_adjustment_requests_requested_by_fkey"
      columns: ["requested_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    }
                  ]
                },"point_ledger": {
                  Row: {
                    "awarded_by": string | null,"branch_id": string,"created_at": string,"customer_id": string,"entry_type": Database["public"]['Enums']["point_entry_type"],"expires_at": string | null,"id": string,"idempotency_key": string,"organization_id": string,"points_delta": number,"reason": string,"rule_id": string | null,"source_id": string | null,"source_type": string
                  }
                  ComputedFields: never
                  Insert: {
                    "awarded_by"?: string | null,"branch_id": string,"created_at"?: string,"customer_id": string,"entry_type": Database["public"]['Enums']["point_entry_type"],"expires_at"?: string | null,"id"?: string,"idempotency_key": string,"organization_id": string,"points_delta": number,"reason": string,"rule_id"?: string | null,"source_id"?: string | null,"source_type": string
                  }
                  Update: {
                    "awarded_by"?: string | null,"branch_id"?: string,"created_at"?: string,"customer_id"?: string,"entry_type"?: Database["public"]['Enums']["point_entry_type"],"expires_at"?: string | null,"id"?: string,"idempotency_key"?: string,"organization_id"?: string,"points_delta"?: number,"reason"?: string,"rule_id"?: string | null,"source_id"?: string | null,"source_type"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "pl_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "point_ledger_awarded_by_fkey"
      columns: ["awarded_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_ledger_awarded_by_fkey"
      columns: ["awarded_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "point_ledger_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_ledger_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "point_ledger_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_ledger_rule_id_fkey"
      columns: ["rule_id"]
isOneToOne: false
      referencedRelation: "reward_rules"
      referencedColumns: ["id"]
    }
                  ]
                },"privacy_notice_versions": {
                  Row: {
                    "created_at": string,"created_by": string,"id": string,"is_active": boolean,"language_code": string,"notice_code": string,"organization_id": string,"published_at": string,"summary": string,"title": string,"version_label": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"created_by": string,"id"?: string,"is_active"?: boolean,"language_code": string,"notice_code": string,"organization_id": string,"published_at"?: string,"summary": string,"title": string,"version_label": string
                  }
                  Update: {
                    "created_at"?: string,"created_by"?: string,"id"?: string,"is_active"?: boolean,"language_code"?: string,"notice_code"?: string,"organization_id"?: string,"published_at"?: string,"summary"?: string,"title"?: string,"version_label"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "privacy_notice_versions_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "privacy_notice_versions_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "privacy_notice_versions_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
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
                },"reward_redemptions": {
                  Row: {
                    "branch_id": string,"created_at": string,"customer_id": string,"fulfilled_at": string | null,"fulfilled_by": string | null,"id": string,"ledger_entry_id": string,"notes": string | null,"organization_id": string,"points_spent": number,"reversal_ledger_entry_id": string | null,"reward_id": string,"status": Database["public"]['Enums']["redemption_status"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id": string,"created_at"?: string,"customer_id": string,"fulfilled_at"?: string | null,"fulfilled_by"?: string | null,"id"?: string,"ledger_entry_id": string,"notes"?: string | null,"organization_id": string,"points_spent": number,"reversal_ledger_entry_id"?: string | null,"reward_id": string,"status"?: Database["public"]['Enums']["redemption_status"],"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string,"created_at"?: string,"customer_id"?: string,"fulfilled_at"?: string | null,"fulfilled_by"?: string | null,"id"?: string,"ledger_entry_id"?: string,"notes"?: string | null,"organization_id"?: string,"points_spent"?: number,"reversal_ledger_entry_id"?: string | null,"reward_id"?: string,"status"?: Database["public"]['Enums']["redemption_status"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "red_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "reward_redemptions_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reward_redemptions_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "reward_redemptions_fulfilled_by_fkey"
      columns: ["fulfilled_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reward_redemptions_fulfilled_by_fkey"
      columns: ["fulfilled_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "reward_redemptions_ledger_entry_id_fkey"
      columns: ["ledger_entry_id"]
isOneToOne: false
      referencedRelation: "point_ledger"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reward_redemptions_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reward_redemptions_reversal_ledger_entry_id_fkey"
      columns: ["reversal_ledger_entry_id"]
isOneToOne: false
      referencedRelation: "point_ledger"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reward_redemptions_reward_id_fkey"
      columns: ["reward_id"]
isOneToOne: false
      referencedRelation: "rewards_catalog"
      referencedColumns: ["id"]
    }
                  ]
                },"reward_rules": {
                  Row: {
                    "action_code": string,"branch_id": string | null,"counts_toward_daily_cap": boolean,"created_at": string,"created_by": string,"expiry_months": number,"id": string,"is_active": boolean,"max_per_day": number | null,"organization_id": string,"points_delta": number,"title": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "action_code": string,"branch_id"?: string | null,"counts_toward_daily_cap"?: boolean,"created_at"?: string,"created_by": string,"expiry_months"?: number,"id"?: string,"is_active"?: boolean,"max_per_day"?: number | null,"organization_id": string,"points_delta": number,"title": string,"updated_at"?: string
                  }
                  Update: {
                    "action_code"?: string,"branch_id"?: string | null,"counts_toward_daily_cap"?: boolean,"created_at"?: string,"created_by"?: string,"expiry_months"?: number,"id"?: string,"is_active"?: boolean,"max_per_day"?: number | null,"organization_id"?: string,"points_delta"?: number,"title"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "reward_rules_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reward_rules_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "reward_rules_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "rr_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    }
                  ]
                },"rewards_catalog": {
                  Row: {
                    "branch_id": string | null,"created_at": string,"created_by": string,"description": string | null,"id": string,"is_active": boolean,"organization_id": string,"points_cost": number,"reward_type": Database["public"]['Enums']["reward_type"],"stock_quantity": number | null,"title": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"created_at"?: string,"created_by": string,"description"?: string | null,"id"?: string,"is_active"?: boolean,"organization_id": string,"points_cost": number,"reward_type": Database["public"]['Enums']["reward_type"],"stock_quantity"?: number | null,"title": string,"updated_at"?: string
                  }
                  Update: {
                    "branch_id"?: string | null,"created_at"?: string,"created_by"?: string,"description"?: string | null,"id"?: string,"is_active"?: boolean,"organization_id"?: string,"points_cost"?: number,"reward_type"?: Database["public"]['Enums']["reward_type"],"stock_quantity"?: number | null,"title"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "rc_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "rewards_catalog_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "rewards_catalog_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "rewards_catalog_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"session_bookings": {
                  Row: {
                    "booked_at": string,"branch_id": string,"cancellation_reason": string | null,"cancelled_at": string | null,"checked_in_at": string | null,"checked_in_by": string | null,"confirmed_at": string | null,"created_at": string,"customer_id": string,"id": string,"offer_expires_at": string | null,"offered_at": string | null,"organization_id": string,"session_id": string,"status": Database["public"]['Enums']["booking_status"],"updated_at": string,"waitlisted_at": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "booked_at"?: string,"branch_id": string,"cancellation_reason"?: string | null,"cancelled_at"?: string | null,"checked_in_at"?: string | null,"checked_in_by"?: string | null,"confirmed_at"?: string | null,"created_at"?: string,"customer_id": string,"id"?: string,"offer_expires_at"?: string | null,"offered_at"?: string | null,"organization_id": string,"session_id": string,"status": Database["public"]['Enums']["booking_status"],"updated_at"?: string,"waitlisted_at"?: string | null
                  }
                  Update: {
                    "booked_at"?: string,"branch_id"?: string,"cancellation_reason"?: string | null,"cancelled_at"?: string | null,"checked_in_at"?: string | null,"checked_in_by"?: string | null,"confirmed_at"?: string | null,"created_at"?: string,"customer_id"?: string,"id"?: string,"offer_expires_at"?: string | null,"offered_at"?: string | null,"organization_id"?: string,"session_id"?: string,"status"?: Database["public"]['Enums']["booking_status"],"updated_at"?: string,"waitlisted_at"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "session_bookings_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "session_bookings_checked_in_by_fkey"
      columns: ["checked_in_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "session_bookings_checked_in_by_fkey"
      columns: ["checked_in_by"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "session_bookings_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "session_bookings_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "session_bookings_session_id_fkey"
      columns: ["session_id"]
isOneToOne: false
      referencedRelation: "analytics_session_attendance"
      referencedColumns: ["session_id"]
    },{
      foreignKeyName: "session_bookings_session_id_fkey"
      columns: ["session_id"]
isOneToOne: false
      referencedRelation: "club_sessions"
      referencedColumns: ["id"]
    }
                  ]
                },"user_consents": {
                  Row: {
                    "granted": boolean,"id": string,"ip_hash": string | null,"notice_version_id": string,"organization_id": string,"purpose_code": string,"recorded_at": string,"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "granted": boolean,"id"?: string,"ip_hash"?: string | null,"notice_version_id": string,"organization_id": string,"purpose_code": string,"recorded_at"?: string,"user_id": string
                  }
                  Update: {
                    "granted"?: boolean,"id"?: string,"ip_hash"?: string | null,"notice_version_id"?: string,"organization_id"?: string,"purpose_code"?: string,"recorded_at"?: string,"user_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "user_consents_notice_version_id_fkey"
      columns: ["notice_version_id"]
isOneToOne: false
      referencedRelation: "privacy_notice_versions"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_consents_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_consents_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "user_consents_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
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
            "analytics_branch_membership_summary": {
                  Row: {
                    "active_count": number,"branch_id": string,"expired_count": number,"frozen_count": number,"grace_count": number,"new_count_all_time": number,"organization_id": string,"renewals_all_time": number
                  }
                  ComputedFields: never
                  Relationships: [
                    {
      foreignKeyName: "fk_memberships_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "memberships_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"analytics_collections_daily": {
                  Row: {
                    "branch_id": string,"collection_date": string | null,"completed_refunds_minor": number,"currency": string,"gross_collections_minor": number,"is_online": boolean | null,"method": Database["public"]['Enums']["payment_method"],"net_collections_minor": number,"organization_id": string,"payment_count": number,"refund_policy_label": string,"revenue_source": string | null,"status": Database["public"]['Enums']["payment_status"],"subtotal_minor": number,"tax_minor": number
                  }
                  ComputedFields: never
                  Relationships: [
                    {
      foreignKeyName: "fk_payments_org_branch"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "payments_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"analytics_event_participation": {
                  Row: {
                    "branch_id": string,"confirmed_registrations": number,"event_id": string,"organization_id": string,"verified_participation": number
                  }
                  ComputedFields: never
                  Relationships: [
                    {
      foreignKeyName: "event_registrations_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "event_registrations_event_id_fkey"
      columns: ["event_id"]
isOneToOne: false
      referencedRelation: "events"
      referencedColumns: ["id"]
    }
                  ]
                },"analytics_rewards_summary": {
                  Row: {
                    "branch_id": string,"challenge_enrolments_label": string,"organization_id": string,"points_issued": number,"points_redeemed": number,"verified_challenge_completions": number
                  }
                  ComputedFields: never
                  Relationships: [
                    {
      foreignKeyName: "pl_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    },{
      foreignKeyName: "point_ledger_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"analytics_session_attendance": {
                  Row: {
                    "attendance_rate_pct": number | null,"branch_id": string,"capacity": number,"confirmed_bookings": number,"no_show_count": number,"organization_id": string,"session_id": string,"session_status": Database["public"]['Enums']["session_status"],"starts_at": string,"verified_attendance": number,"waitlisted_count": number
                  }
                  ComputedFields: never
                  Relationships: [
                    {
      foreignKeyName: "club_sessions_branch_fk"
      columns: ["organization_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["organization_id","id"]
    }
                  ]
                },"customer_point_balances": {
                  Row: {
                    "available_points": number,"customer_id": string,"lifetime_earned": number,"organization_id": string,"total_redeemed": number
                  }
                  ComputedFields: never
                  Relationships: [
                    {
      foreignKeyName: "point_ledger_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "point_ledger_customer_id_fkey"
      columns: ["customer_id"]
isOneToOne: false
      referencedRelation: "v_coach_assigned_customers"
      referencedColumns: ["customer_id"]
    },{
      foreignKeyName: "point_ledger_organization_id_fkey"
      columns: ["organization_id"]
isOneToOne: false
      referencedRelation: "organizations"
      referencedColumns: ["id"]
    }
                  ]
                },"v_coach_assigned_customers": {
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
"fn_award_points":
{ Args: { "p_action_code": string,"p_customer_id": string,"p_idempotency_key": string,"p_reason"?: string,"p_source_id": string,"p_source_type": string }; Returns: Json
                           },
"fn_complete_account_deletion":
{ Args: { "p_request_id": string }; Returns: Json
                           },
"fn_create_manual_membership":
{ Args: { "p_actor_id": string,"p_actor_role": Database["public"]['Enums']["app_role"],"p_backdate_reason"?: string,"p_branch_id": string,"p_customer_id": string,"p_external_reference": string,"p_notes"?: string,"p_organization_id": string,"p_payment_method": Database["public"]['Enums']["payment_method"],"p_plan_id": string,"p_request_id"?: string,"p_starts_at": string }; Returns: Json
                           },
"fn_execute_branch_transfer":
{ Args: { "p_transfer_id": string }; Returns: Json
                           },
"fn_next_document_number":
{ Args: { "p_document_type": Database["public"]['Enums']["tax_document_type"],"p_organization_id": string,"p_prefix"?: string }; Returns: string
                           },
"fn_reserve_food_gallery_slot":
{ Args: { "p_caption": string,"p_customer_id": string,"p_declared_mime_type": string,"p_declared_size_bytes": number,"p_meal_type": Database["public"]['Enums']["meal_type"] }; Returns: Json
                           },
"fn_reverse_redemption":
{ Args: { "p_reason": string,"p_redemption_id": string }; Returns: {
              "branch_id": string,
"created_at": string,
"customer_id": string,
"fulfilled_at": string | null,
"fulfilled_by": string | null,
"id": string,
"ledger_entry_id": string,
"notes": string | null,
"organization_id": string,
"points_spent": number,
"reversal_ledger_entry_id": string | null,
"reward_id": string,
"status": Database["public"]['Enums']["redemption_status"],
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "reward_redemptions"
        isOneToOne: true
        isSetofReturn: false
      } },
"fn_run_membership_expiry_sweep":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"fn_run_waitlist_offer_sweep":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"fn_settle_verified_event_payment":
{ Args: { "p_amount_minor": number,"p_currency": string,"p_payload_jsonb"?: Json,"p_provider": string,"p_provider_order_id": string,"p_provider_payment_id": string }; Returns: Json
                           },
"fn_settle_verified_payment":
{ Args: { "p_paid_amount_minor": number,"p_paid_currency": string,"p_provider": string,"p_provider_order_id": string,"p_provider_payment_id": string,"p_request_id"?: string,"p_tax_breakdown"?: Json }; Returns: Json
                           },
"fn_sync_wellness_batch":
{ Args: { "p_customer_id": string,"p_items": Json }; Returns: Json
                           },
"rpc_accept_waitlist_offer":
{ Args: { "p_booking_id": string }; Returns: {
              "booked_at": string,
"branch_id": string,
"cancellation_reason": string | null,
"cancelled_at": string | null,
"checked_in_at": string | null,
"checked_in_by": string | null,
"confirmed_at": string | null,
"created_at": string,
"customer_id": string,
"id": string,
"offer_expires_at": string | null,
"offered_at": string | null,
"organization_id": string,
"session_id": string,
"status": Database["public"]['Enums']["booking_status"],
"updated_at": string,
"waitlisted_at": string | null
            }
                          SetofOptions: {
        from: "*"
        to: "session_bookings"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_admin_override_booking":
{ Args: { "p_action": string,"p_customer_id": string,"p_reason": string,"p_session_id": string }; Returns: {
              "booked_at": string,
"branch_id": string,
"cancellation_reason": string | null,
"cancelled_at": string | null,
"checked_in_at": string | null,
"checked_in_by": string | null,
"confirmed_at": string | null,
"created_at": string,
"customer_id": string,
"id": string,
"offer_expires_at": string | null,
"offered_at": string | null,
"organization_id": string,
"session_id": string,
"status": Database["public"]['Enums']["booking_status"],
"updated_at": string,
"waitlisted_at": string | null
            }
                          SetofOptions: {
        from: "*"
        to: "session_bookings"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_advance_branch_transfer":
{ Args: { "p_action": string,"p_effective_at"?: string,"p_notes"?: string,"p_transfer_id": string }; Returns: {
              "approved_by": string | null,
"completed_at": string | null,
"created_at": string,
"customer_id": string,
"decided_at": string | null,
"decision_notes": string | null,
"dest_accepted_at": string | null,
"dest_accepted_by": string | null,
"effective_at": string | null,
"from_branch_id": string,
"id": string,
"is_owner_override": boolean,
"organization_id": string,
"override_reason": string | null,
"reason": string,
"requested_by": string,
"source_reviewed_at": string | null,
"source_reviewed_by": string | null,
"status": Database["public"]['Enums']["transfer_status"],
"to_branch_id": string,
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "branch_transfers"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_book_club_session":
{ Args: { "p_session_id": string }; Returns: {
              "booked_at": string,
"branch_id": string,
"cancellation_reason": string | null,
"cancelled_at": string | null,
"checked_in_at": string | null,
"checked_in_by": string | null,
"confirmed_at": string | null,
"created_at": string,
"customer_id": string,
"id": string,
"offer_expires_at": string | null,
"offered_at": string | null,
"organization_id": string,
"session_id": string,
"status": Database["public"]['Enums']["booking_status"],
"updated_at": string,
"waitlisted_at": string | null
            }
                          SetofOptions: {
        from: "*"
        to: "session_bookings"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_cancel_event_by_organizer":
{ Args: { "p_event_id": string,"p_reason": string }; Returns: Json
                           },
"rpc_cancel_event_registration":
{ Args: { "p_reason"?: string,"p_registration_id": string }; Returns: Json
                           },
"rpc_cancel_session_booking":
{ Args: { "p_booking_id": string,"p_reason"?: string }; Returns: {
              "booked_at": string,
"branch_id": string,
"cancellation_reason": string | null,
"cancelled_at": string | null,
"checked_in_at": string | null,
"checked_in_by": string | null,
"confirmed_at": string | null,
"created_at": string,
"customer_id": string,
"id": string,
"offer_expires_at": string | null,
"offered_at": string | null,
"organization_id": string,
"session_id": string,
"status": Database["public"]['Enums']["booking_status"],
"updated_at": string,
"waitlisted_at": string | null
            }
                          SetofOptions: {
        from: "*"
        to: "session_bookings"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_checkin_session_booking":
{ Args: { "p_booking_id": string,"p_status": Database["public"]['Enums']["booking_status"] }; Returns: {
              "booked_at": string,
"branch_id": string,
"cancellation_reason": string | null,
"cancelled_at": string | null,
"checked_in_at": string | null,
"checked_in_by": string | null,
"confirmed_at": string | null,
"created_at": string,
"customer_id": string,
"id": string,
"offer_expires_at": string | null,
"offered_at": string | null,
"organization_id": string,
"session_id": string,
"status": Database["public"]['Enums']["booking_status"],
"updated_at": string,
"waitlisted_at": string | null
            }
                          SetofOptions: {
        from: "*"
        to: "session_bookings"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_decide_event_cancellation":
{ Args: { "p_approve": boolean,"p_notes"?: string,"p_request_id": string }; Returns: {
              "branch_id": string | null,
"created_at": string,
"customer_id": string,
"decided_at": string | null,
"decided_by": string | null,
"decision_notes": string | null,
"event_id": string,
"id": string,
"organization_id": string,
"reason": string,
"registration_id": string,
"status": Database["public"]['Enums']["cancellation_request_status"],
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "event_cancellation_requests"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_decide_point_adjustment":
{ Args: { "p_approve": boolean,"p_notes"?: string,"p_request_id": string }; Returns: {
              "approved_by": string | null,
"branch_id": string,
"created_at": string,
"customer_id": string,
"decided_at": string | null,
"decision_notes": string | null,
"id": string,
"ledger_entry_id": string | null,
"organization_id": string,
"points_delta": number,
"reason": string,
"requested_by": string,
"status": Database["public"]['Enums']["adjustment_request_status"],
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "point_adjustment_requests"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_get_analytics_summary":
{ Args: { "p_branch_id"?: string,"p_date_from"?: string,"p_date_to"?: string,"p_payment_status"?: Database["public"]['Enums']["payment_status"],"p_plan_id"?: string }; Returns: Json
                           },
"rpc_record_18plus_attestation":
{ Args: { "p_is_18_plus": boolean,"p_notice_version_id"?: string }; Returns: {
              "attested_at": string,
"id": string,
"is_18_plus_confirmed": boolean,
"notice_version_id": string | null,
"organization_id": string,
"user_id": string
            }
                          SetofOptions: {
        from: "*"
        to: "age_eligibility_attestations"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_redeem_reward":
{ Args: { "p_reward_id": string }; Returns: {
              "branch_id": string,
"created_at": string,
"customer_id": string,
"fulfilled_at": string | null,
"fulfilled_by": string | null,
"id": string,
"ledger_entry_id": string,
"notes": string | null,
"organization_id": string,
"points_spent": number,
"reversal_ledger_entry_id": string | null,
"reward_id": string,
"status": Database["public"]['Enums']["redemption_status"],
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "reward_redemptions"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_register_event":
{ Args: { "p_category_id"?: string,"p_event_id": string }; Returns: {
              "bib_number": string | null,
"branch_id": string,
"cancelled_at": string | null,
"category_id": string | null,
"checked_in_at": string | null,
"checked_in_by": string | null,
"created_at": string,
"currency_snapshot": string,
"customer_id": string,
"event_id": string,
"fee_minor_snapshot": number,
"id": string,
"organization_id": string,
"registered_at": string,
"result_notes": string | null,
"status": Database["public"]['Enums']["event_registration_status"],
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "event_registrations"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_request_branch_transfer":
{ Args: { "p_customer_id": string,"p_reason": string,"p_to_branch_id": string }; Returns: {
              "approved_by": string | null,
"completed_at": string | null,
"created_at": string,
"customer_id": string,
"decided_at": string | null,
"decision_notes": string | null,
"dest_accepted_at": string | null,
"dest_accepted_by": string | null,
"effective_at": string | null,
"from_branch_id": string,
"id": string,
"is_owner_override": boolean,
"organization_id": string,
"override_reason": string | null,
"reason": string,
"requested_by": string,
"source_reviewed_at": string | null,
"source_reviewed_by": string | null,
"status": Database["public"]['Enums']["transfer_status"],
"to_branch_id": string,
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "branch_transfers"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_request_point_adjustment":
{ Args: { "p_customer_id": string,"p_points_delta": number,"p_reason": string }; Returns: {
              "approved_by": string | null,
"branch_id": string,
"created_at": string,
"customer_id": string,
"decided_at": string | null,
"decision_notes": string | null,
"id": string,
"ledger_entry_id": string | null,
"organization_id": string,
"points_delta": number,
"reason": string,
"requested_by": string,
"status": Database["public"]['Enums']["adjustment_request_status"],
"updated_at": string
            }
                          SetofOptions: {
        from: "*"
        to: "point_adjustment_requests"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_review_account_deletion":
{ Args: { "p_decision": string,"p_hold_scope"?: string,"p_notes"?: string,"p_request_id": string }; Returns: {
              "completed_at": string | null,
"fulfillment_due_at": string,
"id": string,
"organization_id": string,
"reason_category": string | null,
"requested_at": string,
"retained_categories_jsonb": NonNullable<Json>,
"review_due_at": string,
"review_notes": string | null,
"reviewed_at": string | null,
"reviewed_by": string | null,
"status": Database["public"]['Enums']["deletion_request_status"],
"updated_at": string,
"user_id": string
            }
                          SetofOptions: {
        from: "*"
        to: "account_deletion_requests"
        isOneToOne: true
        isSetofReturn: false
      } },
"rpc_submit_account_deletion":
{ Args: { "p_reason_category"?: string }; Returns: {
              "completed_at": string | null,
"fulfillment_due_at": string,
"id": string,
"organization_id": string,
"reason_category": string | null,
"requested_at": string,
"retained_categories_jsonb": NonNullable<Json>,
"review_due_at": string,
"review_notes": string | null,
"reviewed_at": string | null,
"reviewed_by": string | null,
"status": Database["public"]['Enums']["deletion_request_status"],
"updated_at": string,
"user_id": string
            }
                          SetofOptions: {
        from: "*"
        to: "account_deletion_requests"
        isOneToOne: true
        isSetofReturn: false
      } }
          }
          Enums: {
            "adjustment_request_status": "pending"|"approved"|"rejected","app_role": "customer"|"coach"|"branch_admin"|"org_admin"|"org_owner","audit_log_category": "operational"|"security"|"auth"|"ownership"|"system","booking_status": "booked"|"waitlisted"|"offered"|"offer_expired"|"cancelled"|"attended"|"no_show","cancellation_request_status": "pending"|"approved"|"rejected","content_status": "draft"|"published"|"archived","deletion_request_status": "requested"|"in_review"|"legal_hold"|"verified_pending_purge"|"completed"|"cancelled","difficulty_level": "beginner"|"intermediate"|"advanced","event_registration_status": "pending_payment"|"registered"|"waitlisted"|"cancellation_requested"|"cancelled"|"checked_in"|"completed","event_status": "draft"|"published"|"cancelled"|"completed","event_type": "event"|"marathon"|"workshop"|"other","exercise_category": "exercise"|"yoga"|"mobility"|"breathing"|"other","export_format": "csv"|"pdf"|"json","export_status": "queued"|"ready"|"expired"|"failed","feedback_type": "food_entry"|"wellness_log"|"general","invitation_status": "pending"|"accepted"|"revoked"|"expired","meal_type": "breakfast"|"lunch"|"dinner"|"snack"|"beverage"|"other","membership_freeze_status": "requested"|"approved"|"active"|"ended"|"rejected"|"cancelled","membership_source": "manual_admin"|"online_purchase"|"renewal"|"upgrade","membership_status": "pending_payment"|"active"|"grace"|"frozen"|"expired"|"cancelled","notification_channel": "in_app"|"push","notification_priority": "standard"|"promotional"|"critical_security","notification_status": "queued"|"sent"|"failed"|"read","payment_method": "online_gateway"|"cash"|"bank_transfer"|"upi_manual"|"card_pos"|"other_manual","payment_order_purpose": "new_membership"|"renewal"|"upgrade_proration"|"auto_renewal"|"event_registration","payment_order_status": "created"|"pending"|"paid"|"failed"|"expired"|"cancelled","payment_status": "captured"|"failed","point_entry_type": "earn"|"redeem"|"expire"|"adjustment"|"reversal","profile_status": "invited"|"active"|"suspended"|"pending_deletion"|"deleted","record_status": "active"|"inactive"|"archived","redemption_status": "requested"|"approved"|"fulfilled"|"cancelled_reversed","retention_data_category": "food_gallery_photos"|"pending_uploads"|"exports_private_files"|"operational_personal_data"|"security_access_logs"|"gst_accounting_records"|"backups_post_deletion","reward_type": "merchandise"|"discount_coupon"|"complimentary_session"|"event_benefit","session_status": "draft"|"published"|"cancelled"|"completed","tax_document_type": "payment_receipt"|"tax_invoice","transfer_status": "requested"|"source_reviewed"|"destination_accepted"|"approved"|"completed"|"rejected"|"cancelled","upload_status": "pending_upload"|"uploaded"|"validated"|"rejected"|"deleted","webhook_processing_status": "received"|"processed"|"ignored_duplicate"|"failed"|"invalid_signature","wellness_checkin_status": "thriving"|"steady"|"tired"|"stressed"|"low_energy"|"unwell"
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
            "adjustment_request_status": ["pending", "approved", "rejected"],"app_role": ["customer", "coach", "branch_admin", "org_admin", "org_owner"],"audit_log_category": ["operational", "security", "auth", "ownership", "system"],"booking_status": ["booked", "waitlisted", "offered", "offer_expired", "cancelled", "attended", "no_show"],"cancellation_request_status": ["pending", "approved", "rejected"],"content_status": ["draft", "published", "archived"],"deletion_request_status": ["requested", "in_review", "legal_hold", "verified_pending_purge", "completed", "cancelled"],"difficulty_level": ["beginner", "intermediate", "advanced"],"event_registration_status": ["pending_payment", "registered", "waitlisted", "cancellation_requested", "cancelled", "checked_in", "completed"],"event_status": ["draft", "published", "cancelled", "completed"],"event_type": ["event", "marathon", "workshop", "other"],"exercise_category": ["exercise", "yoga", "mobility", "breathing", "other"],"export_format": ["csv", "pdf", "json"],"export_status": ["queued", "ready", "expired", "failed"],"feedback_type": ["food_entry", "wellness_log", "general"],"invitation_status": ["pending", "accepted", "revoked", "expired"],"meal_type": ["breakfast", "lunch", "dinner", "snack", "beverage", "other"],"membership_freeze_status": ["requested", "approved", "active", "ended", "rejected", "cancelled"],"membership_source": ["manual_admin", "online_purchase", "renewal", "upgrade"],"membership_status": ["pending_payment", "active", "grace", "frozen", "expired", "cancelled"],"notification_channel": ["in_app", "push"],"notification_priority": ["standard", "promotional", "critical_security"],"notification_status": ["queued", "sent", "failed", "read"],"payment_method": ["online_gateway", "cash", "bank_transfer", "upi_manual", "card_pos", "other_manual"],"payment_order_purpose": ["new_membership", "renewal", "upgrade_proration", "auto_renewal", "event_registration"],"payment_order_status": ["created", "pending", "paid", "failed", "expired", "cancelled"],"payment_status": ["captured", "failed"],"point_entry_type": ["earn", "redeem", "expire", "adjustment", "reversal"],"profile_status": ["invited", "active", "suspended", "pending_deletion", "deleted"],"record_status": ["active", "inactive", "archived"],"redemption_status": ["requested", "approved", "fulfilled", "cancelled_reversed"],"retention_data_category": ["food_gallery_photos", "pending_uploads", "exports_private_files", "operational_personal_data", "security_access_logs", "gst_accounting_records", "backups_post_deletion"],"reward_type": ["merchandise", "discount_coupon", "complimentary_session", "event_benefit"],"session_status": ["draft", "published", "cancelled", "completed"],"tax_document_type": ["payment_receipt", "tax_invoice"],"transfer_status": ["requested", "source_reviewed", "destination_accepted", "approved", "completed", "rejected", "cancelled"],"upload_status": ["pending_upload", "uploaded", "validated", "rejected", "deleted"],"webhook_processing_status": ["received", "processed", "ignored_duplicate", "failed", "invalid_signature"],"wellness_checkin_status": ["thriving", "steady", "tired", "stressed", "low_energy", "unwell"]
          }
        }
} as const
