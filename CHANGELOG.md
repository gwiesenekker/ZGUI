# Changelog

ZGUI changes, newest first, starting from the GWDGUI 3.4 baseline.

## 1.5 — 2026-12-29

- Updated the offline manual with steps for upgrading from 1.4, resuming
  interrupted tournaments and exporting games before CLI shutdown.

- The GUI test runner reports each check’s elapsed time and identifies
  timeouts by name and limit. The tournament tab check now has a 200-second
  outer timeout. Its internal deadlines and fairness checks are unchanged.

- Chess and draughts tournaments now track game status separately from the
  displayed Reason. Editing or clearing a referee decision preserves the
  original reason, including after saving and reopening a tournament.
  Existing SQLite and JSON tournaments still load.
- Switching between chess and draughts restores the original hints on
  controls that become available again.

- Chess and draughts tournaments now check that SQLite supports concurrent
  connections from separate threads. ZGUI explains which library to install
  if the check fails.

- Each chess and draughts tournament now saves results, logs and live PGN
  or PDN updates on its own background thread. The GUI can process more
  finishes while a write is in progress. CLI queries report pending writes
  until saving completes. Export and shutdown wait for outstanding writes.

- Chess and draughts tournaments now use one SQLite `.zgt` file per event.
  Results and their log entries commit together. Recovery filenames include
  the tournament name and creation timestamp. Loading an older JSON tournament
  preserves the original and saves a separate database.
- Finished games append to a live PGN or PDN. Reloading repairs missing
  publications and identifies games interrupted by a crash. Right-click the
  games grid or use `export_tournament` in the CLI to export a JSON snapshot
  or a PGN/PDN in pairing order. SQLite is now required for tournaments.

- Reduced disk writes during chess and draughts tournaments. ZGUI saves
  results detected together in one operation.
  Game starts can share a save for up to three seconds. Unchanged
  PGN and PDN files stay in place.

- Fixed slow shutdown after large chess and draughts tournaments. ZGUI
  leaves finalized tournament and game files untouched when clearing game
  history on exit. Games still running at shutdown are captured before
  the final save.

- The status bar now shows active games separately from playing engines
  and annotators across chess and draughts. Each game counts once, including
  games between humans.
- The manual walks through comparing two engine versions, collecting
  the paired results and shutting down ZGUI from the CLI.
- `query_tournament` now reports `finalized`, `storage_pending` and
  `storage_error` for chess and draughts. Scripts can wait for cleanup and
  the final log write after the last result or a referee stop.
- The interactive `shutdown` command flushes pending tournament logs and
  acknowledges the request before ZGUI exits. It refuses to interrupt
  active games or tournaments and leaves the session open on save errors.

## 1.4 — 2026-12-26

### Tournament window on Windows

- Windows now buffers the tournament window and its controls together to
  reduce visible redraw when opening the window, adding a tab or switching
  between chess and draughts.
- The Windows tournament form now applies measured widths in one pass so
  the game selector, Starting FEN, Time forfeit and neighbouring controls
  keep their final widths while the layout settles.
- Closing a tournament tab on Windows now hides the outgoing dialog as a
  whole before removing its controls, reducing flicker.

### Adaptive tournament concurrency — 2026-12-26

- Chess and draughts tournaments now halve the effective concurrency after
  three launch failures in five attempts. At one game they wait 30 seconds
  before trying again.
- Recovery now tries one extra slot after a successful launch streak scaled
  to the current limit, or after ten minutes with a successful launch and
  no qualifying failures. A failed trial returns to the previous limit and
  makes further attempts less frequent. `query_tournament` reports the
  remembered limit as `trouble_level`, or 0 when none is remembered.
- Failures confined to one registration that has never started successfully
  in this run still count in launch statistics, but no longer reduce concurrency,
  delay other games or interrupt recovery. The log shows the failed game before
  the resulting adjustment.
- The tournament tab shows the effective limit and cooldown. Adaptive mode
  defaults to on. Clear **Adaptive** or use `adaptive_concurrency=false` in
  `run_tournament` to keep a fixed limit.
- `query_tournament` reports both limits, adaptive mode, failed launches and
  cooldown seconds. The tournament log records each automatic adjustment.

### Dialog layout — 2026-12-26

- Keep OK, Cancel and Apply together at the right edge as fonts and dialog
  sizes change. Reserve space for the resized tournament log so that the
  games grid fits at minimum window height in both games.

### Tournament layout — 2026-12-26

- Moved **Create pairing** and **Clear pairing** slightly lower beside the
  pairing options in chess and draughts tournaments.

### Tournament scheduling — 2026-12-26

- Chess and draughts tournaments competing for the same engines now get
  their turns in order of eligibility even when several one-second delays
  expire between GUI updates. Equal times use queue registration order.

### Tournament tab backgrounds — 2026-12-26

- On Linux, tournament buttons and dropdowns now blend into the tab
  background in both games, including the expanded SPRT panel.

### Dialog buttons — 2026-12-26

- Confirmation, choice and text dialogs in both games now use the same
  button width as Preferences. Longer captions widen the whole row. The
  database rebuild prompt now shows just one **Cancel** button.
- In Preferences, **OK**, **Cancel** and **Apply** now share the same width
  as the corresponding buttons in other dialogs for both games.
- Chess and draughts now show **OK** before **Cancel** in New Game, position
  setup and engine editors. Enter accepts by default and Escape cancels.
- **OK** replaces **Launched correctly** when saving engine settings and
  **Apply** when accepting a position or SPRT settings. **Launch engine**
  remains a separate test. Preferences keeps **Apply** for saving without closing.

### Dialog backgrounds — 2026-12-26

- Chess and draughts dialogs now use the window background behind buttons
  and labels, removing white strips in New Game, engine settings, Position
  Setup, tournaments, the database and Help. The main toolbar follows the
  same theme colour. Input fields, tables and colour previews keep their
  own backgrounds.

### Preferences buttons — 2026-12-26

- In chess and draughts, **OK** saves and closes Preferences. **Apply** saves
  without closing and is enabled only for pending changes. **Cancel** or Escape
  discards only unapplied edits. Closing with **X** still asks before discarding edits.

### Notation font size — 2026-12-26

- Preferences → Notation now offers `<System size>` alongside fixed point
  sizes. Chess and draughts can follow the interface font size independently
  while retaining their chosen typefaces and styles.

### Tournament option history and CLI updates — 2026-12-26

- Chess and draughts tournaments save readable engine option values by
  colour. Warnings show the previous and current values, such as
  `Hash 16 → 77`. Older fingerprints still work for change detection and SPRT.
- Option records omit environment overrides, GUI settings, buttons and
  options with recognised credential names.
- `configure_engine` reports why an engine is busy before checking proposed
  option values. Inspection and dry runs stay available.

### Consistent error messages — 2026-12-25

- Chess and draughts tournaments share validation messages for fixed depth,
  search timeouts, engine selection and opening ballots across the GUI, CLI
  and saved files. CLI error codes are unchanged.
- UCI, Hub and DXP share command handling and report worker failures
  consistently. Annotator, engine configuration, adjudication and missing
  argument errors now use consistent wording.
- Tournament scheduling recognises waiting and preparation messages without
  relying on fixed text lengths. Older referee and operator reasons remain readable.

### Game and tournament logs — 2026-12-25

- Chess and draughts tournament summaries group interrupted games by cause.
  The detailed reason stays on each game's result line.
- A persistent tournament save failure produces one error per change in
  the failure message and an information entry when saving succeeds again.
- UCI, Hub and DXP searches report progress at increasing intervals. Search
  timeouts and final game results no longer repeat across adjacent log lines.

### CLI busy-engine diagnostics — 2026-12-25

- `list_engines` now returns `busy` and `busy_reason` for every chess and
  draughts registration, separately from executable availability.
- For chess and draughts, a blocked `configure_engine` update now returns
  the Engines dialog’s reason in the JSON `message`, identifying the game,
  annotator or tournament. An open editor is reported separately.

### Tournament engine changes — 2026-12-25

- Chess and draughts tournaments record option fingerprints for each side
  and warn in the log when an engine starts with different options. The
  SPRT pane and CLI flag comparisons that mix settings.
- Renaming a registration keeps existing pairings, results and SPRT history
  usable. The tournament logs renames and failed identity checks.
- CLI engine names now use the same trimming and executable-name fallback
  as the Engines dialog.

### Busy engine registrations — 2026-12-25

- The Engines dialog greys out registrations in use by chess and draughts
  games, annotators or tournaments. Hovering identifies the activity.
  Editing and deletion become available again when the reservation ends.

### Shared engine registry — 2026-12-25

- Engines, New Game, annotators, tournament tabs and the CLI now share engine
  registrations for chess and draughts. Running games and annotators retain
  their launch settings.
- Play picks up saved option and copy-policy changes in a stopped tournament.
  If a paired engine or adjudicator has changed identity or been removed,
  ZGUI prevents substitution and preserves the results and SPRT history.

### Engine names in logs — 2026-12-25

- Chess and draughts engine logs, annotator startup messages and missing
  executable errors now use the registered name without a slot or protocol suffix.

### Engine selection — 2026-12-25

- New Game and the annotator menus now show just the registered engine name
  for chess and draughts, including MCTS. As in tournaments, a number appears
  only to distinguish older registrations with matching names.

### Tournament log menu — 2026-12-25

- Right-click the chess or draughts tournament log and choose **Edit engines...**
  to open the Engines dialog for that tab’s game.

### Engine names — 2026-12-25

- Adding or renaming an engine now requires a unique name across UCI, Hub and
  DXP. Chess and draughts tournaments show the name alone, with a number only
  to distinguish existing duplicates. Older tournament labels still load.

### Successful engine preparation — 2026-12-25

- Chess and draughts tournaments now log an INFO entry after each successful
  batch of engine copies, with per-engine counts, template costs and estimated
  totals in MiB. Increasing concurrency reports only the new copies.

### Engine copy estimates — 2026-12-25

- The tournament copy budget error now shows each engine’s new instance
  count, size per instance, any new template and the total in MiB.

### Excluding engine files — 2026-12-25

- Added `gui-exclude-data` to the engine editor. Choose files or folders,
  type relative paths or edit the JSON list.
- Private chess and draughts tournament instances omit excluded files and
  recreate existing excluded folders empty. Excluded contents no longer
  count toward the copy budget or affect snapshot fingerprints.

### Engine copy budget — 2026-12-25

- The copy budget error now lists each engine’s estimated space in MiB
  and suggests sharing files and directories the engine never modifies,
  such as endgame tablebases, through `gui-readonly-data`.

### Busy engine warnings — 2026-12-25

- Chess and draughts tournaments now log the busy engine and its activity
  once when preparation starts waiting and again if the blocker changes.

### Busy tournament engines — 2026-12-25

- When chess or draughts tournaments wait to copy an engine, the Reason
  column now names the busy engine and its current activity. For tournament
  games it includes the tournament name, game number and side. Copy progress
  no longer shows `0/0 bytes` while waiting.

### Tournament log messages — 2026-12-25

- Closing a chess or draughts tournament now logs a warning for each game
  stopped by the close. Engine crashes still appear as errors.
- A failed log-only save now reports a separate error and keeps pending
  entries for the next save without marking game results as unsaved.

### Log size dropdowns — 2026-12-25

- In Preferences > Logs, choose `<System size>`, select a preset or type a
  point size independently for the game and tournament logs. Returning to
  the system size preserves the typeface and colours for chess and draughts.

### Log font sizes — 2026-12-25

- The game and tournament logs now default to the interface font size in
  chess and draughts. Existing font choices and saved sizes are preserved.

### Two-line clocks — 2026-12-25

- Chess and draughts clocks show remaining and used time on separate lines
  with aligned HH:MM:SS values. Fixed-depth games retain the depth display.

### Game log and log colours — 2026-12-25

- Both logs show bold timestamps and italic source or severity names.
- The main game log now uses SynEdit. Right-click to filter Orchestrator,
  Runner and Engine messages. Engine lines retain the engine name.
