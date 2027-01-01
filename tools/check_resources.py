#!/usr/bin/env python3
"""Static checks that need no Garmin SDK. Usage: check_resources.py APP_FOLDER

- every .xml file is well formed
- no strings.xml has the same string id twice (the second one silently wins)
- every language has the same string ids as res/base, but for the ids in APP_FOLDER/same_as_english.txt
  (these texts are left out on purpose: the watch shows the text of res/base)
"""
import collections
import pathlib
import sys
import xml.etree.ElementTree as ET


def read_same(f):
    """Lines like "deu: Id1 Id2"."""
    if not f.exists():
        return {}
    lines = [x for x in f.read_text(encoding="utf-8").splitlines() if x.strip() and not x.startswith("#")]
    return {lang.strip(): set(ids.split()) for lang, ids in (x.split(":", 1) for x in lines)}


def main(app):
    errors, ids = [], {}
    files = [f for f in sorted(app.rglob("*.xml")) if "bin" not in f.relative_to(app).parts]
    if not files:
        errors.append(f"{app}: no .xml files found")
    for f in files:
        try:
            root = ET.parse(f).getroot()
        except ET.ParseError as e:
            errors.append(f"{f}: {e}")
            continue
        if f.name == "strings.xml":
            count = collections.Counter(s.get("id") for s in root.iter("string"))
            errors += [f"{f}: duplicate string id {i}" for i, n in count.items() if n > 1]
            ids[f] = set(count)
    base = ids.pop(app / "res/base/strings/strings.xml", None)
    if base is not None:
        same = read_same(app / "same_as_english.txt")
        for f, have in ids.items():
            left_out = same.get(f.parent.parent.name, set())
            errors += [f"{f}: missing string id {i}" for i in sorted(base - have - left_out)]
            errors += [f"{f}: {i} is translated, remove it from same_as_english.txt" for i in sorted(left_out & have)]
            errors += [f"same_as_english.txt: {i} is not in res/base" for i in sorted(left_out - base)]
            errors += [f"{f}: string id {i} is not in res/base" for i in sorted(have - base)]
    for e in errors:
        print(e)
    print(f"{app}: {len(files)} xml files, {len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(pathlib.Path(sys.argv[1])))
