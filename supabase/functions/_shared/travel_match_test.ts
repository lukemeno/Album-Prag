import { assert, assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { handleTravelMatch, type TravelMatchDeps, type TravelMatchStore } from "./travel_match.ts";

const TOKEN = "t".repeat(43), KEY = "k".repeat(43), SESSION = "a0000000-0000-4000-8000-000000000001";

function deps(overrides: Partial<TravelMatchStore> = {}, user: string | null = "user-1") {
  const calls: Record<string, unknown[]> = {};
  const record = (name: string, value: unknown) => (calls[name] ??= []).push(value);
  const store: TravelMatchStore = {
    create: async args => { record("create", args); return SESSION; },
    guestView: async (t, v) => { record("guestView", [t, v]); return { status: "open", candidates: [] }; },
    guestVote: async (t, v, n, votes) => { record("guestVote", [t, v, n, votes]); return { status: "open", my_votes: {} }; },
    ownerResults: async (o, s) => { record("ownerResults", [o, s]); return { session_id: s }; },
    ownerRevoke: async (o, s) => { record("ownerRevoke", [o, s]); return true; },
    ownerList: async (o, t) => { record("ownerList", [o, t]); return []; },
    ...overrides,
  };
  const value: TravelMatchDeps = {
    store, hash: async v => `h(${v})`, randomToken: () => "fresh-token", now: () => new Date("2026-12-13T10:00:00Z"),
    userID: async () => user,
  };
  return { value, calls };
}

const candidates = [{ id: "p1", title: "Café", note: "privat", image: "x" }, { id: "p2", title: "Brücke", address: "Straße 1" }];

Deno.test("Gast: Ansicht hasht Link und Schlüssel, der Klartext erreicht die Datenbank nie", async () => {
  const d = deps();
  const r = await handleTravelMatch({ action: "guest.view", token: TOKEN, voter_key: KEY }, d.value);
  assertEquals(r.status, 200);
  assertEquals(d.calls.guestView[0], [`h(${TOKEN})`, `h(${KEY})`]);
});

Deno.test("Gast: unbekannter oder kaputter Link bleibt 404 ohne Details", async () => {
  const d = deps({ guestView: async () => null });
  assertEquals((await handleTravelMatch({ action: "guest.view", token: TOKEN }, d.value)).status, 404);
  assertEquals((await handleTravelMatch({ action: "guest.view", token: "kurz" }, d.value)).status, 404);
  assertEquals((await handleTravelMatch({ action: "guest.view", token: "ü".repeat(40) }, d.value)).status, 404);
});

Deno.test("Gast: Stimmen werden streng geprüft", async () => {
  const bad = [
    { token: TOKEN, voter_key: "kurz", votes: { p1: true } },
    { token: TOKEN, voter_key: KEY, votes: {} },
    { token: TOKEN, voter_key: KEY, votes: { p1: "ja" } },
    { token: TOKEN, voter_key: KEY, votes: { p1: 1 } },
    { token: TOKEN, voter_key: KEY, votes: [true] },
    { token: TOKEN, voter_key: KEY, votes: { p1: true }, name: "x".repeat(61) },
    { token: TOKEN, voter_key: KEY, votes: Object.fromEntries(Array.from({ length: 31 }, (_, i) => [`p${i}`, true])) },
  ];
  for (const body of bad) {
    const d = deps();
    const r = await handleTravelMatch({ action: "guest.vote", ...body }, d.value);
    assertEquals(r.status, 400, JSON.stringify(body).slice(0, 80));
    assert(!d.calls.guestVote);
  }
  const d = deps();
  const ok = await handleTravelMatch({ action: "guest.vote", token: TOKEN, voter_key: KEY, name: "Anna", votes: { p1: true, p2: null } }, d.value);
  assertEquals(ok.status, 200);
  assertEquals(d.calls.guestVote[0], [`h(${TOKEN})`, `h(${KEY})`, "Anna", { p1: true, p2: null }]);
});

Deno.test("Gast: Datenbankfehler werden auf Statuscodes abgebildet", async () => {
  for (const [code, status] of [["55000", 410], ["54000", 429], ["P0002", 404], ["22023", 400], ["42501", 403], ["XX000", 500]] as const) {
    const d = deps({ guestVote: async () => { throw { code, message: "intern: geheim" }; } });
    const r = await handleTravelMatch({ action: "guest.vote", token: TOKEN, voter_key: KEY, votes: { p1: true } }, d.value);
    assertEquals(r.status, status);
    assert(!JSON.stringify(r.body).includes("geheim"), "keine internen Meldungen nach außen");
  }
});

Deno.test("Besitzer: ohne Anmeldung nie, auch nicht für Gäste-Aktionen mit Besitzer-Namen", async () => {
  for (const action of ["owner.create", "owner.results", "owner.revoke", "owner.list"]) {
    const d = deps({}, null);
    const r = await handleTravelMatch({ action, session_id: SESSION, title: "x", candidates }, d.value);
    assertEquals(r.status, 401, action);
    assertEquals(Object.keys(d.calls).length, 0);
  }
});

Deno.test("Besitzer: Anlegen reicht nur Titel, Kategorie, Adresse und ID weiter; Token wird nur gehasht gespeichert", async () => {
  const d = deps();
  const r = await handleTravelMatch({ action: "owner.create", title: "Abend", expires_in_hours: 24, max_voters: 5, show_address: true, trip_id: SESSION, candidates }, d.value);
  assertEquals(r.status, 200);
  assertEquals(r.body, { session_id: SESSION, token: "fresh-token", expires_at: "2026-12-14T10:00:00.000Z" });
  const call = d.calls.create[0] as Record<string, unknown>;
  assertEquals(call.tokenHash, "h(fresh-token)");
  assertEquals(call.candidates, [{ id: "p1", title: "Café", category: "", address: "" }, { id: "p2", title: "Brücke", category: "", address: "Straße 1" }]);
  assertEquals(call.maxVoters, 5);
  assert(!JSON.stringify(call).includes("privat"), "Notiz geht nicht weiter");
});

Deno.test("Besitzer: Standardwerte und Grenzen", async () => {
  const d = deps();
  await handleTravelMatch({ action: "owner.create", title: "Abend", candidates }, d.value);
  const call = d.calls.create[0] as Record<string, unknown>;
  assertEquals([call.maxVoters, call.showAddress, call.expiresAt], [20, false, "2026-12-16T10:00:00.000Z"]);
  const bad = [
    { title: "", candidates }, { title: "x", candidates: [candidates[0]] }, { title: "x", candidates, expires_in_hours: 721 },
    { title: "x", candidates, expires_in_hours: 0 }, { title: "x", candidates, max_voters: 101 }, { title: "x", candidates, show_address: "ja" },
    { title: "x", candidates: [candidates[0], { id: "p9" }] }, { title: "x", candidates, trip_id: "kein-uuid" },
    { title: "x", candidates: Array.from({ length: 31 }, (_, i) => ({ id: `p${i}`, title: "T" })) },
  ];
  for (const body of bad) {
    const e = deps();
    assertEquals((await handleTravelMatch({ action: "owner.create", ...body }, e.value)).status, 400, JSON.stringify(body).slice(0, 60));
    assert(!e.calls.create);
  }
});

Deno.test("Besitzer: Ergebnis, Widerruf und Liste", async () => {
  const d = deps();
  assertEquals((await handleTravelMatch({ action: "owner.results", session_id: SESSION }, d.value)).status, 200);
  assertEquals((await handleTravelMatch({ action: "owner.revoke", session_id: SESSION }, d.value)).body, { revoked: true });
  assertEquals((await handleTravelMatch({ action: "owner.list" }, d.value)).body, { sessions: [] });
  assertEquals((await handleTravelMatch({ action: "owner.results", session_id: "x" }, d.value)).status, 400);
  const other = deps({ ownerResults: async () => { throw { code: "P0002" }; } });
  assertEquals((await handleTravelMatch({ action: "owner.results", session_id: SESSION }, other.value)).status, 404);
});

Deno.test("Unbekannte Aktionen und Müll", async () => {
  const d = deps();
  for (const body of [null, "x", [], {}, { action: 3 }, { action: "owner.drop" }]) {
    assertEquals((await handleTravelMatch(body, d.value)).status, 400);
  }
});