- Preferences > Logs has independent font and size settings for each log and
  six colour pickers for game sources and tournament severities. Chess and
  draughts each keep their own settings.

### Tournament log filters — 2026-12-25

- Chess and draughts tournament logs label messages [INFO], [WARNING] and
  [ERROR]. Right-click to show or hide each type. The pane and text export
  include all matching events. Filtering leaves JSON and CLI history intact.

### Saved tournament logs — 2026-12-25

- Chess and draughts tournaments save the complete event log in JSON, including
  final summaries. Reloading restores timestamps and colours. Resuming play
  appends to the same history. Older files without a log still open.
- `query_tournament log=true` returns the complete history.

### Tournament diagnostics and terminal help — 2026-12-25

- For chess and draughts, a confirmed engine crash during play now identifies
  the engine and side in Reason. **Show diagnostics...** includes process
  details and recent stdout and stderr. Saved tournaments keep interruption
  details for each attempt, including attempts later rescheduled.
- **Preferences > Engines** sets the diagnostic buffer for newly launched
  engines in both games, from 1 to 256 KiB per stream. The default is 16 KiB.
- Tournament retries and summaries use game records. The event log and CLI
  read the same in-memory events. Fixed-depth timeouts use the engine label
  shown at game start.
- Invalid help requests print usage to stderr and exit with code 2 without
  opening a window. The manual shows the CLI's JSON formatting.

### Tournament interruption counts — 2026-12-25

- For chess and draughts, `query_tournament` reports `games_crashed` and
  `games_stopped_by_referee`. Each scheduled game counts once per category
  across replays, result edits and reloads. Crash counts exclude launch
  failures, timeouts and disconnects without a confirmed engine exit.

### Tournament log filenames and retry outcomes — 2026-12-25

- **Save As...** in the tournament log suggests the current tournament name
  with a `.txt` extension.
- `query_tournament` now returns `launch_retries_succeeded` and
  `launch_retries_failed` for chess and draughts. Successful launches count
  once both engines initialize. Saved tournaments retain these outcomes
  independently of game results and manual rescheduling.

### Tournament launch retries and log colours — 2026-12-25

- Chess and draughts tournaments retry first-attempt engine launch failures
  once after the scheduled games finish, or at the end of the current Swiss
  round. Each retry keeps its game number, opening and colours. The original
  diagnostics stay in the saved attempt history.
- `query_tournament` reports `launch_retries_pending`, the number of games
  waiting for automatic rescheduling.
- The tournament log stays visible and resizable. Ordinary events are green,
  warnings blue and errors red. The log summarizes recovered games and
  remaining launch failures, including in text exports and CLI log queries.
  The final summary also identifies referee stops and reports crashes during
  play with their original reasons. Neither triggers an automatic retry.

### Terminal help — 2026-12-25

- `zgui help` and `zgui --help` print general usage and exit without opening
  the GUI. `zgui help run_tournament` prints examples for starting a saved
  tournament and creating a match through `--cli`. Help works without a
  graphical display and can be redirected to a file.

### CLI response format and tournament log — 2026-12-25

- **Breaking change for scripts.** Each interactive or piped CLI reply is now
  one JSON object with `"status":"OK"` or `"status":"ERROR"`. Parse the entire
  line and read `status` instead of stripping a prefix. This includes input
  and transport errors. The manual shows the new format for every command.
- `query_tournament id=N log=true` includes the tournament tab’s retained
  timestamped events, oldest first. It works with `pairs=true` and `sprt=true`
  for both chess and draughts.

### Command-line manual — 2026-12-25

- The command-line section now follows Preferences. It shows sample replies
  for all five interactive commands and an error, and explains how to parse
  the JSON status field.

### Tournament event log and stable game clocks — 2026-12-25

- Chess and draughts tournament tabs show a resizable event log by default.
  Each entry has a timestamp with milliseconds. The log records game starts,
  results, errors and referee actions, even while collapsed.
- Right-click either the main game log or a tournament log to copy selected
  text, select all or save the complete displayed log as a text file.
- Human and engine clock digits now occupy fixed positions. Player names stay
  in place as the countdown and elapsed seconds change.

### Engine launch diagnostics — 2026-12-25

- Failed Hub, UCI and local DXP launches identify the engine and startup stage.
  When a process exits, ZGUI reports its exit code or termination signal.
- Right-click a failed tournament game and choose **Show diagnostics...** for
  process details and separate stderr and stdout excerpts. The report stays
  with the saved attempt, including when a referee reschedules the game.
- Engine launch tests in the editor also show startup failure details.

### Fixed-depth search timeout — 2026-12-24

- Set **Timeout (s)** or `fixed_depth_timeout=N` to limit each UCI or Hub
  search in fixed-depth tournaments. Zero keeps the default unlimited wait.
  The tournament saves the setting.
- On timeout, ZGUI shuts down the engines, identifies the player and limit
  in the Reason column and leaves the game at `*` for the referee. Other
  eligible games can continue.

### Window resizing and fixed-depth play — 2026-12-24

- Keep the chess and draughts game details pane tall enough during resizing to
  prevent a layout error when shrinking and enlarging the main window.
- Prevent the Linux tournament window from repeatedly resizing when a new tab
  requires more room for large fonts.
- Disable Hub pondering in fixed-depth draughts games, matching fixed-depth
  chess. Timed games retain their existing pondering settings.
- Make the build information checks work in both Git checkouts and exported
  source archives.

### Fixed-depth chess tournaments — 2026-12-24

- Use **Fixed depth** or `run_tournament fixed_depth=N` with two UCI engines.
  ZGUI sends `go depth N` in plies, shows the depth beside both engine names
  and restores the setting when reopening the tournament.

### Fixed-depth Hub tournaments — 2026-12-24

- Enter a positive integer beside the draughts time controls to play at a fixed
  Hub search depth. The clock labels show the depth, and time forfeits are disabled.
- DXP engines stay visible, unchecked and greyed out until the field is cleared.
  Tournament files retain the depth. Chess tournaments are unchanged.
- Interactive `run_tournament` accepts `fixed_depth=N` for two Hub engines
  in place of clock and adjudication options.

### Windows symbolic links for read-only engine data — 2026-12-24

- Concurrent chess and draughts tournaments try symbolic links for each declared file or folder in each private instance, including when concurrency increases. Windows tries unprivileged creation first, then standard permissions. Unavailable links fall back to private copies within the shared copy budget.
- Both platforms keep declared data out of the frozen template. Executables and writable settings stay private. The manual and editor explain the behaviour.

### Tournament preparation and copy budget — 2026-12-23

- Chess and draughts can retry failed instance preparation with **Play** after correcting the cause. The retry clears preparation failures only.
- Read the workspace marker through its existing exclusive handle so Windows can clean up abandoned instances.
- Add **Engine instance copy budget...** to the Engines context menu. All tournaments share a persistent limit of 1024 MiB by default. Errors report the batch estimate and existing reservations. Each instance retains its private executable and the template stays separate.

### Read-only data editor validation — 2026-12-23

Both editor views now identify the offending entry and stay open if the list includes the registered executable or a folder containing it. Applies to chess and draughts.

### Automatic private tournament instances — 2026-12-23

- Prepare private UCI/Hub instances in the background at Play when concurrency
  exceeds 1. Every such player starts from a frozen template, including the first.
  Reuse the existing tournament queue, launch staggering, runner, clocks and
  process workers. Copying is bounded to one preparation worker at a time;
  owners waiting for a busy source do not block unrelated preparation.
- Keep original registrations in names, game trees, histories, PGN/PDN, results,
  CLI opening pairs and GSPRT. Runtime plans grant complete player/adjudicator
  bindings together and release capacity after processes retire, including early
  cancellation. Finished history retains no private execution plan.
- Preserve live concurrency changes: increases prepare additional capacity as a
  group, decreases leave active games running. Stop/Close cancel preparation,
  including before the first game, without scoring an artificial loss.
- Linux shares explicitly declared gui-readonly-data entries through links;
  Windows currently makes independent copies. Preflight the complete batch with
  a 1 GiB application-wide copy budget; unsafe links, external selected INI paths
  and unsupported layouts fail clearly. Rebind internal INI paths safely through
  directory aliases; source configurations remain untouched by preparation.
- Use owned, locked workspaces outside engine installations. Clean idle/orphan
  workspaces through the Engines context menu; keep live sessions intact. Remove
  unused workspaces after stop/completion instead of retaining a persistent cache.
  Preserve private writable state within each run; document learning/experience
  behavior and relocation requirements.
- Save logical generation fingerprints in guarded storage version 6; continue
  reading versions 1–5. Reopen with identical pair/SPRT evidence; mark changed
  generations after play began as amended. Saved private-instance tournaments
  retain that policy on resume, including at concurrency 1. CLI queries expose
  preparation progress and byte counts; existing commands/execution are reused.
- Applies to chess and draughts. DXP registrations remain exclusive and retain
  their existing endpoints; independent DXP registrations can still run in a
  multi-engine schedule. A two-engine DXP match needing multiplication is refused
  before play. DXP port-zero semantics are unchanged, as requested.

### Engine launch leases and read-only data declarations — 2026-12-23

- Bind UCI, Hub and DXP adapters to owned launch definitions with their original logical
  identity; acquire installation/executable/endpoint leases before launch and
  release them after process/connection closure, with idempotent destructor
  cleanup. Reuse existing factories, workers, runner and tournament scheduler.
- Add a per-registration JSON list of engine-relative read-only files/folders,
  reusing the environment table/JSON dialog. Reject absolute paths, traversal,
  wildcards, duplicates/overlaps and controls. Defaults are empty for every
  protocol. Preserve the list through save/load and definition copies; never send
  it as a native engine parameter or change the original engine identity.
- Applies to chess and draughts. This stage preserves exclusive installed-directory
  use: automatic copies, actual read-only sharing and additional tournament
  capacity are not enabled yet. Manual documents this boundary. DXP port-zero
  semantics are unchanged, as requested.

## 1.3 — 2026-11-25

### Prepare the embedded release number for 1.3 — 2026-11-25

- Set AppReleaseVersion to 1.3, so About and --version identify subsequent Linux
  and Windows builds as 1.3-<short commit ID>. Align current manual examples. Release branding only; game behavior is unchanged.

### Document the Windows version-command prompt quirk — 2026-11-25

- Explain that cmd can display its prompt before the --version output, making
  ZGUI appear to hang after it has already exited. Enter redraws the prompt.

### Match SCU version reporting and Windows build entry point — 2026-11-24

- Report 1.2-<seven-character commit> using the current release number, or
  1.2-unknown when unidentified. --version prints one line before GUI startup;
  About retains the full commit, build description and modification status.
- Read this checkout's metadata when Git is unavailable, including detached or
  packed HEAD references and linked worktrees. Mark modification status unknown
  in that case. Git source archives retain their commit through export-subst.
- Make build.bat a SCU-style PowerShell entry point. Reuse the existing candidate
  publisher in tools/build_zgui.cmd, retaining backup/recovery, failed-build and
  failed-publish safeguards and the current Lazarus argument/override behavior.
  Preserve a cmd-only fallback; Windows IDE and batch builds share the existing
  native generator and configured FPC/resource compiler.
- Update the version and build documentation.

### Configure registered engines through the interactive CLI — 2026-11-24

- Add configure_engine to the existing --cli dispatcher and pipe transport, using
  its name/ID/key selectors. Inspect settings, merge captured native option values,
  replace environment overrides or feature flags, load JSON patches from a file,
  and validate with dry_run=true. No new registrations or executable paths.
- Reuse the GUI's parameter loaders/serializers and share its validation helper.
  Keep the installation uniqueness rule. Return the new identity/ID after an
  environment change; never redirect old IDs to the changed registration.
- Refuse writes while the engine is reserved, referenced by an active/stopping
  tournament (including its adjudicator), or exposed in an engine settings window.
  Inspection and dry runs remain available. Applies to chess/UCI and draughts/Hub
  and DXP; tournament execution and GUI layout are unchanged.
