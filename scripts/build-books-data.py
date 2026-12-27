#!/usr/bin/env python3
"""Build src/data/books.json from a BookOrbit export JSON.

Input is the JSON array the Robin sync (sawlemon/homelab
stacks/bookorbit/scripts/portfolio-books-sync.py) writes. Kept for local
re-runs and tests; the monthly automation runs on hplaptop.

Usage: python3 scripts/build-books-data.py <bookorbit-export.json>
"""
import json
import sys
from datetime import date
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "src" / "data" / "books.json"
FIELDS = ("id", "title", "author", "status", "readDate", "dateAdded",
          "publishedYear", "pages", "format", "currentPosition")


def build(raw):
    books = []
    for row in raw:
        if row.get("status") not in ("read", "currently-reading"):
            continue
        books.append({k: row.get(k) for k in FIELDS})
    if not books:
        sys.exit("no read or currently-reading books in export")
    return books


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: build-books-data.py <bookorbit-export.json>")
    raw = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    books = build(raw)
    data = {"generated": date.today().isoformat(), "books": books}
    OUT.write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    reading = sum(1 for b in books if b["status"] == "currently-reading")
    print(f"wrote {OUT} ({len(books)} books: {len(books) - reading} read, {reading} currently reading)")


if __name__ == "__main__":
    main()
