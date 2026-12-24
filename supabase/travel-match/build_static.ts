// Schreibt die Gäste-Seite als statische Datei für beliebigen Webspace.
// Aufruf: deno run --allow-write=. supabase/travel-match/build_static.ts <API-Adresse> [Zielordner]
// Beispiel: deno run --allow-write=. supabase/travel-match/build_static.ts https://PROJEKT.supabase.co/functions/v1/travel-match supabase/travel-match/dist
import { renderGuestHtml } from "../functions/_shared/travel_match_guest_html.ts";

const [apiBase, outDir = "supabase/travel-match/dist"] = Deno.args;
if (!apiBase) {
  console.error("Aufruf: build_static.ts <https://…/functions/v1/travel-match> [Zielordner]");
  Deno.exit(2);
}
await Deno.mkdir(outDir, { recursive: true });
await Deno.writeTextFile(`${outDir}/index.html`, renderGuestHtml(apiBase));
// Netlify/Cloudflare Pages: Sicherheitsheader (andere Hoster stellen sie in ihrer Konfiguration ein).
await Deno.writeTextFile(`${outDir}/_headers`, "/*\n  Referrer-Policy: no-referrer\n  X-Content-Type-Options: nosniff\n  X-Frame-Options: DENY\n  Cache-Control: no-store\n");
console.log(`geschrieben: ${outDir}/index.html (API: ${apiBase})`);
