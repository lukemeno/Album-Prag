import { clients, hashToken, jsonHeaders, respond } from "../_shared/album.ts";

function isAccountUnavailable(error: unknown): boolean {
  if (!error || typeof error !== "object") return false;
  const err = error as { code?: unknown; message?: unknown };
  return err.code === "42501" || (typeof err.message === "string" && err.message.includes("ALBUM_ACCOUNT_UNAVAILABLE"));
}

Deno.serve(async request => {
  if (request.method !== "POST") return new Response(null, { status: 405 });
  try {
    const { user, admin } = await clients(request);
    let body: Record<string, unknown>;
    try {
      const parsed: unknown = await request.json();
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
        return new Response(JSON.stringify({ error: "Ungültige Einladung" }), { status: 400, headers: jsonHeaders });
      }
      body = parsed as Record<string, unknown>;
    } catch {
      return new Response(JSON.stringify({ error: "Ungültiges JSON" }), { status: 400, headers: jsonHeaders });
    }
    const token = typeof body.invite_token === "string" ? body.invite_token : "";
    if (token.length < 32) return new Response(JSON.stringify({ error: "Ungültige Einladung" }), { status: 400, headers: jsonHeaders });
    const { data, error } = await admin.rpc("join_trip_for_user", {
      target_user_id: user.id,
      token_hash: await hashToken(token),
    });
    if (error) {
      if (isAccountUnavailable(error)) {
        return new Response(JSON.stringify({ error: "Konto ist nicht verfügbar", code: "account_unavailable" }), { status: 403, headers: jsonHeaders });
      }
      throw error;
    }
    if (!data) return new Response(JSON.stringify({ error: "Einladung ungültig oder abgelaufen" }), { status: 404, headers: jsonHeaders });
    return new Response(JSON.stringify({ trip_id: data }), { headers: jsonHeaders });
  } catch (error) { return respond(error); }
});
