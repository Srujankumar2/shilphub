// ShilpHub — Secure Road Routing Edge Function (OpenRouteService / HeiGIT)
// ============================================================================
// Keeps OPENROUTESERVICE_API_KEY strictly on the server. Never embed private
// routing keys inside Flutter Web or Android clients.
//
// Verified endpoint (DO NOT revert to deprecated api.openrouteservice.org):
//   https://api.heigit.org/openrouteservice/v2/directions/driving-car/geojson
//
// Deploy to staging:
//   supabase functions deploy calculate-route --project-ref apmdfqjbyujecrvvyvco
// ============================================================================

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ORS_ENDPOINT =
  "https://api.heigit.org/openrouteservice/v2/directions/driving-car/geojson";
const ORS_TIMEOUT_MS = 12_000;
const RATE_LIMIT_MAX_REQUESTS = 20;
const RATE_LIMIT_WINDOW_SECONDS = 60;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(payload: Record<string, unknown>, status: number) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function isValidCoord(lat: unknown, lng: unknown): lat is number {
  return (
    typeof lat === "number" &&
    typeof lng === "number" &&
    Number.isFinite(lat) &&
    Number.isFinite(lng) &&
    lat >= -90 &&
    lat <= 90 &&
    lng >= -180 &&
    lng <= 180
  );
}

// Per-isolate fallback limiter when migration 009 RPC has not been applied yet.
const fallbackHits = new Map<string, { startMs: number; count: number }>();

function checkFallbackRateLimit(userId: string): boolean {
  const now = Date.now();
  const windowMs = RATE_LIMIT_WINDOW_SECONDS * 1000;
  const entry = fallbackHits.get(userId);
  if (!entry || now - entry.startMs >= windowMs) {
    fallbackHits.set(userId, { startMs: now, count: 1 });
    return true;
  }
  entry.count += 1;
  return entry.count <= RATE_LIMIT_MAX_REQUESTS;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed. Use POST." }, 405);
  }

  try {
    // 1. Require valid authenticated Supabase session
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return jsonResponse({ error: "Authorization required." }, 401);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: userData, error: userErr } = await supabase.auth.getUser();
    if (userErr || !userData.user) {
      return jsonResponse({ error: "Invalid or expired session." }, 401);
    }

    // 2. Verify active (non-suspended, non-archived) account status
    const { data: profile, error: profErr } = await supabase
      .from("profiles")
      .select("account_status, archived_at")
      .eq("id", userData.user.id)
      .maybeSingle();

    if (
      profErr ||
      !profile ||
      profile.account_status !== "active" ||
      profile.archived_at !== null
    ) {
      return jsonResponse(
        {
          error: "Active account required to calculate routes.",
          code: "account_inactive",
        },
        403,
      );
    }

    // 3. Enforce per-user rate limiting (DB-backed atomic RPC preferred)
    let allowed = true;
    const { data: rpcAllowed, error: rlErr } = await supabase.rpc(
      "consume_route_rate_limit",
      {
        p_max_requests: RATE_LIMIT_MAX_REQUESTS,
        p_window_seconds: RATE_LIMIT_WINDOW_SECONDS,
      },
    );
    if (!rlErr && typeof rpcAllowed === "boolean") {
      allowed = rpcAllowed;
    } else {
      allowed = checkFallbackRateLimit(userData.user.id);
    }
    if (!allowed) {
      return jsonResponse(
        {
          error: "Too many routing requests. Please wait a minute and retry.",
          code: "rate_limited",
        },
        429,
      );
    }

    // 4. Verify server-side routing secret exists
    const orsKey = Deno.env.get("OPENROUTESERVICE_API_KEY");
    if (!orsKey) {
      return jsonResponse(
        {
          error: "Road routing service is not configured on this server.",
          code: "not_configured",
        },
        503,
      );
    }

    // 5. Parse and validate coordinate bounds
    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return jsonResponse({ error: "Invalid JSON request body." }, 400);
    }

    const { origin_lat, origin_lng, dest_lat, dest_lng } = body;
    if (!isValidCoord(origin_lat, origin_lng) || !isValidCoord(dest_lat, dest_lng)) {
      return jsonResponse(
        {
          error: "Invalid origin or destination coordinates.",
          code: "invalid_coordinates",
        },
        400,
      );
    }

    // 6. Call HeiGIT OpenRouteService with strict timeout
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), ORS_TIMEOUT_MS);
    let orsRes: Response;
    try {
      // OpenRouteService expects [longitude, latitude] ordering
      orsRes = await fetch(ORS_ENDPOINT, {
        method: "POST",
        headers: {
          Authorization: orsKey,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          coordinates: [
            [origin_lng, origin_lat],
            [dest_lng, dest_lat],
          ],
        }),
        signal: controller.signal,
      });
    } catch (fetchErr) {
      clearTimeout(timer);
      if (fetchErr instanceof DOMException && fetchErr.name === "AbortError") {
        return jsonResponse(
          {
            error: "Road routing request timed out. Please retry.",
            code: "routing_timeout",
          },
          504,
        );
      }
      return jsonResponse(
        {
          error: "Road routing service is temporarily unavailable.",
          code: "provider_unreachable",
        },
        502,
      );
    }
    clearTimeout(timer);

    if (!orsRes.ok) {
      // Safely parse provider error code without leaking secrets or raw payloads
      let orsCode: number | null = null;
      try {
        const parsed = await orsRes.json();
        orsCode = parsed?.error?.code ?? null;
      } catch {
        orsCode = null;
      }

      if (orsCode === 2010) {
        return jsonResponse(
          {
            error:
              "Road route unavailable. Please select a nearby accessible location.",
            code: "unroutable_location",
          },
          422,
        );
      }

      return jsonResponse(
        {
          error: "Unable to calculate road route right now. Please retry.",
          code: "routing_failed",
        },
        502,
      );
    }

    const data = await orsRes.json();
    const feature = data?.features?.[0];
    const summary = feature?.properties?.summary;
    const coords = (feature?.geometry?.coordinates ?? []) as [number, number][];

    const distanceKm =
      typeof summary?.distance === "number"
        ? Math.round((summary.distance / 1000) * 100) / 100
        : null;
    const durationMinutes =
      typeof summary?.duration === "number"
        ? Math.max(1, Math.round(summary.duration / 60))
        : null;

    if (distanceKm === null || durationMinutes === null) {
      return jsonResponse(
        {
          error: "Road route unavailable for the selected coordinates.",
          code: "unroutable_location",
        },
        422,
      );
    }

    return jsonResponse(
      {
        provider: "OpenRouteService",
        road_distance_km: distanceKm,
        estimated_duration_minutes: durationMinutes,
        route_geometry: coords.map(([lng, lat]) => ({ lat, lng })),
        calculated_at: new Date().toISOString(),
      },
      200,
    );
  } catch {
    return jsonResponse(
      { error: "Unexpected routing error. Please try again." },
      500,
    );
  }
});
