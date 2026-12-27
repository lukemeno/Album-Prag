// Liest die Angaben aus dem Anker. Der Link kommt von außen: Was nicht genau passt, gilt als ungültig.
// Gleiche Regeln wie in Album/Models.swift (InvitationLink) und Album/TripSharing.swift (TripShareLink).

const kategorien = new Set(["Idee", "Sehenswert", "Essen & Trinken", "Aussicht", "Shopping", "Nachtleben"]);
const verboten = /[\p{Cc}\u2028\u2029\u200E\u200F\u202A-\u202E\u2066-\u2069]/u;
const wieLink = /:\/\/|www\.|\b(mailto|tel|sms|javascript|data|file|facetime):\S|\b[\w-]+\.(com|de|net|org|io|app|me|co|ru|info|xyz)\b/iu;

function name(wert, laenge) {
  if (typeof wert !== "string") return null;
  const zeile = wert.split(/\s+/u).filter(Boolean).join(" ");
  if (!zeile || verboten.test(zeile) || wieLink.test(zeile)) return null;
  return [...zeile].slice(0, laenge).join("").trim();
}

export function einladung(anker) {
  const [token, ...rest] = anker.replace(/^#/, "").split("&");
  if (!/^[A-Za-z0-9_-]{32,128}$/.test(token)) return null;
  const angaben = new URLSearchParams(rest.join("&"));
  const von = name(angaben.get("von"), 40), ziel = name(angaben.get("ziel"), 40);
  const teile = Object.entries({ von, ziel }).filter(([, wert]) => wert).map(([feld, wert]) => `${feld}=${encodeURIComponent(wert)}`);
  return { von, ziel, link: `album://join/${token}${teile.length ? "?" + teile.join("&") : ""}` };
}

export async function orte(anker) {
  const daten = anker.replace(/^#/, "");
  if (!/^[A-Za-z0-9_-]{1,8000}$/.test(daten)) return null;
  const ergebnis = { link: `album://orte/${daten}`, orte: null };
  // Ältere Browser können nicht entpacken. Dann öffnet die App den Link ohne Vorschau.
  if (typeof DecompressionStream === "undefined") return ergebnis;
  try {
    const bytes = Uint8Array.from(atob(daten.replaceAll("-", "+").replaceAll("_", "/")), (z) => z.charCodeAt(0));
    const text = await entpacken(bytes, 32000);
    const { v, p } = JSON.parse(text);
    if (v !== 1 || !Array.isArray(p) || p.length < 1 || p.length > 60) return null;
    ergebnis.orte = p.map((eintrag) => {
      if (!Array.isArray(eintrag) || eintrag.length !== 4 || !kategorien.has(eintrag[3])) throw new Error("Ort");
      const ort = name(eintrag[0], 80);
      if (ort === null || ort !== eintrag[0]) throw new Error("Name");
      return { name: ort, art: eintrag[3] };
    });
    return ergebnis;
  } catch {
    return null;
  }
}

/// Bricht ab, sobald mehr als erlaubt herauskommt. Ein kleiner Link darf nicht beliebig viel Speicher belegen.
async function entpacken(bytes, grenze) {
  const leser = new Blob([bytes]).stream().pipeThrough(new DecompressionStream("deflate-raw")).getReader();
  const stuecke = [];
  let laenge = 0;
  for (;;) {
    const { done, value } = await leser.read();
    if (done) break;
    laenge += value.length;
    if (laenge > grenze) { await leser.cancel(); throw new Error("zu groß"); }
    stuecke.push(value);
  }
  return new TextDecoder("utf-8", { fatal: true }).decode(await new Blob(stuecke).arrayBuffer());
}
