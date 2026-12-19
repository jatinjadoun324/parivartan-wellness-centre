// Strict origin allowlist CORS helper for Supabase Edge Functions.
// Never uses wildcard "*" for authenticated/privileged endpoints.

function parseAllowedOrigins(): string[] {
  const raw = Deno.env.get("ALLOWED_WEB_ORIGINS") ?? "";
  return raw
    .split(",")
    .map((origin) => origin.trim())
    .filter((origin) => origin.length > 0);
}

export function buildCorsHeaders(req: Request): Headers {
  const headers = new Headers({
    "Vary": "Origin",
    "Access-Control-Allow-Methods": "GET, POST, PUT, PATCH, DELETE, OPTIONS",
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type, idempotency-key, x-request-id",
  });

  const origin = req.headers.get("origin");
  if (!origin) return headers;

  const allowlist = parseAllowedOrigins();
  if (allowlist.includes(origin)) {
    headers.set("Access-Control-Allow-Origin", origin);
  }

  return headers;
}

export function handleCorsPreflight(req: Request): Response | null {
  if (req.method !== "OPTIONS") return null;
  const headers = buildCorsHeaders(req);
  return new Response(null, { status: 204, headers });
}
