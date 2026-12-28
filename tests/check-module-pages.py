#!/usr/bin/env python3
"""Validate manual module manifests and page files."""

import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
modules_dir = root / "modules"
errors = []

if not modules_dir.is_dir():
    raise SystemExit("missing modules directory")

for module_dir in sorted(path for path in modules_dir.iterdir() if path.is_dir()):
    manifest = module_dir / "module.nix"
    if not manifest.is_file():
        errors.append(f"{module_dir.relative_to(root)}: missing module.nix")
        continue
    text = manifest.read_text(encoding="utf-8")
    id_match = re.search(r'id\s*=\s*"([^"]+)"', text)
    if not id_match:
        errors.append(f"{manifest.relative_to(root)}: missing id")
    elif id_match.group(1) != module_dir.name:
        errors.append(
            f"{manifest.relative_to(root)}: id {id_match.group(1)} does not match {module_dir.name}"
        )
    files = re.findall(r'file\s*=\s*"([^"]+)"', text)
    if not files:
        errors.append(f"{manifest.relative_to(root)}: no page files")
    seen = set()
    for name in files:
        if name in seen:
            errors.append(f"{manifest.relative_to(root)}: duplicate page {name}")
        seen.add(name)
        if not (module_dir / "pages" / name).is_file():
            errors.append(f"{module_dir.relative_to(root)}: missing page {name}")

cover = modules_dir / "core" / "pages" / "index.md"
if not cover.is_file():
    errors.append("missing modules/core/pages/index.md")

if errors:
    print("\n".join(errors), file=sys.stderr)
    raise SystemExit(1)
