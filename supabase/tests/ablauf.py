#!/usr/bin/env python3
"""Spielt die Server-Abläufe der App mit frischen anonymen Testkonten gegen ein Supabase-Projekt durch.

    ablauf.py vorher  --url … --key … --stand datei.json   vor den Migrationen: Testreise nach altem Stand
    ablauf.py nachher --url … --key … --stand datei.json   nach den Migrationen: alles prüfen, dann alles löschen

Der Schlüssel ist der öffentliche (publishable). Die Datei enthält Sitzungen der Testkonten und gehört nicht ins
Repository. „nachher“ löscht am Ende alle Testkonten und Testreisen über die Funktionen der App.
"""
import argparse
import hashlib
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

PDF = b"%PDF-1.4\n1 0 obj<</Type/Catalog>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF\n"
LEER = PDF + b"% leer\n"
JPG = bytes.fromhex("ffd8ffe000104a46494600010100000100010000ffd9")


class Konto:
    def __init__(self, url, key, sitzung=None):
        self.url, self.key, self.sitzung = url.rstrip("/"), key, sitzung

    def ruf(self, methode, pfad, body=None, kopf=None, roh=False):
        koepfe = {"apikey": self.key, "User-Agent": "album-ablauf"}
        if self.sitzung:
            koepfe["Authorization"] = "Bearer " + self.sitzung["token"]
        daten = body if isinstance(body, bytes) else None if body is None else json.dumps(body).encode()
        if daten is not None and not isinstance(body, bytes):
            koepfe["Content-Type"] = "application/json"
        anfrage = urllib.request.Request(self.url + pfad, daten, {**koepfe, **(kopf or {})}, method=methode)
        try:
            with urllib.request.urlopen(anfrage, timeout=60) as antwort:
                status, inhalt = antwort.status, antwort.read()
        except urllib.error.HTTPError as fehler:
            status, inhalt = fehler.code, fehler.read()
        if roh:
            return status, inhalt
        try:
            return status, json.loads(inhalt) if inhalt else None
        except ValueError:
            return status, inhalt.decode(errors="replace")[:300]

    def anmelden(self):
        status, d = self.ruf("POST", "/auth/v1/signup", {})
        if status != 200:
            raise SystemExit(f"Anonyme Anmeldung: HTTP {status} {d}")
        self.sitzung = {"token": d["access_token"], "refresh": d["refresh_token"], "id": d["user"]["id"]}
        return self

    def auffrischen(self):
        status, d = self.ruf("POST", "/auth/v1/token?grant_type=refresh_token", {"refresh_token": self.sitzung["refresh"]})
        if status == 200:
            self.sitzung.update(token=d["access_token"], refresh=d["refresh_token"])

    @property
    def id(self):
        return self.sitzung["id"]

    def funktion(self, name, body=None):
        return self.ruf("POST", "/functions/v1/" + name, body or {})

    def rpc(self, name, **params):
        return self.ruf("POST", "/rest/v1/rpc/" + name, params)

    def tabelle(self, name, **filter_):
        return self.ruf("GET", f"/rest/v1/{name}?" + urllib.parse.urlencode(filter_))

    def hochladen(self, bucket, pfad, daten, typ, upsert=True):
        return self.ruf("POST", f"/storage/v1/object/{bucket}/{pfad}", daten,
                        {"Content-Type": typ, "x-upsert": "true" if upsert else "false"})

    def laden(self, bucket, pfad):
        return self.ruf("GET", f"/storage/v1/object/authenticated/{bucket}/{pfad}", roh=True)


fehler = []


def pruefe(name, ok, detail=""):
    print(("ok     " if ok else "FEHLER ") + name + ("" if ok else f"  {detail}"))
    if not ok:
        fehler.append(name)
    return ok


def unterlage(konto, reise, id_, name, daten):
    pfad = f"{reise.upper()}/{id_}.pdf"
    s1, d1 = konto.hochladen("trip-files", pfad, daten, "application/pdf")
    zeile = {"trip_id": reise, "id": id_, "name": name, "filename": id_ + ".pdf", "extracted_text": name,
             "storage_path": pfad, "updated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    s2, d2 = konto.ruf("POST", "/rest/v1/documents?on_conflict=trip_id,id", zeile,
                       {"Prefer": "resolution=merge-duplicates"})
    return s1 == 200 and s2 in (200, 201), (s1, d1, s2, d2)


