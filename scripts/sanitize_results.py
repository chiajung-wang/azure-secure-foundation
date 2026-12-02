"""Remove IDs and personal data from scanner output before a commit.

Usage: python3 -I scripts/sanitize_results.py <replacements.json> <file> [<file> ...]

replacements.json maps each private value to a placeholder, for example
{"00000000-0000-0000-0000-000000000000": "<sub-management>"}. Keep that
file outside the repo. The script also replaces email addresses and
user principal names, and fails if a private value is still present.
"""

import json
import re
import sys

EMAIL = re.compile(r"[A-Za-z0-9._%+-]+(?:#EXT#)?@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")


def main():
    replacements = json.load(open(sys.argv[1]))
    # Replace longer values first, so a short value does not split a long one.
    ordered = sorted(replacements.items(), key=lambda kv: -len(kv[0]))
    bad = False
    for path in sys.argv[2:]:
        text = open(path, encoding="utf-8", errors="replace").read()
        for value, placeholder in ordered:
            text = re.sub(re.escape(value), placeholder, text, flags=re.IGNORECASE)
        text = EMAIL.sub("<user>", text)
        open(path, "w", encoding="utf-8").write(text)
        left = [v for v, _ in ordered if v.lower() in text.lower()]
        if left:
            bad = True
            print(f"FAIL {path}: {len(left)} private values remain")
        else:
            print(f"ok   {path}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
