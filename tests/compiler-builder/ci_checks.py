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
summary_script = step_run("SUMMARY links resolve")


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
    (root / "src").mkdir()
    (root / "src" / "index.md").write_text("# Fixture\n", encoding="utf-8")


def copy_tree(root):
    shutil.copy(source_root / "README.md", root / "README.md")
    shutil.copytree(source_root / "src", root / "src")
    for path in root.rglob("*"):
        path.chmod(0o755 if path.is_dir() else 0o644)
    (root / "README.md").chmod(0o644)


# INVENTORY: ci.2.2
def test_broken_relative_link_fails_lychee():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        clean_tree(root)
        (root / "src" / "index.md").write_text(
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
            (root / "src" / "token.md").write_text(f"{token}\n", encoding="utf-8")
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
        (root / "src" / "todo.md").write_text("TODO\n", encoding="utf-8")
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


# INVENTORY: ci.3.6
def test_placeholder_scan_allows_unreleased_marker():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        index = (root / "src" / "index.md").read_text(encoding="utf-8")
        if "unreleased-marker" not in index:
            fail("ci.3.6", "src/index.md has no unreleased-marker comment")
        result = run(placeholder_script, root)
        if result.returncode != 0:
            fail("ci.3.6", f"scan failed: {result.stderr.strip()}")


# INVENTORY: ci.3.7
def test_placeholder_scan_covers_readme():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "README.md").write_text("TODO\n", encoding="utf-8")
        result = run(placeholder_script, root)
        if result.returncode == 0:
            fail("ci.3.7", "scan did not read README.md")


# INVENTORY: ci.4.1
def test_summary_links_resolve():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        result = run(summary_script, root)
        if result.returncode != 0:
            fail("ci.4.1", f"summary links failed: {result.stderr.strip()}")


# INVENTORY: ci.4.2
def test_summary_missing_page_reports_and_fails():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        with (root / "src" / "SUMMARY.md").open("a", encoding="utf-8") as summary:
            summary.write("- [Missing](missing.md)\n")
        result = run(summary_script, root)
        if result.returncode == 0:
            fail("ci.4.2", "summary check accepted a missing page")
        if "missing page: src/missing.md" not in result.stderr:
            fail("ci.4.2", f"missing stderr line: {result.stderr.strip()}")


# INVENTORY: ci.4.3
def test_summary_strips_anchor_suffix():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        with (root / "src" / "SUMMARY.md").open("a", encoding="utf-8") as summary:
            summary.write("- [Index](index.md#reading-the-chapters)\n")
        result = run(summary_script, root)
        if result.returncode != 0:
            fail("ci.4.3", f"anchored link failed: {result.stderr.strip()}")


# INVENTORY: ci.4.4
def test_summary_skips_url_targets():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        with (root / "src" / "SUMMARY.md").open("a", encoding="utf-8") as summary:
            summary.write("- [Site](https://example.org/x.md)\n")
            summary.write("- [Mail](mailto:someone@example.org)\n")
        result = run(summary_script, root)
        if result.returncode != 0:
            fail("ci.4.4", f"URL target failed: {result.stderr.strip()}")


# INVENTORY: ci.4.5
def test_summary_step_exits_zero():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        result = run(summary_script, root)
        if result.returncode != 0:
            fail("ci.4.5", f"summary step exited {result.returncode}")


# INVENTORY: ci.4.6
def test_summary_does_not_check_anchors():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        copy_tree(root)
        with (root / "src" / "SUMMARY.md").open("a", encoding="utf-8") as summary:
            summary.write("- [Index](index.md#not-a-real-anchor)\n")
        result = run(summary_script, root)
        if result.returncode != 0:
            fail("ci.4.6", f"anchor was checked: {result.stderr.strip()}")


tests = [
    test_broken_relative_link_fails_lychee,
    test_placeholder_scan_matches_tokens,
    test_placeholder_scan_excludes_notes,
    test_placeholder_scan_reports_and_fails,
    test_placeholder_scan_passes_clean_tree,
    test_placeholder_scan_skips_non_markdown,
    test_placeholder_scan_allows_unreleased_marker,
    test_placeholder_scan_covers_readme,
    test_summary_links_resolve,
    test_summary_missing_page_reports_and_fails,
    test_summary_strips_anchor_suffix,
    test_summary_skips_url_targets,
    test_summary_step_exits_zero,
    test_summary_does_not_check_anchors,
]

for test in tests:
    test()

print(f"compiler-builder ci checks passed ({len(tests)} tests)")
