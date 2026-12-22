import { cleanTripStorage, type TripLifecycleStore } from "./trip_lifecycle.ts";

type Trip = { trip_id: string; title: string };
type Preview = { owned: Trip[]; joined: Trip[] };
export type AccountState =
  | ({ status: "preview" } & Preview)
  | { status: "changed" }
  | { status: "pending" | "ready"; jobs: string[] };

export interface AccountStore {
  inspect(): Promise<AccountState>;
  confirm(preview: Preview): Promise<AccountState>;
  files: TripLifecycleStore;
  deleteIdentity(): Promise<void>;
}

const uuid = /^[a-f\d]{8}-(?:[a-f\d]{4}-){3}[a-f\d]{12}$/i;

function trips(value: unknown, seen: Set<string>): Trip[] | undefined {
  if (!Array.isArray(value)) return;
  const result: Trip[] = [];
  for (const item of value) {
    if (
      typeof item?.trip_id !== "string" || !uuid.test(item.trip_id) ||
      typeof item.title !== "string" || Object.keys(item).length !== 2
    ) return;
    const id = item.trip_id.toLowerCase();
    if (seen.has(id)) return;
    seen.add(id);
    result.push({ trip_id: id, title: item.title });
  }
  return result;
}

function readPreview(value: Record<string, unknown>): Preview | undefined {
  const seen = new Set<string>();
  const owned = trips(value.owned, seen);
  const joined = trips(value.joined, seen);
  if (owned && joined) return { owned, joined };
}

export async function accountDeletion(
  user: { id: string; is_anonymous?: boolean },
  request: unknown,
  store: AccountStore,
): Promise<{ status: number; body: Record<string, unknown> }> {
  if (user.is_anonymous !== true || !uuid.test(user.id)) {
    return {
      status: 403,
      body: { error: "Nur für bestehende anonyme Konten." },
    };
  }
  const invalid = { status: 400, body: { error: "Ungültige Anfrage." } };
  if (!request || typeof request !== "object" || Array.isArray(request)) {
    return invalid;
  }
  const input = request as Record<string, unknown>;
  const account_id = user.id.toLowerCase();
  const reply = (status: "pending" | "deleted" | "changed") => ({
    status: 200,
    body: { account_id, status },
  });
  if (input.action === "preview") {
    if (Object.keys(input).length !== 1) return invalid;
    const state = await store.inspect();
    if (state.status === "ready" || state.status === "pending") {
      return reply("pending");
    }
    const snapshot = state.status === "preview" && readPreview(state);
    if (!snapshot) throw new Error("Invalid account preview");
    return {
      status: 200,
      body: { account_id, status: "preview", ...snapshot },
    };
  }

  if (
    (input.action !== "confirm" && input.action !== "resume") ||
    typeof input.account_id !== "string" || !uuid.test(input.account_id)
  ) {
    return invalid;
  }
  if (account_id !== input.account_id.toLowerCase()) {
    return reply("changed");
  }
  let state: AccountState;
  if (
    input.action === "confirm" && input.confirmed === true &&
    Object.keys(input).length === 5
  ) {
    const snapshot = readPreview(input);
    if (!snapshot) return invalid;
    state = await store.confirm(snapshot);
  } else if (input.action === "resume" && Object.keys(input).length === 2) {
    state = await store.inspect();
  } else {
    return invalid;
  }

  if (state.status === "changed" || state.status === "preview") {
    return reply("changed");
  }
  if (!Array.isArray(state.jobs)) throw new Error("Invalid account state");
  // Only process jobs selected by the authenticated account transaction.
  if (state.status === "pending") {
    for (const job of state.jobs.slice(0, 5)) {
      if (typeof job !== "string" || !uuid.test(job)) return reply("pending");
      await cleanTripStorage(job, store.files);
    }
    state = await store.inspect();
  }
  if (
    state.status !== "ready" || !Array.isArray(state.jobs) ||
    state.jobs.length !== 0
  ) {
    return reply("pending");
  }
  try {
    await store.deleteIdentity();
  } catch {
    // A storage dependency or timeout is not a deletion receipt.
    return reply("pending");
  }
  return reply("deleted");
}
