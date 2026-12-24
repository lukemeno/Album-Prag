import { assert, assertEquals, assertThrows } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { renderGuestHtml } from "./travel_match_guest_html.ts";

const API = "https://abc.supabase.co/functions/v1/travel-match";

Deno.test("Gäste-Seite: Platzhalter ersetzt, Verbindung nur zur eigenen API", () => {
  const html = renderGuestHtml(API);
  assert(!html.includes("__API_"));
  assert(html.includes(`connect-src https://abc.supabase.co;`));
  assert(html.includes(`content="${API}"`));
  assert(html.includes("default-src 'none'"));
  assert(html.includes('name="referrer" content="no-referrer"'));
});

Deno.test("Gäste-Seite: kein Fremdcode, keine Einbettung von Orten über innerHTML", () => {
  const html = renderGuestHtml(API);
  assertEquals([...html.matchAll(/<script[^>]*\ssrc=/g)].length, 0);
  assertEquals([...html.matchAll(/<link[^>]*href=|<img|<iframe|@import|url\(/g)].length, 0);
  assert(!/innerHTML|outerHTML|insertAdjacentHTML|document\.write|eval\(/.test(html), "Orte und Namen nur über textContent");
});

Deno.test("Gäste-Seite: Token liegt im Fragment und wird nie in eine URL gesetzt", () => {
  const html = renderGuestHtml(API);
  assert(html.includes("location.hash"));
  assert(html.includes("replace(/^#(t=)?/,\"\")"), "Token aus #t=… oder #…, auch wenn er mit t beginnt");
  assert(!html.includes("location.search"));
});

Deno.test("Gäste-Seite: unsichere API-Adressen werden abgelehnt", () => {
  for (const bad of ["http://abc.supabase.co/x", "javascript:alert(1)", "https://user:pw@abc.example/x", "https://abc.example/x#frag", "https://abc.example/x?a=1", "nicht-url"]) {
    assertThrows(() => renderGuestHtml(bad), Error, undefined, bad);
  }
  assert(renderGuestHtml("http://localhost:54321/functions/v1/travel-match").includes("connect-src http://localhost:54321"));
});

Deno.test("Gäste-Seite: Skript ist syntaktisch gültig", () => {
  const script = renderGuestHtml(API).match(/<script>([\s\S]*?)<\/script>/)![1];
  new Function(script); // wirft bei Syntaxfehler, führt nichts aus
});

Deno.test("Gäste-Seite: Bei einem Verbindungsfehler gewinnt die letzte Auswahl", async () => {
  class Element {
    content = API;
    value = "";
    hidden = false;
    textContent = "";
    children: Element[] = [];
    events: Record<string, () => void> = {};
    addEventListener(key: string, handler: () => void) { this.events[key] = handler; }
    appendChild(child: Element) { this.children.push(child); }
    querySelectorAll() { return this.children; }
    setAttribute() {}
  }
  const elements = new Map<string, Element>();
  function get(id: string) {
    if (!elements.has(id)) elements.set(id, new Element());
    return elements.get(id)!;
  }
  const document = Object.assign(new Element(), {
    getElementById: get, querySelector: get, createElement: () => new Element(),
  });
  const first = Promise.withResolvers<Response>();
  const votes: Record<string, boolean>[] = [];
  function request(url: string, options: RequestInit) {
    assertEquals(url, API);
    const body = JSON.parse(String(options.body));
    if (body.action === "guest.view") {
      return Promise.resolve(Response.json({ status: "open", can_vote: true, candidates: [{ id: "p", title: "Park" }] }));
    }
    votes.push(body.votes);
    return votes.length === 1 ? first.promise : Promise.resolve(Response.json({}));
  }
  const script = renderGuestHtml(API).match(/<script>([\s\S]*?)<\/script>/)![1];
  const run = new Function("document", "location", "window", "fetch", "setTimeout", script);
  let flush = () => {};
  run(document, { hash: "#t=" + "a".repeat(43) }, {}, request, (cb: () => void) => { flush = cb; });
  const tick = () => new Promise((resolve) => setTimeout(resolve, 0));
  await tick();
  const [yes, no] = get("list").children[0].children.at(-1)!.children;
  yes.events.click();
  flush();
  no.events.click();
  flush();
  assertEquals(votes, [{ p: true }]);
  first.reject(new Error("offline"));
  await tick();
  assert(!get("retry").hidden);
  get("retry").events.click();
  await tick();
  assertEquals(votes, [{ p: true }, { p: false }]);
  assert(get("retry").hidden);
  assert(get("status").textContent.includes("Gespeichert"));
});