- Publish existing settings serializers through the atomic-file helper. Restore
  prior files/definition on reported multi-file write failures. Add configuration
  examples and a parameter reference to the embedded manual and startup help.

### Require separate engine installations and fix cross-table resizing — 2026-11-24

- Each installation has one configuration. Registrations sharing an executable cannot have separate overrides.
- Reject duplicate directories or executables across all engine protocols before
  registration acceptance or editor probe launch. Compare filesystem identities
  to catch directory aliases, executable symlinks and hard links. Separate actual
  installed copies in separate directories remain valid; overrides cannot bypass
  this rule.
- Retain conflicting legacy registry entries for inspection/removal, mark them in
  Engines, and block game/annotator/tournament/adapter launches. CLI availability
  reports the conflict. The legacy allow_shared_executable flag cannot waive it.
- Reuse existing engine definitions, launch guards and editor validation. Preserve
  UCI options/environment metadata, shared-parameter compatibility and saved game
  data. Update the manual for both games for separate installations.
- Allow resizing the cross-table divider after Engine and preserve user widths by
  engine/statistic role across result and participant refreshes, for both games.

### Configure private engine environments — 2026-11-24

- Add a Variables/JSON editor through the existing engine parameter grid. Validate
  portable variable names and string values; preserve empty values and Unicode.
- Save overrides per registration in engines.json, including Hub and DXP; exclude
  them from shared parameter files. Include canonical overrides in engine identity
  while preserving existing identities for empty/default environments.
- Reuse the existing platform process launcher with a private inherited snapshot.
  Linux passes it to TProcess; Windows uses a Unicode child environment block.
  Apply it to editor probes, UCI/Hub runtime workers and local DXP launches, without
  changing the parent environment or remote DXP peers. Both games are supported.

### Embed the Markdown manual as a resource — 2026-11-20

- Replace generated Pascal manual string literals with a named ZGUI_MANUAL
  RCDATA resource compiled by FPC's resource compiler. Keep the small generated
  build-identity include and keep generated files in the build directories.
- Load the resource through TResourceStream and pass the same Markdown to the
  existing Help parser, renderer, contents and search. Both chess and draughts
  retain the same visible Help behavior and offline manual; Default IDE builds
  retain their MANUAL.md fallback.
- Use the configured Windows FPC installation's fpcres.exe; Linux uses fpcres
  on PATH. Keep resource inputs separate from FPC's unit output to prevent its
  resource-copy step from overwriting an input with itself.

## 1.2 — 2026-11-18

### Laptop resizing, tournament scheduling and opening ballots — 2026-11-18

- Remove child-pane resizing from ChangeBounds; queue guarded adjustments
  after viewport negotiation and use the existing guarded measurement hook.
  Treat the PV graph's height as a preference, measure its label minimum, and
  allow compact log space while preserving readable text, three notation lines
  and all MCTS rows. Applies to both chess and draughts.
- Preserve the shared memo minimum when reserving annotator space, so the status
  log remains at least as tall as the actual No PV box after a font change.
- Keep oldest-ready precedence, while allowing one successful shared-key
  backfill behind a turn blocked by live reservations. Polls and failed launches
  do not spend the allowance; refreshes do not replenish it. Use the existing
  reservations, queue and tournament start path for both games.
- Reject new terminal ballots through the existing rules adapters, reporting
  line/reason atomically. Valid terminal positions in saved archives remain
  readable. Reject unpromoted draughts men on their own promotion rank before
  committing a FEN load; kings on those squares remain valid.
- Add ballot-only chess EPD normalization through the position interface.
  Four-field positions get counters 0/1; trailing operations are ignored. Full
  FEN counters and strict non-ballot FEN entry remain unchanged. Add .epd to the
  chess ballot picker and document both formats and queue policy.
- Stop tracking the obsolete PDF and ignore local minidumps.

## 1.1 — 2026-11-18

### Refresh the manual and prepare release 1.1 — 2026-11-18

- Correct stale shared-UCI-settings descriptions,
  Auto Play deletion instructions, chess opening-ballot support, engine identity
  guidance, selector placement, and the three/ten-line notation sizing policy.
- Complete the CLI table with all 19 run_tournament parameters. Document private
  UCI option migration and the fact that tournament identities do not freeze
  option values; clarify optional DXP stdout scores.
- Document SQLite runtime loading: 64-bit sqlite3.dll for Windows databases and
  the libsqlite3.so loader name on Linux, including Windows troubleshooting.
- Update README and release notes for 1.1.

### Clarify private UCI option storage — 2026-11-18

- Clarify that private UCI options do not isolate engine-written logs/learning
  files. The history-editing/archive distinction is already documented.

### Per-engine UCI options, Game Tree deletion and tournament saves — 2026-11-17

- Save UCI options inside each engine registration, so registrations sharing an
  executable can have independent settings. Existing registrations keep reading
  the legacy executable-side file until saved in the editor; that file is left
  unchanged. Retain the shared-file warning for legacy registrations.
- Add confirmed, inclusive “Delete from here...” to the existing Game Tree popup
  for both chess and draughts. Reuse actor/tree removal and normal refresh paths;
  retain sibling variations, earlier annotations and the result. Disable deletion
  during play and PV preview; reject stale commands/search replies and prevent
  finished-runner snapshots from restoring an edited history tree.
- Capture tournament history removal and persist it once, rather than saving for
  both GameStopped and GameRemoved. Ordinary immediate saves are unchanged.
- Manual updated for private UCI options and tree deletion. Older ZGUI builds do
  not read private registration options: rebuild both platform versions together.

### Correct shared choice-dialog button labels — 2026-11-17

- Create database and Open game now use OK for game selection; move selection
  retains Play move. Applies to both chess and draughts.

### Release finished-game engine workers and stop CLI transport once — 2026-11-17

- Make CLI Stop idempotent after a successful wait, preserving the main form's
  early transport stop without a second join during terminal destruction.
- After stopping a completed game's engines, detach runtime log callbacks and
  release both adapters on the existing runner thread before publishing completion.
  Finished history retains its snapshots/tree/logs without idle protocol workers;
  avoids serial worker waits on the GUI thread for retained finished games.
  Applies to chess and draughts; no pairing, clocks, results or persistence changes.

### Keep draughts square labels clear of pieces — 2026-11-17

- Move square numbers closer to the upper-left corner and size their font in
  pixels relative to the square, avoiding overlap with the pieces.
- Draughts-only rendering change; chess rendering is unchanged.

### Fix Windows tournament-lock compilation — 2026-11-17

- Qualify both environment lookups with SysUtils to resolve the string-returning
  function when the Windows unit is imported.

### Shuffle opening pairs before tournament pairing — 2026-11-17

- Add an opt-in **Shuffle opening pairs** checkbox in the pairing row for both
  chess and draughts, enabled only with a ballot before pairings exist. Default
  remains file order. Clear ballot and game switching reset the option.
- Shuffle a copy of the opening entries before the existing pairing generator;
  preserve duplicate frequency, opening groups and reversed-colour game pairs.
  Commit the chosen order only after accepting pairing creation.
- Interactive `run_tournament` accepts `shuffle_opening_pairs=true|false` through
  the same GUI configuration/pairing path. True requires a ballot.
- Save the actual scheduled position list and optional boolean preference in
  existing ballot metadata. Loading, resuming, game replay and SPRT queries do
  not reshuffle. Older files default to false; no save-format version bump is
  needed because existing readers already preserve the embedded position order.
- Update the built-in manual for shuffled opening pairs.

### Preserve terminal results before timeout adjudication — 2026-11-17

- Before optional timeout analysis, reuse the orchestrator's existing rules-result
  check. Preserve terminal wins/draws and their reason without invoking the
  adjudicator. Applies to chess and draughts; no GUI or game-specific rule changes.
- Keep symmetric adjudication for nonterminal positions, including wins for the
  side whose clock expired. The default Orchestrator timeout policy is unchanged.
- Use “Adjudicator” in evaluation reasons and manual examples. Explain terminal
  precedence and the symmetric policy in the built-in manual.

### Describe SPRT progress and result in one line — 2026-11-17

- Remove the status hint and retain graph point hints.
- Replace the heading/paragraph block with one descriptive line for running,
  blocked, completed-inconclusive, stopped-incomplete and boundary-crossed
  comparisons. Read the existing tournament running state and show the current
  Elo hypothesis when H0/H1 is favoured. Apply to chess and draughts.
- Keep provenance explanations in the manual; preserve existing saved/CLI
  provenance and statistical calculations. Add the requested 0/+5 Elo, 5% error
  example comparing an early stop at pair 42 with a full 79-pair tournament.
- Use standard label drawing with end ellipsis at narrow widths, with status
  hints disabled. Update the manual.

### Arrange tournament settings in six aligned rows — 2026-11-17

- Arrange Chess/Draughts and tournament name first; starting FEN, ballot path,
  browse/clear buttons and position count second; time controls third; Time
  forfeit fourth; pairing options and stacked Create/Clear actions fifth;
  Play/concurrency/Stop/Save/Load sixth. Apply the same layout to both games.
- Reuse the existing measured-row helper with multiple expanding fields. Center
  labels and controls, size engine choices to their contents, and center pairing
  actions alongside the radio group. Retain full measured FEN and count widths.
- Complete custom tournament measurements inside the shared guarded layout pass
  before publishing its minimum to the host, avoiding intermediate resize loops
  at large fonts. Preserve existing controls, handlers and tournament execution.
- Update the built-in manual to match the six-row arrangement.
- Inspect the reported two-engine SB values: both equal 159*157/2 = 12481.5
  under the existing calculation; scoring code is unchanged.

### Refresh SPRT comparison immediately after loading — 2026-11-17

- Refresh the comparison after the load/reset guard is released. Previously,
  loading updated the controls while retaining the earlier unavailable report;
  a later CLI query or selection change happened to refresh it.
- Reconcile underlying keys and displayed selections even when the participant
  list is unchanged. Repeated loads of older two-engine events without SPRT
  metadata initialize exploratory defaults instead of retaining empty keys.

### Open saved tournament games in Game History — 2026-11-17

- Reuse saved-record PGN/PDN rendering, existing importers and the existing
  finished-game history container. Double-click loads the game with its effective
  result, mainline, comments and variations without starting or reserving engines.
- Identify entries by variant, event UUID, game number and replay attempt.
  Repeated clicks and event reloads select the existing entry. Preserve live-game
  selection; referee result changes update the history header without replacing
  its moves/annotations. Unplayed rows do not create placeholders.
- Keep imported history independent of the tournament tab and leave source files
  unchanged. Reuse clock configuration while allowing history viewing with a
  missing adjudicator. Update the manual.

### Add optional Time forfeit adjudication — 2026-11-17

- Add a measured tournament row for chess and draughts. Orchestrator preserves
  normal timeout rules; an engine enables the 1.0-second/200-cp defaults. Reuse
  existing setup, runner, protocol search, cancellation and engine reservations.
  The adjudicator is reserved with the game, which can limit concurrency.
- Stop both players before analyzing the unchanged final board. White-perspective
  scores at/above +T or at/below -T declare White/Black wins; inside the band is a
  draw. Reasons name the engine, comparison and original timeout. Missing/failed
  analysis stays * for referee attention; adjudicator moves are not played.
- Persist nondefault policies in guarded version-5 tournament documents; older
  files keep existing behavior and older binaries refuse new policies. CLI uses
  the same controls and execution, with optional ID/key engine disambiguation.
- Clarify the live GSPRT pane button as “SPRT settings...”;
  replace its log-like status with a heading and readable pair/provenance text,
  and show LLR beside the graph. Add point markers and hover hints for opening
  number, LLR, prefix estimated logistic Elo and the first crossing, using the score-history hint behavior.

### Add live paired GSPRT tournament comparison — 2026-11-17

- Add a collapsible, splitter-sized pane below the games table for chess and
  draughts, with independent selectors, Swap, measured five-category counts,
  hypothesis/error settings and an LLR graph. Preserve standings checkboxes and
  the existing tournament/game/engine execution paths.
