"""Resolve every Markdown link in src/SUMMARY.md, mirroring checks.manual-summary."""

import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
summary = root / "src" / "SUMMARY.md"
if not summary.exists():
    raise SystemExit("missing src/SUMMARY.md")
text = summary.read_text(encoding="utf-8")
missing = [
    link
    for link in re.findall(r"\]\(([^)]+\.md)\)", text)
    if not (root / "src" / link).exists()
]
if missing:
    print("\n".join(missing))
    raise SystemExit(1)
