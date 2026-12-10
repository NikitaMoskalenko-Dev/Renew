#!/usr/bin/env python3
"""Compares the catalog with the keys the Swift compiler actually extracted from the sources.

Build the app with SWIFT_EMIT_LOC_STRINGS=YES first, then:
    python3 Tools/l10n/check_keys.py <derived-data-dir>
Reports keys used in code but missing from the catalog, and catalog keys no code uses.
"""
import glob
import json
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
catalog = json.loads((root / "Resources" / "Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]

used = {}
pattern = sys.argv[1] + "/Build/Intermediates.noindex/Renew.build/*/*.build/Objects-normal/*/*.stringsdata"
for path in glob.glob(pattern):
    data = json.load(open(path))
    for entries in data.get("tables", {}).get("Localizable", []) and [data["tables"]["Localizable"]] or []:
        for entry in entries:
            used.setdefault(entry["key"], data["source"].split("Renew/")[-1])

missing = sorted(set(used) - set(catalog))
unused = sorted(set(catalog) - set(used))
print(f"{len(used)} keys in code, {len(catalog)} in catalog")
for key in missing:
    print(f"MISSING from catalog: {key!r}  ({used[key]})")
for key in unused:
    print(f"UNUSED in catalog:    {key!r}")
sys.exit(1 if missing else 0)
