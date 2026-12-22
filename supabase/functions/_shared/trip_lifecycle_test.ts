import { deepStrictEqual as assertEquals } from "node:assert/strict";
import { cleanTripStorage, handleTripLifecycle, retryTripCleanups, supabaseTripStore, type TripLifecycleStore, TRIP_BUCKETS } from "./trip_lifecycle.ts";

const TRIP = "8b0a6d8e-4c1f-4b7e-9d2a-1f3c5e7a9b11";
const OWNER = "owner-user";
const MEMBER = "member-user";
const STRANGER = "stranger-user";

function fakeStore(options: { failStorage?: boolean } = {}) {
  const members = new Map<string, "owner" | "member">([[OWNER, "owner"], [MEMBER, "member"]]);
  let tripExists = true;
  const files = new Map<string, string[]>(TRIP_BUCKETS.map(bucket => [bucket, [`${TRIP}/a.jpg`, `${TRIP}/${OWNER}/b.jpg`]]));
  let pending = false;
  const store: TripLifecycleStore = {
    begin(action, trip, user) {
      assertEquals(trip, TRIP);
      if (!tripExists) return Promise.resolve({ status: "gone", job: pending && user === OWNER ? "queued" : undefined });
      const role = members.get(user);
      if (!role || action === "delete" && role !== "owner") return Promise.resolve({ status: "forbidden" });
      if (action === "leave" && role === "member") {
        members.delete(user);
        return Promise.resolve({ status: "left" });
      }
      if (action === "leave" && members.size > 1) return Promise.resolve({ status: "owner_required" });
      tripExists = false;
      members.clear();
      pending = true;
      return Promise.resolve({ status: "deleted", job: "queued" });
    },
    batch(job) {
      assertEquals(job, "queued");
      if (!pending) return Promise.resolve({ status: "missing" });
      const objects = [...files].flatMap(([bucket_id, names]) => names.map(name => ({ bucket_id, name }))).slice(0, 100);
      if (objects.length) return Promise.resolve({ status: "pending", trip: TRIP, objects });
      pending = false;
      return Promise.resolve({ status: "complete" });
    },
    removeFiles: (bucket, paths) => {
      if (options.failStorage) return Promise.reject(new Error("storage down"));
      files.set(bucket, (files.get(bucket) ?? []).filter(path => !paths.includes(path)));
      return Promise.resolve();
    },
  };
  return { store, members, files, isTripGone: () => !tripExists };
}

Deno.test("invalid trip id is rejected", async () => {
  const { store } = fakeStore();
  assertEquals((await handleTripLifecycle("delete", "kein-uuid", OWNER, store)).status, 400);
});

Deno.test("stranger can neither delete nor leave", async () => {
  const { store, isTripGone } = fakeStore();
  assertEquals((await handleTripLifecycle("delete", TRIP, STRANGER, store)).status, 403);
  assertEquals((await handleTripLifecycle("leave", TRIP, STRANGER, store)).status, 403);
  assertEquals(isTripGone(), false);
});

Deno.test("member cannot delete the trip for everyone", async () => {
  const { store, isTripGone } = fakeStore();
  assertEquals((await handleTripLifecycle("delete", TRIP, MEMBER, store)).status, 403);
  assertEquals(isTripGone(), false);
});

Deno.test("member leaves and only loses their own membership", async () => {
  const { store, members, isTripGone } = fakeStore();
  const result = await handleTripLifecycle("leave", TRIP, MEMBER, store);
  assertEquals(result.status, 200);
  assertEquals(members.has(MEMBER), false);
  assertEquals(members.has(OWNER), true);
  assertEquals(isTripGone(), false);
});

Deno.test("owner cannot leave while others remain", async () => {
  const { store, members } = fakeStore();
  assertEquals((await handleTripLifecycle("leave", TRIP, OWNER, store)).status, 409);
  assertEquals(members.has(OWNER), true);
});

Deno.test("owner as last member leaving deletes the trip", async () => {
  const { store, members, isTripGone } = fakeStore();
  members.delete(MEMBER);
  assertEquals((await handleTripLifecycle("leave", TRIP, OWNER, store)).status, 200);
  assertEquals(isTripGone(), true);
});

Deno.test("owner delete removes the trip and every stored file", async () => {
  const { store, files, isTripGone } = fakeStore();
  const result = await handleTripLifecycle("delete", TRIP, OWNER, store);
  assertEquals(result.status, 200);
  assertEquals(result.body.status, "deleted");
  assertEquals(isTripGone(), true);
  for (const bucket of TRIP_BUCKETS) assertEquals(files.get(bucket), []);
});

Deno.test("repeating a delete after success answers gone, not an error", async () => {
  const { store } = fakeStore();
  await handleTripLifecycle("delete", TRIP, OWNER, store);
  const again = await handleTripLifecycle("delete", TRIP, OWNER, store);
  assertEquals(again.status, 200);
  assertEquals(again.body.status, "gone");
});

