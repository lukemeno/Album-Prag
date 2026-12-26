import { appStore } from "./einstellungen.js";
import { einladung, orte } from "./lesen.js";

const $ = (id) => document.getElementById(id);
const istEinladung = document.body.dataset.seite === "join";
const amIPhone = /iPhone|iPad|iPod/.test(navigator.userAgent) || (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1);

async function zeigen() {
  const inhalt = istEinladung ? einladung(location.hash) : await orte(location.hash);
  if (!inhalt) return ungueltig();
  if (istEinladung) {
    if (inhalt.von) $("von").textContent = `${inhalt.von} lädt dich ein`;
    if (inhalt.ziel) $("ziel").textContent = inhalt.ziel;
  } else if (inhalt.orte) {
    const anzahl = inhalt.orte.length;
    $("ziel").textContent = anzahl === 1 ? "Ein Ort für deine Reise" : `${anzahl} Orte für deine Reise`;
    $("orte").replaceChildren(...inhalt.orte.map((ort) => {
      const zeile = document.createElement("li"), art = document.createElement("span");
      zeile.textContent = ort.name;
      if (ort.art !== "Idee") { art.textContent = ort.art; zeile.append(art); }
      return zeile;
    }));
  }
  $("oeffnen").href = inhalt.link;
  $("oeffnen").hidden = !amIPhone;
  if (!amIPhone) $("meldung").textContent = "Album gibt es fürs iPhone. Öffne diesen Link dort.";
  $("laden").hidden = !appStore;
  if (appStore) $("laden").href = appStore;
  $("kopieren").onclick = async () => {
    try {
      await navigator.clipboard.writeText(location.href);
      $("meldung").textContent = "Kopiert. In Album auf „Einladungslink einsetzen“ tippen.";
    } catch {
      $("meldung").textContent = "Kopieren ging nicht. Kopiere bitte die Adresse dieser Seite.";
    }
  };
}

function ungueltig() {
  $("von").textContent = "Das hat nicht geklappt";
  $("ziel").textContent = "Dieser Link ist nicht vollständig";
  $("text").textContent = "Bitte lass ihn dir noch einmal schicken und tippe ihn direkt an.";
  $("schritte").hidden = true;
  document.querySelector("nav").hidden = true;
}

addEventListener("hashchange", () => location.reload());
zeigen();
