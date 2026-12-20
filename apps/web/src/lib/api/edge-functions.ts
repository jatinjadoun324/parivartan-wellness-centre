"use client";

import { createSupabaseBrowserClient } from "@/lib/supabase/client";

export interface EdgeErrorEnvelope {
  error?: {
    code?: string;
    message?: string;
    request_id?: string;
  };
}

export async function invokeEdgeFunction<TResponse>(
  functionName: string,
  body: Record<string, unknown>,
): Promise<{ data: TResponse | null; error: string | null }> {
  const supabase = createSupabaseBrowserClient();

  const { data, error } = await supabase.functions.invoke<
    TResponse & EdgeErrorEnvelope
  >(functionName, {
    body,
  });

  if (error) {
    // Attempt to read safe message from Edge Function JSON error envelope
    const ctx = (error as { context?: Response }).context;
    if (ctx && typeof ctx.json === "function") {
      try {
        const parsed = (await ctx.json()) as EdgeErrorEnvelope;
        if (parsed.error?.message) {
          return { data: null, error: parsed.error.message };
        }
      } catch {
        // fall through to generic safe message
      }
    }
    return {
      data: null,
      error: error.message || "Request failed. Please try again.",
    };
  }

  if (data && typeof data === "object" && "error" in data && data.error?.message) {
    return { data: null, error: data.error.message };
  }

  return { data: data as TResponse, error: null };
}
