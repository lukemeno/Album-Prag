#!/usr/bin/env python3
"""Trägt eine neue Swift-Datei ohne Xcode ins Projekt ein: add_swift_file.py <Pfad> <Datei im selben Ordner und Target>"""
import hashlib
import os
import re
import sys

PROJECT = os.path.join(os.path.dirname(__file__), "..", "Album.xcodeproj", "project.pbxproj")


def main(new: str, sibling: str) -> None:
    text = open(PROJECT, encoding="utf-8").read()
    name, near = os.path.basename(new), os.path.basename(sibling)
    if f"/* {name} */" in text:
        sys.exit(f"{name} steht schon im Projekt.")
    ref = hashlib.sha256(f"ref:{new}".encode()).hexdigest()[:24].upper()
    build = hashlib.sha256(f"build:{new}".encode()).hexdigest()[:24].upper()
    lines = []
    seen = 0
    for line in text.splitlines(keepends=True):
        lines.append(line)
        if f"/* {near}" in line:
            old_ref = re.search(r"fileRef = ([0-9A-F]{24})", line)
            copy = line.replace(near, name)
            ids = re.findall(r"\b[0-9A-F]{24}\b", copy)
            is_build = f"{near} in Sources" in line
            copy = copy.replace(ids[0], build if is_build else ref, 1)
            if old_ref:
                copy = copy.replace(old_ref.group(1), ref)
            lines.append(copy)
            seen += 1
    if seen != 4:
        sys.exit(f"{near} kommt {seen} statt 4 Mal vor, nichts geändert.")
    open(PROJECT, "w", encoding="utf-8").write("".join(lines))


if __name__ == "__main__":
    main(*sys.argv[1:])
