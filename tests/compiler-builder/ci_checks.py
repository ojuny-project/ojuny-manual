"""Run the docs workflow snippets against fixtures and assert their contract."""

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

docs_yml = Path(sys.argv[1])
source_root = Path(sys.argv[2])
lychee = sys.argv[3]
docs_text = docs_yml.read_text(encoding="utf-8")


def fail(test_id, message):
    raise SystemExit(f"{test_id}: {message}")


def step_run(step_name):
    lines = docs_text.splitlines()
    start = None
    for index, line in enumerate(lines):
        if line.strip() == f"- name: {step_name}":
            start = index
            break
    if start is None:
        raise SystemExit(f"step not found: {step_name}")

    run_index = None
    for index in range(start + 1, len(lines)):
        stripped = lines[index].strip()
        if stripped == "run: |":
            run_index = index
            break
        if stripped.startswith("- name:"):
            break
    if run_index is None:
        raise SystemExit(f"run block not found: {step_name}")

    base_indent = len(lines[run_index]) - len(lines[run_index].lstrip())
    block = []
    for line in lines[run_index + 1 :]:
        if not line.strip():
            block.append("")
            continue
        indent = len(line) - len(line.lstrip())
        if indent <= base_indent:
            break
        block.append(line[base_indent + 2 :])
    return "\n".join(block).rstrip() + "\n"


def lychee_args():
    for line in docs_text.splitlines():
        stripped = line.strip()
        if stripped.startswith("args:"):
            return stripped[len("args:") :].strip().split()
    raise SystemExit("lychee args not found in docs.yml")


placeholder_script = step_run("Placeholder scan")
module_pages_script = step_run("Module pages resolve")
banned_script = step_run("Banned command scan")

MODULE_MANIFEST = """{
  id = "core";
  title = "Core";
  description = "Core module.";
  order = 10;
  part = "Core";
  requires = [ ];
  pages = [
    { title = "Overview"; file = "index.md"; cover = true; }
  ];
}
"""


def run(script, cwd):
    return subprocess.run(
        ["bash", "-c", script],
        cwd=cwd,
        check=False,
        text=True,
        capture_output=True,
    )


def clean_tree(root):
    (root / "README.md").write_text("# Fixture\n", encoding="utf-8")
    module = root / "modules" / "core"
    (module / "pages").mkdir(parents=True)
    (module / "module.nix").write_text(MODULE_MANIFEST, encoding="utf-8")
    (module / "pages" / "index.md").write_text("# Fixture\n", encoding="utf-8")
    scripts = root / "tests"
    scripts.mkdir()
    for name in ("check-module-pages.py", "check-manual-links.py"):
        shutil.copy(source_root / "tests" / name, scripts / name)


def copy_tree(root):
    shutil.copy(source_root / "README.md", root / "README.md")
    shutil.copytree(source_root / "modules", root / "modules")
    (root / "tests").mkdir()
    for name in ("check-module-pages.py", "check-manual-links.py"):
        shutil.copy(source_root / "tests" / name, root / "tests" / name)
    for path in root.rglob("*"):
        path.chmod(0o755 if path.is_dir() else 0o644)
    (root / "README.md").chmod(0o644)


# INVENTORY: ci.2.2
def test_broken_relative_link_fails_lychee():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        clean_tree(root)
        (root / "modules" / "core" / "pages" / "index.md").write_text(
            "[broken](missing.md)\n", encoding="utf-8"
        )
        result = subprocess.run(
            [lychee, *lychee_args()],
            cwd=root,
            check=False,
            text=True,
            capture_output=True,
        )
        if result.returncode == 0:
            fail("ci.2.2", "lychee accepted a broken relative link")


# INVENTORY: ci.3.1
def test_placeholder_scan_matches_tokens():
    for token in ("TODO", "FIXME", "TBD", "XXX", "PLACEHOLDER", "Lorem ipsum"):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            clean_tree(root)
            (root / "modules" / "core" / "pages" / "token.md").write_text(
                f"{token}\n", encoding="utf-8"
            )
            result = run(placeholder_script, root)
            if result.returncode == 0:
                fail("ci.3.1", f"placeholder scan accepted {token}")


