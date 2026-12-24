import assert from "node:assert/strict";
import { accountDeletion, type AccountState } from "../../functions/_shared/account_deletion.ts";
import { supabaseTripStore } from "../../functions/_shared/trip_lifecycle.ts";

const [socket, psql] = Deno.args;
assert.match(socket, /^\/tmp\/album-account\.[a-zA-Z0-9]{6}$/);
const sql = (statement: string) => {
  const result = new Deno.Command(psql, {
    clearEnv: true,
    args: [
      "-XqAt",
      "-h",
      socket,
      "-p",
      "54398",
      "-U",
      "postgres",
      "-d",
      "postgres",
      "-v",
      "ON_ERROR_STOP=1",
      "-c",
      statement,
    ],
  }).outputSync();
  assert.equal(result.code, 0, new TextDecoder().decode(result.stderr));
  return new TextDecoder().decode(result.stdout).trim();
};
const quote = (s: string) => "'" + s.replaceAll("'", "''") + "'";
const service = (call: string) => sql("set role service_role; select public." + call);
const actor = crypto.randomUUID(), other = crypto.randomUUID();
sql(`insert into auth.users(id) values ('${actor}'),('${other}')`);
const create = (user: string, title: string) => {
  const id = service(`create_trip_for_user('${user}',${quote(title)})`);
  sql(`update public.trips set payload=jsonb_build_object('title',${quote(title)}) where id='${id}'`);
  return { trip_id: id, title };
};
const own = create(actor, "L'Aquila"), guest = create(other, "Wien");
assert.equal(service(`join_trip_for_user('${actor}','Wien')`), guest.trip_id);
assert.equal(service(`join_trip_for_user('${other}',${quote(own.title)})`), own.trip_id);

// Mirror the two account callbacks of delete-account. Each query opens a
// separate connection. The only simulated services are Storage and Auth.
function request(body: unknown, interrupt = false) {
  const inspect = (): AccountState => JSON.parse(service(`album_account_preview(p_user_id => '${actor}')`));
  return accountDeletion({ id: actor, is_anonymous: true }, body, {
    inspect: () => Promise.resolve(inspect()),
    confirm({ owned, joined }) {
      return Promise.resolve(JSON.parse(service(`album_account_confirm(p_user_id => '${actor}',
        p_owned => ${quote(JSON.stringify(owned))}::jsonb, p_joined => ${
        quote(JSON.stringify(joined))
      }::jsonb)`)));
    },
    files: supabaseTripStore({
      rpc(name, { p_job_id }) {
        assert.equal(name, "album_trip_cleanup_batch");
        return Promise.resolve({
          data: JSON.parse(service(`album_trip_cleanup_batch(p_job_id => ${quote(p_job_id)})`)),
          error: null,
        });
      },
      storage: {
        from: (bucket) => ({
          remove(paths) {
            if (interrupt && bucket === "trip-images") return Promise.resolve({ error: "simulated outage" });
            sql(
              `delete from storage.objects where bucket_id=${quote(bucket)} and name in (${
                paths.map(quote)
              })`,
            );
            return Promise.resolve({ error: null });
          },
        }),
      },
    }),
    deleteIdentity() {
      assert.deepEqual(inspect(), { status: "ready", jobs: [] });
      assert.equal(sql(`delete from auth.users where id='${actor}' returning id`), actor);
      return Promise.resolve();
    },
  });
}

const preview = async () => (await request({ action: "preview" })).body;
const confirm = ({ owned, joined }: Record<string, unknown>, interrupt = false) =>
  request({ action: "confirm", account_id: actor, confirmed: true, owned, joined }, interrupt);
const first = await preview();
assert.deepEqual(first, { status: "preview", account_id: actor, owned: [own], joined: [guest] });
const next = create(actor, "Bern");
assert.equal((await confirm(first)).body.status, "changed");
const current = await preview();
assert.deepEqual(current.owned, [own, next].sort((a, b) => a.trip_id.localeCompare(b.trip_id)));
assert.deepEqual(current.joined, [guest]);

const kept = `${guest.trip_id}/${actor}/keep.jpg`;
sql(`insert into storage.objects(bucket_id,name) values
  ('trip-files','${own.trip_id}/file'),('trip-images','${own.trip_id}/image'),
  ('trip-album','${next.trip_id}/photo'),('trip-album','${kept}')`);
const remaining = () =>
  sql(`select name from storage.objects where split_part(name,'/',1)
  in ('${own.trip_id}','${next.trip_id}','${guest.trip_id}') order by name`).split("\n");
assert.equal((await confirm(current, true)).body.status, "pending");
assert.deepEqual(remaining(), [kept, `${own.trip_id}/image`].sort());
assert.equal(sql(`select id from auth.users where id='${actor}'`), actor);
assert.equal((await preview()).status, "pending");
assert.deepEqual(await request({ action: "resume", account_id: actor }), {
  status: 200,
  body: { status: "deleted", account_id: actor },
});
assert.deepEqual(remaining(), [kept]);
assert.equal(sql(`select id from auth.users where id in ('${actor}','${other}')`), other);
assert.equal(
  sql(`select id from public.trips where id in ('${own.trip_id}','${next.trip_id}','${guest.trip_id}')`),
  guest.trip_id,
);
assert.equal(
  sql(`select user_id,role from public.trip_members where trip_id='${guest.trip_id}'`),
  other + "|owner",
);
assert.equal(sql(`select count(*) from trip_cleanup_private.jobs where requested_by='${actor}'`), "0");
console.log(
  "ok: accountDeletion + supabaseTripStore + SQL, changed list, Storage retry, foreign trip retained",
);
