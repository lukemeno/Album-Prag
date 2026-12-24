// Die Gäste-Seite von Travel Match: eine Datei, kein Fremdcode, keine Fremdanfragen außer an die eigene API.
// Eine Quelle für beide Wege: die Edge Function (GET, nur mit eigener Domain als HTML) und das statische
// Gerüst unter supabase/travel-match/ (beliebiger Webspace).

const TEMPLATE = String.raw`<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="referrer" content="no-referrer">
<meta name="robots" content="noindex, nofollow">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src __API_ORIGIN__; base-uri 'none'; form-action 'none'">
<meta name="travel-match-api" content="__API_BASE__">
<title>Abstimmen · Travel Match</title>
<style>
:root{color-scheme:light dark;--bg:#f4f3ff;--card:#fff;--ink:#2a285c;--soft:#555474;--line:#dddbf5;--yes:#1f7a4d;--no:#ae2a25;--btn:#132233}
@media(prefers-color-scheme:dark){:root{--bg:#0f1725;--card:#1c2737;--ink:#fbf8ef;--soft:#c2cbd5;--line:#3d4a58;--yes:#207451;--no:#ad3731;--btn:#385366}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.45 -apple-system,system-ui,"Segoe UI",sans-serif}
main{max-width:34rem;margin:0 auto;padding:1.25rem 1rem 4rem}h1{font-size:1.5rem;margin:.25rem 0 .25rem}p{margin:.25rem 0 1rem;color:var(--soft)}
.card{background:var(--card);border:1px solid var(--line);border-radius:1rem;padding:1rem;margin:.75rem 0}
.card h2{font-size:1.1rem;margin:0}.card small{color:var(--soft);display:block}
.row{display:flex;gap:.5rem;margin-top:.75rem}
button{flex:1;min-height:2.75rem;border-radius:.75rem;border:2px solid var(--line);background:transparent;color:var(--ink);font:inherit;font-weight:600;cursor:pointer}
button[aria-pressed=true].y{background:var(--yes);border-color:var(--yes);color:#fff}button[aria-pressed=true].n{background:var(--no);border-color:var(--no);color:#fff}
button:focus-visible,input:focus-visible{outline:3px solid #4c8bf5;outline-offset:2px}
label{display:block;font-weight:600;margin-top:.5rem}input{width:100%;min-height:2.75rem;border:1px solid var(--line);border-radius:.75rem;padding:0 .75rem;background:var(--card);color:var(--ink);font:inherit}
#status{min-height:1.5rem;color:var(--soft)}#status.err{color:var(--no)}[hidden]{display:none}
body{min-height:100svh;background:linear-gradient(175deg,rgba(157,140,246,.23),transparent 24rem),var(--bg);overflow-wrap:anywhere}
main{padding-top:max(2rem,env(safe-area-inset-top))}h1{font-size:clamp(2rem,7vw,2.7rem);font-weight:850;line-height:1.04;letter-spacing:-.04em;margin:.9rem 0}
.brand{font-size:.77rem;letter-spacing:.13em;font-weight:750;display:flex;align-items:center;gap:.55rem}
.brand svg{height:2.1rem;width:2.1rem}.card{border:none;box-shadow:0 6px 24px #3528650c;border-radius:1.4rem;padding:1.15rem}
.card h2{font-size:1.23rem;letter-spacing:-.025em}button{border-radius:1.3rem}button:active{transform:scale(.97)}
#status:not(:empty){position:sticky;bottom:max(.5rem,env(safe-area-inset-bottom));background:var(--ink);color:var(--bg);padding:.75rem 1rem;border-radius:1rem;text-align:center;box-shadow:0 8px 18px #24154021}
#retry{width:100%;margin-bottom:1rem;background:var(--card)}
@media(prefers-reduced-motion:no-preference){button{transition:background .16s,transform .15s,color .16s}}
</style>
</head>
<body>
<main>
<div class="brand"><svg aria-hidden="true" viewBox="0 0 36 36"><rect width="36" height="36" rx="12" fill="#332e71"/><path d="M7 25l9-17 5 10 3-5 6 12z" fill="#cdc8ff"/><circle cx="24" cy="9" r="3" fill="#ffce77"/></svg>ALBUM · TRAVEL MATCH</div>
<h1 id="title">Travel Match</h1>
<p id="sub">Lade Abstimmung …</p>
<div id="who" hidden><label for="name">Dein Name (optional)</label><input id="name" maxlength="30" autocomplete="given-name" placeholder="z. B. Anna"></div>
<div id="list"></div>
<p id="status" role="status" aria-live="polite"></p>
<button type="button" id="retry" hidden>Erneut versuchen</button>
<p><small>Die Einladung zeigt nur ausgewählte Orte deiner Reisegruppe. Wer die Runde erstellt hat, sieht die Stimmen und deinen freiwillig angegebenen Namen. Dieser Browser merkt sich deine Auswahl über einen zufälligen Schlüssel.</small></p>
</main>
<script>
(function(){
"use strict";
var $=function(id){return document.getElementById(id)};
var api=document.querySelector('meta[name="travel-match-api"]').content;
var token=(location.hash||"").replace(/^#(t=)?/,"");
if(!token){$("title").textContent="Gemeinsam entscheiden";$("sub").textContent="Öffne den persönlichen Link aus deiner Einladung, um über die nächsten Stopps abzustimmen. Du brauchst dafür keine App.";return}
var store;try{store=window.localStorage;store.getItem("x")}catch(e){store=null}
var memo={};
function keep(k,v){if(v===undefined)return store?store.getItem(k):memo[k];try{store?store.setItem(k,v):0}catch(e){}memo[k]=v}
function secret(){var a=new Uint8Array(32);crypto.getRandomValues(a);return btoa(String.fromCharCode.apply(null,a)).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"")}
var slot="tm:"+token.slice(0,10);
var voter=keep(slot+":k")||memo[slot+":k"];if(!voter){voter=secret();keep(slot+":k",voter)}
var mine={},timer=null,pending={},sending=false;
function say(t,bad){var s=$("status");s.textContent=t;s.className=bad?"err":""}
function call(body){return fetch(api,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(body),cache:"no-store",keepalive:true,credentials:"omit",referrerPolicy:"no-referrer"}).then(function(r){return r.json().catch(function(){return{}}).then(function(j){if(!r.ok){var e=new Error(j.error||"Fehler");e.status=r.status;throw e}return j})})}
function closed(status,title){$("title").textContent=title||"Travel Match";$("who").hidden=true;$("list").textContent="";
 $("sub").textContent=status==="expired"?"Diese Abstimmung ist abgelaufen.":"Diese Abstimmung wurde beendet.";say("")}
function render(view){
 $("title").textContent=view.title;
 $("sub").textContent=view.can_vote?"Tippe bei jedem Ort auf Dafür oder Dagegen. Du kannst deine Meinung jederzeit ändern.":"Diese Abstimmung ist voll. Du kannst nur ansehen.";
 $("who").hidden=!view.can_vote;if(!$("name").value)$("name").value=view.my_name||keep(slot+":n")||"";
 mine=view.my_votes||{};var list=$("list");list.textContent="";
 view.candidates.forEach(function(c){
  var card=document.createElement("section");card.className="card";
  var h=document.createElement("h2");h.textContent=c.title;card.appendChild(h);
  var meta=[c.category,c.address].filter(Boolean).join(" · ");
  if(meta){var m=document.createElement("small");m.textContent=meta;card.appendChild(m)}
  var row=document.createElement("div");row.className="row";
  [["y","Dafür",true],["n","Dagegen",false]].forEach(function(spec){
   var b=document.createElement("button");b.type="button";b.className=spec[0];b.textContent=spec[1];
   b.disabled=!view.can_vote;b.setAttribute("aria-pressed",String(mine[c.id]===spec[2]));
   b.setAttribute("aria-label",spec[1]+": "+c.title);
   b.addEventListener("click",function(){choose(c.id,spec[2],row)});row.appendChild(b)});
  card.appendChild(row);list.appendChild(card)})}
function paint(row,id){var b=row.querySelectorAll("button");b[0].setAttribute("aria-pressed",String(mine[id]===true));b[1].setAttribute("aria-pressed",String(mine[id]===false))}
function choose(id,value,row){
 if(mine[id]===value){delete mine[id];pending[id]=null}else{mine[id]=value;pending[id]=value}
 paint(row,id);say("Wird gespeichert …");clearTimeout(timer);timer=setTimeout(send,250)}
function send(){
 if(sending||!Object.keys(pending).length)return;
 sending=true;$("retry").hidden=true;say("Wird gespeichert …");
 var votes=pending;pending={};
 var name=$("name").value.trim();keep(slot+":n",name);
 call({action:"guest.vote",token:token,voter_key:voter,name:name,votes:votes}).then(function(){
  sending=false;
  if(Object.keys(pending).length)send();else say("Gespeichert. Danke!")
 }).catch(function(e){
  sending=false;
  pending=Object.assign({},votes,pending);
  if(e.status===410){load();return}
  $("retry").hidden=false;
  say(e.status===429?"Diese Abstimmung ist voll.":"Noch nicht gespeichert. Bitte versuche es erneut.",true)})}
$("retry").addEventListener("click",send);
document.addEventListener("visibilitychange",function(){if(document.hidden)send()});
function load(){
 if(!/^[A-Za-z0-9_-]{22,128}$/.test(token)){$("sub").textContent="Dieser Link ist unvollständig. Bitte öffne ihn noch einmal vollständig.";return}
 call({action:"guest.view",token:token,voter_key:voter}).then(function(v){v.status==="open"?render(v):closed(v.status,v.title)})
  .catch(function(e){$("sub").textContent=e.status===404?"Dieser Link ist ungültig oder nicht mehr verfügbar.":"Die Abstimmung konnte nicht geladen werden. Bitte versuche es später noch einmal."})}
$("name").addEventListener("change",function(){var all=Object.keys(mine);if(!all.length)return;all.forEach(function(k){pending[k]=mine[k]});send()});
load()})();
</script>
</body>
</html>
`;

/// Erlaubt nur https (und http auf localhost zum Ausprobieren); alles andere würde Stimmen woandershin schicken.
export function validateApiBase(apiBase: string): URL {
  const url = new URL(apiBase);
  const local = url.hostname === "localhost" || url.hostname === "127.0.0.1";
  if (!(url.protocol === "https:" || (local && url.protocol === "http:")) || url.username || url.password || url.hash || url.search) {
    throw new Error("API-Adresse muss https:// sein und darf keine Zugangsdaten, Query oder Fragment enthalten");
  }
  return url;
}

export function renderGuestHtml(apiBase: string): string {
  const url = validateApiBase(apiBase);
  // `URL` maskiert Anführungszeichen und Leerzeichen, daher ist die Adresse als Attributwert unbedenklich.
  return TEMPLATE.replaceAll("__API_ORIGIN__", url.origin).replaceAll("__API_BASE__", url.href);
}
