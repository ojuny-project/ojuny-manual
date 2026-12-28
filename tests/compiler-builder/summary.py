#!/usr/bin/env python3
"""Check module page files and relative Markdown links in a manual tree."""

import pathlib
import subprocess
import sys

root = pathlib.Path(sys.argv[1])
scripts = pathlib.Path(__file__).resolve().parent

for script, target in (
    ("check-module-pages.py", root),
    ("check-manual-links.py", root / "modules"),
):
    result = subprocess.run([sys.executable, str(scripts.parent / script), str(target)])
    if result.returncode != 0:
        raise SystemExit(result.returncode)
