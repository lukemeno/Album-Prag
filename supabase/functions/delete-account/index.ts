import { clients, jsonHeaders, respond } from "../_shared/album.ts";
import {
  accountDeletion,
  type AccountState,
} from "../_shared/account_deletion.ts";
import { supabaseTripStore } from "../_shared/trip_lifecycle.ts";

Deno.serve(async (request) => {
  if (request.method !== "POST") return new Response(null, { status: 405 });
  try {
    const { user, admin } = await clients(request);
    const state = async (
      name: string,
      lists?: Record<string, unknown>,
    ): Promise<AccountState> => {
      const { data, error } = await admin.rpc(name, {
        ...lists,
        p_user_id: user.id,
      });
      if (error) throw error;
      return data as AccountState;
    };
    const result = await accountDeletion(
      user,
      await request.json().catch(() => null),
      {
        inspect: () => state("album_account_preview"),
        confirm: ({ owned, joined }) =>
          state("album_account_confirm", { p_owned: owned, p_joined: joined }),
        files: supabaseTripStore(admin),
        async deleteIdentity() {
          const { data, error } = await admin.auth.admin.deleteUser(user.id);
          if (error || data?.user?.id !== user.id) {
            throw new Error("Missing deletion receipt");
          }
        },
      },
    );
    return new Response(JSON.stringify(result.body), {
      status: result.status,
      headers: { ...jsonHeaders, "Cache-Control": "no-store" },
    });
  } catch (error) {
    return respond(error);
  }
});
