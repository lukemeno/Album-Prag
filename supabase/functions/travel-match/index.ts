// Travel Match: Gäste-Abstimmung. Deploy: `supabase functions deploy travel-match --no-verify-jwt`
// (Gäste haben kein Konto, daher kein JWT-Zwang; `owner.*` prüft das Nutzer-JWT selbst.)
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { clients, hashToken, jsonHeaders, randomToken } from "../_shared/album.ts";
import { handleTravelMatch, MAX_BODY_BYTES, type TravelMatchStore } from "../_shared/travel_match.ts";
import { renderGuestHtml } from "../_shared/travel_match_guest_html.ts";

const origin = Deno.env.get("TRAVEL_MATCH_ALLOWED_ORIGIN") ?? "https://lukemeno.github.io";
const cors = {
  "Access-Control-Allow-Origin": origin,
  "Access-Control-Allow-Headers": "authorization, content-type, apikey",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Vary": "Origin",
};
const withCors = (response: Response) => {
  for (const [key, value] of Object.entries(cors)) response.headers.set(key, value);
  return response;
};

function store(): TravelMatchStore {
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const rpc = async (name: string, args: Record<string, unknown>) => {
    const { data, error } = await admin.rpc(name, args);
    if (error) throw { code: error.code, message: error.message };
    return data;
  };
  return {
    create: a => rpc("travel_match_create", {
      p_owner: a.owner, p_trip: a.trip, p_title: a.title, p_token_hash: a.tokenHash, p_expires_at: a.expiresAt,
      p_max_voters: a.maxVoters, p_show_address: a.showAddress, p_candidates: a.candidates,
    }) as Promise<string>,
    guestView: (t, v) => rpc("travel_match_guest_view", { p_token_hash: t, p_voter_hash: v }),
    guestVote: (t, v, n, votes) => rpc("travel_match_guest_vote", { p_token_hash: t, p_voter_hash: v, p_name: n, p_votes: votes }),
    ownerResults: (o, s) => rpc("travel_match_owner_results", { p_owner: o, p_session: s }),
    ownerRevoke: async (o, s) => (await rpc("travel_match_owner_revoke", { p_owner: o, p_session: s })) === true,
    ownerList: (o, t) => rpc("travel_match_owner_list", { p_owner: o, p_trip: t }),
  };
}

/// Öffentliche Adresse dieser Funktion, wie sie ein Gast erreicht (nicht die interne Gateway-Adresse).
function apiBase(): string {
  return Deno.env.get("TRAVEL_MATCH_PUBLIC_API_URL") ?? `${Deno.env.get("SUPABASE_URL")}/functions/v1/travel-match`;
}

Deno.serve(async request => {
  if (request.method === "OPTIONS") return withCors(new Response(null, { status: 204 }));
  if (request.method === "GET") {
    // Supabase schreibt text/html auf der Standard-Domain zu text/plain um. Als Seite funktioniert das nur mit eigener
    // Domain; sonst die statische Seite aus supabase/travel-match/ verwenden.
    return withCors(new Response(renderGuestHtml(apiBase()), {
      headers: {
        "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store", "Referrer-Policy": "no-referrer",
        "X-Content-Type-Options": "nosniff", "X-Frame-Options": "DENY",
      },
    }));
  }
  if (request.method !== "POST") return withCors(new Response(null, { status: 405 }));
  try {
    const raw = await request.text();
    if (new TextEncoder().encode(raw).length > MAX_BODY_BYTES) {
      return withCors(new Response(JSON.stringify({ error: "Zu groß" }), { status: 413, headers: jsonHeaders }));
    }
    let body: unknown;
    try { body = JSON.parse(raw); } catch { body = null; }
    let userID: string | null = null;
    const result = await handleTravelMatch(body, {
      store: store(), hash: hashToken, randomToken, now: () => new Date(),
      userID: async () => {
        try { userID = (await clients(request)).user.id; } catch { userID = null; }
        return userID;
      },
    });
    return withCors(new Response(JSON.stringify(result.body), {
      status: result.status, headers: { ...jsonHeaders, "Cache-Control": "no-store" },
    }));
  } catch {
    return withCors(new Response(JSON.stringify({ error: "Serverfehler" }), { status: 500, headers: jsonHeaders }));
  }
});
