#!/usr/bin/env python3
"""
Convert a public India-medicines CSV into MedRead's bundled brand->salt dataset.

Usage:
    python3 scripts/convert_meds.py "<input.csv>" [output.json]

Default output: MedRead/Resources/brand_salt.json

The source CSV is messy: the composition (active ingredients) is mashed together
with manufacturer text in the raw columns. This script:
  1. Takes the clean product name from the "Medicine Name" column.
  2. Derives a brand base by stripping strength/form/marketing suffixes.
  3. Extracts the composition run ("Salt (strength) + Salt2 (strength) ...") from
     the "Product Name" blob, and ungluess the first ingredient (which is stuck to
     the manufacturer) using a vocabulary of ingredient names learned from the
     cleanly-delimited later ingredients across the whole file.
  4. Deduplicates by brand base, preferring an entry that has a recovered salt.

NOTE: This recovers an active ingredient for ~98% of rows; the rest get an empty
salt. Verify the LICENCE of your source CSV before shipping the output.
"""

import csv
import re
import json
import os
import sys

DEFAULT_OUT = "MedRead/Resources/brand_salt.json"

avail = re.compile(r'(not available|ADD|currently unavailable|out of stock)\s*$', re.I)
run_re = re.compile(
    r'([A-Za-z][A-Za-z0-9\'’\-\.\s]*?\(\s*[\d.]+[^)]*\)'
    r'(?:\s*\+\s*[A-Za-z][A-Za-z0-9\'’\-\.\s]*?\([^)]*\))*)'
)
seg_split = re.compile(r'\s*\+\s*')
name_of_seg = re.compile(r'^(.*?)\s*\(')
form_words = re.compile(
    r'\b(Tablet|Tablets|Capsule|Capsules|Syrup|Injection|Suspension|Drop|Drops|Cream|Gel|'
    r'Ointment|Solution|Lotion|Powder|Inhaler|Spray|Sachet|Respules|Infusion|Granules|'
    r'Kit|Soap|Shampoo|Gargle|Mouthwash|Liquid|Paste|Oil|Serum|Wash|Cap|Tab)\b', re.I)

MFG_SUFFIX = {
    "ltd", "limited", "pvt", "private", "healthcare", "health", "pharma", "pharmaceutical",
    "pharmaceuticals", "remedies", "biotech", "biotec", "laboratories", "laboratory", "labs",
    "lab", "lifesciences", "sciences", "science", "formulations", "formulation", "drugs",
    "drug", "organics", "industries", "inc", "llp", "company", "co", "international",
    "ventures", "lifecare", "life", "care", "cures", "cure", "generics", "overseas",
    "exports", "impex", "medico", "medilabs", "bio", "medi", "therapeutics", "specialities",
    "speciality", "nutrition", "wellness", "global", "india",
}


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


def extract_comp_run(blob):
    b = avail.sub('', blob).strip()
    last = ""
    for mm in run_re.finditer(b):
        last = mm.group(1)
    return last.strip()


def seg_names(run):
    out = []
    for seg in seg_split.split(run):
        m = name_of_seg.match(seg)
        if m:
            out.append(m.group(1).strip())
    return out


def clean_first(glued, vocab):
    g = glued.strip()
    low = g.lower()
    best = ""
    for v in vocab:
        if len(v) > len(best) and low.endswith(v):
            best = v
    if best:
        return g[len(g) - len(best):]
    spaced = re.sub(r'(?<=[a-z])(?=[A-Z])', ' ', g)
    toks = spaced.split()
    while toks and toks[0].lower() in MFG_SUFFIX:
        toks.pop(0)
    return toks[-1] if toks else ""


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    src = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_OUT

    # Pass 1 — learn an ingredient vocabulary from cleanly-delimited ingredients.
    vocab_count = {}
    rows_cache = []
    with open(src, encoding="utf-8-sig") as f:
        r = csv.reader(f)
        next(r)
        for row in r:
            if len(row) < 9:
                continue
            name = row[4].strip()
            if not name:
                continue
            run = extract_comp_run(row[2])
            rows_cache.append((name, run))
            for s in seg_names(run)[1:]:
                key = s.strip(" -.,").lower()
                if 3 <= len(key) <= 40 and key.isascii():
                    vocab_count[key] = vocab_count.get(key, 0) + 1
    vocab = {k for k, c in vocab_count.items() if c >= 3}

    # Pass 2 — build brand -> salt, deduplicated by brand base.
    result = {}
    recovered = 0
    total = 0
    for name, run in rows_cache:
        total += 1
        bb = brand_base(name)
        if not bb:
            continue
        norm = "".join(ch for ch in bb.lower() if ch.isalnum())
        if len(norm) < 3:
            continue
        key = bb.lower()
        names = seg_names(run)
        salt = ""
        if names:
            first = clean_first(names[0], vocab)
            parts = [first] + [s.strip(" -.,") for s in names[1:]]
            parts = [p for p in parts if p]
            salt = " + ".join(parts)
            if first:
                recovered += 1
        if key not in result:
            result[key] = {"brand": bb, "salt": salt}
        elif not result[key]["salt"] and salt:
            result[key] = {"brand": bb, "salt": salt}

    entries = sorted(result.values(), key=lambda e: e["brand"].lower())
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        json.dump(entries, f, ensure_ascii=False, separators=(",", ":"))

    print(f"rows parsed:                 {total}")
    print(f"unique brands written:       {len(entries)}")
    print(f"rows with recovered salt:    {recovered} ({100 * recovered / total:.1f}%)")
    print(f"output:                      {out} ({os.path.getsize(out) / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
