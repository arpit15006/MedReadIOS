#!/usr/bin/env python3
"""
Build MedRead's salt-keyed knowledge file (uses + side effects + therapeutic
class) by joining a brand-keyed "usage" CSV to the existing brand->salt dataset.

Usage:
    python3 scripts/build_salt_uses.py "<250k_usage.csv>" [brand_salt.json] [out.json]

Defaults:
    brand_salt.json : MedRead/Resources/brand_salt.json
    out.json        : MedRead/Resources/salt_uses.json

The usage CSV is keyed by brand/product name (no salt column), so we derive a
brand base the same way the brand dataset did, look up its salt, and aggregate
the most common uses / side effects / therapeutic class per salt.

LICENCE NOTE: usage datasets like this are typically scraped (NonCommercial).
Fine for development/demo; replace with a license-clean source before a paid
release. Output is labelled as derived sample data in the app.
"""

import csv
import re
import json
import os
import sys
from collections import defaultdict, Counter

DEFAULT_BRAND = "MedRead/Resources/brand_salt.json"
DEFAULT_OUT = "MedRead/Resources/salt_uses.json"

form_words = re.compile(
    r'\b(Tablet|Tablets|Capsule|Capsules|Syrup|Injection|Suspension|Drop|Drops|Cream|Gel|'
    r'Ointment|Solution|Lotion|Powder|Inhaler|Spray|Sachet|Respules|Infusion|Granules|'
    r'Kit|Soap|Shampoo|Gargle|Mouthwash|Liquid|Paste|Oil|Serum|Wash|Cap|Tab)\b', re.I)


def brand_base(name):
    cut = len(name)
    m = re.search(r'\s\d', name)
    if m:
        cut = min(cut, m.start())
    fm = form_words.search(name)
    if fm:
        cut = min(cut, fm.start())
    p = name.find(' | ')
    if p != -1:
        cut = min(cut, p)
    return name[:cut].strip(" -.,|")


def norm(s):
    return "".join(ch for ch in s.lower() if ch.isalnum())


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    usage_csv = sys.argv[1]
    brand_path = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_BRAND
    out = sys.argv[3] if len(sys.argv) > 3 else DEFAULT_OUT

    # brand base -> salt
    brand_to_salt = {}
    with open(brand_path, encoding="utf-8") as f:
        for e in json.load(f):
            if e.get("salt"):
                brand_to_salt[norm(e["brand"])] = e["salt"]
    print(f"brand->salt entries: {len(brand_to_salt)}", file=sys.stderr)

    uses_by_salt = defaultdict(Counter)
    effects_by_salt = defaultdict(Counter)
    class_by_salt = defaultdict(Counter)

    rows = 0
    joined = 0
    with open(usage_csv, encoding="utf-8-sig") as f:
        r = csv.DictReader(f)
        use_cols = [c for c in r.fieldnames if c.startswith("use")]
        eff_cols = [c for c in r.fieldnames if c.startswith("sideEffect")]
        tclass = "Therapeutic Class"
        for row in r:
            rows += 1
            salt = brand_to_salt.get(norm(brand_base(row.get("name", ""))))
            if not salt:
                continue
            joined += 1
            for c in use_cols:
                v = (row.get(c) or "").strip()
                if v and v.upper() != "NA":
                    uses_by_salt[salt][v] += 1
            for c in eff_cols:
                v = (row.get(c) or "").strip()
                if v and v.upper() != "NA":
                    effects_by_salt[salt][v] += 1
            tc = (row.get(tclass) or "").strip()
            if tc and tc.upper() != "NA":
                class_by_salt[salt][tc] += 1

    def core(use):
        u = use.lower().strip()
        for p in ("treatment of ", "prevention of ", "treatment and prevention of "):
            if u.startswith(p):
                u = u[len(p):]
        return u.strip(" .")

    def top_uses(counter):
        # Merge "Treatment of X" / "Prevention of X" / "X" by core phrase, then
        # keep the strongest 1-3, dropping the long tail of cross-brand noise.
        merged = Counter()
        display = {}
        for use, cnt in counter.items():
            k = core(use)
            if not k:
                continue
            merged[k] += cnt
            # Prefer a verbose, readable display form.
            if k not in display or (use.lower().startswith(("treatment", "prevention")) and not display[k].lower().startswith(("treatment", "prevention"))):
                display[k] = use
        ranked = merged.most_common()
        if not ranked:
            return []
        top_count = ranked[0][1]
        out = []
        for k, cnt in ranked[:3]:
            if cnt >= max(2, 0.4 * top_count):
                out.append(display[k].strip(" ."))
        return out

    entries = []
    for salt in sorted(uses_by_salt.keys() | effects_by_salt.keys()):
        uses = top_uses(uses_by_salt[salt])
        effects = [e for e, _ in effects_by_salt[salt].most_common(6)]
        tclass_top = class_by_salt[salt].most_common(1)
        if not uses:
            continue
        entries.append({
            "salt": salt,
            "uses": ". ".join(uses) + ".",
            "sideEffects": effects,
            "therapeuticClass": tclass_top[0][0] if tclass_top else "",
            "source": "Derived from a public India medicines usage dataset (sample/illustrative). Not from an authoritative clinical source.",
        })

    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        json.dump(entries, f, ensure_ascii=False, separators=(",", ":"))

    print(f"usage rows:           {rows}")
    print(f"rows joined to salt:  {joined} ({100*joined/rows:.1f}%)")
    print(f"unique salts written: {len(entries)}")
    print(f"output:               {out} ({os.path.getsize(out)/1e6:.2f} MB)")
    print("\n--- samples ---")
    for e in entries[:6]:
        print(f"  {e['salt']!r}\n     uses: {e['uses']!r}\n     effects: {e['sideEffects']}\n     class: {e['therapeuticClass']!r}")


if __name__ == "__main__":
    main()