- Calculate paired logistic-Elo GSPRT with constrained outcome probabilities.
  Reuse scheduled opening membership and result normalization for pair snapshots
  and comparison views. Wait for the completed prefix, preserve duplicate FEN
  occurrences and report the first crossing while fixed matches continue.
- Share the exact report with optional query_tournament sprt=true, preserving
  omitted/false response shapes. Save explicit settings in versioned optional
  metadata and reconstruct evidence on reload; label exploratory, preconfigured
  and amended comparisons. Swiss and incomplete single-leg schedules report why
  they are unavailable. No automatic stopping or new scheduler.
- Update the built-in manual. Add a measured composite-panel boundary so the form fitter
  does not override the new pane's internal native control sizing.

### Follow new games while watching the finished list tail — 2026-11-17

- Before appending a game, check that the previous selection is the list's last
  game, fully finished and in live-follow mode with no PV preview. Reuse the
  existing new-game selection path when eligible. Clicked moves, including a
  clicked final move, earlier games, variations, standalone boards, ongoing and
  stopping games keep their selection. Escape resumption allows following again.
- Intentionally change background-arrival selection for both games, including
  across tournament tabs/game types. Preserve explicit New Game/replay selection,
  GUI layout, runners, clocks, game trees and tournament execution.
- Update the built-in manual.

### Expose opening-pair results in CLI tournament queries — 2026-11-17

- Return all scheduled pairs with their opening number, stored FEN, game
  numbers and engine1 scores (1/0.5/0; null for unfinished/unresolved). Reuse the
  existing format-aware effective-result pass and saved opening validation.
- Preserve duplicate FEN entries as separate pairs and order by scheduled
  opening number. Default/pairs=false response shape is unchanged. Referee edits,
  rescheduling and saved-event reloads are reflected without a second cache or
  storage schema change. No GUI layout or game execution changes for either game.
- Update the manual and Windows checklist.

### Add interactive stop_tournament — 2026-11-17

- Share one StopTournament method between the existing button and CLI. Return
  immediately; keep engine shutdown, queue withdrawal, referee reasons and
  persistence on the existing path. Repeated stops are harmless; other events
  continue. Validate session tab/event identity and retain modal BUSY protection.
- Update built-in Help, the manual and Windows checklist.

### Add interactive CLI command and parameter reference — 2026-11-16

- Add tables for all three interactive commands, every tournament parameter,
  defaults and units, engine selectors, query response fields and separate
  startup forms. Include a start/query example for chess and draughts users.

### Document Windows interactive CLI testing — 2026-11-16

- Add a Windows walkthrough to the built-in manual: launch --cli, list engines,
  start/query a short tournament, use an opening ballot, and check GUI Stop,
  modal BUSY, EOF and normal close behavior for chess and draughts.
- Include cmd pipe and multi-command-file examples, expected JSON output,
  session-ID lifetime, immediate query semantics, separate diagnostics and the
  five-tournament stdout-isolation check.

### Interactive CLI output and tournament startup errors — 2026-11-16

- Reserve original stdout privately before Lazarus initializes. Send ordinary
  OS/RTL diagnostics to stderr through shutdown; responses use only the private,
  noninheritable handle. Normal GUI startup keeps its existing output behavior.
- Reuse the existing shared-UCI-executable check before pairing publishes
  files. A refused fresh command leaves no tab or files; Play still rechecks the
  authoritative pairings. Unknown names identify the missing name and point
  to list_engines; removed IDs/keys retain their existing explanation.
- In CLI sessions, both chess and draughts engine-failure notices use the
  existing analysis log instead of modal popups, keeping queries available.
  Ordinary GUI sessions retain modal notices; other modal dialogs still return
  BUSY to CLI commands. Shared tournament execution and the GUI layout are unchanged.
- Update the built-in manual and Windows checklist.

### Connect interactive --cli to the existing executable — 2026-11-16

- Connect the terminal to the shared actions and transport.
- Enable `zgui --cli` after normal GUI initialization. The existing GUI event
  timer dispatches owned requests to list_engines, run_tournament and
  query_tournament; no second tournament execution path. Both chess and draughts
  appear in normal live tabs and retain GUI board selection, Stop and save/close
  handling. Normal startup and saved-file startup commands remain available.
- Reject combined startup modes, preserve toolkit options and update help. Stop
  terminal I/O during GUI destruction; EOF detaches input without closing ZGUI.
  Modal requests return BUSY rather than entering partially completed GUI actions.
  Relative ballot paths stay anchored to the launch directory even after GUI
  dialogs change the working directory; an explicit empty ballot is rejected.
- Extend the built-in manual with commands, selectors, defaults/units, JSON
  responses/errors, score/pair perspective, path quoting, platform behavior.

### Shared interactive-CLI actions and transport — 2026-11-16

- Add shared tournament controls for the interactive CLI, including
  typed fresh-match configuration, result-returning pairing creation, command-mode
  start and read-only match snapshots. Reuse the existing visible tabs, controls,
  pairing builders, clocks, reservation queue, runners, saves and results for both
  games. GUI button behavior and the saved-file startup command are preserved.
- Prepare list_engines, two-engine run_tournament and query_tournament handlers,
  with session IDs, identity checks, engine1-perspective counts, complete opening
  pairs, referee/replay handling and typed errors. Reject modal/reentrant commands
  with BUSY; keep partly published events and discard only unpublished invalid tabs.
- Isolate Unix engines in their own process groups before exec, including
  normal GUI launches. Adapt SCU tokenization so unquoted Windows backslashes are
  literal. Route shutdown diagnostics to stderr.
- Prepare the cancellable terminal/pipe transport, Unicode Windows dedicated
  console backend, and a native Windows helper.

### CLI file handling and read-only tournament viewing — 2026-11-16

- Both chess and draughts archives can open read-only when directory permissions
  prevent writing. Label the tab/caption; disable editing, Play, saving, pairing
  and referee/replay mutations. Skip automatic saves and close without a save
  prompt. Held or uninspectable locks still refuse opening.
- Report missing tournament files with the expanded path. Reuse the existing
  scrollable text dialog for CLI help, preserving blank lines and one OK button.
  A missing option value now says “Expected a value for --file.”
- Acquire Linux lock descriptors atomically with O_CLOEXEC; retain checked fcntl
  fallback on other Unix systems. No change to engine process management.
- Update the built-in manual.

### Start live tournaments from the existing executable — 2026-11-16

- Add `zgui run_tournament file="tournament.json"` (also positional and `--file`),
  `--help` and `help run_tournament`. Bind Unicode process arguments with the SCU
  parser subset, preserve toolkit options and show help/errors in the GUI.
- Reuse the existing tournament host, tab loading, timer, scheduler, engine queue,
  clocks and game runners through one public StartTournament action shared with
  GUI Play. No controller rewrite, second executable or GUI command/audit pipeline.
  Queue startup once, show the live tab, select its game once and leave ZGUI open.
- Both chess and draughts retain completed/referee results and require explicit
  Reschedule for stopped/failed rows. Already-running tabs are not duplicated.
  Failed/ineligible starts return explanations; disabled GUI Play remains silent.
- Protect JSON and publication files against other cooperating ZGUI processes,
  including manual opens, automatic saves and Save As. Use OS-held sidecar leases;
  preserve source ownership on failure and release on close/reset/crash. Sidecars
  remain on disk to avoid unlink races and are ignored by Git. Existing snapshot
  formats and engine installations are unchanged.
- Extend the built-in manual.

### Reserve space for the ballot position count — 2026-11-15

- Leave the empty ballot status
  blank and reserve measured count space plus a font-based margin. Account for
  longer actual captions and include the count cell in the row's minimum width.
  Both chess and draughts use this presentation; game/scheduling/storage
  behavior is unchanged.

### Opening ballot files for chess and draughts tournaments — 2026-11-15

- Add Ballot file / Clear ballot to the existing tournament setup. Validate and
  normalize one full FEN per line with the selected game's existing position
  adapter; report invalid lines, ignore blanks/comment lines and accept UTF-8 BOM.
  Keep file order and repeated positions. Select double round-robin for a ballot.
- Each engine pair gets two consecutive ordinary game rows per opening, with
  engine colours reversed and the identical position. Round identifies the ballot
  entry. The supplied 79-position ballot validates and yields 158 games for GWD
  versus Kingsrow. The source ballot and engine directories are untouched.
- Reuse existing pair generation, game records, scheduler, runners, clocks,
  reservations, result/reason handling and PGN/PDN renderers. Each row carries its
  own FEN for play, replay and export. Both chess and draughts support the feature.
- Embed the validated ballot and per-game FENs in version-4 snapshots, so reopening
  does not depend on an external file. Validate snapshots before replacing state;
  older versions reject these files. Ordinary tournament formats remain unchanged.
  Clear pairing before changing/clearing a ballot; game switching resets it.
- Update the manual and README for opening ballots.

### Fit the complete MCTS grid at startup — 2026-11-02

- After the existing layout pass measures row heights, resize the existing
  statistics grid to its full content plus native borders. Include that height
  in the analysis panel's minimum. Chess and draughts retain the same grid,
  columns, labels, font, scroll behavior and engine/game infrastructure.

## 1.0 — 2026-11-01

### First ZGUI release

- Publish chess and international draughts together as ZGUI 1.0, based on
  GWDGUI 3.4 and the existing shared infrastructure.
- Refresh README installation/features/build instructions and correct obsolete
  external-font requirements in Help and the Windows build warning.
- Ignore build products, local engines/settings, databases and SQLite sidecars,
  release packages and scratch exports while retaining source/test fixtures.
- Provide Linux and author-built Windows x86_64 executables and portable packages,
  with SHA1SUMS and SHA256SUMS. No engines, local preferences or piece font bundled.

### Remove excess height inside the Linux engine status bar — 2026-11-01

- For GTK2 only, set the existing native status bar to its measured font height
  plus native edge space, instead of accepting a potentially larger preferred
  height from GTK2's separate theme widget. Keep Windows native sizing. Both
  chess and draughts retain the same engine counts, hints and bottom alignment.

### Engine compatibility flags and optional DXP PV — 2026-11-01

- Rename the DXP feature flag from `gui-gwd-dxp-pv` to `dxp-pv`.
- Add `gui-feature-flags`, a JSON string containing an array of names, to the
  existing engine parameter grid. Clicking its name/value opens a font-measured
  checkbox dialog. Validate input, preserve unknown flags and retain the exact
  original value on Cancel. GUI flags are not sent as engine options.
- Support `no-pondering` and `no-ponder-hit` in both chess/UCI and draughts/Hub.
  The first prevents speculative searches; the second uses the existing
  stop/drain/restart path even on a hit. Disabling pondering takes precedence.
  Saved Ponder preferences are preserved; default behaviour is unchanged.
- With `dxp-pv`, collect Hub-format PV, score, depth and time from local DXP
  engine stdout during matches, using the existing Hub parser and score
  perspective. Actual moves/results remain socket-only; DXP cannot annotate.
  Accept the earlier flag spelling when reading and normalize on editor accept.
- Reuse bounded output framing for Hub/UCI/DXP. Frame mixed LF/CRLF lines
  separately on Windows, preserve fragmented lines and recover after oversized
  output. Preserve existing engine ownership, game, clock and tournament logic.
- Update built-in Help.

### Guard tournament Play and refresh switched-game titles — 2026-11-01

- Disable Play when the existing pairing grid is empty, retaining the current
  running/shutdown and settings-change conditions. Guard the click handler too,
  so an empty schedule cannot start scheduling or create automatic-save files.
  Creating/loading pairings enables Play; clearing/reloading an empty schedule
  disables it. No pairing, scheduler, clock or game-result policy changes.
- Fix the stale game suffix after switching a tournament in place.
  Emit the existing title-change notification after reset; retain tournament name,
  duplicate-name IDs, native controls and other tabs' captions.

