// Placeholder Supabase Database type definition for M0 workspace scaffold.
// Replace with generated output once M1+ migrations are applied:
//   supabase gen types typescript --local > apps/web/src/types/database.ts

export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[];

export interface Database {
  public: {
    Tables: Record<string, never>;
    Views: Record<string, never>;
    Functions: Record<string, never>;
    Enums: {
      app_role:
        | "customer"
        | "coach"
        | "branch_admin"
        | "org_admin"
        | "org_owner";
    };
    CompositeTypes: Record<string, never>;
  };
}
