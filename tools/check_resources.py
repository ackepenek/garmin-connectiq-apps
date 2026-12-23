#!/usr/bin/env python3
"""Static checks that need no Garmin SDK. Usage: check_resources.py APP_FOLDER

- every .xml file is well formed
- no strings.xml has the same string id twice (the second one silently wins)
- every language has the same string ids as res/base
"""
import collections
import pathlib
import sys
import xml.etree.ElementTree as ET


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
        for f, have in ids.items():
            errors += [f"{f}: missing string id {i}" for i in sorted(base - have)]
            errors += [f"{f}: string id {i} is not in res/base" for i in sorted(have - base)]
    for e in errors:
        print(e)
    print(f"{app}: {len(files)} xml files, {len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(pathlib.Path(sys.argv[1])))