### Show engine use in the native status bar — 2026-11-01

- Use Lazarus TStatusBar in the main window, replacing the padded label. Keep
  its count, breakdown and explanatory hint; leave engine lifecycle/counting
  unchanged. Both chess and draughts use the same global status bar.
- Use native sizing with a font-measured minimum height, zero external bottom
  spacing and a measured text minimum including room for the size grip. Disable AutoHint so menu hints do not
  replace the engine count. No shared layout-helper changes are needed.
- Update built-in Help.

### Reuse tournament controls and compact measured fields — 2026-11-01

- Switching chess/draughts now clears and repopulates the existing controls and
  preserves their native handles, rather than destroying/recreating the dialog.
  Keep Save/Discard/Cancel, stop/capture/save of the old game, tab/name identity,
  and target-game defaults. Reset incompatible pairings/results, engine choices,
  recovery/publication paths and tournament identity; update result-menu spellings.
  No scheduling, engine, clock or adjudication policy changes.
- Move the game chooser before the words “Starting FEN”. Put Clear pairing below
  Create pairing. Order the remaining sections as Pairing, Time control, Play.
  Keep tournament name and FEN fields full width and font-measured.
- Introduce a small measured numeric edit using existing LCL sizing: count fields
  use `999`, decimal fields `999.99`, database limits `999999`, all plus font
  margins. Apply to Tournament, New Game, Database, Preferences and annotator
  time. Preserve input validation and larger accepted values. Size fixed-choice
  row dropdowns to their entries rather than stretching them across the window.

### Tournament controls and game-independent referee reasons — 2026-11-01

- Both games now show moves, duration with minutes/seconds (minutes default),
  increment and increment mode on one row; Play, concurrency, Stop, Save and Load
  occupy the next row. Preserve canonical clock values and old-file compatibility;
  persist the chosen display unit and protect unit edits with existing Revert.
- Stop cancels scheduling and active games. Incomplete games keep `*` and
  “Referee stopped tournament”; completed outcomes and genuine errors retain
  precedence. Disable restart/repeated Stop until shutdown completes. Correct
  cancellation during engine initialization instead of reporting a false launch
  error; this also fixes early Stop in ordinary chess and draughts games.
- Save/Load are disabled while that tab is running or stopping. Existing automatic
  saving and other tournament tabs continue. Place Chess/Draughts left of FEN.
- Manual results say “Referee declared win for White”, “Referee declared win for
  Black” or “Referee declared draw”, retaining the original cause. Recognize older
  operator annotations and restore the original cause when clearing an override.
  Engine crashes still leave `*` for referee adjudication/rescheduling.
- Update built-in Help with controls, loading behaviour and a reference of reason
  families for chess, draughts, clocks, engines, referee actions and diagnostics.

### Show engine use and correct startup/tournament presentation — 2026-11-01

- Show a measured global “Engines in use” total with game/annotator breakdown.
  Count player slots across chess, draughts and all tournaments, plus visible and
  hidden annotator/MCTS sessions. Include pondering, idle opponents and sessions
  awaiting startup/shutdown completion. Exclude humans, queued pairings and
  configuration probes. Count remote DXP sessions too; explain this distinction
  from CPU usage/thread counts in the tooltip and manual. No scheduling changes.
- Reapply the existing Auto Play availability check after game-feature refresh;
  startup and profile switches no longer enable it without an annotator. Preserve
  the existing Auto Play/Stop conditions and all game/analysis behavior.
- Move the existing tournament Chess/Draughts chooser to the right of
  the starting FEN, in the same measured row. Keep the complete FEN minimum and
  size the chooser to all game names plus margin; preserve settings and switching.

### Retain specific tournament termination reasons — 2026-11-01

- Retain the existing adjudication reason through the existing orchestrator,
  owned runner snapshots and running-game accessors. Both chess and draughts
  tournament rows now show the actual clock/rule cause instead of generic
  “Game finished” / “Draw” text. Preserve timeout-draw explanations in chess.
- Engine endings show the configured name and colour. DXP reasons also retain
  the raw code, for example “GWD (Black) claimed draw (DXP reason 2)”. Log the
  source and raw code alongside the existing raw DXP packet interpretation.
  Keep actual errors and operator results ahead of descriptive reasons.
  Label orchestrator decisions in both games and preserve original claims
  with “Operator set result to …” through later edits, completion and save/reload.
  Clearing an override restores the original reason.
- Save the resulting text in the existing tournament row field. No new schema,
  result policies, rules, clock handling, pairing or layout. Older saved rows
  retain their text. DXP move-cap/time-control mapping is explicitly outside
  this fix. Update the built-in manual.

### Reveal new tournament tabs after assembly; preserve normal window size — 2026-10-31

- Address the user's Windows follow-up: redraw suppression alone still exposed
  buildup when adding another tab. Keep its page hidden while native controls
  and measured layout are prepared; select/reveal it only after alignment resumes.
  Keep existing tabs and the deferred game-switch lifetime fix intact.
- Fix the oversized/fullscreen opening regression. Hidden page bounds
  are provisional and must not count as window chrome or inflate a hidden host.
  Use the notebook's actual client area for visible-page layout and sizing.

### Present completed tournament tabs without visible buildup — 2026-10-31

- Prevent visible buildup when adding a tab on Windows. Batch
  constructor/host alignment and engine-list population, then finish the active
  tab's measured bounds before resuming drawing. Coalesce the queued host layout
  pass when the batched update has already supplied the final measurements.
- On Windows, suspend redraw only on the already visible tournament page control,
  then restore redraw and invalidate its children in a finally block. Do not use
  a desktop-wide drawing lock or make a hidden host visible. Apply the same
  presentation batching to New, Open and in-place game switches for both games.
  Pairing, scheduling, clocks, engine protocols and saved data are unchanged.

### Keep tournament visible when changing Game — 2026-10-31

- Queue replacement until the native event returns, identifying the existing tab
  by stable ID. Preserve the same tab, fresh target-game settings, Save / Discard /
  Cancel and other tournaments. A queued switch cannot recreate a closed tab.
  Apply the same safe event lifetime to both switch directions and both games.

### Named tournament tabs and oldest-waiting-first engines — 2026-10-31

- Embed existing tournament dialogs in named tabs; retain existing pairing, game, clock,
  standings, publication and engine infrastructure for chess and draughts.
- New creates a tab; changing Game updates the current tab after protecting
  existing data. Reopening Tournament selects the last-used matching-game tab.
  Loading opens/selects the file's own tab; conflicting file/identity ownership
  is refused before writing. Protect edited empty drafts and disambiguate names.
- Close explicitly stops with Save / Discard / Cancel. Window/application Close
  collects all decisions before stopping any tournament. Capture final state
  before saving/removing tabs; save failure leaves stopped tabs open. Discard
  retains existing files without automatic recovery offers. Closed unfinished
  rows save `*` and `Stopped: tournament closed`; resume preserves completed rows.
- Queue competing tournament turns by
  arrival, preserving age across refreshes and giving the whole engine pair
  together through existing reservations. After one start, the next turn rejoins
  at the back. Unrelated engines can proceed; stopped/closed turns leave the
  queue. Applies equally to chess and draughts, including DXP reservation aliases.
- Update the built-in manual with tabs, close/recovery semantics and allocation.

### Fit the main window on laptop screens — 2026-10-31

- Treat existing splitter panes' heights as preferences, preserving their
  measured content minimums. Let notation shrink to three lines; prefer ten
  when space allows. Budget the existing panes before native resizing and
  limit the initial window height to the monitor work area.
- Refresh annotator text measurements after font changes; measure native
  edit/combo heights without carrying the previous larger minimum forward.
  Keep the existing GUI arrangement and both games' functionality unchanged.

### Restore game-specific views and clean up hidden controls — 2026-10-31

- Restore each game's PV memo, label and browsing selection on switching;
  measure setup radio-button sizes; capture colour previews inside their
  scroll viewport; destroy hidden dialogs before shared state; release removed
  games' display objects; save hidden boards with their own event names; and
  remove the stray annotator-log control name.
- Apply the fixes to both chess and draughts, retaining the existing GUI layout
  and game, tournament, database, engine, tree and clock infrastructure.

### Keep visible tournament rows in view when starting games — 2026-10-31

- Stop placing every newly started game at the top of the tournament grid.
  Keep the current viewport when its selected row is already visible; let native
  row selection reveal an offscreen start. Also reveal an already-selected row
  if manual scrolling has hidden or partly clipped it.
- Apply the same view-only behavior to chess and draughts; scheduling, results,
  engines, clocks, storage and the dialog layout are unchanged.

### Preserve DXP termination reasons in tournament rows — 2026-10-31

- Carry a separate, lock-protected engine termination reason through the existing
  engine interface, orchestrator, runner snapshot and running-game view. The DXP
  adapter supplies the text; shared units remain independent of DXP codes.
- Show **Draw claimed**, **Win claimed**, **Resigned** or **Engine ended game** in
  the tournament Reason column; retain unknown DXP code numbers. Draw/win claims
  keep result `*` under existing adjudication. Preserve actual error precedence,
  manual overrides, snapshot shutdown behavior and saved tournament reason text.
- No game-tree, scheduling, clock, official-result, DXP acknowledgement or storage
  schema changes. Chess/UCI and Hub keep their existing fallback labels because
  they publish no termination reason.
- Update the manual to describe the separate DXP termination reason.

### Refresh the built-in manual and show complete engine path hints — 2026-10-31

- Replace the accumulated chess-port addendum with a current combined manual.
  Add a dedicated UCI subsection to the engine chapter alongside Hub and DXP;
  move PGN, chess clocks, ending rules, pondering and tournament details into
  their corresponding chapters. Correct draughts-only defaults/menu/file wording
  that previously appeared to describe both games.
- Cover automatic Hub initialization, DXP game-end reasons, engine labels and
  external engine paths, current preferences/setup/database support and table
  scrolling. Rebuild the embedded Help manual; the requested format is built-in
  Help only, with no new PDF.
- Supply explicit full data-cell hints in the Engines grid, regardless of column
  width, using native LCL hint handling. This avoids relying on the platform's
  truncated-text detection and preserves headers, selection and grid sizing.
  Both chess and draughts benefit.

### Make table scrolling immediate and consistent — 2026-10-31

- Apply the parameter editor's native viewport wheel scrolling to tournament
  games/cross-table, registered engines, PGN/PDN games, database games/results and
  analysis statistics. The first wheel event scrolls without changing selection.
- Enable live horizontal/vertical scrollbar thumb tracking in all eight tables,
  including engine parameters. Retain native scrollbar arrows/pages, editing,
  column sizing, click/double-click actions and keyboard navigation in both games.
- Audit text panes, lists, notation/manual and settings/preferences scroll boxes:
  they use separate native handling, not the grid cursor-scroll policy. Preserve
  their existing behavior, including intentional log tailing on new output.

### Size the tournament setup fields from their content — 2026-10-31

- Give the existing tournament name and starting FEN full-width rows. Measure the
  FEN using its actual font, a representative chess FEN and a margin; update its
  minimum width when the text, font or DPI changes. Both chess and draughts benefit.
- Keep clock settings in a compact aligned label/edit group, with pairing and
  action groups beside it when they fit and wrapping below on narrower windows.
  Preserve existing controls, tournament logic, event handling and storage.

### Remove the configurable Hub initialization script — 2026-10-31

- Remove the Hub initialization field and retire `gui-hub-init`. Both the editor
  launch test and the Hub adapter now send the mandatory `init` command directly
  after engine parameters, following Scan 3.1 protocol.txt. Blank or nonempty
  legacy Hub scripts no longer control startup; UCI initialization is unchanged.
- Ignore legacy values on load and omit the retired key from the parameter section
  on normal Save, preserving other settings. No local engine files are migrated
  or modified as part of this source change.

### Restore Hub initialization and readable GUI controls — 2026-10-31

