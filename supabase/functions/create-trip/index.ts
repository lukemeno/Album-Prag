import { clients, hashToken, jsonHeaders, randomToken, respond } from "../_shared/album.ts";

function isAccountUnavailable(error: unknown): boolean {
  if (!error || typeof error !== "object") return false;
  const err = error as { code?: unknown; message?: unknown };
  return err.code === "42501" || (typeof err.message === "string" && err.message.includes("ALBUM_ACCOUNT_UNAVAILABLE"));
}

Deno.serve(async request => {
  if (request.method !== "POST") return new Response(null, { status: 405 });
  try {
    const { user, admin } = await clients(request);
    const inviteToken = randomToken();
    const { data, error } = await admin.rpc("create_trip_for_user", {
      target_user_id: user.id,
      token_hash: await hashToken(inviteToken),
    });
    if (error) {
      if (isAccountUnavailable(error)) {
        return new Response(JSON.stringify({ error: "Konto ist nicht verfügbar", code: "account_unavailable" }), { status: 403, headers: jsonHeaders });
      }
      throw error;
    }
    return new Response(JSON.stringify({ trip_id: data, invite_token: inviteToken }), { headers: jsonHeaders });
  } catch (error) { return respond(error); }
});
