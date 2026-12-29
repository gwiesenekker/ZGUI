#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." >/dev/null && pwd -P)"
OUT_DIR="${TMPDIR:-/tmp}/gwdgui-tournament-checks"
mkdir -p "$OUT_DIR/config" "$OUT_DIR/units"
echo "==> tournament_preservation_check (GTK2, hidden tournament form)"
if ! python3 "$ROOT_DIR/tests/build_lazarus_check.py" gtk2 "$OUT_DIR" \
  "$ROOT_DIR/tests/tournament_preservation_check.lpi" > "$OUT_DIR/build.log" 2>&1; then
  cat "$OUT_DIR/build.log"
  exit 1
fi
cd "$OUT_DIR"
XDG_CONFIG_HOME="$OUT_DIR/recovery" "$OUT_DIR/tournament_preservation_check" "$@"
python3 "$ROOT_DIR/tests/tournament_crash_check.py" "$OUT_DIR/tournament_preservation_check"

echo "==> chess_tournament_check (GTK2, existing tournament dialog and runners)"
if ! python3 "$ROOT_DIR/tests/build_lazarus_check.py" gtk2 "$OUT_DIR/chess" \
  "$ROOT_DIR/tests/chess_tournament_check.lpi" > "$OUT_DIR/chess-build.log" 2>&1; then
  cat "$OUT_DIR/chess-build.log"
  exit 1
fi
XDG_CONFIG_HOME="$OUT_DIR/recovery" "$OUT_DIR/chess/chess_tournament_check"
