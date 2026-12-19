// Public client-safe environment validation.
// Throws early on missing public config outside build-time placeholders.
// NEVER read SUPABASE_SERVICE_ROLE_KEY or gateway secrets in apps/web.

export type AppEnvironment = "development" | "staging" | "production";

export interface PublicEnv {
  appEnv: AppEnvironment;
  supabaseUrl: string;
  supabaseAnonKey: string;
}

function parseAppEnv(value: string | undefined): AppEnvironment {
  if (value === "staging" || value === "production") return value;
  return "development";
}

export function getPublicEnv(): PublicEnv {
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const supabaseAnonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;

  if (!supabaseUrl || !supabaseAnonKey) {
    throw new Error(
      "Missing NEXT_PUBLIC_SUPABASE_URL or NEXT_PUBLIC_SUPABASE_ANON_KEY. Copy apps/web/.env.example to .env.local.",
    );
  }

  return {
    appEnv: parseAppEnv(process.env.NEXT_PUBLIC_APP_ENV),
    supabaseUrl,
    supabaseAnonKey,
  };
}
