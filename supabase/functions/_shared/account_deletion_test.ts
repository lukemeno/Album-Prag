import { deepStrictEqual as equal, rejects } from "node:assert/strict";
import {
  accountDeletion,
  type AccountState,
  type AccountStore,
} from "./account_deletion.ts";

const user = { id: "20ad3960-8282-4077-a707-cbb8c20333ea", is_anonymous: true };
const owned = [{
  trip_id: "c5740e74-5606-4cee-afa2-914261a4cc57",
  title: "Berlin",
}];
const joined = [{
  trip_id: "191b4951-0f65-4158-a741-bd7261732e8e",
  title: "Boston",
}];
const preview = { action: "preview" };
const confirm = {
  action: "confirm",
  account_id: user.id,
  confirmed: true,
  owned,
  joined,
};
const resume = { action: "resume", account_id: user.id };
const job = "e8f53669-192d-46fe-a3a1-c90c8b74ddb1";
const initial: AccountState = { status: "preview", owned, joined };
const pending: AccountState = { status: "pending", jobs: [job] };
const ready: AccountState = { status: "ready", jobs: [] };

function fixture(state: AccountState = initial) {
  const calls: string[] = [];
  const store: AccountStore = {
    inspect() {
      calls.push("inspect");
      return Promise.resolve(state);
    },
    confirm(snapshot) {
      calls.push("confirm");
      equal(snapshot, { owned, joined });
      state = pending;
      return Promise.resolve(state);
    },
    files: {
      begin() {
        throw new Error("Unexpected independent trip deletion");
      },
      batch(id) {
        calls.push("batch");
        equal(id, job);
        state = ready;
        return Promise.resolve({ status: "complete" });
      },
      removeFiles() {
        throw new Error("Unexpected storage paths");
      },
    },
    deleteIdentity() {
      calls.push("delete");
      return Promise.resolve();
    },
  };
  return {
    calls,
    store,
    run: (input: unknown) => accountDeletion(user, input, store),
  };
}

Deno.test("Preview lists both groups and never completes an earlier deletion", async () => {
  const { calls, run } = fixture();
  equal((await run(preview)).body, { ...initial, account_id: user.id });
  equal(calls, ["inspect"]);
  for (const state of [ready, pending]) {
    const x = fixture(state);
    equal((await x.run(preview)).body, {
      status: "pending",
      account_id: user.id,
    });
    equal(x.calls, ["inspect"]);
  }
});

Deno.test("Invalid or unconfirmed lists and caller-supplied IDs cannot trigger writes", async () => {
  const { store, calls, run } = fixture();
  for (
    const bad of [
      null,
      {},
      { ...confirm, confirmed: false },
      { ...confirm, owned: null },
      { ...confirm, joined: owned },
      { ...confirm, user_id: user.id },
      { ...resume, jobs: [job] },
      { ...confirm, owned: [{ trip_id: "bad", title: "" }] },
      { ...confirm, joined: [{}] },
    ]
  ) {
    equal((await run(bad)).status, 400);
  }
  equal(
    (await accountDeletion(
      { id: user.id, is_anonymous: false },
      confirm,
      store,
    )).status,
    403,
  );
  equal((await accountDeletion({ id: user.id }, confirm, store)).status, 403);
  equal((await run({ ...confirm, account_id: job })).body.status, "changed");
  equal(calls, []);
});

Deno.test("Changed ownership or resume without a previous confirmation requires a new preview", async () => {
  const { calls, store, run } = fixture();
  store.confirm = () => Promise.resolve({ status: "changed" });
  equal((await run(confirm)).body.status, "changed");
  equal((await run(resume)).body.status, "changed");
  equal(calls, ["inspect"]);
});

Deno.test("Confirmation checks both lists, only the server receipt permits identity deletion", async () => {
  const { calls, run } = fixture();
  const result = await run({
    ...confirm,
    account_id: user.id.toUpperCase(),
    owned: [{ ...owned[0], trip_id: owned[0].trip_id.toUpperCase() }],
  });
  equal(result.body, { status: "deleted", account_id: user.id });
  equal(calls, ["confirm", "batch", "inspect", "delete"]);
});

Deno.test("Storage failure keeps the session available for a deliberate retry", async () => {
  const { store, calls, run } = fixture();
  const working = store.files.batch;
  store.files.batch = () => Promise.reject(new Error("offline"));
  equal((await run(confirm)).body, { status: "pending", account_id: user.id });
  equal(calls, ["confirm", "inspect"]);
  store.files.batch = working;
  equal((await run(resume)).body.status, "deleted");
  equal(calls, ["confirm", "inspect", "inspect", "batch", "inspect", "delete"]);
});

Deno.test("Unconfirmed Auth deletion and inconsistent receipts stay pending", async () => {
  const x = fixture(ready);
  x.store.deleteIdentity = () => Promise.reject(new Error("dependency"));
  equal((await x.run(resume)).body.status, "pending");
  const y = fixture({ status: "ready", jobs: [job] });
  equal((await y.run(resume)).body.status, "pending");
  equal(y.calls, ["inspect"]);
  y.store.inspect = () => Promise.reject(new Error("interrupted"));
  await rejects(y.run(resume));
});

Deno.test("An explicitly confirmed empty account skips file cleanup", async () => {
  const { run, calls, store } = fixture();
  store.confirm = (snapshot) => {
    equal(snapshot, { owned: [], joined: [] });
    return Promise.resolve(ready);
  };
  equal(
    (await run({ ...confirm, owned: [], joined: [] })).body.status,
    "deleted",
  );
  equal(calls, ["delete"]);
});