- Show the existing initialization memo as **Hub init** for Hub engines. Empty or
  whitespace-only scripts default to `init` in both the editor and Hub adapter,
  including existing empty registrations. Preserve custom scripts and their
  parameter-file round trip; keep the field hidden for UCI and DXP. No local
  engine files are migrated or rewritten by this fix.
- Restore Preferences colour swatches with an explicit font-aware preferred size,
  a blank caption and their own painted background. Keep previews for board,
  highlight, notation and score-history colours, including picker updates and
  independent game drafts. Add padding after native checkbox captions so the end
  of “Italic” remains visible with different fonts/themes.
- Measure the main FEN field against a representative chess FEN and the current
  displayed FEN, with a margin. Reserve at least ten native SynEdit lines for the
  game-moves pane. Refresh geometry when the FEN or notation preferences change;
  preserve the game tree, notation content and existing pane/splitter layout.

### Scroll engine parameters immediately with the mouse wheel — 2026-10-31

- Set the existing parameter grid's native MouseWheelOption to mwGrid. Previously
  wheel events moved the selected row until it reached the viewport edge, giving
  the appearance of a delay. The first event now scrolls the viewport and leaves
  the selected parameter/value unchanged, for both chess and draughts.

### Start the DXP launch-test listener before its client — 2026-10-30

- In the engine editor's DXP listen role, start the existing socket-test thread
  and wait for its successful Listen signal before launching the client process.
  Report bind failures without starting an engine; clean up on launch failure.
  Preserve the connect role's engine-server-first order and the match adapter.
- Use an event instead of a dummy connection: a probe would consume the test
  listener's single client. Wake only our own active listener during cancellation,
  so a failed bind does not connect to another program occupying the port.

### Automatic GUI sizing for both games — 2026-10-30

- Reuse the existing controls and event handlers with native LCL panels, alignment,
  measured rows, wrapping toolbars and scrollable settings pages. Adapt the main
  header, engine dialogs, New Game, Tournament, Preferences, Database filters,
  position setup and supporting windows to font and window size changes.
- Preserve the existing pane groupings and splitters; keep grids and text areas
  usable at their measured minimum sizes. Long tournament names use the grid's
  scrollbar instead of forcing the entire window wider than the screen.
- Grow an already visible form when wrapping raises its measured minimum.

### Keep the engine INI editor inside its panel — 2026-10-30

- Anchor the INI/config text box explicitly to the bottom of its existing panel,
  so the remaining text and scrollbar are accessible after Scan's `# DXP` heading.
  This fixes the shared editor for chess and draughts while retaining the
  surrounding dialog layout and leaving engine configuration files untouched.

### Separate chess and draughts preferences — 2026-10-30

- Add separate game preferences with a flat game selector and
  the existing Appearance, Evaluation, Notation and Score history pages. Keep an
  independent draft per game, save all edited sections in one atomic publication,
  and ask Discard / Cancel before closing with unsaved changes. Defaults affects
  only the selected game.
- Saving uses the explicit game identity from the edit session, including
  when the main window has since switched games. Refresh the active context and
  retain inactive settings for its next activation.
- Both chess and draughts now have independent notation fonts/styles and
  score-history colours, alongside their existing board/highlight colours and
  evaluation settings. Preserve legacy root values, unknown keys and the other
  game's layer; old files keep their appearance until changed.
- Update the manual for game-specific preferences.

### Background tournament starts and a shared Engines window — 2026-10-30

- Tournament callbacks start games through the existing runner path without
  selecting them. Preserve the visible document, annotator, dialogs and last-game
  preference. User-started New Game and Replay retain automatic selection.
- Use one shared Engines window for the application-wide engine registry.
  Its Add-engine default follows the active game; reload the registry when the
  window is shown. Remove per-game copies that could overwrite each other's edits.

### Mixed-game startup and session ownership — 2026-10-30

- Fix startup from the remembered draughts context to create exactly two
  standalone documents. Reapply board orientation and feature availability on
  switches, clear obsolete unavailable hints, and refresh the selected tree view.
- Make queued slot/session identity read-only. Route source-free actor snapshots
  by their exact tree reference; discard unidentified logs and retired sessions.
  Preserve snapshot ordering barriers even when an event is discarded.
- Fix the reproduced Linux startup race between preference access and inherited
  temporary-file locks: use compatible shared locks with atomic publication.
  Preserve the existing shared file-publication helper and protocol worker.

### Hub pondering through existing engine hooks — 2026-10-30

- Implement Hub `go ponder` / `ponder-hit` only when the engine advertises a
  Boolean ponder option, that option is enabled, and the game permits it.
  Validate predictions against the full actual history and own clock budget.
- Drain output on the existing process worker's idle hook. Keep speculative
  scores private; reuse an early result only on a hit, retaining its evaluation.
  On a miss, retain the Hub adapter's stop/acknowledgement fence and charge its
  elapsed time. Keep protocol commands, completion rules and fences in adapters.

### Require explicit game contexts — 2026-10-30

- Remove the migration constructors and nil-to-startup fallbacks from trees,
  actors, analysis bases, setups, boards and game-specific dialogs. Startup
  selects its game explicitly; linking the draughts unit no longer installs a
  default.
- Fix the database position-setup creation path exposed by the stricter API.
  Publish preferences with the existing atomic-file helper so repeated switches
  during engine process startup cannot expose a partially written preference file.

### Mixed chess and draughts contexts — 2026-10-30

- Enable both games in one process using the existing runners, clocks, trees,
  analysis coordinator, database and tournament implementations. Keep a standalone
  document and board views for each game; add Game choices to New Game and tournaments.
- Route annotator/MCTS events by game slot and session generation. Keep hidden
  annotators loaded, pause their live searches and resume on selection. Reserve
  engines until their workers finish. Route tournament stop/removal/completion to
  the owning window and clear ownership when that window is destroyed.
- Classify files through existing strict readers/preflights before replacing a
  document or database window; ask for ambiguous game files and database creation.
  Save by the tree's format and enumerate both documents/tournaments on close.
  Preserve contexts on cancellation and block replacement during database imports.
- Store board colours and evaluation range per game, retain shared preferences,
  and restore the last selected game at startup. Preserve measured engine columns
  when adding the derived Game column. Correct filtered tournament checkbox indices.

### Multi-game foundation: registration and explicit contexts — 2026-10-30

- Register both application-owned game variants
  with disjoint protocol mappings; release them after windows and runners.
- Pass variant identity through setups, validation, runners, running trees, replay
  copies and tournament setups. Give existing dialogs explicit target-game
  constructors; engine defaults now follow that context. Preserve legacy wrappers
  while mixed-game views are prepared. No mixed selection is exposed at this step.

### Include grid titles in measured engine-column widths — 2026-10-30

- Fix clipped DXP headers: column titles are stored separately from cell text, so
  measuring `Cols[].Text` missed them. Use the existing grid's native autosizing,
  which includes header/cell fonts and native cell padding, then add the margin.
- Apply the same correction to measured parameter name/type columns. Preserve the
  existing filling path/value columns and the rest of both dialogs.

### Prepare two Scan engines — 2026-10-30

- At the user's request, install the official Scan 3.1 archive independently in
  `engine6` and `engine7`, retaining Linux/Windows binaries, source, GPLv3 license,
  checksums and per-directory notes. Register both via the existing registry API
  as distinct Hub engines, preserving all prior registrations.
- Configure international draughts, one thread and 64 MiB hash per engine; disable
  book and unavailable bitbases for testing. No shared configuration or symlinks.
- Engine assets and machine-local registrations remain ignored. Application source
  and the existing GUI are unchanged; no application rebuild is required.

### Fix engine-game Save format and long annotator budgets — 2026-10-30

- Use the same renderer for standalone and engine
  game exports, taking PGN/PDN from the tree's variant profile. Save dialog title,
  filter and extension also follow the selected tree, rather than the process
  default. Preserve moves, result, custom FEN/SetUp and clock annotations.
- Annotation and one-shot analysis use the requested duration plus
  the stop allowance as their watchdog budget. Keep the move-time cap for games
  and the finite-budget failure for engines that do not finish.

### Fit the Engines dialog columns — 2026-10-30

- Size executable and protocol-ID columns to their longest header/value plus a
  font-based margin. Let the path column fill the remaining client width using
  the grid's existing automatic filling, so long paths do not force a wide window.
- Remeasure when registrations refresh or the dialog font changes. Retain manual
  column resizing and show full clipped cell text in hover hints. Preserve row
  selection and the existing add/edit/delete actions.

### Fit engine parameter columns to the dialog — 2026-10-30

- Measure the name and type column headers/values with the grid font and add a
  margin to each. Use the existing grid's automatic filling for the value column
  so it takes the remaining client width, including when vertical scrolling is
  needed. Preserve the fixed name column, parameter editing and manual resizing.
- Initialize grid callbacks after the inline editor to avoid selection callbacks
  during column creation. Preserve the rest of the dialog layout.

### Default new chess engines to UCI — 2026-10-30

- Use UCI with no Hub `init` command for new registrations when the
  current game profile supports only UCI. This is shared Windows/Linux code.
- Preserve the protocol when editing any existing engine and retain Hub as the
  new-engine default for draughts. No changes to game functionality or GUI layout.

### Measured text sizes and quieter Auto Play notation — 2026-10-30

- Apply the font-based sizing: a reusable text/font measurement
  helper accepts CRLF, CR and LF, including a trailing empty line. Reserve two
  text lines plus native borders/scrollbar space for annotator status, and size
  the existing PV/header area accordingly. Preserve the existing control layout.
- Fit the engine parameter name column to its widest name/header plus a margin;
  retain manual resizing.
- Remove repeated Auto Play origin labels from move notation, keeping evaluations
  and PVs. Keep provenance in node metadata and tree details. New nodes use the
  registered readable engine name; old registry-key origins display an executable
  name in the tree without changing their saved metadata.

### Restore real-move Auto Play and its Stop button — 2026-10-30

- In both games, Auto Play appends real mainline moves at the tip;
  elsewhere it follows matching children or creates variations without replacing
  existing continuations. Preserve legacy `autopv` data unchanged.
- Record each search's exact annotator PV, evaluation, depth and time on its
  source node, protecting deeper stored analysis. Never change playing-engine
  fields, results or clocks. Mark only newly created nodes with Auto Play origin
  and display that origin through the existing notation and tree views.
- Restore an enabled Stop button; Escape still stops. Stop on navigation away
  from the node being extended and reject late moves and cancelled snapshots.
- Retain chess-only rule-based stopping. Document the lack of a user-facing
  undo/truncate command and the existing save/reload/discard workflow.

### Matching Windows engine downloads — 2026-10-30

- Download official Windows builds matching the five installed Linux versions
  into `engine1/windows` through `engine5/windows`: Stockfish 19, Koivisto 9.0,
  Arasan 26.1, RubiChess 20240817 and Igel 3.8.0. Include required networks,
  Arasan's book, license notices, CPU guidance and per-engine download/hash records.
- Preserve existing Linux binaries and registrations. Engine directories remain
  local ignored assets; application code and GUI are unchanged.

### Mate scores in score history and displayed-position evaluation — 2026-10-30

- Retain the browsed PV's own score.
- Recognize signed mate scores in the existing history control: positive mates
  reach the configured maximum, negative mates the minimum, and tooltips keep
  the mate text. Both graph/bar modes and linear/logarithmic scales are covered.
- Bind the existing evaluation bar to the displayed node, including root and
  real variations. During engine/annotator PV previews use only that source's
  score; unscored Auto Play previews stay neutral. Forward this to the popout.
- The root/variation bar correction also applies to draughts. GUI layout,
  mainline history, stored scores, game trees, PGN and databases are unchanged.
- Update the manual.

### Respect the annotator seconds setting — 2026-10-30

- Replace indefinite UCI annotation with `go movetime` using the seconds field
  beside Auto Play, through the existing analysis interface. Completed searches
  leave the annotator loaded and retain their final score and PV; changing the
  position or time setting starts another search through the existing GUI.
- Remove the obsolete infinite-search mode and keep finite-search watchdog,
  clocked-game and pondering behaviour. No GUI or shared infrastructure changes.