def foto(konto, reise):
    id_ = str(uuid.uuid4())
    basis = f"{reise}/{konto.id}/{id_}"
    a = konto.hochladen("trip-album", basis + ".jpg", JPG, "image/jpeg", upsert=False)
    b = konto.hochladen("trip-album", basis + "-thumb.jpg", JPG, "image/jpeg", upsert=False)
    summe = hashlib.sha256(JPG).hexdigest()
    payload = {"id": id_, "authorID": konto.id, "authorName": "Test", "filename": id_ + ".jpg", "caption": "",
               "thumbnailFilename": id_ + "-thumb.jpg", "sha256": summe, "thumbnailSHA256": summe,
               "width": 1, "height": 1, "createdAt": 1000}
    c = konto.rpc("commit_trip_feature", p_trip_id=reise, p_id=id_, p_kind="photo", p_payload=json.dumps(payload),
                  p_owner_id=konto.id, p_deleted=False, p_mutation_token=str(uuid.uuid4()), p_expected_version=None,
                  p_storage_path=basis + ".jpg")
    return a[0] == 200 and b[0] == 200 and c[0] == 200, (a, b, c), basis + ".jpg"


def vorher(neu, stand):
    a, b = neu(), neu()
    stand["konten"] = {"a": a.sitzung, "b": b.sitzung}
    s, d = a.funktion("create-trip")
    pruefe("Reise anlegen", s == 200, d)
    stand.update(reise=d["trip_id"], link=d["invite_token"])
    s, d = b.funktion("join-trip", {"invite_token": stand["link"]})
    pruefe("Beitreten", s == 200 and d["trip_id"] == stand["reise"], d)
    pruefe("Unterlage teilen", *unterlage(b, stand["reise"], "alt", "Alt", PDF))
    ok, detail, stand["foto"] = foto(b, stand["reise"])
    pruefe("Foto teilen", ok, detail)
    s, d = a.rpc("trip_invitation_status", p_trip_id=stand["reise"])
    print("Info   Linkstatus vor den Migrationen: HTTP", s)


def konto_loeschen(k):
    s, v = k.funktion("delete-account", {"action": "preview"})
    if s != 200 or v.get("status") not in ("preview", "pending"):
        return s, v
    if v["status"] == "preview":
        s, v = k.funktion("delete-account", {"action": "confirm", "confirmed": True, "account_id": v["account_id"],
                                             "owned": v["owned"], "joined": v["joined"]})
    for _ in range(3):
        if s != 200 or v.get("status") != "pending":
            break
        s, v = k.funktion("delete-account", {"action": "resume", "account_id": k.id})
    return s, v


