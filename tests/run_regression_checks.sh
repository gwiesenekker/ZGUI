#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." >/dev/null && pwd -P)"
OUT_DIR="${TMPDIR:-/tmp}/gwdgui-regression-checks"
export GWDGUI_ROOT="$ROOT_DIR"
export ZGUI_ENGINE_INSTANCE_CACHE="$OUT_DIR/engine-instance-cache"
CHECKS=(
  engine_instances_check.pas
  engine_launch_lease_check.pas
  engine_readonly_data_check.pas
  time_forfeit_protocol_check.pas
  time_forfeit_check.pas
  sprt_check.pas
  interactive_command_check.pas
  startup_command_check.pas
  engine_configuration_check.pas
  engine_installation_check.pas
  engine_environment_check.pas
  engine_feature_flags_check.pas
  position_contract_check.pas
  chess_position_check.pas
  chess_san_parse_check.pas
  chess_pgn_lexer_check.pas
  chess_pgn_check.pas
  chess_pgn_database_check.pas
  chess_database_check.pas
  chess_database_worker_check.pas
  chess_database_recovery_check.pas
  game_tree_variant_check.pas
  runner_engine_release_check.pas
  runner_early_stop_check.pas
  analyzer_runner_shutdown_check.pas
  analyzer_position_check.pas
  hub_search_fence_check.pas
  hub_ponder_check.pas
  uci_game_check.pas
  uci_ponder_check.pas
  uci_engine_check.pas
  hub_worker_trace_check.pas
  hub_default_init_check.pas
  game_end_reason_check.pas
  endgame_draw_check.pas
  board_regression_check.pas
  pdn_regression_check.pas
  database_import_recovery_check.pas
  database_preflight_check.pas
  database_import_worker_check.pas
  pdn_variation_identity_check.pas
  pdn_comment_preservation_check.pas
  pdn_batch_import_check.pas
  pdn_tree_check.pas
  game_tree_pdn_filter_check.pas
  game_tree_delete_check.pas
  game_tree_actor_check.pas
  game_tree_validation_check.pas
  game_runner_history_check.pas
  running_game_lifecycle_check.pas
  analysis_coordinator_check.pas
  notation_prototype_document_check.pas
  manual_document_check.pas
  notation_presentation_check.pas
  notation_analysis_order_check.pas
  notation_analysis_source_check.pas
  displayed_position_check.pas
  move_interaction_check.pas
  game_tree_index_check.pas
  game_tree_cursor_check.pas
  game_preservation_check.pas
  game_tree_topology_check.pas
  platform_process_check.pas
  socket_disconnect_check.pas
  engine_clock_check.pas
  atomic_file_check.pas
  tournament_record_check.pas
  chess_tournament_record_check.pas
  tournament_engine_queue_check.pas
  tournament_concurrency_check.pas
  tournament_ballot_check.pas
  tournament_pairing_check.pas
)

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

run_check() {
  local source_file="$1"
  local binary_name
  local compile_log

  binary_name="$(basename "$source_file" .pas)"
  compile_log="$OUT_DIR/$binary_name.compile.log"
  echo "==> $binary_name"
  if ! fpc -B -Fu"$ROOT_DIR" -FU"$OUT_DIR" -FE"$OUT_DIR" "$ROOT_DIR/tests/$source_file" \
    >"$compile_log" 2>&1; then
    cat "$compile_log"
    exit 1
  fi
  "$OUT_DIR/$binary_name"
}

for check in "${CHECKS[@]}"; do
  run_check "$check"
done

echo "==> engine_instances_check (private copies when symbolic links are unavailable)"
fpc -B -dZGUI_TEST_COPY_DATA -Fu"$ROOT_DIR" -FU"$OUT_DIR" -FE"$OUT_DIR" \
  "$ROOT_DIR/tests/engine_instances_check.pas" > "$OUT_DIR/instances-copy.compile.log" 2>&1
"$OUT_DIR/engine_instances_check"

echo "==> atomic_file_check (filesystem without hard links)"
fpc -B -dGWDGUI_TEST_NO_HARDLINK -Fu"$ROOT_DIR" -FU"$OUT_DIR" -FE"$OUT_DIR" \
  "$ROOT_DIR/tests/atomic_file_check.pas" > "$OUT_DIR/atomic_file_no_link.compile.log" 2>&1
"$OUT_DIR/atomic_file_check"

bash "$ROOT_DIR/tests/run_database_import_performance_checks.sh" 3

echo "==> cli_terminal_transport_check"
fpc -B -Fu"$ROOT_DIR" -FU"$OUT_DIR" -FE"$OUT_DIR" "$ROOT_DIR/tests/cli_terminal_check.pas" > "$OUT_DIR/terminal-build.log" 2>&1 || { cat "$OUT_DIR/terminal-build.log"; exit 1; }
python3 "$ROOT_DIR/tests/cli_terminal_transport_check.py" "$OUT_DIR/cli_terminal_check"

bash "$ROOT_DIR/tests/source_audit_check.sh"

python3 "$ROOT_DIR/tests/build_info_check.py"
python3 "$ROOT_DIR/tests/windows_build_info_check.py"
python3 "$ROOT_DIR/tests/version_reporting_check.py"

python3 "$ROOT_DIR/tests/performance_archive_check.py"
