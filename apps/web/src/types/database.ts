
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
                }
          }
          Functions: {
            "fn_assign_or_reassign_coach":
{ Args: { "p_actor_id": string,"p_actor_role": Database["public"]['Enums']["app_role"],"p_branch_id": string,"p_coach_id": string,"p_customer_id": string,"p_organization_id": string,"p_reason"?: string,"p_request_id"?: string }; Returns: Json
                           }
          }
          Enums: {
            "app_role": "customer"|"coach"|"branch_admin"|"org_admin"|"org_owner","audit_log_category": "operational"|"security"|"auth"|"ownership"|"system","invitation_status": "pending"|"accepted"|"revoked"|"expired","profile_status": "invited"|"active"|"suspended"|"pending_deletion"|"deleted","record_status": "active"|"inactive"|"archived"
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
            "app_role": ["customer", "coach", "branch_admin", "org_admin", "org_owner"],"audit_log_category": ["operational", "security", "auth", "ownership", "system"],"invitation_status": ["pending", "accepted", "revoked", "expired"],"profile_status": ["invited", "active", "suspended", "pending_deletion", "deleted"],"record_status": ["active", "inactive", "archived"]
          }
        }
} as const
