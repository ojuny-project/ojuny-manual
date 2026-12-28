#!/usr/bin/env bash
set -euo pipefail

manual=$1
source_root=$2

fail() {
  printf 'FAIL %s: %s\n' "$1" "$2" >&2
  exit 1
}

# INVENTORY: flake.7.3
test_path_prints_markdown_dir() {
  local actual expected
  actual=$("$manual/bin/ojuny-manual" --path)
  expected="$manual/share/ojuny-manual/md"
  [ "$actual" = "$expected" ] ||
    fail flake.7.3 "--path printed '$actual', expected '$expected'"
}

# INVENTORY: flake.7.4
test_list_contains_reading_offline() {
  "$manual/bin/ojuny-manual" --list | grep -xF 'Reading offline' >/dev/null ||
    fail flake.7.4 "'Reading offline' missing from --list"
}

# INVENTORY: flake.7.5
test_desktop_entry_installed() {
  local desktop
  desktop=$manual/share/applications/ojuny-manual.desktop
  [ -f "$desktop" ] || fail flake.7.5 "missing $desktop"
}

# INVENTORY: flake.7.6
test_desktop_entry_exec_and_terminal() {
  local desktop
  desktop=$manual/share/applications/ojuny-manual.desktop
  grep -qxF 'Exec=ojuny-manual --gui' "$desktop" ||
    fail flake.7.6 "Exec=ojuny-manual --gui missing"
  grep -qxF 'Terminal=false' "$desktop" ||
    fail flake.7.6 "Terminal=false missing"
}

# INVENTORY: flake.8.3
test_summary_check_passes() {
  python3 "$source_root/tests/compiler-builder/summary.py" "$source_root"
}

test_path_prints_markdown_dir
test_list_contains_reading_offline
test_desktop_entry_installed
test_desktop_entry_exec_and_terminal
test_summary_check_passes

printf 'compiler-builder flake checks passed\n'
