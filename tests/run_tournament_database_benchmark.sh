#!/usr/bin/env bash
# Separate producer submission and background SQLite + live publication measurements.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." >/dev/null && pwd -P)"
work="$(mktemp -d "${TMPDIR:-/tmp}/zgui-database-benchmark.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
fpc -B -Fu"$root" -FU"$work" -FE"$work" "$root/tests/tournament_database_benchmark.pas"
TMPDIR="$work" "$work/tournament_database_benchmark"