Deno.test("delete removes files stored under either case of the trip id", async () => {
  const { store, files } = fakeStore();
  const upper = TRIP.toUpperCase();
  files.set("trip-images", [`${upper}/x/1.jpg`]);
  files.set("trip-files", [`${upper}/doc.pdf`]);
  files.set("trip-album", [`${TRIP}/${OWNER}/2.jpg`]);
  const result = await handleTripLifecycle("delete", upper, OWNER, store);
  assertEquals(result.status, 200);
  for (const bucket of TRIP_BUCKETS) assertEquals(files.get(bucket), [], bucket);
});

Deno.test("storage failure still deletes the trip and reports leftovers", async () => {
  const { store, isTripGone } = fakeStore({ failStorage: true });
  const result = await handleTripLifecycle("delete", TRIP, OWNER, store);
  assertEquals(result.status, 200);
  assertEquals(isTripGone(), true);
  assertEquals(result.body.storageCleanup, "incomplete");
});

Deno.test("only the deleting owner can retry a partial cleanup after trip deletion", async () => {
  const options = { failStorage: true };
  const { store, files } = fakeStore(options);
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body, { status: "deleted", storageCleanup: "incomplete" });
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body, { status: "gone", storageCleanup: "incomplete" });
  options.failStorage = false;
  for (const actor of [MEMBER, STRANGER]) {
    assertEquals((await handleTripLifecycle("delete", TRIP, actor, store)).body, { status: "gone" });
    assertEquals(files.get("trip-images")?.length, 2);
  }
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body, { status: "gone", storageCleanup: "complete" });
  for (const bucket of TRIP_BUCKETS) assertEquals(files.get(bucket), []);
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body, { status: "gone" });
});

Deno.test("bounded cleanup resumes after more than 500 files", async () => {
  const { store, files } = fakeStore();
  files.set("trip-files", Array.from({ length: 501 }, (_, i) => TRIP + "/" + i + ".pdf"));
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body.storageCleanup, "incomplete");
  assertEquals(files.get("trip-files")?.length, 1);
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body.storageCleanup, "complete");
});

Deno.test("a silent partial removal never reports completion", async () => {
  const { store } = fakeStore();
  store.removeFiles = () => Promise.resolve();
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body.storageCleanup, "incomplete");
});

Deno.test("foreign paths or buckets are never sent to Storage", async () => {
  for (const [bucket, name] of [["other", TRIP + "/a"], ["trip-images", TRIP + "-other/a"]]) {
    const { store } = fakeStore();
    let removed = false;
    store.batch = () => Promise.resolve({ status: "pending", trip: TRIP, objects: [{ bucket_id: bucket, name }] });
    store.removeFiles = () => { removed = true; return Promise.resolve(); };
    assertEquals(await cleanTripStorage("queued", store), "incomplete");
    assertEquals(removed, false);
  }
});

Deno.test("RPC adapter uses the authenticated actor and does not expose job keys", async () => {
  const calls: string[] = [];
  const store = supabaseTripStore({
    rpc(name, args) {
      calls.push(name);
      if (name === "album_trip_lifecycle") {
        assertEquals(args, { p_user_id: OWNER, p_trip_id: TRIP, p_action: "delete" });
        return Promise.resolve({ data: { status: "deleted", job: "private" }, error: null });
      }
      assertEquals(args, { p_job_id: "private" });
      return Promise.resolve({ data: null, error: "RPC unavailable" });
    },
    storage: { from: () => { throw new Error("unexpected storage call"); } },
  });
  assertEquals((await handleTripLifecycle("delete", TRIP, OWNER, store)).body, { status: "deleted", storageCleanup: "incomplete" });
  assertEquals(calls, ["album_trip_lifecycle", "album_trip_cleanup_batch"]);
});

Deno.test("maintenance pass works without user session and counts only verified jobs", async () => {
  let removed = false;
  const counts = await retryTripCleanups({
    rpc(name, args) {
      const data = name === "album_trip_cleanup_pending" ? [{ job_id: "one" }, { job_id: "two" }]
        : args.p_job_id === "two" ? { status: "blocked" }
        : removed ? { status: "complete" }
        : { status: "pending", trip: TRIP, objects: [{ bucket_id: "trip-files", name: TRIP + "/a.pdf" }] };
      return Promise.resolve({ data, error: null });
    },
    storage: {
      from(bucket) {
        assertEquals(bucket, "trip-files");
        return { remove(paths) {
          assertEquals(paths, [TRIP + "/a.pdf"]);
          removed = true;
          return Promise.resolve({ error: null });
        } };
      },
    },
  });
  assertEquals(counts, { complete: 1, incomplete: 1 });
  assertEquals(removed, true);
});
