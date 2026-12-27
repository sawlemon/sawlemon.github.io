#!/usr/bin/env python3
"""Merge a BookOrbit export JSON into src/data/books.json.

BookOrbit is the source going forward: its read/reading books upsert into
the data file. Books already in books.json but absent from BookOrbit are
kept as history and never deleted by the sync.

Input is the JSON array the Robin sync (sawlemon/homelab
stacks/bookorbit/scripts/portfolio-books-sync.py) writes. Kept for local
re-runs and tests; the monthly automation runs on hplaptop.

Usage: python3 scripts/build-books-data.py <bookorbit-export.json>
"""
import json
import re
import sys
from datetime import date
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "src" / "data" / "books.json"
FIELDS = ("id", "title", "author", "status", "readDate", "dateAdded",
          "publishedYear", "pages", "format", "currentPosition")


def norm_title(title):
    return " ".join(re.sub(r"[^a-z0-9 ]", " ", title.lower().split(":")[0]).split())


def order(books):
    reading = [b for b in books if b["status"] == "currently-reading"]
    dated = sorted((b for b in books if b["status"] == "read" and b["readDate"]),
                   key=lambda b: (b["readDate"], b["id"]), reverse=True)
    undated = sorted((b for b in books if b["status"] == "read" and not b["readDate"]),
                     key=lambda b: (b["dateAdded"] or "", b["id"]), reverse=True)
    return reading + dated + undated


def merge(existing, incoming):
    """Upsert incoming (BookOrbit) books into existing by id, then by title."""
    by_id = {b["id"]: i for i, b in enumerate(existing)}
    by_title = {norm_title(b["title"]): i for i, b in enumerate(existing)}
    merged = list(existing)
    for row in incoming:
        if row.get("status") not in ("read", "currently-reading"):
            continue
        book = {k: row.get(k) for k in FIELDS}
        idx = by_id.get(book["id"], by_title.get(norm_title(book["title"])))
        if idx is None:
            by_id[book["id"]] = len(merged)
            by_title[norm_title(book["title"])] = len(merged)
            merged.append(book)
        else:
            # Keep the existing id when matched by title (e.g. legacy ids).
            merged[idx] = {**book, "id": merged[idx]["id"]}
    return order(merged)


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: build-books-data.py <bookorbit-export.json>")
    raw = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    existing = []
    if OUT.exists():
        existing = json.loads(OUT.read_text(encoding="utf-8")).get("books", [])
    books = merge(existing, raw)
    if not books:
        sys.exit("no books after merge; leaving books.json untouched")
    data = {"generated": date.today().isoformat(), "books": books}
    OUT.write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    reading = sum(1 for b in books if b["status"] == "currently-reading")
    print(f"wrote {OUT} ({len(books)} books: {len(books) - reading} read, {reading} currently reading)")


if __name__ == "__main__":
    main()