- Correct the manual to explain the configured analysis duration.

### Ignore local SQLite databases — 2026-10-29

- Add `*.sqlite` to `.gitignore`, including the local `GW.sqlite` database.
  Existing database files remain untouched.

### Indefinite live UCI annotation — 2026-10-29

- Correct live UCI annotation to send go infinite and exclude that search from
  the finite-search watchdog. The previous adapter incorrectly applied the
  Auto Play time allowance to live annotation, causing Arasan to stop with
  "UCI search exceeded its finite budget".
- Retain configured movetime for one-shot analysis/Auto Play and the existing
  clock budgets for games. Position changes and cancellation still stop and
  drain bestmove before another search; process-exit and missing-stop failures
  remain errors. Preserve the GUI, shared runner and existing book policy.
- Clarify the analysis-time edit's scope in the manual.

### Arasan annotator opening-book replies — 2026-10-29

- In the existing UCI adapter, temporarily disable an advertised OwnBook check
  option for annotation and one-shot analysis/Auto Play. Restore the saved value
  or advertised default when switching to clocked game mode. Do not alter saved
  preferences, GUI layout or shared engine/analysis infrastructure.

### Chess Auto Play — 2026-10-29

- Enable the existing Auto Play button for stopped chess games with a UCI
  annotator. Reuse timed annotator searches, search references, PV browsing,
  Escape cancellation and typed Auto Play PV storage; keep the GUI layout.
- Seed one variant rules object with the root-to-source-node path (including variations),
  then feed accepted preview moves. Check outcomes before the first request and
  each next request, including mate, stalemate, material and automatic/claimable
  draws. Report the stop reason in the existing annotator log; retain the played
  tree and game result.
- Follow the user's chess-only policy: the GUI profile enables outcome stopping
  for chess and leaves draughts Auto Play behavior unchanged. Chess MCTS remains
  disabled; clocks, running games, tournaments and rules implementations are
  unchanged.
- Keep the lossless PGN envelope for root/node Auto Play
  PVs. Ordinary file exports omit analysis PVs, as before. Both database storage
  policies preserve lossless PV data and index only the played mainline.

### Legal SAN aliases and compatible PGN storage — 2026-10-29

- Handle SAN aliases through the existing chess
  position adapter, PGN parser/token writer and database importer. Accept only
  unique legal interpretations of the documented SAN aliases; lower-case `b`
  always denotes the b-file. Ambiguous/illegal moves, spurious capture markers
  and invalid promotions remain errors.
- Format the chosen move once, reusing canonical SAN with check/mate suffixes for
  GUI captions and schema-8 storage. File/Open and database imports warn at most
  once per game about normalized SAN, including moves inside variations.
- New chess databases use schema 8 with canonical-legal-pgn-token-v2 identity and
  conventional token layout. Existing schema 7 stays readable/writable with its
  original token bytes, hash domain/version and metadata. No automatic migration
  or mixed identity versions; keep position keys, tables and search unchanged.
- Document supported spellings, warning behavior and schema policy in the manual.

### Font-aware database FEN width — 2026-10-29

- Measure a representative long chess FEN with the edit field's actual font once
  handles exist, with padding and a 440-pixel minimum. Size the existing window
  as needed to retain room for the continuation columns; no controls are added.
- Keep draughts geometry unchanged.

### Chess import logging — 2026-10-29

- Log and count the failing chess record before propagating a fatal import error,
  matching the existing draughts failure behavior. Keep syntax/hash conflicts
  recoverable per game and SQL/I/O failures fatal with existing rollback/recovery.
- Use PGN labels and duplicate-record delimiters. Add game number, ending source
  byte offset and source size to chess error/warning/duplicate entries; parser
  line/column values remain relative to the game. Draughts log content is retained.

### Database stale-result display — 2026-10-29

- Clear old continuations after a successful database Open/Create, when the
  search board changes, after accepted setup and before import. Rendering stale
  moves can no longer turn a successful database switch into an apparent failure.
- Display an illegal stored chess continuation as its raw move with `(?)`;
  retain the existing legality guard so it cannot execute. Keep the existing
  controls, queries, scratch position and game-loading behavior.

### PGN collection recovery — 2026-10-29

- Use the existing browser's column-one tag-prefix recovery boundary for streaming
  imports too. A broken comment or variation rejects its own game instead of
  silently merging or swallowing subsequent games. Indent literal tag-like
  lines inside multiline comments; document this collection recovery policy.

### Database continuation browsing — 2026-10-29

- Connect continuation-row double-clicks to the existing position adapter,
  miniboard/FEN update and position search. Use the stored canonical move while
  preserving SAN presentation for chess. Support chess and draughts through the
  same handler, without changing the window layout or main game tree.
- Associate results with the complete FEN of a successful search. Ignore stale
  results after FEN/setup changes, database replacement/import or failed searches;
  ignore header/empty rows and activation during search/import. Hit-test the
  clicked cell instead of trusting the grid's retained selection.
- Document opening exploration and the existing main-board follow behavior in the manual.

### Database FEN column width — 2026-10-29

- Widen the chess database window's miniboard/FEN column from 220 to 440 pixels
  so the complete starting FEN is visible at the default window size. Retain
  the existing controls, window size and database behavior; draughts keeps its
  previous width.

### Chess database GUI integration — 2026-10-29

- Enable the chess database actions. Reuse the existing database window, board factory,
  position setup, filters, sorting, modal import progress and worker lifecycle;
  preserve all control geometry. Chess labels/files use PGN and continuations
  display SAN while stored moves remain UCI.
- Wire database selection into the existing validated file-game selection path,
  retaining full comments/variations and Save / Discard / Cancel protection.
  Automatic search follows the displayed chess position without changing the tree.
- Document the chess schema boundary, metadata, import identity, mainline indexing,
  occurrence counts and distinct-game list in the existing manual.

### Chess database storage and import — 2026-10-29

- Extend the existing database importer, SQL queries, worker and recovery shell
  with the PGN boundary; retain the draughts defaults and schema 6.
  Chess schema 7 records explicit variant/key/identity metadata and typed
  Date/UTCDate, ECO and Elo columns without adding filter controls.
- Consume the existing parser's single-pass database output, pack complete PGN
  including tags/comments/NAGs/variations, and index initial-through-terminal
  mainline positions. Hash the existing chess position key into the two integer
  columns; canonical UCI moves remain the stored continuation format.
- Compare complete canonical PGN on duplicate hash matches. A conflicting hash
  logs/counts one bad game and continues. Reject cross-variant, missing-metadata,
  foreign and future schemas before replacing the open connection or running DDL.
- Keep the existing transaction batches, cancellation, dirty-summary fallback,
  rollback and recovery. For chess bulk imports, retain the unique hash index,
  rebuild secondary indexes, use file-backed temporary sorting and explicitly
  prepare the existing position INSERT. No second persistence pipeline is added.
- Return selected chess games as immutable memory-backed entries through the
  existing PGN validation/import path. Borrow the database's variant during entry
  validation/import; callers own and free each entry.

### PGN database-output milestone — 2026-10-29

- Extend the existing PGN scanner with per-game callbacks and 64 KiB progress /
  cancellation checks, retaining browser collection/recovery behavior. Streaming
  retains one record, reports oversized games without loading them, and avoids
  guessed boundaries inside comments, strings and variations.
- Add a database-output mode to the existing recursive PGN grammar: validate
  once, preserve complete token-based PGN/tags/comments/NAGs/RAVs, and emit UCI
  mainline moves plus initial-through-terminal position keys. Construct no game
  tree or typed annotation model. Reuse the renderer's extracted tag quoting.

### FEN error wording — 2026-10-29

- Raise the specific reason from the chess FEN validator, allowing existing
  callers to supply their single "Invalid FEN:" prefix. Draughts wording and
  accepted chess positions are unchanged.

### Faster chess SAN parsing — 2026-10-29

- Filter legal SAN candidates by piece and destination before using the existing
  formatter for final matching. Skip check/mate suffix calculation when input
  omits it; keep coordinate moves, castling, promotions and disambiguation rules.

### Chess FEN diagnostics — 2026-10-29

- Explain rejected chess FENs at the existing validator's call sites: placement,
  king counts, side, castling, en passant, counters and piece limits. Retain the
  EConvertError exception, validation rules and transactional position updates.
  Existing callers display the reason without GUI or shared-core changes.

### Database crash recovery — 2026-10-29

- Allow SQLite to recover a hot rollback journal during database preflight.
  Schema inspection still executes queries only, before
  closing the current database or running migrations, and rolls back afterward.

### Chess opening database test collection — 2026-10-29

- Download the CC0 Lichess opening catalogue into `testdata/openings`.
  Include its five original tables, licence, provenance and checksums, plus a
  reproducible PGN conversion containing 3,865 named lines across A00–E99.

### Database preflight protection — 2026-10-29

- Inspect existing databases through a separate connection before closing the
  current database or running migrations. Reject foreign schemas without
  modifying their bytes; retain supported draughts upgrades and explicit creation.

### Score-history swatch captions — 2026-10-29

- Clear the score-history swatch panel captions after assigning their control
  names, so the colour squares display no text. Preserve their size and colours.

### Chess setup and score-history preferences — 2026-10-29

- Implement the position setup adapters in the existing dialog and
  enable chess setup. Keep its outer layout and draughts palette, and fit twelve
  chess pieces into the existing palette region. Reuse board geometry, artwork,
  preferences, FEN validation and standalone acceptance/replacement paths.
- Keep incomplete chess drafts outside the playable-position interface.
  Retain castling rights still supported by home-square kings/rooks; never add
  rights through placement. Clear en passant on placement or side changes and
  reset the halfmove counter on placement while retaining the fullmove number.
- Keep the setup window, draft and text when replacement is cancelled or
  saving fails. Consume typed FEN on explicit Paste FEN/Apply only; prompt
  once, defaulting to Cancel, before board edits discard pending typed text.
  Keep the inherited draughts FEN behavior and database setup callback behavior.
- Add the Score history Preferences tab using the existing colour
  chooser, swatches, Save, Close and global Defaults. Persist eight colour roles
  with legacy-compatible defaults; update embedded and popout graphs immediately
  outside the score-signature cache. Score interpretation and data are unchanged.
- Apply the PV Escape key-preview fix while preserving Auto Play's
  stop-first priority. Restore Clear pairing confirmation for chess results
  by passing the profile format to the existing parser.
- Update the manual for setup metadata, cancellation, orientation, FEN edits,
  colour preferences and PV Escape.

### Score-history colour key — 2026-10-29

- Add the playing-engine and annotator colour key to the manual, including
  missing-score marks, paired bar order and the selected-ply indicator.

### Chess engine tournaments — 2026-10-29

- Integrate chess tournaments using the existing dialog,
  pairings, scheduler, game runner, clocks, reservations, standings and recovery
  paths. Enable the existing tournament action for chess, with UCI participants,
  chess FEN/clock defaults and validated settings; preserve the GUI layout.
- Parse results by file format. Chess displays 1/0.5/0 and scaled SB values,
  including quarter points, while preserving internal scoring, pairing and
  tie-break arithmetic and the exact legacy draughts result set.
- Force tournament pondering off at runtime through the setup flag
  and engine hook, without changing saved options or ordinary games. Log
  ponder-miss acknowledgements distinctly from actual early ponder completions.
- Publish PGN through the existing capture and ownership/recovery pipeline.
  Preserve comments, variations, manual-result provenance and attempt history.
  Retain Seven Tag Roster order and the game's start date. Store explicit
  chess/PGN metadata in version 3; retain existing JSON keys and reject
  cross-variant loads before changing the dialog. Legacy draughts stays version 2.
- Warn about tournament participants sharing an executable/options file.
  Document that limitation, CPU/hash contention, the single opening FEN, inherited
  Swiss BYE/tie-break conventions and unfinished `*` results after engine errors.
  Per-registration options and opening-file support remain separate work.
