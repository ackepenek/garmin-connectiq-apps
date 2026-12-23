#!/usr/bin/env python3
"""Check rally/CHANGELOG.md in a pull request. Usage: check_changelog.py BASE_REF

It compares HEAD with the merge base of BASE_REF and HEAD, so commit your work first.
- a change of the app needs a new "- " line under "## Unreleased" (not with NO_CHANGELOG=true)
- "## Unreleased" has only short "- " lines
- the sections of released versions stay as they are
"""
import os
import re
import subprocess
import sys

CHANGELOG = "rally/CHANGELOG.md"
MAX_ITEM, MIN_ITEM, MAX_TOTAL = 200, 10, 4000  # 4000: the limit of "What's new" in the Garmin store
EXAMPLE = "- Padel: the serve side is now easier to see on small watches."
APP = re.compile(r"rally/(source/|res/|manifest\.xml$|monkey\.jungle$)")
NOT_APP = re.compile(r"rally/source/(.*Test|Screens)\.mc$")  # tests and store pictures


def git(*args):
    r = subprocess.run(["git", *args], capture_output=True)
    if r.returncode:
        sys.exit(f"git {args[0]} failed: {r.stderr.decode(errors='replace').strip()}\n"
                 "Is the base ref right, and is the git history deep enough?")
    return r.stdout.decode("utf-8", errors="replace")


def sections(text):
    """[(heading, [lines])]; the first heading is '' for the text before all sections."""
    out = [("", [])]
    for line in text.split("\n"):
        if line.startswith("## "):
            out.append((line.rstrip(), []))
        elif line.strip():
            out[-1][1].append(line.rstrip())
    return out


def unreleased(secs):
    return next((lines for head, lines in secs if head == "## Unreleased"), [])


def items(lines):
    """Join each "- " line with its indented lines. Returns (items, wrong lines)."""
    found, wrong = [], []
    for line in lines:
        if line.startswith("- ") or line == "-":
            found.append(line[2:].strip())
        elif line.startswith(" ") and found and not line.lstrip().startswith(("- ", "* ")):
            found[-1] += " " + line.strip()
        else:
            wrong.append(line)
    return found, wrong


def check_format(lines):
    found, wrong = items(lines)
    errors = [f'This line under "## Unreleased" is not a "- " line: {line!r}. Start each change with "- ". '
              "Start the next lines of a long text with two spaces. Do not use lists in lists." for line in wrong]
    for item in found:
        if len(item) > MAX_ITEM:
            errors.append(f"This line has {len(item)} characters, the limit is {MAX_ITEM}. "
                          f"Make it shorter: {item[:60]!r}...")
        if len(item) < MIN_ITEM or not re.search(r"\w\W+\w", item):
            errors.append(f"This line is too short to be clear: {item!r}. Say what changes for the user.")
        if not item.isprintable():
            errors.append(f"This line has a tab or a hidden character: {item[:60]!r}. Use normal spaces.")
    total = len("\n".join(lines))
    if total > MAX_TOTAL:
        errors.append(f'"## Unreleased" has {total} characters, the limit is {MAX_TOTAL}. '
                      "Make your line shorter, or ask the maintainer for help.")
    return errors


def check_released(old, new):
    """Everything except the lines under "## Unreleased" must be the same as in the base."""
    heads = [head for head, _ in new]
    if heads.count("## Unreleased") != 1 or heads[1] != "## Unreleased":
        return ['The first section must be "## Unreleased", and only one time. Put this heading back.']
    old = [s for s in old if s[0] != "## Unreleased"]
    new = [s for s in new if s[0] != "## Unreleased"]
    if old == new:
        return []
    before = dict(old)
    changed = [head or "the text at the top" for head, lines in new if before.get(head) != lines]
    changed += [head for head, _ in old if head not in heads]
    return [f"You changed a part that must stay as it is: {', '.join(changed) or 'the order of the versions'}. "
            'Undo this change, and put your line under "## Unreleased". If you did not change it, a release came '
            'after you started: update your branch from main, then move your line up to "## Unreleased".']


def main(base_ref):
    base = git("merge-base", base_ref, "HEAD").strip()
    files = git("diff", "--no-renames", "--name-only", "-z", base, "HEAD").split("\0")
    app = [f for f in files if APP.match(f) and not NOT_APP.match(f)]
    if not git("ls-tree", "HEAD", "--", CHANGELOG):
        errors = [f"{CHANGELOG} is missing. Put it back."]
    else:
        text = git("show", f"HEAD:{CHANGELOG}")
        old = sections(git("show", f"{base}:{CHANGELOG}").replace("\r", ""))
        new = sections(text.replace("\r", ""))
        errors = ["The file has Windows line ends (CRLF). Save it with LF."] if "\r" in text else []
        errors += check_released(old, new) + check_format(unreleased(new))
        added = set(items(unreleased(new))[0]) - set(items(unreleased(old))[0])
        if app and not added and os.environ.get("NO_CHANGELOG") != "true":
            errors.append(f'You changed the app ({app[0]!r}), but there is no new line under "## Unreleased". '
                          "Add one line that says what a watch user will notice. If a user will notice nothing, "
                          "say so in the pull request. The maintainer can then add the label no-changelog.")
    for e in errors:
        print(f"{CHANGELOG}: {e}")
    if errors:
        print(f'\nExample:\n\n## Unreleased\n{EXAMPLE}\n\nMore help: "The changelog line" in CONTRIBUTING.md')
    else:
        print(f"{CHANGELOG}: OK")
    return 1 if errors else 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1]))
