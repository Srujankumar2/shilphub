// ShilpHub — Secure Road Routing Edge Function (OpenRouteService)
// ============================================================================
// Keeps OPENROUTESERVICE_API_KEY strictly on the server. Never embed private
// routing keys inside Flutter Web or Android clients.
//
// Deploy to staging:
//   supabase secrets set OPENROUTESERVICE_API_KEY=<your-key> --project-ref apmdfqjbyujecrvvyvco
//   supabase functions deploy calculate-route --project-ref apmdfqjbyujecrvvyvco
// ============================================================================

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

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

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Require an authenticated Supabase user session
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Authorization required." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: userData, error: userErr } = await supabase.auth.getUser();
    if (userErr || !userData.user) {
      return new Response(
        JSON.stringify({ error: "Invalid or expired session." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const orsKey = Deno.env.get("OPENROUTESERVICE_API_KEY");
    if (!orsKey) {
      return new Response(
        JSON.stringify({
          error:
            "Road routing provider is not configured on this server (OPENROUTESERVICE_API_KEY missing).",
          configured: false,
        }),
        { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const body = await req.json();
    const { origin_lat, origin_lng, dest_lat, dest_lng } = body;
    if (!isValidCoord(origin_lat, origin_lng) || !isValidCoord(dest_lat, dest_lng)) {
      return new Response(
        JSON.stringify({ error: "Invalid origin or destination coordinates." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // OpenRouteService expects [longitude, latitude] ordering
    const orsUrl =
      "https://api.heigit.org/openrouteservice/v2/directions/driving-car/geojson";
    const orsRes = await fetch(orsUrl, {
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
    });

    if (!orsRes.ok) {
      const errText = await orsRes.text();
      return new Response(
        JSON.stringify({ error: "OpenRouteService error", detail: errText }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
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

    return new Response(
      JSON.stringify({
        provider: "OpenRouteService",
        road_distance_km: distanceKm,
        estimated_duration_minutes: durationMinutes,
        route_geometry: coords.map(([lng, lat]) => ({ lat, lng })),
        calculated_at: new Date().toISOString(),
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