- Validate numeric/FEN settings before pairing, saving and starting; pause new
  scheduling on an invalid concurrency edit while active games finish. Busy
  participants show a temporary waiting reason in the existing row column.

### Handle tournament start failures — 2026-10-29

- Check executable availability and contain throwing or rejected start callbacks
  in the existing scheduler. Persist/log one unfinished row reason and allow
  independent rows to continue; timer ticks do not repeatedly retry failures.

### UCI pondering and annotator information — 2026-10-28

- Implement UCI pondering through the existing
  engine adapter, game orchestrator, clocks, snapshots and process worker.
  Enable only a saved true Ponder check option in game sessions; discovery and
  analysis keep it off without overwriting the saved choice. INI editing remains.
- Start background work only after move acceptance. Match full root/history and
  the engine's own clock fields for ponderhit; ignore stale opponent clock fields.
  On a miss, stop/fence the predicted search before searching the actual position.
  Charge reconciliation to the real turn and retain its original total deadline.
- Retain a legal early ponder bestmove, return it on a hit without ponderhit,
  and discard it on a miss without waiting for stop. Illegal/duplicate replies
  and background failures retain the existing explicit-error/unfinished-result
  policy. Stop still takes precedence over timeout in both return/error paths.
- Discard speculative info: no predictions, scores or PVs become played moves,
  variations, hints or annotations. Keep existing game and analysis GUI layout.
  Document per-engine opt-in, CPU contention and the future tournament-level
  ponder-off default; tournaments remain disabled.
- At the user's additional request, add the annotator score/depth/time line above
  its PV by supplying a label to the same existing PV browser used by engines.
  No renderer, game-tree or analysis-coordinator changes.

### Pondering infrastructure — 2026-10-28

- Add an optional accepted-move notification and a reused side-specific clock-record builder.
  Notify only the mover after accepted nonterminal moves without a stop request.
- Add an optional owner-thread idle callback to the existing process worker.
  Preserve the infinite-wait path for Hub/DXP; add no process reader or worker.

### Local UCI engine installation — 2026-10-28

- Install Stockfish 19, Koivisto 9.0, Arasan 26.1, RubiChess 20240817 and
  Igel 3.8.0 in engine1 through engine5 and register them using the existing
  registry API. Keep executables, networks and machine-specific configuration
  locally ignored. Record official sources, licenses and SHA-256 checksums.
- Use official Linux releases for the first four; build Igel from its release
  source/network. Configure
  one thread and 64 MB hash per engine; pondering remains disabled.

### Clocked UCI games — 2026-10-28

- Support clocked UCI games through the existing New Game dialog, game runner,
  orchestrator, clocks, snapshots, actors, engine factory and process worker.
  Preserve GUI layout; no replacement game loop, clock, tree or process manager.
- Add a complete two-sided clock value with a default bridge to the existing
  single-side virtual method. Hub/DXP remain on their existing protocol paths.
  Independently record a baseline clocked Hub go-think trace. Both API paths match its exact bytes and the original worker trace.
- Extend UCI with explicit game/analysis context, both clocks/increments and
  moves-to-go, fresh-clock validation, mode-aware deadlines and AnalyseMode.
  Keep finite analysis, exact primary PV tuples, option persistence and INI editing.
  Remove duplicate first-game ucinewgame. Retain live search-info updates
  when the existing game runner hides raw stdout.
- Distinguish real deadline expiry from cancellation/process failure. Guard
  both orchestrator return and exception paths before timeout adjudication.
  Stop retains * and charges elapsed engine time without accepting a move.
  A crash/protocol failure stops with an explicit error and unfinished *;
  it is not awarded as a time loss.
- Use one available-time policy for moves, engine deadlines and idle-human
  expiry, retaining the inherited increment/period semantics. Adjudicate terminal
  starting positions with existing rules. Add view-only snapshot clock anchors
  and update existing labels through the existing GUI timer, including quiet
  engines. Clock updates use the runner's time reference.
- Supply chess 5+3 sudden-death defaults through the GUI profile. Validate
  FEN, numeric fields, player kinds and engine definitions through one shared
  setup path before creating a game; keep invalid dialogs open. Enable only
  gfNewGame; pondering, Auto Play, setup, tournaments and databases stay guarded.

### PGN recovery and actor validation cache — 2026-10-28

- Require a real tag-line prefix for damaged-game recovery; keep column-1
  embedded commands inside comments. Indent bracket/percent comment continuation
  lines on export and cover raw wrapped comments plus ZGUI's own round trip.
- Add a one-position actor cache. Key it by node identity
  and structural generation; annotation-only mutations retain the entry. Fall
  back to existing replay on a miss and invalidate on rebuild/header/topology
  changes. No validation bypass or alternate import/tree model.

### UCI configuration and analysis — 2026-10-28

- Integrate UCI through the existing engine factory,
  extracted process worker, analysis runner, coordinator, tree and GUI. No new
  game, clock, tournament, database, navigation or analysis controller.
- Add the UCI protocol adapter: handshake/readiness, advertised options, new-game
  notification, root FEN plus played moves, finite analysis and bestmove/stop
  fences. A missing completion or known protocol violation makes the session
  unusable; cancellation interrupts discovery and shutdown waits.
- Publish coherent exact primary PV/score/depth/time tuples only. Keep the
  last exact tuple on bounds/secondary lines; validate legal PV prefixes and
  normalize pawn/mate scores to White. Unchanged-PV score/depth updates reach
  the existing tree, PV views and score history without becoming played moves.
- Match saved option names without regard to case and send advertised spelling.
  Retain separate UCI JSON settings, defaults/ranges/choices, custom identities
  and INI editing; preserve Hub/DXP settings and ordinals. Discover options and
  invoke buttons on the existing engine worker, with timer-delivered UI updates
  and Cancel. Buttons are one-shot and never replayed on launch.
- Keep existing widget bounds and layout. Enable the existing chess engine editor
  and annotator; filter the analysis picker by profile. Keep clocked games,
  pondering, Auto Play, Hub MCTS, setup, tournaments and databases disabled.

### Hub worker extraction — 2026-10-28

- Extract Hub's existing process worker, command completion, line framing,
  bounded reply queue, launch preparation and shutdown into a neutral helper
  owned by the existing engine. Preserve Hub inheritance and protocol policy.

### PGN recovery, indexing and annotation display — 2026-10-28

- Recover collection entries at a fresh tag line after movetext, including
  unclosed comments/variations and missing results; keep later games reachable.
- Index byte offsets and decode only header prefixes, without copying or
  converting every movetext byte. Keep per-game validation deferred.
- Reuse successful validation of identical entry bytes for replay; changed
  bytes still require a new candidate.
- Retain evaluation depth, document evaluation-source and comment-order
  normalization, and show traditional NAG symbols on screen while files keep $n.

### PGN integration — 2026-10-28

- Preserve existing tree/actor, notation traversal, file browser and atomic append/save workflow.
- Add owned header-tag arrays, typed NAGs and leading comments. Merge repeated
  variations and their annotations with warnings; keep one child per move.
  Import comments literally through typed node data, never free-text draughts
  score recognition.
- Read and write PGN with legal SAN, custom FENs, nested variations, all results,
  unknown tags, escaped strings and UTF-8. Convert CP1252 with a warning.
  Reject null moves clearly; accept e.p. only after en passant.
- Add standard evaluation/clock/elapsed-time commands without projection prose;
  keep unknown commands literal. Offer an API option for lossless typed metadata,
  preserving PV/depth without turning analysis into variations.
- Validate in a temporary existing tree, then replay immutable text through the
  displayed actor before one refresh. Invalid input preserves tree identity.
- Reuse the existing multi-game browser and deferred selection, with a 16 MiB
  per-game limit. Supply file capabilities, reader/export policy, board factory
  and click policy through a GUI composition profile; enable PGN Open/Save
  while keeping the existing layout and other pending chess features disabled.
- Use the Seven Tag Roster, matching termination result, paired SetUp/FEN tags,
  numeric NAGs and token-boundary wrapping near column 80. Indivisible
  comments/tokens may exceed that width; their literal text is preserved.
- Reuse the existing standalone display transition. Cancelled saves retain the browsed position and view. Update README and manual.

### PGN adapter foundation — 2026-10-28

- Start the chess PGN file adapter with an independent text scanner for tags,
  comments, move symbols/numbers, NAGs, variations and results. Retain UTF-8,
  report source locations and bound token sizes. This is syntax scanning;
  semantic game parsing and GUI Open/Save are not enabled yet.

### Default to Cancel when discarding a chess game — 2026-10-28

- Add an optional Cancel-default setting to the existing confirmation
  dialog. Chess discard prompts select and initially focus Cancel, so Enter
  keeps the exploration; explicit Discard remains available. Existing save
  and OK prompts retain their accept-button default.
- Clarify the question as “Discard the current board and its moves?” to cover
  custom root FENs as well as explored moves.

### Protect chess explorations and improve coordinate contrast — 2026-10-28

- Reuse the existing confirmation dialog to ask Discard / Cancel before
  replacing or closing a chess exploration. Protect moves, variations and
  custom FEN roots without offering unavailable PDN saving. Cancel leaves the
  tree, node identities, navigation selection and displayed position intact;
  an untouched standard board does not prompt. Draughts save prompts remain.
- Choose black or white chess-coordinate text from the actual square
  background, preserving layout and improving contrast with custom themes.

### Select standalone chess exploration — 2026-10-28

- Explicitly select chess in `zgui.lpr` before form creation, retaining the
  selected variant until all forms/views are destroyed. ZGUI opens an 8×8 board
  with the existing GUI layout, board/list input, promotions, FEN and navigation.
- Document working exploration features and the disabled pending chess adapters
  in README and the manual. State that exploration is not yet saved as games.
- Record the original vector artwork's GPLv3 licence.

### Chess board and shared PV integration — 2026-10-28

- Bind the main/mini/popout views to owned game-position
  snapshots and adapt the existing PV browser, retaining its navigation,
  pending-update freeze, selection offsets and invalid-prefix behaviour.
  Show SAN and variant-provided move numbers; clear incompatible PV bases.
- Add original GPLv3 Canvas vector chess artwork and edge coordinates
  that follow board orientation. No external piece font/assets are required.
- Retain the existing move router and promotion/capture chooser, with
  neutral wording and an optional GUI interaction flag so chess always waits
  for a destination click. Draughts retains its one-move source shortcut.
- Centralize GUI capability guards for not-yet-connected chess features,
  including automatic database search and PDN save/replace/close paths. Keep
  all existing controls and layout. Standalone exploration is this step's scope.
- Keep trees, runners, clocks, tournaments, databases and engine process
  implementations unchanged; these are view bindings, not replacement systems.

### Shared board presentation extraction — 2026-10-28

- Extract the existing board rendering shell, themes,
  flip mapping and highlights into `TGameBoardControl`, with owned position
  snapshots and game-specific geometry/piece/coordinate hooks.
- Preserve `TDraughtsBoardControl.Board` for existing setup/database consumers;
  refresh its legacy board snapshot before paint so pieces and marker agree.
- Remove the inherited GWDGUI changelog entries through version 3.4 as requested.

### Chess position and rules adapter — 2026-10-28

- Add `uChessPosition.pas` implementing the existing position, variant and rules
  interfaces for orthodox chess: transactional six-field FEN, legal UCI moves,
  SAN, castling, en passant, promotions and repetition identity.
- Add checkmate/stalemate, automatic acceptance of available threefold/50-move
  claims (including intended moves), fivefold/75-move outcomes, and standard
  insufficient-material and timeout handling. Arbitrary dead-position
  fortresses are not solved; FEN checks do not prove historical reachability.
- Keep chess opt-in and unregistered: no GUI, default-variant, game runner,
  tree, tournament, database or engine infrastructure changes.

### ZGUI baseline — 2026-10-28

- Import GWDGUI 3.4 as an exact upstream baseline.
- Rename the application, Lazarus project and executable to ZGUI / `zgui`;
  update build scripts and help branding.
