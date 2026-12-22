export const TRIP_BUCKETS = ["trip-files", "trip-images", "trip-album"] as const;
export type TripAction = "delete" | "leave";
type Outcome = { status: "deleted" | "gone" | "left" | "forbidden" | "owner_required"; job?: string };
type CleanupBatch = { status: "complete" | "missing" | "blocked" } |
  { status: "pending"; trip: string; objects: { bucket_id: string; name: string }[] };

export interface TripLifecycleStore {
  begin(action: TripAction, tripID: string, userID: string): Promise<Outcome>;
  batch(job: string): Promise<CleanupBatch>;
  removeFiles(bucket: string, paths: string[]): Promise<void>;
}

export interface TripLifecycleResult {
  status: number;
  body: Record<string, unknown>;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function handleTripLifecycle(action: TripAction, tripID: string, userID: string,
                                          store: TripLifecycleStore): Promise<TripLifecycleResult> {
  if (!UUID.test(tripID)) return { status: 400, body: { error: "Ungültige Reise" } };
  const { status, job } = await store.begin(action, tripID.toLowerCase(), userID);
  switch (status) {
    case "forbidden":
      return { status: 403, body: { error: "Keine Berechtigung für diese Reise" } };
    case "owner_required":
      return { status: 409, body: { error: "Als Besitzer kannst du die Reise nur löschen" } };
    case "left":
      return { status: 200, body: { status } };
    case "gone":
    case "deleted": {
      if (!job && status === "gone") return { status: 200, body: { status } };
      const storageCleanup = job ? await cleanTripStorage(job, store) : "incomplete";
      return { status: 200, body: { status, storageCleanup } };
    }
    default:
      throw new Error("Invalid lifecycle response");
  }
}

// A bounded pass can finish up to 500 objects. The final read confirms deletion
// or leaves the job for the next pass. Callers never supply storage paths.
export async function cleanTripStorage(job: string, store: TripLifecycleStore): Promise<"complete" | "incomplete"> {
  try {
    for (let page = 0; page <= 5; page++) {
      const batch = await store.batch(job);
      if (batch.status === "complete") return "complete";
      if (batch.status !== "pending" || page === 5 || !UUID.test(batch.trip) ||
          batch.objects.length === 0 || batch.objects.length > 100) return "incomplete";
      const paths = new Map<string, string[]>();
      for (const { bucket_id, name } of batch.objects) {
        if (!TRIP_BUCKETS.some(bucket => bucket === bucket_id) ||
            !name.toLowerCase().startsWith(batch.trip.toLowerCase() + "/")) return "incomplete";
        const group = paths.get(bucket_id) ?? [];
        group.push(name);
        paths.set(bucket_id, group);
      }
      for (const [bucket, names] of paths) await store.removeFiles(bucket, names);
    }
  } catch {
    // No acknowledgement on errors. Keep file names, user IDs and service
    // responses out of logs and out of the public JSON response.
    return "incomplete";
  }
  return "incomplete";
}

interface Admin {
  rpc(name: string, params: Record<string, string>): PromiseLike<{ data: unknown; error: unknown }>;
  storage: { from(bucket: string): { remove(paths: string[]): PromiseLike<{ error: unknown }> } };
}

export function supabaseTripStore(admin: Admin): TripLifecycleStore {
  return {
    async begin(action, tripID, userID) {
      const { data, error } = await admin.rpc("album_trip_lifecycle", {
        p_action: action, p_trip_id: tripID, p_user_id: userID,
      });
      if (error) throw error;
      return data as Outcome;
    },
    async batch(job) {
      const { data, error } = await admin.rpc("album_trip_cleanup_batch", { p_job_id: job });
      if (error) throw error;
      return data as CleanupBatch;
    },
    async removeFiles(bucket, paths) {
      const { error } = await admin.storage.from(bucket).remove(paths);
      if (error) throw error;
    },
  };
}

export async function retryTripCleanups(admin: Admin) {
  const { data, error } = await admin.rpc("album_trip_cleanup_pending", {});
  if (error) throw error;
  if (!Array.isArray(data)) throw new Error("Invalid cleanup queue");
  const store = supabaseTripStore(admin);
  let complete = 0;
  for (const { job_id } of data) {
    if (await cleanTripStorage(job_id, store) === "complete") complete++;
  }
  return { complete, incomplete: data.length - complete };
}
