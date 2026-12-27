#!/usr/bin/env python3
"""Prüft Album/Resources/TrendCatalog.json. Schreibt nichts und braucht keinen Schlüssel.

    python3 scripts/check_trend_catalog.py            nur die Datei
    python3 scripts/check_trend_catalog.py --links    zusätzlich die Quellenlinks

Die Regeln entsprechen der Prüfung in Album/TrendCatalogUpdate.swift (dort ändern, hier mitziehen),
dazu ein paar Regeln für die Redaktion. Geladene Apps übernehmen eine Liste nur, wenn `asOf` neuer ist
als die mitgelieferte: Bei jeder inhaltlichen Änderung `asOf` hochsetzen.

Ausgang: 0 in Ordnung, 1 Liste fehlerhaft, 2 nur tote Links.
"""

import argparse
import concurrent.futures
import datetime
import json
import math
import os
import socket
import sys
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_PATH = os.path.join(os.path.dirname(__file__), "..", "Album", "Resources", "TrendCatalog.json")
SIZE_LIMIT = 2 * 1024 * 1024
VERSION = 1
THEMES = {"highlights", "food", "nightlife", "cafes", "view", "culture", "shopping"}


def filled(value):
    return isinstance(value, str) and value.strip() != ""


def number(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def whole(value):
    return isinstance(value, int) and not isinstance(value, bool)


def on_earth(latitude, longitude):
    return (number(latitude) and number(longitude) and -90 <= latitude <= 90 and -180 <= longitude <= 180
            and (latitude != 0 or longitude != 0))


def records(owner, key, where, errors):
    """Die Liste unter `key` als Objekte. Alles andere wird gemeldet und übersprungen."""
    value = owner.get(key)
    if not isinstance(value, list) or not all(isinstance(item, dict) for item in value):
        errors.append(f"{where}: {key} muss eine Liste von Objekten sein")
        return []
    return value


def known_timezone(name):
    if not filled(name):
        return False
    try:
        from zoneinfo import ZoneInfo
        ZoneInfo(name)
        return True
    except Exception:
        return False


def check(data, today=None):
    """Fehler als Liste von Sätzen. Leer heißt in Ordnung."""
    if len(data) > SIZE_LIMIT:
        return [f"Datei ist {len(data)} Bytes groß, erlaubt sind {SIZE_LIMIT}"]
    try:
        catalog = json.loads(data.decode("utf-8"))
    except (UnicodeDecodeError, ValueError) as error:
        return [f"Kein gültiges JSON: {error}"]
    if not isinstance(catalog, dict):
        return ["Oberste Ebene muss ein Objekt sein"]

    errors = []
    if not whole(catalog.get("version")) or catalog["version"] != VERSION:
        errors.append(f"version muss {VERSION} sein")
    today = today or datetime.datetime.now(datetime.timezone.utc).date()
    try:
        as_of = datetime.date.fromisoformat(catalog.get("asOf", ""))
        if catalog["asOf"] != as_of.isoformat():
            raise ValueError
        if as_of > today + datetime.timedelta(days=2):
            errors.append(f"asOf {as_of} liegt in der Zukunft")
    except (TypeError, ValueError):
        errors.append("asOf muss ein Datum der Form 2026-12-31 sein")

    city_ids, place_ids, trip_ids = set(), set(), set()

    def unique(value, seen, where):
        if not filled(value):
            errors.append(f"{where}: id fehlt")
        elif value in seen:
            errors.append(f"{where}: id {value} doppelt")
        else:
            seen.add(value)

    cities = records(catalog, "cities", "Katalog", errors)
    if not cities:
        errors.append("Keine Städte")
    for city in cities:
        where = str(city.get("id", "Stadt ohne id"))
        unique(city.get("id"), city_ids, where)
        for key in ("name", "country"):
            if not filled(city.get(key)):
                errors.append(f"{where}: {key} fehlt")
        aliases = city.get("aliases")
        if not isinstance(aliases, list) or not all(filled(alias) for alias in aliases):
            errors.append(f"{where}: aliases muss eine Liste von Namen sein")
        if not known_timezone(city.get("timeZoneIdentifier")):
            errors.append(f"{where}: unbekannte Zeitzone")
        center = city.get("latitude"), city.get("longitude")
        if not on_earth(*center):
            errors.append(f"{where}: Koordinaten ungültig")
        total = city.get("videoTotal")
        if total is not None and not whole(total):
            errors.append(f"{where}: videoTotal muss eine ganze Zahl sein")
            total = None

        source_ids = set()
        for source in records(city, "sources", where, errors):
            unique(source.get("id"), source_ids, f"{where}, Quelle")
            if not filled(source.get("title")):
                errors.append(f"{where}: Quelle ohne title")
            url = source.get("url")
            parsed = urllib.parse.urlsplit(url) if isinstance(url, str) else None
            if not parsed or parsed.scheme != "https" or not parsed.hostname or any(c.isspace() for c in url):
                errors.append(f"{where}: Quelle ist keine https Adresse: {url}")

        own, themes = set(), {}
        places = records(city, "places", where, errors)
        if not places:
            errors.append(f"{where}: keine Orte")
        for place in places:
            spot = str(place.get("id", f"{where}, Ort ohne id"))
            unique(place.get("id"), place_ids, spot)
            if filled(place.get("id")):
                own.add(place["id"])
                themes[place["id"]] = place.get("theme")
            for key in ("name", "note"):
                if not filled(place.get(key)):
                    errors.append(f"{spot}: {key} fehlt")
            if any(dash in f"{place.get('name')}{place.get('note')}" for dash in "\u2013\u2014"):
                errors.append(f"{spot}: kein Gedankenstrich in Name und Hinweis")
            if not isinstance(place.get("theme"), str) or place["theme"] not in THEMES:
                errors.append(f"{spot}: unbekanntes Thema {place.get('theme')} (neue Themen brauchen ein App-Update)")
            latitude, longitude = place.get("latitude"), place.get("longitude")
            if not on_earth(latitude, longitude):
                errors.append(f"{spot}: Koordinaten ungültig")
            elif on_earth(*center) and not (abs(latitude - center[0]) < 0.5 and abs(longitude - center[1]) < 0.7):
                errors.append(f"{spot}: liegt zu weit von der Stadt entfernt")
            source_id = place.get("sourceID")
            if source_id is not None and (not isinstance(source_id, str) or source_id not in source_ids):
                errors.append(f"{spot}: unbekannte Quelle {source_id}")
            if place.get("signal") is not None and not filled(place.get("signal")):
                errors.append(f"{spot}: signal ist leer")
            videos = place.get("videoCount")
            if videos is not None and (not whole(videos) or videos < 0 or (total is not None and videos > total)):
                errors.append(f"{spot}: videoCount passt nicht zu videoTotal")

        trips = records(city, "trips", where, errors)
        if not trips:
            errors.append(f"{where}: keine fertige Reise")
        for trip in trips:
            tour = str(trip.get("id", f"{where}, Reise ohne id"))
            unique(trip.get("id"), trip_ids, tour)
            for key in ("title", "subtitle"):
                if not filled(trip.get(key)):
                    errors.append(f"{tour}: {key} fehlt")
            days = records(trip, "days", tour, errors)
            if not 1 <= len(days) <= 14:
                errors.append(f"{tour}: 1 bis 14 Tage erlaubt")
            stops = set()
            for day in days:
                if not filled(day.get("title")):
                    errors.append(f"{tour}: Tag ohne title")
                ids = day.get("placeIDs")
                if not isinstance(ids, list) or not ids or not all(isinstance(i, str) for i in ids):
                    errors.append(f"{tour}: Tag ohne Orte")
                    continue
                for place_id in ids:
                    if place_id not in own:
                        errors.append(f"{tour}: unbekannter Ort {place_id}")
                    elif place_id in stops:
                        errors.append(f"{tour}: Ort {place_id} doppelt")
                    stops.add(place_id)
    return errors


def source_urls(data):
    """Jede Quelle einmal, mit den Städten, die sie nennen. Nur für eine geprüfte Liste."""
    urls = {}
    for city in json.loads(data.decode("utf-8"))["cities"]:
        for source in city["sources"]:
            urls.setdefault(source["url"], []).append(city["id"])
    return urls


def probe(url):
    """("ok" | "dead" | "unsure", Grund). Sperren für Automaten gelten nicht als tot."""
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (compatible; link-check)",
                                                   "Accept": "text/html,*/*"})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return "ok", str(response.status)
    except urllib.error.HTTPError as error:
        return ("dead" if error.code in (404, 410) else "unsure"), f"HTTP {error.code}"
    except urllib.error.URLError as error:
        gone = isinstance(error.reason, socket.gaierror)
        return ("dead" if gone else "unsure"), str(error.reason)
    except Exception as error:
        return "unsure", str(error) or type(error).__name__