# INVENTORY: ci.3.2
def test_placeholder_scan_excludes_notes():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        clean_tree(root)
        (root / "notes").mkdir()
        (root / "notes" / "todo.md").write_text("TODO\n", encoding="utf-8")
        result = run(placeholder_script, root)
        if result.returncode != 0:
            fail("ci.3.2", f"scan failed on notes/: {result.stderr.strip()}")


# INVENTORY: ci.3.3
def test_placeholder_scan_reports_and_fails():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        clean_tree(root)
        (root / "modules" / "core" / "pages" / "todo.md").write_text(
            "TODO\n", encoding="utf-8"
        )
        result = run(placeholder_script, root)
        if result.returncode == 0:
            fail("ci.3.3", "scan exited 0 on a placeholder")
        if "Placeholder strings remain." not in result.stderr:
            fail("ci.3.3", f"missing stderr message: {result.stderr.strip()}")


# INVENTORY: ci.3.4
def test_placeholder_scan_passes_clean_tree():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        result = run(placeholder_script, root)
        if result.returncode != 0:
            fail("ci.3.4", f"scan failed on the tree: {result.stderr.strip()}")


# INVENTORY: ci.3.5
def test_placeholder_scan_skips_non_markdown():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        clean_tree(root)
        (root / "flake.nix").write_text("# TODO\n", encoding="utf-8")
        result = run(placeholder_script, root)
        if result.returncode != 0:
            fail("ci.3.5", "scan read a non-Markdown file")


# INVENTORY: ci.3.7
def test_placeholder_scan_covers_readme():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "README.md").write_text("TODO\n", encoding="utf-8")
        result = run(placeholder_script, root)
        if result.returncode == 0:
            fail("ci.3.7", "scan did not read README.md")


# INVENTORY: ci.4.1
def test_module_pages_resolve():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        result = run(module_pages_script, root)
        if result.returncode != 0:
            fail("ci.4.1", f"module pages failed: {result.stderr.strip()}")


# INVENTORY: ci.4.2
def test_module_pages_missing_page_fails():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        (root / "modules" / "core" / "pages" / "index.md").unlink()
        result = run(module_pages_script, root)
        if result.returncode == 0:
            fail("ci.4.2", "module pages accepted a missing page")


# INVENTORY: ci.4.3
def test_module_pages_broken_link_fails():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        page = root / "modules" / "core" / "pages" / "index.md"
        page.write_text(page.read_text(encoding="utf-8") + "\n[x](missing.md)\n", encoding="utf-8")
        result = run(module_pages_script, root)
        if result.returncode == 0:
            fail("ci.4.3", "module pages accepted a broken relative link")


# INVENTORY: ci.4.4
def test_banned_command_scan_accepts_clean_tree():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        result = run(banned_script, root)
        if result.returncode != 0:
            fail("ci.4.4", f"banned scan failed: {result.stderr.strip()}")


# INVENTORY: ci.4.5
def test_banned_command_scan_rejects_nix_profile():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        clean_tree(root)
        (root / "README.md").write_text("nix profile install x\n", encoding="utf-8")
        result = run(banned_script, root)
        if result.returncode == 0:
            fail("ci.4.5", "banned scan accepted nix profile")


# INVENTORY: ci.4.6
def test_banned_command_scan_rejects_nixos_rebuild():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        clean_tree(root)
        (root / "README.md").write_text("nixos-rebuild switch\n", encoding="utf-8")
        result = run(banned_script, root)
        if result.returncode == 0:
            fail("ci.4.6", "banned scan accepted nixos-rebuild")


tests = [
    test_broken_relative_link_fails_lychee,
    test_placeholder_scan_matches_tokens,
    test_placeholder_scan_excludes_notes,
    test_placeholder_scan_reports_and_fails,
    test_placeholder_scan_passes_clean_tree,
    test_placeholder_scan_skips_non_markdown,
    test_placeholder_scan_covers_readme,
    test_module_pages_resolve,
    test_module_pages_missing_page_fails,
    test_module_pages_broken_link_fails,
    test_banned_command_scan_accepts_clean_tree,
    test_banned_command_scan_rejects_nix_profile,
    test_banned_command_scan_rejects_nixos_rebuild,
]

for test in tests:
    test()

print(f"compiler-builder ci checks passed ({len(tests)} tests)")
