#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
eikasia_bin="${EIKASIA_BIN:-e}"

if ! command -v "$eikasia_bin" >/dev/null 2>&1; then
	echo "eikasia binary not found: $eikasia_bin (set EIKASIA_BIN)" >&2
	exit 1
fi

tmp="$(mktemp -d "${TMPDIR:-/tmp}/eikasia-nvim-test.XXXXXX")"
socket="$tmp/eikasia.sock"
data="$tmp/data"
config="$tmp/config.toml"
work="$tmp/work"
pid=""

cleanup() {
	if [ -n "$pid" ]; then
		kill "$pid" 2>/dev/null || true
	fi
	rm -rf "$tmp"
}
trap cleanup EXIT

mkdir -p "$data" "$work"
# eikasia parses its config as TOML; `{}` is not a valid document there.
: >"$config"

export EIKASIA_SOCKET="$socket"
export EIKASIA_DATA_DIR="$data"
export EIKASIA_CONFIG="$config"

status_json="$("$eikasia_bin" status --json)"
pid="$(printf '%s' "$status_json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["daemon"]["pid"])')"

EIKASIA_TEST_SOCKET="$socket" EIKASIA_TEST_WORK="$work" \
	nvim --headless -u "$root/tests/minimal_init.lua" -l "$root/tests/integration.lua"