def check_links(urls):
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        results = dict(zip(urls, pool.map(probe, urls)))
    dead = []
    for url, (state, reason) in sorted(results.items()):
        if state == "ok":
            continue
        line = f"{', '.join(urls[url])}: {url} ({reason})"
        if state == "dead":
            dead.append(line)
            print(f"::error title=Toter Quellenlink::{line}")
        else:
            print(f"::warning title=Quellenlink nicht prüfbar::{line}")
    print(f"{len(urls)} Quellenlinks geprüft, {len(dead)} tot.")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(f"## Quellenlinks\n\n{len(urls)} geprüft, {len(dead)} tot.\n\n")
            handle.writelines(f"- {line}\n" for line in dead)
    return dead


def main():
    parser = argparse.ArgumentParser(description="Prüft TrendCatalog.json.")
    parser.add_argument("path", nargs="?", default=DEFAULT_PATH)
    parser.add_argument("--links", action="store_true", help="Quellenlinks aufrufen und tote melden")
    args = parser.parse_args()
    with open(args.path, "rb") as handle:
        data = handle.read(SIZE_LIMIT + 1)
    errors = check(data)
    for error in errors:
        print(f"::error title=TrendCatalog::{error}")
    if errors:
        return 1
    print("TrendCatalog.json ist in Ordnung.")
    if args.links and check_links(source_urls(data)):
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
