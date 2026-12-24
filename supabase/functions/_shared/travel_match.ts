// Travel Match: Anfragen der Gäste-Abstimmung. Reine Logik ohne Netz und Datenbank; `index.ts` verdrahtet sie.

export interface TravelMatchResult {
  status: number;
  body: Record<string, unknown>;
}

export interface TravelMatchCandidate {
  id: string;
  title: string;
  category?: string;
  address?: string;
}

/// Was die Datenbank-Funktionen aus der Migration anbieten. Fehler tragen den SQLSTATE in `code`.
export interface TravelMatchStore {
  create(args: {
    owner: string; trip: string | null; title: string; tokenHash: string; expiresAt: string;
    maxVoters: number; showAddress: boolean; candidates: TravelMatchCandidate[];
  }): Promise<string>;
  guestView(tokenHash: string, voterHash: string | null): Promise<unknown | null>;
  guestVote(tokenHash: string, voterHash: string, name: string, votes: Record<string, boolean | null>): Promise<unknown>;
  ownerResults(owner: string, session: string): Promise<unknown>;
  ownerRevoke(owner: string, session: string): Promise<boolean>;
  ownerList(owner: string, trip: string | null): Promise<unknown>;
}

export interface TravelMatchDeps {
  store: TravelMatchStore;
  hash(value: string): Promise<string>;
  randomToken(): string;
  now(): Date;
  /// Nutzer-ID der Anfrage, oder null ohne gültige Anmeldung. Wird nur für `owner.*` abgefragt.
  userID(): Promise<string | null>;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const SECRET = /^[A-Za-z0-9_-]{22,128}$/;
export const MAX_BODY_BYTES = 32 * 1024;

const fail = (status: number, error: string): TravelMatchResult => ({ status, body: { error } });

const DB_ERRORS: Record<string, [number, string]> = {
  "42501": [403, "Nicht erlaubt"],
  "22023": [400, "Ungültige Eingabe"],
  "54000": [429, "Limit erreicht"],
  "55000": [410, "Diese Abstimmung ist beendet"],
  "P0002": [404, "Nicht gefunden"],
};

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function text(value: unknown, max: number): string | null {
  return typeof value === "string" && value.length <= max ? value : null;
}

function integer(value: unknown, min: number, max: number, fallback: number): number | null {
  if (value === undefined || value === null) return fallback;
  return typeof value === "number" && Number.isInteger(value) && value >= min && value <= max ? value : null;
}

export async function handleTravelMatch(body: unknown, deps: TravelMatchDeps): Promise<TravelMatchResult> {
  if (!isRecord(body) || typeof body.action !== "string") return fail(400, "Ungültige Eingabe");
  try {
    switch (body.action) {
      case "guest.view": return await guestView(body, deps);
      case "guest.vote": return await guestVote(body, deps);
      case "owner.create":
      case "owner.results":
      case "owner.revoke":
      case "owner.list": {
        const user = await deps.userID();
        if (!user) return fail(401, "Nicht angemeldet");
        return await owner(body.action, body, user, deps);
      }
      default: return fail(400, "Unbekannte Aktion");
    }
  } catch (error) {
    const code = isRecord(error) && typeof error.code === "string" ? error.code : "";
    const mapped = DB_ERRORS[code];
    return mapped ? fail(mapped[0], mapped[1]) : fail(500, "Serverfehler");
  }
}

async function guestView(body: Record<string, unknown>, deps: TravelMatchDeps): Promise<TravelMatchResult> {
  const token = text(body.token, 128);
  if (!token || !SECRET.test(token)) return fail(404, "Link ungültig");
  const key = body.voter_key === undefined ? null : text(body.voter_key, 128);
  if (key !== null && !SECRET.test(key)) return fail(400, "Ungültige Eingabe");
  const view = await deps.store.guestView(await deps.hash(token), key === null ? null : await deps.hash(key));
  return view ? { status: 200, body: view as Record<string, unknown> } : fail(404, "Link ungültig");
}

async function guestVote(body: Record<string, unknown>, deps: TravelMatchDeps): Promise<TravelMatchResult> {
  const token = text(body.token, 128), key = text(body.voter_key, 128);
  if (!token || !SECRET.test(token)) return fail(404, "Link ungültig");
  if (!key || !SECRET.test(key)) return fail(400, "Ungültige Eingabe");
  const name = body.name === undefined || body.name === null ? "" : text(body.name, 60);
  if (name === null) return fail(400, "Ungültige Eingabe");
  if (!isRecord(body.votes)) return fail(400, "Ungültige Eingabe");
  const votes: Record<string, boolean | null> = {};
  const entries = Object.entries(body.votes);
  if (entries.length === 0 || entries.length > 30) return fail(400, "Ungültige Eingabe");
  for (const [place, value] of entries) {
    if (place.length < 1 || place.length > 200 || (value !== true && value !== false && value !== null)) {
      return fail(400, "Ungültige Eingabe");
    }
    votes[place] = value;
  }
  const result = await deps.store.guestVote(await deps.hash(token), await deps.hash(key), name, votes);
  return { status: 200, body: result as Record<string, unknown> };
}

async function owner(action: string, body: Record<string, unknown>, user: string, deps: TravelMatchDeps): Promise<TravelMatchResult> {
  const trip = body.trip_id === undefined || body.trip_id === null ? null : text(body.trip_id, 36);
  if (trip !== null && !UUID.test(trip)) return fail(400, "Ungültige Eingabe");
  if (action === "owner.list") return { status: 200, body: { sessions: await deps.store.ownerList(user, trip) } };

  if (action === "owner.create") {
    const title = text(body.title, 80);
    const hours = integer(body.expires_in_hours, 1, 720, 72);
    const maxVoters = integer(body.max_voters, 1, 100, 20);
    if (!title || title.trim() === "" || hours === null || maxVoters === null
        || (body.show_address !== undefined && typeof body.show_address !== "boolean")
        || !Array.isArray(body.candidates) || body.candidates.length < 2 || body.candidates.length > 30) {
      return fail(400, "Ungültige Eingabe");
    }
    // Nur diese vier Felder verlassen die App Richtung Gäste; alles andere wird hier verworfen.
    const candidates: TravelMatchCandidate[] = [];
    for (const raw of body.candidates) {
      if (!isRecord(raw)) return fail(400, "Ungültige Eingabe");
      const id = text(raw.id, 200), name = text(raw.title, 120);
      const category = raw.category === undefined ? "" : text(raw.category, 40);
      const address = raw.address === undefined ? "" : text(raw.address, 160);
      if (!id || !name || name.trim() === "" || category === null || address === null) return fail(400, "Ungültige Eingabe");
      candidates.push({ id, title: name, category, address });
    }
    const token = deps.randomToken();
    const expiresAt = new Date(deps.now().getTime() + hours * 3_600_000).toISOString();
    const session = await deps.store.create({
      owner: user, trip, title, tokenHash: await deps.hash(token), expiresAt, maxVoters,
      showAddress: body.show_address === true, candidates,
    });
    return { status: 200, body: { session_id: session, token, expires_at: expiresAt } };
  }

  const session = text(body.session_id, 36);
  if (!session || !UUID.test(session)) return fail(400, "Ungültige Eingabe");
  if (action === "owner.results") return { status: 200, body: await deps.store.ownerResults(user, session) as Record<string, unknown> };
  return { status: 200, body: { revoked: await deps.store.ownerRevoke(user, session) } };
}
