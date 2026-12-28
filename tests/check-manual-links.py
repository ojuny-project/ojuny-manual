#!/usr/bin/env python3
"""Check relative Markdown links in a manual source tree or composed tree."""

import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1]).resolve()
errors = []

for path in sorted(root.rglob("*.md")):
    text = path.read_text(encoding="utf-8")
    for target in re.findall(r"\]\(([^)]+)\)", text):
        target = target.strip()
        if target.startswith(("http://", "https://", "mailto:", "#")):
            continue
        target = target.split("#", 1)[0]
        if not target.endswith(".md"):
            continue
        resolved = (path.parent / target).resolve()
        try:
            resolved.relative_to(root)
        except ValueError:
            errors.append(f"{path.relative_to(root)}: link escapes tree: {target}")
            continue
        if not resolved.is_file():
            errors.append(f"{path.relative_to(root)}: missing link target: {target}")

if errors:
    print("\n".join(errors), file=sys.stderr)
    raise SystemExit(1)