def nachher(neu, stand, a, b):
    reise = stand["reise"]
    c = neu()
    stand["konten"]["c"] = c.sitzung
    s, d = c.funktion("join-trip", {"invite_token": stand["link"]})
    pruefe("Alter Link gilt nach den Migrationen weiter", s == 200, d)

    s, d = a.rpc("trip_invitation_status", p_trip_id=reise)
    pruefe("Linkstatus", s == 200 and d["role"] == "owner", d)
    s, neu_ = a.rpc("renew_trip_invitation", p_trip_id=reise, p_expected_hash=d["invite_token_hash"])
    pruefe("Link erneuern", s == 200 and neu_["invite_token"] != stand["link"], neu_)
    s, d = neu_ and b.rpc("renew_trip_invitation", p_trip_id=reise, p_expected_hash="x")
    pruefe("Mitglied darf Link nicht erneuern", s in (401, 403), d)
    d_ = neu()
    stand["konten"]["d"] = d_.sitzung
    s, d = d_.funktion("join-trip", {"invite_token": stand["link"]})
    pruefe("Alter Link ist danach gesperrt", s == 404, d)
    s, d = d_.tabelle("trips", select="id", id="eq." + reise)
    pruefe("Außenstehende sehen nichts", s == 200 and d == [], d)

    for k, name in ((a, "Anna"), (b, "Ben"), (c, "Cem")):
        s, d = k.rpc("set_my_trip_display_name", p_trip_id=reise, p_display_name=name)
        pruefe(f"Name {name} melden", s in (200, 204), d)
    s, d = a.rpc("trip_group", p_trip_id=reise)
    pruefe("Mitgliederliste", s == 200 and sorted(p["name"] for p in d["members"]) == ["Ben", "Cem"] and d["blocked"] == [], d)
    s, d = b.rpc("trip_group", p_trip_id=reise)
    pruefe("Mitgliederliste nur für die erstellende Person", s in (401, 403) and d["code"] == "42501", d)
    s, d = b.rpc("remove_trip_member", p_trip_id=reise, p_user_id=c.id)
    pruefe("Mitglied darf niemanden entfernen", s in (401, 403), d)
    s, link = a.rpc("remove_trip_member", p_trip_id=reise, p_user_id=c.id)
    pruefe("Person entfernen", s == 200 and link["trip_id"] == reise, link)
    s, d = c.tabelle("trips", select="id", id="eq." + reise)
    pruefe("Entfernte Person sieht nichts mehr", s == 200 and d == [], d)
    s, d = c.funktion("join-trip", {"invite_token": link["invite_token"]})
    pruefe("Gesperrte Person kommt auch mit neuem Link nicht hinein", s == 404, d)
    s, d = d_.funktion("join-trip", {"invite_token": neu_["invite_token"]})
    pruefe("Vorheriger Link nach dem Entfernen ungültig", s == 404, d)
    s, d = a.rpc("readmit_trip_member", p_trip_id=reise, p_user_id=c.id)
    pruefe("Wieder zulassen", s in (200, 204), d)
    s, d = c.funktion("join-trip", {"invite_token": link["invite_token"]})
    pruefe("Danach klappt der Beitritt", s == 200, d)

    s, d = a.ruf("PATCH", "/rest/v1/trips?id=eq." + reise, {"payload": {"title": "Test"}}, {"Prefer": "return=representation"})
    pruefe("Reise schreiben", s == 200 and len(d) == 1, d)
    s, d = a.ruf("PATCH", "/rest/v1/trips?id=eq." + reise, {"invite_token_hash": "x"})
    pruefe("Linkfelder sind für die App gesperrt", s in (401, 403), d)

    s, d = b.laden("trip-files", f"{reise.upper()}/alt.pdf")
    pruefe("Unterlage von vorher ladbar", s == 200 and d == PDF, s)
    pruefe("Fremde Unterlage löschen (leeres PDF)", *unterlage(a, reise, "alt", "", LEER))
    s, d = b.laden("trip-files", f"{reise.upper()}/alt.pdf")
    pruefe("Andere sehen das leere PDF", s == 200 and d == LEER, s)
    s, d = b.tabelle("documents", select="name,extracted_text", trip_id="eq." + reise, id="eq.alt")
    pruefe("Andere sehen die geleerte Zeile", d == [{"name": "", "extracted_text": ""}], d)
    ok, detail, _ = foto(b, reise)
    pruefe("Neues Foto teilen", ok, detail)

    s, d = b.funktion("create-trip")
    eigene = d["trip_id"]
    pruefe("Eigene Reise mit Unterlage", *unterlage(b, eigene, "x", "X", PDF))
    s, d = konto_loeschen(b)
    pruefe("Konto mit Dateien in fremder Reise löschen", s == 200 and d.get("status") == "deleted", d)
    s, d = b.ruf("GET", "/auth/v1/user")
    pruefe("Konto ist weg", s in (401, 403, 404), (s, d))
    s, d = a.laden("trip-album", stand["foto"])
    pruefe("Foto des gelöschten Kontos bleibt in der fremden Reise", s == 200 and d == JPG, s)

    s, d = a.funktion("leave-trip", {"trip_id": reise})
    pruefe("Erstellende Person kann nicht einfach gehen", s == 409, d)
    s, d = c.funktion("leave-trip", {"trip_id": reise})
    pruefe("Reise verlassen", s == 200 and d["status"] == "left", d)
    s, d = c.funktion("delete-trip", {"trip_id": reise})
    pruefe("Fremde Reise nicht löschbar", s == 403, d)
    s, d = a.funktion("delete-trip", {"trip_id": reise})
    pruefe("Reise samt Dateien löschen", s == 200 and d == {"status": "deleted", "storageCleanup": "complete"}, d)
    s, d = a.laden("trip-album", stand["foto"])
    pruefe("Dateien sind weg", s in (400, 403, 404), s)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("schritt", choices=["vorher", "nachher"])
    for name in ("--url", "--key", "--stand"):
        p.add_argument(name, required=True)
    o = p.parse_args()
    datei = Path(o.stand)

    def neu():
        return Konto(o.url, o.key).anmelden()

    if o.schritt == "vorher":
        stand = {}
        try:
            vorher(neu, stand)
        finally:
            datei.touch(mode=0o600)
            datei.write_text(json.dumps(stand))
    else:
        stand = json.loads(datei.read_text())
        a, b = (Konto(o.url, o.key, stand["konten"][n]) for n in "ab")
        a.auffrischen()
        b.auffrischen()
        try:
            nachher(neu, stand, a, b)
        finally:
            for name, sitzung in stand["konten"].items():
                k = Konto(o.url, o.key, sitzung)
                if k.ruf("GET", "/auth/v1/user")[0] == 200:
                    s, d = konto_loeschen(k)
                    pruefe(f"Testkonto {name} löschen", s == 200 and d.get("status") == "deleted", d)
            datei.write_text(json.dumps(stand))
    print(f"{len(fehler)} Fehler")
    sys.exit(bool(fehler))


if __name__ == "__main__":
    main()
