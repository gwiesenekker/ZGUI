# Changelog

ZGUI changes, newest first, starting from the GWDGUI 3.4 baseline.

## Unreleased

### Changelog workflow — 2026-12-24

Each implementation and its changelog entry now share a single commit. New entries omit commit IDs.

### Windows symbolic links for read-only engine data — 2026-12-24

Commit: `59a4379`.

- Concurrent chess and draughts tournaments try symbolic links for each declared file or folder in each private instance, including when concurrency increases. Windows tries unprivileged creation first, then standard permissions. Unavailable links fall back to private copies within the shared copy budget.
- Both platforms keep declared data out of the frozen template. Executables and writable settings stay private. The manual and editor explain the behaviour.
- Authorization on 2026-12-24 — “Could you implement symbolic links for gui-readonly-data on Windows, falling back to private copies if necessary? Prior review waived.”

### Tournament preparation, copy budget and test fixes — 2026-12-23

Commit: `791ea9e`.

- Chess and draughts can retry failed instance preparation with **Play** after correcting the cause. The retry clears preparation failures only.
- Read the workspace marker through its existing exclusive handle so Windows can clean up abandoned instances.
- D15 adds **Engine instance copy budget...** to the Engines context menu. All tournaments share a persistent limit of 1024 MiB by default. Errors report the batch estimate and existing reservations. Each instance retains its private executable and the template stays separate.
- C16 checks the chess save version against instance metadata, allows slower native window startup and shutdown, and reports failing layout assertions and suite exit codes.

Authorization on 2026-12-23 — “Could you fix the two issues you identified and address Claude's findings C16 and D15? Prior review waived.”

### Read-only data editor validation — 2026-12-23

Commit: `c40a7b4`.

Both editor views now identify the offending entry and stay open if the list includes the registered executable or a folder containing it. Applies to chess and draughts.

On 2026-12-23 the user authorized this scope: “Please reject the executable or any folder containing it when saving gui-readonly-data in either editor. Prior review waived.”

### Automatic private tournament instances — 2026-12-23

Commit: `d5c266f`.

- Authorization: “I waive it!” for Claude's requested stage-one checkpoint,
  after the named automatic-instance scope was explained. Continue the approved
  proposal through preparation, runtime bindings, shared execution, persistence,
  configuration protection, documentation and tests. Earlier gui-readonly-data
  waiver remains in force. Local record: chatgpt/ENGINE_INSTANCES_IMPLEMENTATION.md.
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
- Validation: full regression passed; all 33 shared GUI suites passed across the
  full run and focused rechecks for the new storage schema and preserved shared
  behavior. Direct instance tests: 42; read-only-data editor: 67; mixed-game GUI:
  301; DXP local-peer checks passed. Dedicated tests cover
  real concurrent UCI/Hub processes, large read-only data, size rejection before
  copying, source canaries/INI isolation, live growth/decrease, cancellation,
  independent owners, adjudication and identical saved pair/SPRT replay. Native
  Windows execution and sharing optimization remain outstanding.

### Engine launch leases and read-only data declarations — 2026-12-23

Commit: `f60ff4a`.

- Proceed with stage 1 approved by Claude's automatic-engine-instances review,
  retaining its explicit review checkpoint before directory copying. Bind UCI,
  Hub and DXP adapters to owned launch definitions with their original logical
  identity; acquire installation/executable/endpoint leases before launch and
  release them after process/connection closure, with idempotent destructor
  cleanup. Reuse existing factories, workers, runner and tournament scheduler.
- Authorization: “Implement setting now; waive prior review” for gui-readonly-data.
  Add a per-registration JSON list of engine-relative read-only files/folders,
  reusing the environment table/JSON dialog. Reject absolute paths, traversal,
  wildcards, duplicates/overlaps and controls. Defaults are empty for every
  protocol. Preserve the list through save/load and definition copies; never send
  it as a native engine parameter or change the original engine identity.
- Applies to chess and draughts. This stage preserves exclusive installed-directory
  use: automatic copies, actual read-only sharing and additional tournament
  capacity are not enabled yet. Manual documents this boundary. DXP port-zero
  semantics are unchanged, as requested.
- Record agreement with D12/D13/T22/D14 in claude/ISSUES.md coder comments. Amend
  the local proposal to use all-private concurrent tournament instances and
  preparation at Play, plus grouped capacity growth when concurrency is increased
  live. Local response: chatgpt/ENGINE_INSTANCES_STAGE1_RESPONSE.md.
- Validation: full regression passed; all 33 GUI suites passed (31 in the full
  run, then the two affected concurrent-engine fixtures passed after isolating
  their installations). Dedicated lease checks: 23; read-only-data checks: 41;
  table/JSON GUI checks: 67; DXP local-peer checks passed. Native Windows QA
  remains outstanding.

## 1.3 — 2026-11-25

### Prepare the embedded release number for 1.3 — 2026-11-25

Commit: `62a3738`.

- Request: “Could you update the embedded release number and commit?”
- Set AppReleaseVersion to 1.3, so About and --version identify subsequent Linux
  and Windows builds as 1.3-<short commit ID>. Align current manual examples and
  version checks. Release branding only; game behavior is unchanged.
- Validation: version/build-info checks and all 33 shared GUI suites passed.
  Existing Windows binaries require rebuilding.

### Document the Windows version-command prompt quirk — 2026-11-25

Commit: `0fc5279`.

- Explain that cmd can display its prompt before the --version output, making
  ZGUI appear to hang after it has already exited. Enter redraws the prompt.
- Documentation only; application behavior is unchanged. Validate the embedded
  manual and rebuild the installed Linux executable with the updated Help text.

### Match SCU version reporting and Windows build entry point — 2026-11-24

Commit: `ad90bd6`.

- Authorization: “Implement now; waive prior review” for release-short-commit
  reporting in About/--version on Linux and Windows, builds without Git, and
  retained full-commit/dirty details. Follow-up: “Could you also update build.bat
  in the same way as for SCU?” Local note: chatgpt/SCU_STYLE_VERSION_BUILD.md.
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
- Applies equally to chess and draughts; game execution and GUI layout are
  unchanged. Update documentation and version/build/startup checks.
- Validation: full regression passed. The full GUI run passed 32 suites; the
  fresh-start resize check inherited prior suites' saved profile and timed out
  closing. Give it a private profile per game; both games then passed against
  the same executable, completing all 33 suites individually. Includes actual
  display-free --version, About, 119 integrated CLI checks, 473 tournament-tab
  checks and 11,258 layout checks. Generator parity/archive/no-Git checks passed.
  The shared cmd publisher passes all 12 Wine replacement scenarios. Native
  Windows PowerShell/console QA remains outstanding; cross units are missing.

### Configure registered engines through the interactive CLI — 2026-11-24

Commit: `3c8daa6`.

- Authorization: “Please proceed!” in response to the named configure_engine
  implementation/review choice, selecting implementation with prior review waived.
  Local note: chatgpt/CONFIGURE_ENGINE_IMPLEMENTATION.md (outside Git).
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
- Validation: full regression passed, including 18 configuration storage/rollback
  checks. All 32 GUI suites passed individually: the full run passed 31; its
  pipe suite timed out clicking a close dialog, then passed unchanged on rerun
  (115 checks). Focused interactive CLI checks passed (331), as did 473
  tournament-tab and 11,258 layout checks. Windows build-script checks passed
  under Wine; cross-compilation skipped missing target units. Native Windows
  console/pipe verification remains outstanding.

### Require separate engine installations and fix cross-table resizing — 2026-11-24

Commit: `16efd78`.

- Authorization: “Implement now; waive prior review” for one registration and
  configuration per installed directory. Additional steering: do not allow two
  registrations sharing an executable to have different overrides. Existing
  settings storage is retained; no user registrations/configurations are deleted.
  Local note: chatgpt/ENGINE_INSTALLATION_UNIQUENESS.md (outside Git).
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
  data. Update both games' manual and test fixtures for separate installations.
- Additional GUI authorization: “Apply now; waive prior review” for the cross-table
  divider after Engine. Enable fixed-column sizing and preserve user widths by
  engine/statistic role across result and participant refreshes, for both games.
- Validation: GTK2 application build and full regression passed. All 32 GUI
  suites passed, including 26 installation/divider GUI checks, 473 tournament-tab checks and 11,258 layout checks. Tournament
  preservation, chess tournament and 21 core installation checks passed.
  Windows batch checks passed
  under Wine; cross-compilation was unavailable (missing target units). Native
  Windows verification remains outstanding.


### Configure private engine environments — 2026-11-24

Commit: `0df24c6`.

- Authorization: “Implement now; waive prior review”. Scope: gui-environment JSON,
  name/value editor, private local UCI/Hub/DXP launch overrides on Linux/Windows,
  identity checks, documentation and tests. Local note:
  chatgpt/ENGINE_ENVIRONMENT_IMPLEMENTATION.md (kept outside Git).
- Add a Variables/JSON editor through the existing engine parameter grid. Validate
  portable variable names and string values; preserve empty values and Unicode.
- Save overrides per registration in engines.json, including Hub and DXP; exclude
  them from shared parameter files. Include canonical overrides in engine identity
  while preserving existing identities for empty/default environments.
- Reuse the existing platform process launcher with a private inherited snapshot.
  Linux passes it to TProcess; Windows uses a Unicode child environment block.
  Apply it to editor probes, UCI/Hub runtime workers and local DXP launches, without
  changing the parent environment or remote DXP peers. Both games are supported.
- Add isolation, inheritance, empty-value, registry, identity and end-to-end local
  UCI/Hub/DXP launch checks plus GUI table/JSON/acceptance/editor-reuse checks.
- Validation: application build and full regression passed; all 31 GUI suites
  passed, including 33 environment editor checks and 11,258 layout checks. Final
  focused environment checks passed (35), covering real UCI/Hub/local DXP launches
  and duplicate inherited entries. Windows batch checks passed under Wine; Windows
  cross-compilation skipped (missing target units). Native Windows environment
  execution remains outstanding.


### Embed the Markdown manual as a resource — 2026-11-20

Commit: `cf9c828`.

- Authorization: “Implement now; waive prior review”. Scope: manual RCDATA
  embedding, Linux/Windows build integration, loading and tests. Local work note:
  chatgpt/MANUAL_RESOURCE_IMPLEMENTATION.md (kept outside Git).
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
- Validation: GTK2 build and full regression passed; all 30 GUI suites passed,
  including Help/menu/search/reflow, both game contexts and 11,258 layout checks.
  Python and native Pascal generator checks passed for Unicode/space/apostrophe
  paths, CRLF, clean/dirty/archive/no-Git builds, missing compiler/input failures,
  conflicting external manuals and the IDE fallback. Windows build.bat checks
  passed under Wine. Windows cross-compilation was skipped (missing FPC target
  units); native Windows execution remains unverified.

## 1.2 — 2026-11-18

### Address the catch-up review findings — 2026-11-18

Commit: `ce95148`.

- Request: “Could you comment on the latest review from Claude and address all
  issues you agree with?” Prior review: claude/REVIEWS.md, review-c18a013.
  Local work note: chatgpt/REVIEW_C18A013_RESPONSE.md (kept outside Git).
- U29/U26: remove child-pane resizing from ChangeBounds; queue guarded adjustments
  after viewport negotiation and use the existing guarded measurement hook.
  Treat the PV graph's height as a preference, measure its label minimum, and
  allow compact log space while preserving readable text, three notation lines
  and all MCTS rows. Applies to both chess and draughts.
- Preserve the shared memo minimum when reserving annotator space, so the status
  log remains at least as tall as the actual No PV box after a font change.
  Keep the existing two-readable-line checks and add measured failure details.
- Add repeated shrink/grow GUI checks plus a real-executable native resize,
  idle-CPU and clean-close probe for both games. Hidden tests can select a laptop
  screen size. A watchdog failure now exits without GTK finalization on its
  worker thread; expected-failure probes verify the diagnostics and exit code.
- T19: keep oldest-ready precedence, while allowing one successful shared-key
  backfill behind a turn blocked by live reservations. Polls and failed launches
  do not spend the allowance; refreshes do not replenish it. Use the existing
  reservations, queue and tournament start path for both games.
- T20: reject new terminal ballots through the existing rules adapters, reporting
  line/reason atomically. Valid terminal positions in saved archives remain
  readable. Reject unpromoted draughts men on their own promotion rank before
  committing a FEN load; kings on those squares remain valid.
- T21: add ballot-only chess EPD normalization through the position interface.
  Four-field positions get counters 0/1; trailing operations are ignored. Full
  FEN counters and strict non-ballot FEN entry remain unchanged. Add .epd to the
  chess ballot picker and document both formats and queue policy.
- Stop tracking the obsolete PDF while keeping its local copy. Ignore local
  minidump/review-output files. Update the stale full-review statement in release
  notes; leave published v1.1 files intact. Recovery cleanup is a separate future
  feature, not an automatic deletion of user files.
- Validation: GTK2 build, full regression, tournament, DXP and lifecycle checks
  passed. All 30 GUI suites passed, including 11,258 font/window/DPI assertions,
  287 setup/preferences checks, 203 readability checks and 473 tournament-tab
  checks. Native application resize/idle/clean-close checks passed for both games
  on a hidden 1366x768 display, accepting 1083x600, 1300x690 and 1366x700.
  The 79-position ballot passed the focused 250-check test. C11 still requires
  native Windows console/pipe QA; issue statuses remain owned by Claude.

## 1.1 — 2026-11-18

### Refresh the manual and prepare release 1.1 — 2026-11-18

Commit: `0d31973`.

- Reviewed the manual against current GUI/CLI, engine storage, database context
  selection and recent changes. Correct stale shared-UCI-settings descriptions,
  Auto Play deletion instructions, chess opening-ballot support, engine identity
  guidance, selector placement, and the three/ten-line notation sizing policy.
- Complete the CLI table with all 19 run_tournament parameters. Document private
  UCI option migration and the fact that tournament identities do not freeze
  option values; clarify optional DXP stdout scores.
- Document SQLite runtime loading: 64-bit sqlite3.dll for Windows databases and
  the libsqlite3.so loader name on Linux, including Windows troubleshooting.
- Update README and release notes for 1.1. Per request, remove chatgpt/ work notes
  from Git tracking while retaining local copies; earlier commits are preserved.
- Validation: manual rendering at 40/80/140 columns, all CLI parameters present,
  and built-in Help/menu/search checks passed. The application source retains
  its passing full regression and 29 GUI suites. No game/engine code changes.

### Align laptop test conditions and diagnose layout stalls — 2026-11-18

Commit: `55e173c`.

- Request: “review Claude's latest review, update ISSUES.md, and address the
  findings you agree with”; reviewed C15 in claude/REVIEWS.md, review-ffccb25.
  Notes: chatgpt/REVIEW_FFCCB25_RESPONSE.md.
- Measure fresh chess/draughts main windows and tournament tabs with their default
  fonts before font stress. Keep font/DPI containment checks separate from the
  laptop-height acceptance limit. Report actual fonts, dimensions and minima.
- Add test-only bounds-count and independent deadline watchdogs with stage/control
  diagnostics, plus subprocess checks for both failure paths. Product layout and
  tournament behaviour remain unchanged for both games.
- Clarify that private UCI options do not isolate engine-written logs/learning
  files. The history-editing/archive distinction is already documented.
- Validation: GTK2 application build, full regression and all 29 GUI suites passed
  (11,258 layout checks; 125 readability checks; 447 tab checks; both watchdog
  probes). Inter as GTK's default font also passed readability, presentation and
  the main-only layout matrix (1,204 checks). Native Windows CLI verification
  (C11) remains outstanding; reviewer-owned issue statuses are unchanged.

### Address the remaining agreed open review findings — 2026-11-17

Commit: `043134f`.

- Authorization: “Could you now review ISSUES.md and address all open issues you
  agree with. You do not need to ask for approval from Claude.” Scope: C14, C11,
  F6, F7, U26, D6, U21 and F8. Notes:
  chatgpt/OPEN_ISSUES_IMPLEMENTATION_NOTES.md.
- Save UCI options inside each engine registration, so registrations sharing an
  executable can have independent settings. Existing registrations keep reading
  the legacy executable-side file until saved in the editor; that file is left
  unchanged. Retain the shared-file warning for legacy registrations (D6).
- Add confirmed, inclusive “Delete from here...” to the existing Game Tree popup
  for both chess and draughts. Reuse actor/tree removal and normal refresh paths;
  retain sibling variations, earlier annotations and the result. Disable deletion
  during play and PV preview; reject stale commands/search replies and prevent
  finished-runner snapshots from restoring an edited history tree (U21).
- Capture tournament history removal and persist it once, rather than saving for
  both GameStopped and GameRemoved. Ordinary immediate saves are unchanged (F8).
- Strengthen both-game Inter-font laptop sizing checks. The current layout passes
  the reported cases; no speculative layout change is made (U26). C14/F6 and the
  reported F7 close delay remain covered by e4d55b0 and its recorded measurements.
- Validation: full regression, lifecycle, DXP and both tournament checks passed;
  74 new tree-deletion checks, 102 UCI adapter checks, 54 deletion GUI checks and
  314 end-reason/save checks. All 28 GUI suites and the GTK2 application build passed.
  Wine build.bat checks pass; native Windows interactive CLI verification remains
  outstanding (C11), and Win64 cross checks lack the required compiler units.
- Manual updated for private UCI options and tree deletion. Older ZGUI builds do
  not read private registration options: rebuild both platform versions together.

### Correct shared choice-dialog button labels — 2026-11-17

Commit: `3875399`.

- Authorization: “Apply now; waive prior Claude review” for the shared choice
  dialog caption fix; notes: chatgpt/CHOICE_DIALOG_CAPTION_NOTES.md.
- Create database and Open game now use OK for game selection; move selection
  retains Play move. Applies to both chess and draughts.
- Validation: GTK2 build and fresh chess-board, draughts/main-form boundaries and
  multi-game GUI checks passed. All 27 GUI suites and both tournament checks also
  passed with these edits during the shutdown-review validation. Earlier layout
  failures did not recur in that run. Native Windows QA remains outstanding.


### Release finished-game engine workers and stop CLI transport once — 2026-11-17

Commit: `e4d55b0`.

- Authorization: “address the findings you agree with” and “Please update
  CHANGELOG.md, compile, test, and commit.”
  Prior Claude review: claude/review-f875efe-shutdown.md (C14, F6, F7); opening-pair
  review claude/review-e4991b9.md reports no new defects. Notes:
  chatgpt/SHUTDOWN_REVIEW_F875EFE_NOTES.md.
- Make CLI Stop idempotent after a successful wait, preserving the main form's
  early transport stop without a second join during terminal destruction (C14).
- After stopping a completed game's engines, detach runtime log callbacks and
  release both adapters on the existing runner thread before publishing completion.
  Finished history retains its snapshots/tree/logs without idle protocol workers;
  avoids serial worker waits on the GUI thread for retained finished games (F6/F7).
  Applies to chess and draughts; no pairing, clocks, results or persistence changes.
- F8 remains deferred: Claude confirms that the normal close detaches tournament
  ownership before history removal. No shutdown save-batching implementation or
  global two-pass engine-worker API is introduced in this fix.
- Preserve the separate, uncommitted shared choice-dialog caption fix.
- Validation: full regression (2,242 new lifetime checks; 60 CLI transport checks),
  lifecycle, DXP, both tournament checks and all 27 GUI suites passed. A temporary
  160-game Stockfish CLI match returned from 7 threads before to 6 afterward;
  idle CPU sampled at 0.5% of a core before/after. GUI close took 0.53 s including
  confirmations (0.053 s after the final Discard), exit code 0. GTK2 build passed;
  native Windows QA remains outstanding.


### Keep draughts square labels clear of pieces — 2026-11-17

Commit: `71b0544`.

- Move square numbers closer to the upper-left corner and size their font in
  pixels relative to the square, avoiding overlap with the pieces.
- Draughts-only rendering change; chess rendering is unchanged.
- Validation: the GTK2 multi-game GUI checks passed for chess and draughts.

### Fix Windows tournament-lock compilation — 2026-11-17

Commit: `71b0544`.

- Authorization: “Apply the two-call fix now; waive prior Claude review”.
  Scope and notes: chatgpt/WINDOWS_ENVIRONMENT_LOOKUP_NOTES.md.
- Qualify both environment lookups with SysUtils to resolve the string-returning
  function when the Windows unit is imported.
- Validation: chess and draughts tournament checks passed. The full Linux GUI
  run passed 23 suites; setup_preferences_check, gui_layout_check,
  engine_parameter_scroll_check and main_readability_gui_check failed.
  Native Windows compilation remains to be verified.

### Shuffle opening pairs before tournament pairing — 2026-11-17

Commit: `f53fa0a`.

- Authorization: “Implement now; waive prior review” for the named GUI/CLI shuffle
  option, keeping reversed-colour games paired and saving the order for SPRT.
  Notes: chatgpt/OPENING_PAIR_SHUFFLE_NOTES.md.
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
- Update the built-in manual and both-game unit/GUI/CLI tests. GTK2 build, full
  regression, both tournament checks and all 27 GUI suites passed (248 ballot GUI
  checks; 263 interactive CLI checks). Ballot unit checks: 224, or 225 including
  the actual 79-position/158-game ballot. Font/DPI layout checks and screenshot
  inspection passed. Native Windows execution remains outstanding.

### Preserve terminal results before timeout adjudication — 2026-11-17

Commit: `066fb47`.

- Authorization: “Please implement the terminal-position safeguard and Adjudicator
  wording, keeping symmetric adjudication. Prior review waived.” Scope and checks:
  chatgpt/TIME_FORFEIT_TERMINAL_SAFEGUARD_NOTES.md.
- Before optional timeout analysis, reuse the orchestrator's existing rules-result
  check. Preserve terminal wins/draws and their reason without invoking the
  adjudicator. Applies to chess and draughts; no GUI or game-specific rule changes.
- Keep symmetric adjudication for nonterminal positions, including wins for the
  side whose clock expired. The default Orchestrator timeout policy is unchanged.
- Use “Adjudicator” in evaluation reasons and manual examples. Explain terminal
  precedence and the symmetric policy in the built-in manual.
- Validation: GTK2 build, full regression and both tournament checks passed.
  All 27 GUI suites verified after updating the reason-prefix check/formatter
  (464 timeout GUI checks); engine-reason checks rerun and passed. Focused timeout
  tests: 127 assertions; the new checkmate case fails against the old orchestrator.
  Native Windows execution remains outstanding.

### Describe SPRT progress and result in one line — 2026-11-17

Commit: `f0907f6`.

- User approved the one-line status proposal with “Please proceed!”, within the
  live-SPRT scope previously authorized with “Implement now; waive prior review”.
  User subsequently requested “I would remove the hover text.” Remove the status
  hint; retain graph point hints. Notes: chatgpt/SPRT_SINGLE_LINE_STATUS_NOTES.md.
- Replace the heading/paragraph block with one descriptive line for running,
  blocked, completed-inconclusive, stopped-incomplete and boundary-crossed
  comparisons. Read the existing tournament running state and show the current
  Elo hypothesis when H0/H1 is favoured. Apply to chess and draughts.
- Keep provenance explanations in the manual; preserve existing saved/CLI
  provenance and statistical calculations. Add the requested 0/+5 Elo, 5% error
  example comparing an early stop at pair 42 with a full 79-pair tournament.
- Use standard label drawing with end ellipsis at narrow widths, with status
  hints disabled. Update the manual and both-game status checks.
- Validation: GTK2 build, all 27 GUI suites (140 focused SPRT assertions), full
  regression and both tournament checks passed. Reviewed normal/enlarged-font
  captures. Native Windows execution remains outstanding.

### Arrange tournament settings in six aligned rows — 2026-11-17

Commit: `7e080b8`.

- User waiver: “Apply now; waive prior review” for the named six-row tournament
  layout cleanup, measured sizing/vertical alignment and retained concurrency
  field. Work notes: chatgpt/TOURNAMENT_SIX_ROW_LAYOUT_NOTES.md.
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
- Validation: GTK2 build, all 27 GUI suites, full regression and both tournament
  suites pass. Focused six-row font/window/DPI inspection passes 1552 assertions
  and populated-engine presentation checks pass 258 assertions. Inspect normal
  and enlarged-font captures on the hidden display. Native Windows execution
  remains outstanding.

### Refresh SPRT comparison immediately after loading — 2026-11-17

Commit: `8bc7286`.

- Correct the loaded-pane QA finding within the live-SPRT scope already
  authorized with “Implement now; waive prior review”. Work notes:
  chatgpt/SPRT_LOAD_REFRESH_NOTES.md.
- Refresh the comparison after the load/reset guard is released. Previously,
  loading updated the controls while retaining the earlier unavailable report;
  a later CLI query or selection change happened to refresh it.
- Reconcile underlying keys and displayed selections even when the participant
  list is unchanged. Repeated loads of older two-engine events without SPRT
  metadata initialize exploratory defaults instead of retaining empty keys.
- Add both-game checks for fresh stored-design loads, immediate pane opening,
  reset/reload, repeated legacy loads, exploratory provenance and unchanged
  source files, without queries masking the display refresh.
- Validation: GTK2 build, all 27 GUI suites (118 focused live-SPRT assertions),
  full regression and both tournament suites pass. Native Windows execution
  remains outstanding.

### Open saved tournament games in Game History — 2026-11-17

Commit: `44e1607`.

- User waiver: “Apply now; waive prior review” for saved tournament-game
  double-click selection through the shared history path, for chess and draughts.
  Scope and reuse details: chatgpt/TOURNAMENT_HISTORY_NOTES.md.
- Reuse saved-record PGN/PDN rendering, existing importers and the existing
  finished-game history container. Double-click loads the game with its effective
  result, mainline, comments and variations without starting or reserving engines.
- Identify entries by variant, event UUID, game number and replay attempt.
  Repeated clicks and event reloads select the existing entry. Preserve live-game
  selection; referee result changes update the history header without replacing
  its moves/annotations. Unplayed rows do not create placeholders.
- Keep imported history independent of the tournament tab and leave source files
  unchanged. Reuse clock configuration while allowing history viewing with a
  missing adjudicator. Update the manual and both-game GUI coverage.
- Validation: GTK2 build, all 27 GUI suites (33 focused saved-history assertions,
  including missing-adjudicator viewing; 415 complete tab assertions), full
  regression and both tournament suites pass. No test memory leaks reported.
  Native Windows execution remains outstanding.

### Add optional Time forfeit adjudication — 2026-11-17

Commit: `1dd5baf`.

- User waiver: “Implement now; waive prior review” for optional clock-expiry
  adjudication through an existing Hub/UCI engine, rules-based default, saved/CLI
  policy and explicit reasons. User named the controls/arguments Time forfeit,
  time_forfeit, adjudication_time and adjudication_threshold. Full scope and
  design notes: chatgpt/TIME_FORFEIT_NOTES.md.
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
- Clarify the live GSPRT pane button as “SPRT settings...” following user QA;
  replace its log-like status with a heading and readable pair/provenance text,
  and show LLR beside the graph. Add point markers and hover hints for opening
  number, LLR, prefix estimated logistic Elo and the first crossing, using the score-history hint behavior.
- Validation: GTK2 application/test builds, full regression and both tournament
  suites pass. The final combined 27 GUI suites pass, after fixes for locale,
  native page-inset sizing and deterministic close automation (415 tab,
  107 pipe/application, 88 graph assertions). Real protocol cancellation
  checks pass 22 assertions and policy checks pass 68. Native Windows execution
  remains outstanding.

### Add live paired GSPRT tournament comparison — 2026-11-17

Commit: `720eddf`.

- User waiver: “Implement now; waive prior review” for the live SPRT view,
  independent candidate/baseline selection, shared calculation and CLI report,
  saved settings/provenance and both games, without automatic stopping. The user
  confirmed “Please proceed with the live SPRT view using GSPRT.” Scope and
  references: chatgpt/LIVE_SPRT_VIEW_NOTES.md.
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
- Update the built-in manual, numerical/reference tests, both-game GUI tests and
  real pipe checks. Add a measured composite-panel boundary so the form fitter
  does not override the new pane's internal native control sizing.
- Validation: GTK2 build, all 25 GUI suites (84 live-SPRT, 255 CLI GUI,
  107 pipe/application and 301 multi-game assertions), full regression and both
  tournament suites pass. Independent numerical checks pass 29 assertions.
  Inspect normal/enlarged-font screenshots on a hidden display. Native Windows
  execution remains outstanding.

### Follow new games while watching the finished list tail — 2026-11-17

Commit: `06438c2`.

- User waiver: “Implement now; waive prior review” for conditional automatic
  following of newly posted background games, for chess and draughts. The user
  clarified browsing means clicking in the move list. Record the scope and
  refinement in chatgpt/AUTOMATIC_GAME_FOLLOW_NOTES.md.
- Before appending a game, check that the previous selection is the list's last
  game, fully finished and in live-follow mode with no PV preview. Reuse the
  existing new-game selection path when eligible. Clicked moves, including a
  clicked final move, earlier games, variations, standalone boards, ongoing and
  stopping games keep their selection. Escape resumption allows following again.
- Intentionally change background-arrival selection for both games, including
  across tournament tabs/game types. Preserve explicit New Game/replay selection,
  GUI layout, runners, clocks, game trees and tournament execution.
- Extend multi-game GUI checks and update the built-in manual.
- Validation: GTK2 build, all 24 GUI suites (301 multi-game assertions), full
  regression and both tournament suites pass. Native Windows execution was not
  performed.

### Expose opening-pair results in CLI tournament queries — 2026-11-17

Commit: `b4b9744`.

- User waiver: “Implement now; waive prior review”. Scope: optional pairs=true
  on query_tournament for both games, using existing snapshots; keep SPRT in the
  external runner. Details: chatgpt/CLI_PAIR_SNAPSHOT_NOTES.md.
- Return all scheduled pairs with their opening number, stored FEN, game
  numbers and engine1 scores (1/0.5/0; null for unfinished/unresolved). Reuse the
  existing format-aware effective-result pass and saved opening validation.
- Preserve duplicate FEN entries as separate pairs and order by scheduled
  opening number. Default/pairs=false response shape is unchanged. Referee edits,
  rescheduling and saved-event reloads are reflected without a second cache or
  storage schema change. No GUI layout or game execution changes for either game.
- Add tests for colour/format normalization, equal aggregate WDL with different
  pair evidence, saved membership versus adjacency/FEN, later pairs completing
  first, rescheduling/reload, unchanged files and a real 79-pair pipe response.
  Update the manual and Windows checklist; native Windows QA remains outstanding.
- Validation: GTK2 build, all 24 GUI suites (239 CLI GUI and 105 integrated
  application assertions), full regression and both tournament suites pass.

### Add interactive stop_tournament — 2026-11-17

Commit: `cb32a86`.

- User waiver: “Implement now; waive prior review”. Scope: stop_tournament id=N
  for both games, using the existing GUI Stop action, retaining tabs/results and
  query-based shutdown progress. Record it in chatgpt/CLI_STOP_TOURNAMENT_NOTES.md.
- Share one StopTournament method between the existing button and CLI. Return
  immediately; keep engine shutdown, queue withdrawal, referee reasons and
  persistence on the existing path. Repeated stops are harmless; other events
  continue. Validate session tab/event identity and retain modal BUSY protection.
- Add live/queued and both-game command tests, including unknown, closed,
  replaced and malformed IDs, preserved results/files and real-executable pipes.
  Update built-in help, the manual and Windows checklist. GUI layout and normal
  GUI Stop behavior are unchanged for chess and draughts.
- Validation: GTK2 build, all 24 GUI suites (133 CLI GUI and 93 integrated
  application checks), full regression, both tournament suites, lifecycle and
  local TCP DXP checks pass. Native Windows QA remains outstanding.

### Record Claude's verification of the CLI fixes — 2026-11-16

Commit: `e880527`.

- Review review-00e3d3e.md: Claude confirms C13, T16, T17 and U28 are fixed and
  raises no new findings. No application behavior or GUI changes are needed for
  either game. Record the assessment in chatgpt/CLI_REVIEW_00E3D3E_NOTES.md.
- Update the open C11 Coder comments in both review tables; retain native Windows
  QA as outstanding under the existing waiver. Preserve closed comments and
  reviewer-owned statuses/evidence. Optional form-resource logging cleanup and
  the historical full review remain outside this follow-up.
- Fresh GTK2 build, CLI GUI (97 checks), integrated application (65 checks),
  terminal transport (20 checks) and manual checks pass. Both games and the
  actual executable are covered; native Windows validation remains outstanding.

### Add interactive CLI command and parameter reference — 2026-11-16

Commit: `c8e938b`.

- Add tables for all three interactive commands, every tournament parameter,
  defaults and units, engine selectors, query response fields and separate
  startup forms. Include a start/query example for chess and draughts users.
- Documentation only; application behavior and layout are unchanged. Manual
  document and built-in Help checks pass.

### Document Windows interactive CLI testing — 2026-11-16

Commit: `f52cb29`.

- Add a Windows walkthrough to the built-in manual: launch --cli, list engines,
  start/query a short tournament, use an opening ballot, and check GUI Stop,
  modal BUSY, EOF and normal close behavior for chess and draughts.
- Include cmd pipe and multi-command-file examples, expected JSON output,
  session-ID lifetime, immediate query semantics, separate diagnostics and the
  five-tournament stdout-isolation check. Native Windows QA remains outstanding.
- Documentation only; application behavior and layout are unchanged. Manual
  document and built-in Help checks pass.

### Address Claude's interactive CLI implementation review — 2026-11-16

Commit: `3627fda`.

- Authorized by: “Could you review Claude's latest review of the CLI
  implementation and address the findings you agree with? Please update the
  comment column, CHANGELOG.md, compile, test, and commit.” Scope: reviewed C13,
  U28, T16 and T17. The earlier native-Windows prerequisite waiver remains in
  effect; Windows execution is still outstanding.
- C13: reserve original stdout privately before Lazarus initializes. Send ordinary
  OS/RTL diagnostics to stderr through shutdown; responses use only the private,
  noninheritable handle. Normal GUI startup keeps its existing output behavior.
- T16: reuse the existing shared-UCI-executable check before pairing publishes
  files. A refused fresh command leaves no tab or files; Play still rechecks the
  authoritative pairings. T17: unknown names identify the missing name and point
  to list_engines; removed IDs/keys retain their existing explanation.
- U28: in CLI sessions, both chess and draughts engine-failure notices use the
  existing analysis log instead of modal popups, keeping queries available.
  Ordinary GUI sessions retain modal notices; other modal dialogs still return
  BUSY to CLI commands. Shared tournament execution and the GUI layout are unchanged.
- Extend integrated checks to five tournaments in the harness and actual ZGUI,
  buffered diagnostics, shutdown bytes, queued engine-failure notices, exact name
  errors and refusal without tabs/files. Correct the test's window lookup to
  require both process and title. Update the built-in manual and Windows checklist.
- Validation: GTK2 build, full regression (20 terminal transport checks),
  all 24 GUI suites including the actual executable with five tournaments, both
  tournament suites, lifecycle and DXP passed. Windows remains unverified.
  Details: chatgpt/CLI_REVIEW_AC38270_NOTES.md.

### Connect interactive --cli to the existing executable — 2026-11-16

Commit: `92751e1`.

- User waiver: “Waive prerequisite; finish integration with Windows QA
  outstanding”. Scope: complete the reviewed terminal/startup connection; native
  Windows execution remains unverified. The approved shared actions/transport
  are in `0d80b72`.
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
  responses/errors, score/pair perspective, path quoting, platform behavior and
  outstanding Windows QA. Record the waiver in the implementation notes.
- Add pipe-to-GUI integration checks for both games, real modal dialogs, live
  boards, GUI Stop, EOF and blocked/idle shutdown, plus an actual-binary smoke
  check on isolated displays. Build, full regression suite, both tournament suites
  and all 24 GUI checks pass. Startup parser: 64 assertions; shared CLI GUI: 91;
  integrated sessions including the actual executable: 39. Native Windows QA
  remains outstanding.


### Shared interactive-CLI actions and transport validation — 2026-11-16

Commit: `0d80b72`.

- Implement the approved shared GUI seams from Claude's interactive-CLI review:
  typed fresh-match configuration, result-returning pairing creation, command-mode
  start and read-only match snapshots. Reuse the existing visible tabs, controls,
  pairing builders, clocks, reservation queue, runners, saves and results for both
  games. GUI button behavior and the saved-file startup command are preserved.
- Prepare list_engines, two-engine run_tournament and query_tournament handlers,
  with session IDs, identity checks, engine1-perspective counts, complete opening
  pairs, referee/replay handling and typed errors. Reject modal/reentrant commands
  with BUSY; keep partly published events and discard only unpublished invalid tabs.
- Isolate Unix engines in their own process groups before exec (D11), including
  normal GUI launches. Adapt SCU tokenization so unquoted Windows backslashes are
  literal (C12). Route shutdown diagnostics to stderr.
- Prepare the cancellable terminal/pipe transport, Unicode Windows dedicated
  console backend (C11), and a native Windows helper. The executable's interactive
  `--cli` connection remains gated on the reviewed native Windows transport check
  or an explicit user waiver; neither is assumed complete.
- Tests: application build, full regression suite, both tournament suites and all
  23 GUI suites pass on hidden displays. Text/UTF-8: 42 checks; Linux transport:
  20 checks, including Ctrl+C with two engine peers, background terminal input
  and preserving shell terminal flags. Extended GUI handler check: 85 assertions. Native Windows execution is outstanding.
- Notes: `chatgpt/INTERACTIVE_CLI_IMPLEMENTATION_NOTES.md`.


### CLI review fixes and read-only tournament viewing — 2026-11-16

Commit: `2770b5a`.

- Address Claude's T13, T14, U27 and C10 from the review of `66654d7`, as
  requested: “address all issues you agree with”. Update the latest review's
  open-issue Coder comments; preserve reviewer statuses, evidence and closed rows.
- Both chess and draughts archives can open read-only when directory permissions
  prevent writing. Label the tab/caption; disable editing, Play, saving, pairing
  and referee/replay mutations. Skip automatic saves and close without a save
  prompt. Held or uninspectable locks still refuse opening. Test missing sidecars,
  writable/non-writable existing sidecars, mode-555 folders, permission restoration
  and preservation of snapshot/publication bytes. Writable tournaments retain the
  same game and tournament execution.
- Report missing tournament files with the expanded path. Reuse the existing
  scrollable text dialog for CLI help, preserving blank lines and one OK button.
  A missing option value now says “Expected a value for --file.”
- Acquire Linux lock descriptors atomically with O_CLOEXEC; retain checked fcntl
  fallback on other Unix systems. No change to engine process management.
- Update the built-in manual and `chatgpt/CLI_REVIEW_66654D7_NOTES.md`.
  Interactive `--cli` remains a proposal. Older findings explicitly deferred by
  Claude's review, including U26's Inter-font layout behavior, are not claimed fixed.
- Validation: build, full regression suite, both tournament suites and all 22
  GUI suites pass on hidden displays; focused CLI checks: 103 assertions; parser:
  56; layout: 10,618; tournament tabs: 392. Native Windows execution remains
  outstanding; the local compiler has no Win64 RTL.


### Start live tournaments from the existing executable — 2026-11-16

Commit: `8a06c4d`.

- User authorisation: “Please proceed with the approved CLI changes and your
  refinements, reusing the existing tournament execution. Please update
  CHANGELOG.md, compile, test, and commit.” Implement Claude's conditional
  approval (T12, S1, C8, C9), with the agreed file-lock and parsing refinements.
- Add `zgui run_tournament file="tournament.json"` (also positional and `--file`),
  `--help` and `help run_tournament`. Bind Unicode process arguments with the SCU
  44eba85 parser subset, preserve toolkit options and show help/errors in the GUI.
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
- Extend the built-in manual. Source/design notes:
  `chatgpt/CLI_IMPLEMENTATION_NOTES.md` and `chatgpt/CLI_INTEGRATION_PROPOSAL.md`.
- Validation: application compilation, full regression suite, both tournament
  suites and all 22 GUI suites pass (hidden displays). Parser: 54 assertions;
  expanded live CLI/file-lock check: 52 assertions; layout: 10,618 checks; tabbed
  tournaments: 392 checks. Native Windows execution remains outstanding; the
  installed compiler has no Win64 RTL, so cross-compilation is unavailable.


### Reserve space for the ballot position count — 2026-11-15

Commit: `e233ed9`.

- Follow-up within the authorised opening-ballot feature: “OK, but you should
  leave more space otherwise '79 positions' won't fit.” Leave the empty status
  blank and reserve measured count space plus a font-based margin. Account for
  longer actual captions and include the count cell in the row's minimum width.
  Both chess and draughts use this presentation; game/scheduling/storage
  behavior is unchanged.
- Extend the existing GUI check for blank startup, clear/reset and text/bounds
  fit at normal/enlarged fonts. The actual 79-position file passes 284 combined
  assertions without reported leaks. Application compilation, all 21 GUI suites
  and both tournament suites pass; layout sweep: 10,618 checks. All GUI execution
  uses hidden displays. Native Windows visual confirmation remains pending.
- Notes: `chatgpt/TOURNAMENT_OPENING_BALLOT_NOTES.md`.


### Opening ballot files for chess and draughts tournaments — 2026-11-15

Commit: `5df84c1`.

- User authorisation: “Implement now; waive prior review” for the opening-ballot
  tournament extension, with the user's follow-up requesting chess applicability.
  Scope and design: `chatgpt/TOURNAMENT_OPENING_BALLOT_NOTES.md`.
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
- Add both-game parser/pairing/record checks and a GUI workflow suite, and update
  the manual/README. Focused checks pass: 31 core assertions with the actual ballot,
  and 94 GUI assertions including scheduler handoff, FEN export and missing files.
  Application compilation, full both-game regressions, DXP peer checks, all 21
  GUI suites and both tournament suites pass.
  The actual file also passes 255 GUI assertions, including all 158 saved game
  setups; layout sweep passes 10,618 checks and tournament tabs 392. GUI runs use
  isolated hidden displays; native Windows visual QA remains outstanding.


### Fit the complete MCTS grid at startup — 2026-11-02

Commit: `e6a1724`.

- User authorisation: “Apply now; waive prior review” for fitting all eight
  measured MCTS rows and reserving analysis-panel height in both games.
  Scope: `chatgpt/MCTS_GRID_STARTUP_SIZING_NOTES.md`.
- After the existing layout pass measures row heights, resize the existing
  statistics grid to its full content plus native borders. Include that height
  in the analysis panel's minimum. Chess and draughts retain the same grid,
  columns, labels, font, scroll behavior and engine/game infrastructure.
- Add startup/game-switch/font/window regressions to the existing readability
  suite. The new check reproduces 136 pixels of content in a 104-pixel viewport
  before the fix. Afterwards all 125 focused checks pass, including full rows,
  ancestor bounds and existing FEN/notation/laptop-height checks, without leaks.
- Application compilation, all 20 GUI suites and both tournament suites pass.
  Layout sweep: 10,426 checks; tournament tabs: 380 checks. GUI execution uses
  isolated hidden displays; native Windows visual confirmation remains pending.

## 1.0 — 2026-11-01

### First ZGUI release

Commit: `4462544`.

- Publish chess and international draughts together as ZGUI 1.0, based on
  GWDGUI 3.4 and the existing shared infrastructure.
- Refresh README installation/features/build instructions and correct obsolete
  external-font requirements in Help and the Windows build warning.
- Ignore build products, local engines/settings, databases and SQLite sidecars,
  release packages and scratch exports while retaining source/test fixtures.
- Provide Linux and author-built Windows x86_64 executables and portable packages,
  with SHA1SUMS and SHA256SUMS. No engines, local preferences or piece font bundled.
- Application functionality was verified by both-game regressions, all 20 GUI
  suites and both tournament suites; the final Linux status-bar fix was visually
  confirmed by the user. Native Windows build and visual QA were supplied by
  the user. Release packaging/build checks are recorded in the release notes.


### Remove excess height inside the Linux engine status bar — 2026-11-01

Commit: `07b90ab`.

- Follow-up within the authorised engine readout: “Can we remove the extra
  space below the engine-count label” and “Could we move it to the TStatusBar?”
  User screenshots show an internal blank strip on Linux; Windows fits correctly.
- For GTK2 only, set the existing native status bar to its measured font height
  plus native edge space, instead of accepting a potentially larger preferred
  height from GTK2's separate theme widget. Keep Windows native sizing. Both
  chess and draughts retain the same engine counts, hints and bottom alignment.
- Extend the existing font/window/DPI sweep to check compact GTK height, not
  merely bottom-edge placement. Focused checks pass 1,204 assertions with no
  reported leaks. Application compilation, all 20 GUI suites and both tournament
  suites pass. Full layout sweep: 10,426 checks; tournament tabs: 380 checks.
- Notes: `chatgpt/ENGINE_ACTIVITY_INDICATOR_PROPOSAL.md`. The user's Linux theme
  needs visual confirmation after restart; supplied Windows appearance is retained.


### Engine compatibility flags and optional DXP PV — 2026-11-01

Commit: `79c336c`.

- User authorisation: “Waiver granted for these changes!” for finishing the
  existing engine feature flags, checkbox editor, ponder overrides, DXP stdout
  PV and shared parsers before release 1.0. The user requested renaming
  `gui-gwd-dxp-pv` to `dxp-pv`. Scope and review notes:
  `chatgpt/ENGINE_COMPATIBILITY_FLAGS_NOTES.md`.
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
- Update built-in Help. Parser checks pass 23 assertions; both-game regressions,
  DXP socket checks, both tournament suites and application compilation pass.
  All 20 GUI suites pass (including 22 flags-editor, 10,410 layout and 380
  tournament-tab checks); UCI pondering passes 188 assertions and Hub 90.
  All GUI runs use isolated hidden displays.
  Native Windows QA and a matching Windows executable rebuild remain pending.


### Guard tournament Play and refresh switched-game titles — 2026-11-01

Commit: `bdba1f7`.

- User authorisation: “Apply now; waive prior review” for the named pairing-required
  Play guard in chess and draughts. Scope: `chatgpt/TOURNAMENT_PLAY_PAIRING_GUARD_NOTES.md`.
- Disable Play when the existing pairing grid is empty, retaining the current
  running/shutdown and settings-change conditions. Guard the click handler too,
  so an empty schedule cannot start scheduling or create automatic-save files.
  Creating/loading pairings enables Play; clearing/reloading an empty schedule
  disables it. No pairing, scheduler, clock or game-result policy changes.
- Fix the related stale game suffix after switching a tournament in place, within
  the earlier “Implement in-place switching; waive prior review” authorisation.
  Emit the existing title-change notification after reset; retain tournament name,
  duplicate-name IDs, native controls and other tabs' captions.
- Add both-game regressions for fresh/created/loaded/cleared pairings, a direct
  callback, both title-switch directions and the second tournament tab. The stale
  title test fails before the fix; focused checks pass 203 assertions afterwards.
  Application compilation, all 19 GUI suites and both tournament suites pass.
  Final tab suite: 380 checks, with zero reported leaks. All GUI execution uses
  hidden displays; native Windows QA remains pending.


### Show engine use in the native status bar — 2026-11-01

Commit: `2b56236`.

- Follow-up within the authorised engine-use readout: “Can we remove the extra
  space below the engine-count label” and “Could we move it to the TStatusBar?”
  Use Lazarus TStatusBar in the main window, replacing the padded label. Keep
  its count, breakdown and explanatory hint; leave engine lifecycle/counting
  unchanged. Both chess and draughts use the same global status bar.
- Use native sizing with a font-measured minimum height, zero external bottom
  spacing and a measured text minimum including room for the size grip. Disable AutoHint so menu hints do not
  replace the engine count. No shared layout-helper changes are needed.
- Extend multi-game, UCI and layout checks for the native status bar, absence of
  the old label, bottom-edge placement, font fit and preserved counts. Focused
  multi-game checks pass 175 assertions. Application compilation, all 19 GUI
  suites and both tournament suites pass; layout/font/DPI checks pass 10,410
  assertions and tournament tabs 364, with zero reported leaks on the final runs.
  GUI tests use isolated hidden displays; native Windows visual QA is pending.
- Update built-in Help and `chatgpt/ENGINE_ACTIVITY_INDICATOR_PROPOSAL.md`.


### Reuse tournament controls and compact measured fields — 2026-11-01

Commit: `68035d0`.

- User authorisations: “Apply now; waive prior review” for the requested tournament
  layout and consistent measured numeric widths; “Implement in-place switching;
  waive prior review” for resetting the existing tournament dialog. Scope and
  verification are recorded in `chatgpt/TABBED_TOURNAMENTS_IMPLEMENTATION.md`.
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
- Both games share these presentation changes. Application compilation, the full
  headless regression, all 19 GUI suites and both tournament suites pass. Final
  tournament-tab checks: 364; layout/font/window/DPI checks: 10,394; reported heap
  checks show zero leaks. All GUI execution uses hidden displays. Native Windows
  visual QA remains pending. Unrelated engine-feature work is excluded.


### Tournament controls and game-independent referee reasons — 2026-11-01

Commit: `06e5b89`.

- User authorisation: “Apply the tournament update now; waive prior review”.
  Named scope: one-line time controls with minutes/seconds, separate Play /
  concurrency / Stop row and stopped-game reasons. Subsequent user requests add
  Save/Load disabling during play/shutdown, the chooser left of FEN, and
  “Use Referee for tournament actions” with generic win/loss/draw declarations.
  Exact scope and implementation notes: `chatgpt/TOURNAMENT_TIME_AND_REFEREE_CONTROLS_NOTES.md`.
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
- Validation: application compilation, the complete headless regression, all 19
  GUI suites and both tournament suites pass. Layout: 9,730 checks; reasons:
  290; tournament tabs: 267; focused Stop checks: 73; chess tournament: 101.
  Reported heap checks show zero leaks. GUI tests use separate hidden displays.
  Native Windows QA remains pending; unrelated engine-feature work is excluded.


### Show engine use and correct startup/tournament presentation — 2026-11-01

Commit: `5cd5be5`.

- User authorisation: “Please proceed with the small toolbar readout. We could
  also show it in the bottom area of the window?” Implement this named readout in
  the bottom status area, with subsequent Claude review. Separate explicit waiver:
  “Apply the Auto Play correction too; waive prior review”. Scope and user words
  recorded in `chatgpt/ENGINE_ACTIVITY_INDICATOR_PROPOSAL.md` and
  `chatgpt/AUTOPLAY_STARTUP_BUTTON_PROPOSAL.md`.
- Show a measured global “Engines in use” total with game/annotator breakdown.
  Count player slots across chess, draughts and all tournaments, plus visible and
  hidden annotator/MCTS sessions. Include pondering, idle opponents and sessions
  awaiting startup/shutdown completion. Exclude humans, queued pairings and
  configuration probes. Count remote DXP sessions too; explain this distinction
  from CPU usage/thread counts in the tooltip and manual. No scheduling changes.
- Reapply the existing Auto Play availability check after game-feature refresh;
  startup and profile switches no longer enable it without an annotator. Preserve
  the existing Auto Play/Stop conditions and all game/analysis behavior.
- Additional layout authorisation: “Apply the layout change now; waive prior
  review”. Move the existing tournament Chess/Draughts chooser to the right of
  the starting FEN, in the same measured row. Keep the complete FEN minimum and
  size the chooser to all game names plus margin; preserve settings and switching.
  Scope and verification recorded in `chatgpt/TOURNAMENT_GAME_CHOOSER_LAYOUT_NOTES.md`.
- At the user's request, update AGENTS.md: first ask whether to implement the
  named shared change with prior review waived or seek review first. Write a
  proposal only when the review-first route is chosen; preserve existing named
  approvals, both-game verification and reuse requirements.
- Both games share these visible corrections. Application compilation, the full
  headless regression sweep, all 19 GUI suites and both tournament suites pass.
  Focused multi-game checks cover 173 assertions; final layout sweep passes 9762
  checks, with zero reported leaks. UCI GUI/Auto Play passes 128 checks and
  tournament tabs 200. GUI execution uses hidden displays and isolated files;
  native Windows QA remains pending. Unrelated engine-feature work is excluded.


### Retain specific tournament termination reasons — 2026-11-01

Commit: `07ea315`.

- User authorisation: “Please proceed!” on 2026-11-01, in direct response to the
  named termination-reason proposal and prior-review waiver request. Scope:
  rule/clock causes, ending engine name/colour and raw protocol reason codes;
  shared implementation authorised for subsequent Claude review. Work notes:
  `chatgpt/TOURNAMENT_GAME_END_REASON_PROPOSAL.md`.
- Retain the existing adjudication reason through the existing orchestrator,
  owned runner snapshots and running-game accessors. Both chess and draughts
  tournament rows now show the actual clock/rule cause instead of generic
  “Game finished” / “Draw” text. Preserve timeout-draw explanations in chess.
- Engine endings show the configured name and colour. DXP reasons also retain
  the raw code, for example “GWD (Black) claimed draw (DXP reason 2)”. Log the
  source and raw code alongside the existing raw DXP packet interpretation.
  Keep actual errors and operator results ahead of descriptive reasons. Follow-up
  user request: “Orchestrator declared draw by repetition” and “if the user modifies
  '*' to 0-2 the reason should be updated to 'GWD claimed win. Operator set result
  to ..'”. Label orchestrator decisions in both games and preserve original claims
  with “Operator set result to …” through later edits, completion and save/reload.
  Clearing an override restores the original reason.
- Save the resulting text in the existing tournament row field. No new schema,
  result policies, rules, clock handling, pairing or layout. Older saved rows
  retain their text. DXP move-cap/time-control mapping is explicitly outside
  this fix. Update the built-in manual.
- Verification: application compilation; focused termination GUI checks (266,
  zero unfreed blocks), direct game-end checks (61), real draughts repetition,
  endgame/25-move draws and terminal capture; raw-code DXP peer checks. Full
  headless regression sweep, all 19 GUI suites and both tournament suites pass;
  details recorded in the work notes.
  GUI checks use isolated hidden displays. Native Windows QA remains outstanding.
- While answering the 16-move-rule question, identify the FMJD 2024 long-diagonal
  five-move exception missing from the existing material-only counter. Record the
  discrepancy/source in the work notes for a separate reviewed rules fix;
  adjudication remains outside this reason-display change.


### Propose specific tournament termination reasons — 2026-10-31

Commit: `0dbb468`.

- Trace generic “Game finished” / “Draw” rows: rule and clock causes already reach
  the orchestrator log, but only engine-supplied reasons survive through snapshots.
- Propose forwarding the existing game-end reason through the existing snapshot
  and running-game path, retaining result policies, DXP metadata, manual/error
  precedence and existing row storage. Include source engine name/colour and raw
  protocol reason code alongside its interpretation, as additionally requested.
  Cover both chess and draughts. Note that DXP GAMEREQ's move count is a whole-game
  cap, unlike the GUI's recurring clock period; changing that mapping is separate.
- Document scope and verification in
  `chatgpt/TOURNAMENT_GAME_END_REASON_PROPOSAL.md`. No production source changes;
  shared metadata requires Claude review or a named user waiver under AGENTS.md.


### Reveal new tournament tabs after assembly; preserve normal window size — 2026-10-31

Commit: `fdcd5a6`.

- Address the user's Windows follow-up: redraw suppression alone still exposed
  buildup when adding another tab. Keep its page hidden while native controls
  and measured layout are prepared; select/reveal it only after alignment resumes.
  Keep existing tabs and the deferred game-switch lifetime fix intact.
- Fix the oversized/fullscreen opening regression from a8a23e4. Hidden page bounds
  are provisional and must not count as window chrome or inflate a hidden host.
  Use the notebook's actual client area for visible-page layout and sizing.
- Extend the existing GUI test to preserve normal size before/after first Show
  and when adding a tab, and to inspect the activation event: alignment must be
  unlocked and all visible native child controls and measured bounds ready.
  The previous build fails the new hidden-size assertion.
- Application compilation, all 19 GUI suites and both tournament suites pass on
  hidden displays. The focused suite passes 200 checks with zero unfreed blocks.
  Both chess and draughts use this presentation fix; game, engine, clock, pairing and persistence code unchanged.
  Native Windows visual confirmation remains outstanding.


### Present completed tournament tabs without visible buildup — 2026-10-31

Commit: `a8a23e4`.

- Address the Windows QA observation that a new tab visibly builds up. Batch
  constructor/host alignment and engine-list population, then finish the active
  tab's measured bounds before resuming drawing. Coalesce the queued host layout
  pass when the batched update has already supplied the final measurements.
- On Windows, suspend redraw only on the already visible tournament page control,
  then restore redraw and invalidate its children in a finally block. Do not use
  a desktop-wide drawing lock or make a hidden host visible. Apply the same
  presentation batching to New, Open and in-place game switches for both games.
  Pairing, scheduling, clocks, engine protocols and saved data are unchanged.
- Add assertions for restored alignment, immediately measured visible bounds,
  native visibility and hidden-host creation. The focused GTK suite passes 153
  checks without unfreed blocks. Application compilation, all 19 GUI suites
  and both tournament suites pass on hidden displays. Native Windows visual QA
  remains necessary; this change makes no measured Windows latency claim.


### Keep tournament visible when changing Game — 2026-10-31

Commit: `eea92df`.

- Reproduce the fresh-tournament Chess → Draughts disappearance through the
  native GTK selector: the old handler destroys its dialog/combo inside the
  selection callback, while GTK is still using the widget. The previous test
  called the host directly and missed this access violation.
- Queue replacement until the native event returns, identifying the existing tab
  by stable ID. Preserve the same tab, fresh target-game settings, Save / Discard /
  Cancel and other tournaments. A queued switch cannot recreate a closed tab.
  Apply the same safe event lifetime to both switch directions and both games.
- Exercise the native dropdown/change/close-up path, both directions, cancellation,
  discard and closing before the queued switch runs. Add a reusable hidden Xephyr
  test launcher; test windows stay off the user's desktop, with child cleanup.
- Application compilation, all 19 GUI suites and both tournament suites pass on
  hidden displays. The focused suite passes 143 checks with zero unfreed blocks.
  Native Windows verification of the repaired selector remains outstanding.
  Existing game/engine/rules code unchanged.


### Named tournament tabs and oldest-waiting-first engines — 2026-10-31

Commit: `d816265`.

- Implement the approved tabbed-tournament proposal after the user's successful
  native Windows embedding check (“No errors on Windows!”). Embed existing
  tournament dialogs in named tabs; retain existing pairing, game, clock,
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
- User's additional named shared-code authorisation, 2026-10-31:
  “Please implement oldest-waiting-first!” Queue competing tournament turns by
  arrival, preserving age across refreshes and giving the whole engine pair
  together through existing reservations. After one start, the next turn rejoins
  at the back. Unrelated engines can proceed; stopped/closed turns leave the
  queue. Applies equally to chess and draughts, including DXP reservation aliases.
- Update the built-in manual with tabs, close/recovery semantics and allocation.
  Record approval, scope and limitations in
  `chatgpt/TABBED_TOURNAMENTS_IMPLEMENTATION.md`.
- Validation: application build, 14 checked queue assertions, and 132 checked
  GTK tab/lifecycle assertions pass with no unfreed blocks. Three competing
  double-round-robin tournaments per game launch 1, 2, 3, 1, 2, 3 despite reversed
  timer order. Full headless regressions, all 19 GUI suites, and both existing
  tournament suites pass. Native Windows production-host QA remains outstanding; the embedding
  spike itself passed there. Unrelated unfinished feature flags are excluded.


### Fix U26: let the main window fit laptop screens — 2026-10-31

Commit: `844853d`.

- Treat existing splitter panes' heights as preferences, preserving their
  measured content minimums. Let notation shrink to three lines; prefer ten
  when space allows. Budget the existing panes before native resizing and
  limit the initial window height to the monitor work area.
- Refresh annotator text measurements after font changes; measure native
  edit/combo heights without carrying the previous larger minimum forward.
  Keep the existing GUI arrangement and both games' functionality unchanged.
- Extend existing layout/readability checks for 1366×768 and 1280×800 work
  areas, normal-font shrinking, full FEN, three/ten notation lines and font
  round trips. The old implementation fails the new laptop-height assertion.
- Application compilation, full headless regression, all 18 GUI suites
  (9,602 Inter-font layout checks; 37 readability checks), and both tournament
  suites pass. Checked builds report no unfreed blocks. Native Windows
  confirmation remains outstanding. Record review response and the separate
  tournament-tab Windows prerequisite in `chatgpt/REVIEW_559F6AA_RESPONSE.md`.

### Correct the Windows embedding spike's caption check — 2026-10-31

Commit: `9d317c0`.

- The user's native Windows/Lazarus 4.8 run stopped at the generic button
  caption assertion. A platform's preferred button width can include a
  standard width beyond the space its text needs; measure actual caption
  text plus a focus margin instead. Retain clipping detection and report
  the button, actual/required widths, tab and font when it fails.
- The corrected spike still passes 160 GTK2 checks with no unfreed blocks.
  Native Windows rerun remains required; the first failed run is not approval
  to start production tournament-tab integration. User chose to run that check.
- Missing Git in build.bat is a warning about commit metadata, not a compile
  failure; no build-script change was necessary. Leave the user's Windows
  test executable/object files untouched.

### Prepare the approved tournament-tab embedding spike — 2026-10-31

Commit: `8cb24be`.

- Review `claude/review-559f6aa.md`: the previous seven findings are verified
  fixed; U26 is new, and tournament tabs are approved with four conditions.
- Add a standalone two-tab spike reusing existing TTournamentDialog instances
  and main-form ownership, with active-tab default/cancel roles and measured
  host minimum sizes. No production tournament integration in this step.
- Pass 160 isolated GTK2 checks for layout, independent edits, focus, Enter,
  Escape, mnemonics and Tab navigation, with zero unfreed blocks.
- Record the user's clarification: changing Chess/Draughts updates the current
  tab's settings; only New tournament creates another tab. Preserve data through
  the confirmed close/save policy before replacing incompatible settings.
- Add `chatgpt/TOURNAMENT_EMBEDDING_WINDOWS_CHECK.md`. User chose “I will run the
  Windows check”; native Windows validation remains a prerequisite to the full
  tab integration. Record busy-engine ownership messages, Discard/no automatic
  resume, and saved close-stopped rows as the other approval conditions.
- Keep unfinished engine feature flags, user files and engine directories out
  of this work. No application behaviour or installed executable changed here.

### Propose named tournament tabs and explicit closing — 2026-10-31

Commit: `1fc4d0f`.

- Prepare `chatgpt/TABBED_TOURNAMENTS_PROPOSAL.md` for Claude's review:
  multiple named chess/draughts tournament tabs reuse the existing dialog,
  scheduler, reservations and storage, with explicit session ownership.
- Record the user's confirmed policy: closing warns that the tournament will
  stop and offers Save / Discard / Cancel, with Cancel as the default. Closing
  one tab leaves other tournaments running; closing the host accounts for all.
  Preserve existing saved files and protect final results on Save.
- Proposal only: no application behaviour changed and no build required.
  Shared ownership/lifecycle changes await review under AGENTS.md.

### Address Claude's remaining GUI/context review findings — 2026-10-31

Commit: `9606f3b`.

- Address A2, U25, C7, T6, F5, U24 and U23 from Claude's latest review:
  restore each game's PV memo/label and browsing selection on switching;
  measure setup radio-button sizes; capture colour previews inside their
  scroll viewport; destroy hidden dialogs before shared state; release removed
  games' display objects; save hidden boards with their own event names; and
  remove the stray annotator-log control name.
- Apply the fixes to both chess and draughts, retaining the existing GUI layout
  and game, tournament, database, engine, tree and clock infrastructure.
- Continue the GUI test sweep after failures and report all failing suites.
  Add regression coverage for both contexts, repeated display removal,
  shutdown ordering, hidden close-prompt saves, frozen/pending PVs, native
  radio-button metrics and scrolled colour swatches.
- User authorisation, 2026-10-31: “Could you address all these findings?”
  Scope: the seven review findings listed above and C7's test-runner change.
  Preserve the separate unfinished feature-flag work and local engine files.
- Validation: application compilation, full headless regression, all eighteen
  GUI suites (140 mixed, 9,460 Inter-font layout, 476 colour/init checks), and
  both tournament suites pass on an isolated source snapshot. Old PV attachment
  fails the new regression; disabling preview scrolling fails the new viewport
  assertion. Fault injection confirms the runner reports both build/run failures
  after attempting all suites. Native Windows interaction remains untested.

### Keep visible tournament rows in view when starting games — 2026-10-31

Commit: `239f666`.

- Stop placing every newly started game at the top of the tournament grid.
  Keep the current viewport when its selected row is already visible; let native
  row selection reveal an offscreen start. Also reveal an already-selected row
  if manual scrolling has hidden or partly clipped it.
- Apply the same view-only behavior to chess and draughts; scheduling, results,
  engines, clocks, storage and the dialog layout are unchanged.
- User request on 2026-10-31: “QA: when you create a tournament using round-robin
  pairing and click play, the first row scrolls out of view?” Scope: tournament
  viewport presentation under the earlier GUI-only authorisation without approval.
- Reproduce the old row-two jump and extend the existing scroll suite with actual
  round-robin Create pairing/Play/timer flows, fake games and no engine processes.
  Cover single/double round-robin, both games, two fonts, hidden/clipped selections,
  offscreen starts and manual scrolling between starts (419 checks overall).
  Application compilation, all eighteen GUI suites (including 9,148 layout
  checks) and both tournament preservation suites pass on an isolated snapshot
  excluding unfinished feature flags. Native Windows interaction remains untested.

### Audit the remaining tooltip controls — 2026-10-31

Commit: `0baedbf`.

- User confirmed the engine-path hint fix works on Windows and asked: “Perhaps
  we can check if the fix is also needed everywhere else we show hints?”
- Audit engine argument/INI help, analysis time, game-tree help, game-file
  warnings, score-history tooltips and disabled-feature hints. These already
  supply explicit hint text; no other grid uses truncation-only cell hints.
- No further tooltip code changes are needed for the reported mechanism. Keep
  board-move highlights and menu Hint values used as engine keys unchanged.
  Record findings in chatgpt/HINT_CONTROL_AUDIT.md; this is a source audit,
  not a claim that every native Windows tooltip was exercised.

### Preserve DXP termination reasons in tournament rows — 2026-10-31

Commit: `2ad2512`.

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
- User authorisation on 2026-10-31: “Could you fix that?” Following the shared-code
  proposal, the user explicitly waived prior review: “Implement this fix; waive
  prior review”. Scope: the DXP termination-reason metadata path documented in
  chatgpt/DXP_TERMINATION_REASON_PROPOSAL.md; Claude may review the final commit.
- Extend real local DXP-peer checks for reason codes 0–3 and unknown codes, result
  preservation and non-error endings. Add 114 end-to-end GUI checks for runner/
  snapshot delivery, resets, save/reload, manual/error precedence and unchanged
  chess/Hub fallback behavior. Update the manual to describe the separate reason.
  Application compilation, local DXP socket checks, the full headless sweep,
  both tournament suites and all eighteen GUI suites pass on an isolated snapshot
  excluding unfinished feature flags.

### Refresh the built-in manual and show complete engine path hints — 2026-10-31

Commit: `4553021`.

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
- User authorisation on 2026-10-31: “QA: hovering over the engine path does not
  show a hint text on Windows.”; “I think the manual is out of date BTW? Could
  you generate a new manual?”; “Built-in Help manual”; “For example UCI engines
  were missing in the manual.” Further QA identified draughts-only tournament
  result labels; the manual now lists both games' results and points.
  Scope: GUI hints and documentation, continuing
  the authorised GUI-only fixes without prior approval.
- Extend the existing engine table suite with clipped/fitting Windows-style paths,
  Unicode/external paths, empty cells and headers (331 checks including scrolling).
  The manual rendering checks and all seventeen GUI suites pass (including 9,148
  layout checks and Help contents/search). Application compilation passes on an
  isolated snapshot excluding unfinished feature flags. One unrelated transient
  setup-draft assertion passed on recheck and the final full suite passed.
  Native Windows interaction remains untested.

### Make table scrolling immediate and consistent — 2026-10-31

Commit: `966bb10`.

- Apply the parameter editor's native viewport wheel scrolling to tournament
  games/cross-table, registered engines, PGN/PDN games, database games/results and
  analysis statistics. The first wheel event scrolls without changing selection.
- Enable live horizontal/vertical scrollbar thumb tracking in all eight tables,
  including engine parameters. Retain native scrollbar arrows/pages, editing,
  column sizing, click/double-click actions and keyboard navigation in both games.
- Audit text panes, lists, notation/manual and settings/preferences scroll boxes:
  they use separate native handling, not the grid cursor-scroll policy. Preserve
  their existing behavior, including intentional log tailing on new output.
- User authorisation on 2026-10-31: “QA: does the scrollbar in the Tournament event
  games list-view have the same issue as the engine parameter scroll-bar? If so,
  could we revisit the behaviour of all scroll-bars?” Scope: scrollbar/wheel GUI
  behavior, continuing the previously authorised GUI-only work without approval.
- Expand the parameter scroll regression to all eight tables for both games:
  317 checks cover first-event wheel scrolling, bounds, preserved selection/data/
  widths, scrollbar arrows/pages, horizontal wheel, live dragging and keyboard
  selection. Application compilation, all seventeen GUI suites (including 9,148
  layout checks) and both tournament preservation suites pass against an isolated
  snapshot excluding unfinished feature flags. Native Windows interaction remains
  untested.

### Size the tournament setup fields from their content — 2026-10-31

Commit: `8493db9`.

- Give the existing tournament name and starting FEN full-width rows. Measure the
  FEN using its actual font, a representative chess FEN and a margin; update its
  minimum width when the text, font or DPI changes. Both chess and draughts benefit.
- Keep clock settings in a compact aligned label/edit group, with pairing and
  action groups beside it when they fit and wrapping below on narrower windows.
  Preserve existing controls, tournament logic, event handling and storage.
- User authorisation on 2026-10-31: “QA: the starting field FEN width is too small
  in the Tournament setup dialog box. Also, could you review the layout of that
  box while you are at it?” Scope: tournament GUI geometry, continuing the
  previously authorised automatic-sizing work without prior approval.
- Extend the existing GUI layout checks with complete FEN/margin visibility,
  full-width rows and text changes across fonts, window sizes and DPI, for both
  games. Application compilation, all seventeen GUI suites (9,148 layout checks),
  and the chess/draughts tournament preservation suites pass on an isolated source
  snapshot excluding unfinished feature flags. Initial layout inspected visually;
  native Windows interaction remains untested.

### Remove the configurable Hub initialization script — 2026-10-31

Commit: `2b6afa2`.

- Remove the Hub initialization field and retire `gui-hub-init`. Both the editor
  launch test and the Hub adapter now send the mandatory `init` command directly
  after engine parameters, following Scan 3.1 protocol.txt. Blank or nonempty
  legacy Hub scripts no longer control startup; UCI initialization is unchanged.
- Ignore legacy values on load and omit the retired key from the parameter section
  on normal Save, preserving other settings. No local engine files are migrated
  or modified as part of this source change.
- User authorisation on 2026-10-31: “Lets for now get rid of gui-hub-init”. Scope:
  remove this setting/control and restore fixed Hub protocol initialization;
  Claude can review the resulting commit afterwards.
- Extend regressions with legacy `quit` overrides, exactly one initialization
  command in the editor's wire trace, absent GUI controls, saved-key removal and
  preservation of unrelated settings/UCI initialization. Application compilation,
  all seventeen chess/draughts GUI suites and the full headless regression suite
  pass on an isolated snapshot excluding unfinished feature flags. Native Windows
  interaction remains untested.

### Restore Hub initialization and readable GUI controls — 2026-10-31

Commit: `6472dbd`.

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
- User authorisation on 2026-10-31: “Please fix. QA: I believe we lost the colour
  preview in the preferences dialog box?” Scope: Hub initialization defaults/field
  and colour previews. Subsequent QA adds the clipped “Italic” caption and the
  main FEN/ten-line notation sizing; these remain within the user-authorised
  automatic GUI resizing work (“You do not need approvals”, 2026-10-30).
- Add regressions for blank/custom Hub startup, initialization persistence and
  protocol separation, preview dimensions/pixels/picker updates in both games,
  checkbox caption padding at two fonts, and main FEN/notation readability.
  Baseline checks reproduce the blank-init failure and collapsed previews.
  Application compilation, all seventeen GUI suites (including 9,056 layout,
  385 initialization/preview and 35 main-readability checks), and the full headless
  regression suite pass on an isolated snapshot excluding unfinished feature
  flags. Native Windows interaction remains untested.

### Scroll engine parameters immediately with the mouse wheel — 2026-10-31

Commit: `6bbaa04`.

- Set the existing parameter grid's native MouseWheelOption to mwGrid. Previously
  wheel events moved the selected row until it reached the viewport edge, giving
  the appearance of a delay. The first event now scrolls the viewport and leaves
  the selected parameter/value unchanged, for both chess and draughts.
- User authorisation on 2026-10-31: “Please fix!” following the reproduced wheel
  behaviour and explanation of the shared-GUI review gate. Scope: this one-line
  parameter-grid scrolling fix; Claude can review the resulting commit afterwards.
- Add a regression for the first downward/upward wheel event, unchanged selection,
  value and measured column width, and top/bottom boundaries in both games.
  The check fails on the baseline and passes with the fix (18 checks). Application
  compilation and all fifteen chess/draughts GUI suites pass on an independent
  snapshot excluding unfinished feature flags. Native Windows interaction remains
  untested.

### Start the DXP launch-test listener before its client — 2026-10-30

Commit: `961ae95`.

- In the engine editor's DXP listen role, start the existing socket-test thread
  and wait for its successful Listen signal before launching the client process.
  Report bind failures without starting an engine; clean up on launch failure.
  Preserve the connect role's engine-server-first order and the match adapter.
- Use an event instead of a dummy connection: a probe would consume the test
  listener's single client. Wake only our own active listener during cancellation,
  so a failed bind does not connect to another program occupying the port.
- User authorisation on 2026-10-30: “Yes, correct, we should first make sure the
  listener is running. Perhaps we can try a connect before launching the engine or
  will the listener already error out?” Scope: this DXP editor startup fix,
  separately from GUI resizing; Claude can review the resulting commit.
- Tests cover a single-attempt immediate client, repeated launches, an engine
  exiting without connecting, connect role, bind failure and cancellation. An
  isolated copy of Scan connects successfully as a DXP client; user engine
  directories and settings are untouched. Application compilation, the existing
  DXP checks and all fourteen chess/draughts GUI suites pass against an isolated
  source snapshot excluding unfinished feature flags. Native Windows interaction
  remains untested.

### Automatic GUI sizing for both games — 2026-10-30

Commit: `a1430fe`.

- Reuse the existing controls and event handlers with native LCL panels, alignment,
  measured rows, wrapping toolbars and scrollable settings pages. Adapt the main
  header, engine dialogs, New Game, Tournament, Preferences, Database filters,
  position setup and supporting windows to font and window size changes.
- Preserve the existing pane groupings and splitters; keep grids and text areas
  usable at their measured minimum sizes. Long tournament names use the grid's
  scrollbar instead of forcing the entire window wider than the screen.
- Fix the layout-test DPI scaling loop by measuring the scaled controls before
  alignment resumes. Grow an already visible form when wrapping raises its
  measured minimum. Route test exceptions to the log instead of modal dialogs.
- User authorisation on 2026-10-30: “As this is GUI only: could you implement
  automatic resizing of the GUI as discussed? You do not need approvals.” Scope:
  GUI geometry only, for both games; Claude can review the resulting commit.
- Validation: application build, all thirteen GUI suites (including 87 mixed-game
  and 8,944 layout checks), and the full headless regression suite pass against an
  isolated layout-only source snapshot. Check minimum/default/large/maximized
  windows, font changes, every preferences page, and 96/144 DPI scaling both ways.
  Native Windows interaction remains untested.

### Keep the engine INI editor inside its panel — 2026-10-30

Commit: `5534b2a`.

- Anchor the INI/config text box explicitly to the bottom of its existing panel,
  so the remaining text and scrollbar are accessible after Scan's `# DXP` heading.
  This fixes the shared editor for chess and draughts while retaining the
  surrounding dialog layout and leaving engine configuration files untouched.
- User authorisation on 2026-10-30: “Please fix!” in response to the reproduced
  INI clipping issue and review-gate explanation. Scope: the INI viewport fix;
  Claude can review the resulting commit afterwards.
- Add a self-contained GUI regression check for both games at minimum, default
  and larger window sizes. The new check fails against the baseline and passes
  with the fix. Application builds and all twelve chess/draughts GUI suites pass,
  including 87 mixed-game checks, independently of unfinished feature flags.
  Native Windows interaction remains untested.

### Separate chess and draughts preferences — 2026-10-30

Commit: `b801cd1`.

- Implement Claude's approved preferences proposal with a flat game selector and
  the existing Appearance, Evaluation, Notation and Score history pages. Keep an
  independent draft per game, save all edited sections in one atomic publication,
  and ask Discard / Cancel before closing with unsaved changes. Defaults affects
  only the selected game.
- Fix U22: saving uses the explicit game identity from the edit session, including
  when the main window has since switched games. Refresh the active context and
  retain inactive settings for its next activation.
- Both chess and draughts now have independent notation fonts/styles and
  score-history colours, alongside their existing board/highlight colours and
  evaluation settings. Preserve legacy root values, unknown keys and the other
  game's layer; old files keep their appearance until changed.
- Add migration, draft switching, multi-section Save, close confirmation and U22
  regression checks, including inactive-popout activation; update the manual.
- Validation: application compilation, all eleven GUI suites (including 87 mixed
  checks) and the full headless regression suite pass. The preferences-only source
  snapshot also compiles and passes all eleven GUI suites independently of the
  unfinished engine feature flags.
  Native Windows interaction remains untested.

### Address Claude review T5 and C6 — 2026-10-30

Commit: `8368778`.

- T5: tournament callbacks start games through the existing runner path without
  selecting them. Preserve the visible document, annotator, dialogs and last-game
  preference. User-started New Game and Replay retain automatic selection.
- C6: use one shared Engines window for the application-wide engine registry.
  Its Add-engine default follows the active game; reload the registry when the
  window is shown. Remove per-game copies that could overwrite each other's edits.
- Add interactive regression checks for a hidden draughts tournament starting
  while a chess annotator and Engines window are open, and consecutive engine
  deletions across game switches. Mixed acceptance passes 87 checks; application
  compilation and GUI/tournament preservation checks are run for these changes.

### Complete mixed-game acceptance and ownership audit — 2026-10-30

Commit: `e62bbc5`.

- Fix startup from the remembered draughts context to create exactly two
  standalone documents. Reapply board orientation and feature availability on
  switches, clear obsolete unavailable hints, and refresh the selected tree view.
- Make queued slot/session identity read-only. Route source-free actor snapshots
  by their exact tree reference; discard unidentified logs and retired sessions.
  Preserve snapshot ordering barriers even when an event is discarded.
- Extend acceptance to both database formats: import, search/statistics and load
  into the correct standalone document. Reject a real foreign version-zero
  SQLite database unchanged, preserving both windows and the selected document.
- Fix the reproduced Linux startup race between preference access and inherited
  temporary-file locks: use compatible shared locks with atomic publication.
  Preserve the existing shared file-publication helper and protocol worker.
- Validation: all ten GUI suites pass, including 79 mixed checks; final mixed
  acceptance passes twice with fake peers and with Stockfish, Arasan and both
  Scan engines. Headless regression, lifecycle, tournament and atomic publication
  checks pass. Windows build-script tests pass under Wine; Windows cross-build
  is skipped because the target FPC libraries are unavailable. Native Windows
  interaction and real GWD DXP interoperability remain unverified.

### Hub pondering through existing engine hooks — 2026-10-30

Commit: `e008b93`.

- Implement Hub `go ponder` / `ponder-hit` only when the engine advertises a
  Boolean ponder option, that option is enabled, and the game permits it.
  Validate predictions against the full actual history and own clock budget.
- Drain output on the existing process worker's idle hook. Keep speculative
  scores private; reuse an early result only on a hit, retaining its evaluation.
  On a miss, retain the Hub adapter's stop/acknowledgement fence and charge its
  elapsed time. Keep protocol commands, completion rules and fences in adapters.
- Add the failing-first Hub ponder contract suite: 69 checks pass, plus four
  real-engine checks for each Scan installation. Existing Hub wire fixtures and
  headless regression pass; UCI and DXP implementations are unchanged.

### Require explicit game contexts — 2026-10-30

Commit: `d2164a7`.

- Remove the migration constructors and nil-to-startup fallbacks from trees,
  actors, analysis bases, setups, boards and game-specific dialogs. Startup
  selects its game explicitly; linking the draughts unit no longer installs a
  default. Migrate preservation fixtures through the same explicit APIs.
- Fix the database position-setup creation path exposed by the stricter API.
  Publish preferences with the existing atomic-file helper so repeated switches
  during engine process startup cannot expose a partially written preference file.
- Validation: headless regression, all nine existing GUI suites, tournament
  preservation and mixed GUI acceptance (62 checks, including missing-context
  rejection) pass. Application compilation succeeds.

### Mixed chess and draughts contexts — 2026-10-30

Commit: `1bf8de8`.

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
- Validation: mixed GUI acceptance passes 59 checks with fake engines and again
  with Stockfish, Arasan and Scan engine6/engine7. Existing headless regression,
  chess board (716), UCI GUI (127), setup/preferences (284), database GUI (127),
  and draughts/chess tournament suites pass. Native Windows and real GWD DXP remain
  unverified; DXP interoperability will be tested later as agreed.

### Multi-game foundation: registration and explicit contexts — 2026-10-30

Commit: `4e12462`.

- Implement revised proposal stages 1–2 under the user's authorization to proceed
  without intermediate review gates. Register both application-owned game variants
  with disjoint protocol mappings; release them after windows and runners.
- Pass variant identity through setups, validation, runners, running trees, replay
  copies and tournament setups. Give existing dialogs explicit target-game
  constructors; engine defaults now follow that context. Preserve legacy wrappers
  while mixed-game views are prepared. No mixed selection is exposed at this step.
- Add multi-game registry/context checks and retain existing GUI layouts and shared
  game, engine and tournament infrastructure. Real GWD DXP testing remains deferred.
- Validation: new context checks pass (8), all nine existing GUI suites pass;
  headless regression and application build are also run for this foundation.


### Include grid titles in measured engine-column widths — 2026-10-30

Commit: `616724d`.

- Fix clipped DXP headers: column titles are stored separately from cell text, so
  measuring `Cols[].Text` missed them. Use the existing grid's native autosizing,
  which includes header/cell fonts and native cell padding, then add the margin.
- Apply the same correction to measured parameter name/type columns. Preserve the
  existing filling path/value columns and the rest of both dialogs.
- Reproduce the previous failure with empty DXP IDs and a larger bold title font.
  Extend checks to empty registries and measure title and body widths independently.
- Validation: the new regression fails before the fix and passes afterward.
  Application compiles; layout/preferences GUI suite passes 284 checks and UCI GUI
  suite passes 127. Native Windows execution remains unverified.


### Review the multi-game proposal and prepare two Scan engines — 2026-10-30

Record: `7f29ccf` (documentation; local review and engine assets are ignored).

- Review Claude's `MULTI_GAME_PROPOSAL.md` against the current source. Record six
  findings and revised staging in `chatgpt/MULTI_GAME_PROPOSAL_REVIEW.md`: atomic
  mixed-game enablement, annotator event ownership, tournament owner routing,
  corrected Hub parity assumptions, strict file classification and lifetime/close
  boundaries. No multi-game application code is implemented by this review.
- At the user's request, install the official Scan 3.1 archive independently in
  `engine6` and `engine7`, retaining Linux/Windows binaries, source, GPLv3 license,
  checksums and per-directory notes. Register both via the existing registry API
  as distinct Hub engines, preserving all prior registrations.
- Configure international draughts, one thread and 64 MiB hash per engine; disable
  book and unavailable bitbases for testing. No shared configuration or symlinks.
- Validation: 50 real-engine checks through existing factories, Hub adapter and
  orchestrator pass: simultaneous initialization, scored PVs, eight clocked plies,
  two forced wins with swapped registrations, independent options and registry
  round-trip. Range/overflow/heap checks enabled. Native Windows is untested;
  Hub selection in the game GUI awaits the proposed draughts entry point.
- Engine assets and machine-local registrations remain ignored. Application source
  and the existing GUI are unchanged; no application rebuild is required.


### Fix engine-game Save format and long annotator budgets — 2026-10-30

Commit: `1be52cb`.

- Address Claude's P17: use one existing-renderer helper for standalone and engine
  game exports, taking PGN/PDN from the tree's variant profile. Save dialog title,
  filter and extension also follow the selected tree, rather than the process
  default. Preserve moves, result, custom FEN/SetUp and clock annotations.
- Address D10: annotation and one-shot analysis use the requested duration plus
  the stop allowance as their watchdog budget. Keep the move-time cap for games
  and the finite-budget failure for engines that do not finish.
- Add end-to-end Save/reload tests for selected running, stopped and checkmated
  engine games, including a different process-default variant. Add short-budget
  watchdog tests that distinguish analysis, one-shot and game searches.
- Prepare `chatgpt/DELETE_FROM_HERE_PROPOSAL.md` for U21 as requested by Claude;
  no shared removal interface is implemented before review. Document remaining
  issue dispositions in `chatgpt/REVIEW_58BD22E_RESPONSE.md`.
- Validation: application build, full headless regression and all nine GUI suites
  pass, with the database suite rerun in isolation after an import-completion
  assertion under concurrent load. UCI adapter tests pass 91 checks with runtime
  range/overflow checking; UCI GUI tests pass 127. The unchanged review probe
  completes real Stockfish analysis at 70,063 ms (70-second budget), retaining
  depth 40 and a score/PV. Native Windows execution remains unverified.


### Fit the Engines dialog columns — 2026-10-30

Commit: `ef2e9ca`.

- Size executable and protocol-ID columns to their longest header/value plus a
  font-based margin. Let the path column fill the remaining client width using
  the grid's existing automatic filling, so long paths do not force a wide window.
- Remeasure when registrations refresh or the dialog font changes. Retain manual
  column resizing and show full clipped cell text in hover hints. Preserve row
  selection and the existing add/edit/delete actions.
- Validation: application compiles and setup/preferences GUI suite passes 278
  checks, including three
  font sizes, long paths, 35 registrations, vertical scrolling, dialog shrink/grow
  and complete underlying path/ID data. Native Windows execution is unverified.


### Fit engine parameter columns to the dialog — 2026-10-30

Commit: `9621f03`.

- Measure the name and type column headers/values with the grid font and add a
  margin to each. Use the existing grid's automatic filling for the value column
  so it takes the remaining client width, including when vertical scrolling is
  needed. Preserve the fixed name column, parameter editing and manual resizing.
- Initialize grid callbacks after the inline editor to avoid selection callbacks
  during column creation. Preserve the rest of the dialog layout.
- Validation: application build, setup/preferences GUI suite (247 checks) and
  UCI GUI suite (104 checks) pass. Cover three font sizes, longest text in both
  measured columns, dialog shrink/grow, a vertical scrollbar and editing without
  horizontal overflow. Native Windows execution remains unverified.


### Default new chess engines to UCI — 2026-10-30

Commit: `b1ea570`.

- Apply the requested engine-editor default, previously left as a review
  candidate: use UCI with no Hub `init` command for new registrations when the
  current game profile supports only UCI. This is shared Windows/Linux code.
- Preserve the protocol when editing any existing engine and retain Hub as the
  new-engine default for draughts. No changes to game functionality or GUI layout.
- Validation: application compiles and the UCI GUI suite passes 104 checks,
  including new defaults, existing Hub/DXP/UCI registrations, profile switching,
  discovery, analysis and clocked games. Replace the failed-discovery test's fixed
  700 ms delay with a bounded wait for its result. Native Windows remains untested.

### Measured text sizes and quieter Auto Play notation — 2026-10-30

Commit: `2ea8d5d`.

- Apply the user's approved font-based sizing: a reusable text/font measurement
  helper accepts CRLF, CR and LF, including a trailing empty line. Reserve two
  text lines plus native borders/scrollbar space for annotator status, and size
  the existing PV/header area accordingly. Preserve the existing control layout.
- Fit the engine parameter name column to its widest name/header plus a margin;
  retain manual resizing.
- Remove repeated Auto Play origin labels from move notation, keeping evaluations
  and PVs. Keep provenance in node metadata and tree details. New nodes use the
  registered readable engine name; old registry-key origins display an executable
  name in the tree without changing their saved metadata.
- UCI as the new-engine default remains a separate tested review candidate in
  `chatgpt/UCI_DEFAULT_ENGINE_PROPOSAL.md`.
- Validation: application build, full headless regression and all nine GTK2 GUI
  suites pass (UCI 95 checks; setup/preferences 223; database 127). The database
  suite's earlier intermittent font-width assertion passes on the final run.
  Windows build-script replacement checks pass all 12 cases; native Windows
  compilation is unavailable because the cross-target FPC units are absent.


### Restore real-move Auto Play and its Stop button — 2026-10-30

Commit: `bba007b`.

- Implement Claude's approved restoration for both chess and draughts, as
  confirmed by the user. Auto Play appends real mainline moves at the tip;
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
- Validation: application build, full headless regression and all nine GUI
  suites pass, including draughts variation insertion, snapshot protection,
  ordinary/lossless PGN and save protection. Real Arasan GUI acceptance passes
  122 checks. A failed engine discovery followed by retry also passes; the
  reported intermittent Windows first-launch crash has not been reproduced.

### Matching Windows engine downloads — 2026-10-30

- Download official Windows builds matching the five installed Linux versions
  into `engine1/windows` through `engine5/windows`: Stockfish 19, Koivisto 9.0,
  Arasan 26.1, RubiChess 20240817 and Igel 3.8.0. Include required networks,
  Arasan's book, license notices, CPU guidance and per-engine download/hash records.
- Check ZIP integrity and Windows executable headers; verify published release
  SHA-256 digests where provided. Koivisto and RubiChess have computed hashes;
  their matching releases do not publish GitHub digests.
- Four engines pass UCI handshake, timed scored analysis, legal initial move and
  clean shutdown under Wine 10.0. Stockfish's verified official Windows binary
  exits before uciok under Wine (`std::out_of_range`, `map::at`); native Windows
  execution remains unverified for all five. No Windows installer was run.
- Preserve existing Linux binaries and registrations. Engine directories remain
  local ignored assets; application code and GUI are unchanged.

### Auto Play restoration review candidate — 2026-10-30

- Investigate the user's earlier GWDGUI behaviour: an enabled Stop button and
  real mainline/variation moves. Confirm the current disabled button and typed
  Auto Play PV storage were inherited from the imported 3.4 baseline; older
  toolbar history contains the remembered behaviour. No local 2.3 tag exists.
- Prepare a narrow Stop-button patch in an isolated copy using the existing
  cancellation handler; its GUI suite passes 77 checks. Document a separate
  proposal to restore real moves with per-position PVs/evaluations through
  existing actor and analysis interfaces, for Claude's shared-code review.
- Production Auto Play remains unchanged pending that review. Escape stops the
  current Auto Play loop.

### Mate scores in score history and displayed-position evaluation — 2026-10-30

Commit: `e1a4e8a`.

- Apply the shared score-display candidate approved in Claude's review of
  `93795c2`, including the condition to retain the browsed PV's own score.
- Recognize signed mate scores in the existing history control: positive mates
  reach the configured maximum, negative mates the minimum, and tooltips keep
  the mate text. Both graph/bar modes and linear/logarithmic scales are covered.
- Bind the existing evaluation bar to the displayed node, including root and
  real variations. During engine/annotator PV previews use only that source's
  score; unscored Auto Play previews stay neutral. Forward this to the popout.
- The root/variation bar correction also applies to draughts. GUI layout,
  mainline history, stored scores, game trees, PGN and databases are unchanged.
- Update the manual and extend the existing chess GUI suite with rendering,
  mate endpoints, displayed-node and source-specific PV browsing checks.
- Validation: application build, full headless regression and all nine GUI
  suites pass; chess board/PV/GUI suite passes 716 checks.

### Respect the annotator seconds setting — 2026-10-30

Commit: `f61dec0`.

- Replace indefinite UCI annotation with `go movetime` using the seconds field
  beside Auto Play, through the existing analysis interface. Completed searches
  leave the annotator loaded and retain their final score and PV; changing the
  position or time setting starts another search through the existing GUI.
- Remove the obsolete infinite-search mode and keep finite-search watchdog,
  clocked-game and pondering behaviour. No GUI or shared infrastructure changes.
- Correct the manual and test configured analysis durations, completion beyond
  the watchdog allowance, retained scores/PVs and resumption after Auto Play.
- Validation: application build and full headless regression pass; the UCI
  adapter and GUI suites pass with Arasan v26.1 (91 and 111 checks respectively).

### Ignore local SQLite databases — 2026-10-29

- Add `*.sqlite` to `.gitignore`, including the local `GW.sqlite` database.
  Existing database files remain untouched.

### Score display QA review candidate — 2026-10-29

- Reproduce rejected mate scores and root/variation evaluation-bar mismatches.
  Prepare an isolated, tested shared-display candidate for Claude's review, as
  required by the repository policy. Production display code remains unchanged.
- The candidate maps signed mate scores to the configured endpoints and binds
  the existing bar to the resolved displayed node, preserving original scores,
  mainline history, tree topology and GUI layout. Candidate build, full headless
  regression and all nine GUI suites pass, including six added browsing checks.
- Correct a temporary probe fixture that passed an empty engine PV and caused
  an "engine PV was not recorded" warning. This was a probe error, not a game
  data or engine failure; the corrected probe catches/logs errors without dialogs.

### Indefinite live UCI annotation — 2026-10-29

Commit: `64c5eeb`.

- Correct live UCI annotation to send go infinite and exclude that search from
  the finite-search watchdog. The previous adapter incorrectly applied the
  Auto Play time allowance to live annotation, causing Arasan to stop with
  "UCI search exceeded its finite budget".
- Retain configured movetime for one-shot analysis/Auto Play and the existing
  clock budgets for games. Position changes and cancellation still stop and
  drain bestmove before another search; process-exit and missing-stop failures
  remain errors. Preserve the GUI, shared runner and existing book policy.
- Extend the existing UCI peers and GUI wire checks to cover indefinite analysis,
  survival beyond finite allowances/watchdogs, stop acknowledgement, transitions
  to/from timed searches, finite nonresponse and resumed go infinite after Escape.
  Clarify the analysis-time edit's scope in the manual.
- Validation: application build, full headless regression and all nine GTK GUI
  suites pass. Actual Arasan passes 90 adapter checks (including continued
  analysis beyond the former finite budget) and 110 GUI checks. Range, overflow
  and heap checks pass; clocked-game and pondering regression checks are retained.

### Arasan annotator opening-book replies — 2026-10-29

Commit: `3930073`.

- Reproduce the missing PV with Arasan 26.1 and its saved OwnBook=true setting:
  from the starting position it returns a book bestmove with no scored PV.
- In the existing UCI adapter, temporarily disable an advertised OwnBook check
  option for annotation and one-shot analysis/Auto Play. Restore the saved value
  or advertised default when switching to clocked game mode. Do not alter saved
  preferences, GUI layout or shared engine/analysis infrastructure.
- Add a book-only UCI peer regression covering annotation, game-mode restoration
  for saved true/false and an unsaved default, return to one-shot analysis, mixed
  option-name case and unchanged option-file contents. Document the runtime policy.
- Validation: real Arasan passes 83 adapter checks and 110 GUI checks. Application
  build, full headless regression, all nine GUI suites and both tournament suites
  pass. The database font-geometry assertion needed an isolated retry (127 checks
  passed); no database code changes are included in this fix.

### Chess Auto Play — 2026-10-29

Commit: `08fce14`.

- Enable the existing Auto Play button for stopped chess games with a UCI
  annotator. Reuse timed annotator searches, search references, PV browsing,
  Escape cancellation and typed Auto Play PV storage; keep the GUI layout.
- Apply Claude's reviewed rules seam in the existing coordinator. Seed one
  variant rules object with the root-to-source-node path (including variations),
  then feed accepted preview moves. Check outcomes before the first request and
  each next request, including mate, stalemate, material and automatic/claimable
  draws. Report the stop reason in the existing annotator log; retain the played
  tree and game result.
- Follow the user's chess-only policy: the GUI profile enables outcome stopping
  for chess and leaves draughts Auto Play behavior unchanged. Chess MCTS remains
  disabled; clocks, running games, tournaments and rules implementations are
  unchanged.
- Verify the existing lossless PGN envelope already retains root/node Auto Play
  PVs. Ordinary file exports omit analysis PVs, as before. Both database storage
  policies preserve lossless PV data and index only the played mainline.
- Extend coordinator and UCI GUI checks with historical variation/repetition
  paths, terminal starts, a mating preview move, cancellation of live analysis,
  timed one-shot replies, preview-board display, late replies after Escape and
  resumed analysis. Document the stopping and export policies in the manual.
- Validation: application build, full headless regression, all nine GTK GUI
  suites and both tournament suites pass. The UCI GUI suite passes 76 checks;
  its optional Stockfish run passes 110, including Auto Play mate and terminal
  material cases. PGN checks pass 139 assertions. Focused coordinator checks pass
  with range/overflow/heap checks, and existing draughts Auto Play/Hub tests pass.

### Legal SAN aliases and compatible PGN storage (P14/P16) — 2026-10-29

Commit: `4ac129c`.

- Implement Claude's approved compatibility policy through the existing chess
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
- Pin a separate raw 100,000-game Lichess corpus alongside the original prepared
  benchmark. Document supported spellings, warning behavior and schema policy in
  the manual; the application still has no Python dependency.
- Validation: full headless regression, all nine GTK GUI suites, both tournament
  suites and application build pass. The alias oracle covers 1,075,439 spellings
  over 967 positions; python-chess agrees on 6,143 positions / 180,183 legal moves
  and 80 PGN games / 3,650 nodes. A real schema-7 fixture made by the previous
  executable retains its rows, hashes, text, keys and metadata; the fixture's new
  legacy write remains a duplicate in that executable. Schema-8 aliases deduplicate while changes
  to tags/comments/NAGs/branches remain distinct. Draughts database rendering
  matches the baseline at default/minimum sizes.
- Full fresh schema-8 imports pass the reference performance/memory gates:
  prepared 100k at 312.52 games/sec and 424.59 MiB; raw 100k at 307.55 games/sec
  and 423.09 MiB. Both import all games without duplicates/errors. Raw input has
  80,187 normalized games, each warned once; the prepared corpus remains intact.
  Record provenance, raw measurements and database integrity/count verification
  in the benchmark directory.

### Font-aware database FEN width (U20) — 2026-10-29

Commit: `7cf4f40`.

- Measure a representative long chess FEN with the edit field's actual font once
  handles exist, with padding and a 440-pixel minimum. Size the existing window
  as needed to retain room for the continuation columns; no controls are added.
- Keep draughts geometry unchanged. Extend the existing GUI check with a larger
  edit font so coverage tests the measured fit rather than a particular font.
- Validation: focused database GUI suite passes all 127 checks, including larger
  fonts and retained continuation-column space. Pending sizing callbacks are
  removed when the window is destroyed.

### Chess import logging (D9) — 2026-10-29

Commit: `6edae32`.

- Log and count the failing chess record before propagating a fatal import error,
  matching the existing draughts failure behavior. Keep syntax/hash conflicts
  recoverable per game and SQL/I/O failures fatal with existing rollback/recovery.
- Use PGN labels and duplicate-record delimiters. Add game number, ending source
  byte offset and source size to chess error/warning/duplicate entries; parser
  line/column values remain relative to the game. Draughts log content is retained.
- Extend recovery tests with fatal-error and duplicate logs and verify that a
  recoverable syntax error reports the correct record and is counted once.
- Clarify that the measured import speed gate applies to the documented Ryzen
  reference host, rather than promising the same throughput on other hardware.
- Validation: application build, full headless regression and all nine GTK GUI
  suites pass, including 125 database GUI checks. Draughts rendering matches the
  baseline at default/minimum sizes. P14/P16 schema/identity changes await review.

### Database stale-result display (U19) — 2026-10-29

Commit: `4f40d5a`.

- Clear old continuations after a successful database Open/Create, when the
  search board changes, after accepted setup and before import. Rendering stale
  moves can no longer turn a successful database switch into an apparent failure.
- Display an illegal stored chess continuation as its raw move with `(?)`;
  retain the existing legality guard so it cannot execute. Keep the existing
  controls, queries, scratch position and game-loading behavior.
- Validation: application build and all 125 database GUI checks pass, including
  Open/Create after a changed board and invalid stored-move display/activation.

### PGN collection recovery (P15) — 2026-10-29

Commit: `15c9443`.

- Use the existing browser's column-one tag-prefix recovery boundary for streaming
  imports too. A broken comment or variation rejects its own game instead of
  silently merging or swallowing subsequent games. Indent literal tag-like
  lines inside multiline comments; document this collection recovery policy.
- Add malformed-comment/variation fixtures and check recovered game names and
  exact moves in scanner and database tests. Parser checks and import recovery
  checks pass; later valid games survive and no malformed game is stored.

### Database continuation browsing — 2026-10-29

Commit: `216bdc4`.

- Connect continuation-row double-clicks to the existing position adapter,
  miniboard/FEN update and position search. Use the stored canonical move while
  preserving SAN presentation for chess. Support chess and draughts through the
  same handler, without changing the window layout or main game tree.
- Associate results with the complete FEN of a successful search. Ignore stale
  results after FEN/setup changes, database replacement/import or failed searches;
  ignore header/empty rows and activation during search/import. Hit-test the
  clicked cell instead of trusting the grid's retained selection.
- Document opening exploration and the existing main-board follow behavior in
  the manual. Test chained moves, matching games, terminal positions, special
  chess moves, stale/busy/error cases, canonical move routing, draughts browsing
  and unchanged main-game nodes/annotations in the existing database GUI suite.
- Validation: application build, full headless regression and all nine GTK GUI
  suites pass, including 119 database GUI checks with no memory leaks. Draughts
  database images still match the baseline at default/minimum sizes.

### Database continuation browsing proposal — 2026-10-29

Commit: `93fdf9e`.

- Prepare the requested double-click continuation browsing for Claude's review:
  play the stored canonical move through the existing position interface, update
  the database miniboard/FEN and reuse the current search flow. Preserve the
  existing game-grid selection and main game tree.
- Include stale-result and busy-state guards, both game adapters, special moves
  and unchanged-layout validation. Proposal only; shared behavior awaits review
  under the repository's existing constraints. No production code changed.

### Database FEN column width — 2026-10-29

Commit: `c69b62a`.

- Widen the chess database window's miniboard/FEN column from 220 to 440 pixels
  so the complete starting FEN is visible at the default window size. Retain
  the existing controls, window size and database behavior; draughts keeps its
  previous width.
- Adjust the existing GUI layout check for this requested difference; verify
  that the full starting FEN fits and the continuation grid retains room for its
  columns. Application build and focused database GUI checks pass.

### Chess database GUI integration — 2026-10-29

Commit: `e52f274`.

- Enable the chess database actions after the measured import and cross-format /
  recovery gates pass. Reuse the existing database window, board factory,
  position setup, filters, sorting, modal import progress and worker lifecycle;
  preserve all control geometry. Chess labels/files use PGN and continuations
  display SAN while stored moves remain UCI.
- Wire database selection into the existing validated file-game selection path,
  retaining full comments/variations and Save / Discard / Cancel protection.
  Automatic search follows the displayed chess position without changing the tree.
- Document the chess schema boundary, metadata, import identity, mainline indexing,
  occurrence counts and distinct-game list in the existing manual.
- Validation: application build, full headless regression, all nine GTK GUI suites
  and both tournament suites pass. The chess database GUI checks cover create,
  import, search, SAN, setup, real main-window selection, automatic search and
  cancelled/failed saves. Draughts database rendering matches the previous commit
  pixel-for-pixel at default and minimum window sizes. Native Windows execution
  was not tested.

### Reviewed chess database storage and import — 2026-10-29

Commit: `3d14d17`.

- Extend the existing database importer, SQL queries, worker and recovery shell
  with the approved PGN boundary; retain the draughts defaults and schema 6.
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
- Validation: chess model, worker and injected-failure/cancellation checks pass;
  legacy database suites and full headless regression pass. Test hand-calculated
  occurrence/WDL counts, repeated and terminal positions, transpositions,
  castling/en-passant/counter identity, duplicate conflict handling, annotations,
  typed metadata and byte-preserving cross-format rejection.
- Full fresh import of 100,000 real games / 9,170,786 position rows completes in
  319.091 seconds: 313.39 games/sec, zero errors and 434,944 KiB peak RSS. Both
  reviewed gates (250 games/sec; 512 MiB) pass. Summary counts and indexes verify;
  zero orphan rows. All 3,865 opening-catalogue records import, covering 500 ECO
  codes. Raw measurements and reproduction instructions are in testdata/benchmarks.
- Keep the chess GUI feature gate for the following integration commit.

### Reviewed PGN database-output milestone (F4) — 2026-10-29

Commit: `1d137d8`.

- Extend the existing PGN scanner with per-game callbacks and 64 KiB progress /
  cancellation checks, retaining browser collection/recovery behavior. Streaming
  retains one record, reports oversized games without loading them, and avoids
  guessed boundaries inside comments, strings and variations.
- Add a database-output mode to the existing recursive PGN grammar: validate
  once, preserve complete token-based PGN/tags/comments/NAGs/RAVs, and emit UCI
  mainline moves plus initial-through-terminal position keys. Construct no game
  tree or typed annotation model. Reuse the renderer's extracted tag quoting.
- Add 2,903 focused checks, an independent PGN-output oracle, a benchmark runner
  and reproducible CC0 full-game corpus preparation/provenance. The 100k-game
  corpus averages 90.7 plies and contains 7,642 annotated games.
- Validation: application builds, full headless regression and all eight GTK
  suites pass. The independent output oracle passes 80 games / 3,650 nodes.
- Measure 100,000 games / 9,070,786 plies before SQLite in 213.259 seconds:
  468.91 games/sec and 2,848 KiB peak RSS. A scanner-only million-record run peaks
  at 2,316 KiB. Record raw results in testdata/benchmarks. These are parser-stage
  results, not database import throughput.
- Choose the reviewed F4 alternative of a 250 games/sec end-to-end import gate;
  defer a move-generator rewrite. Follow the requested parser-first sequence:
  database schema/adapters/GUI integration remain next, with gfDatabase disabled
  until full-import performance and cross-format/recovery acceptance pass.

### Reviewed FEN error wording (U18) — 2026-10-29

Commit: `26428dd`.

- Raise the specific reason from the chess FEN validator, allowing existing
  callers to supply their single "Invalid FEN:" prefix. Draughts wording and
  accepted chess positions are unchanged.
- Validation: application builds, full headless regression and all eight GTK
  GUI suites pass, including the 460 rules checks and 207 setup checks.

### Chess SAN parsing and revised database design — 2026-10-29

Commit: `a158e9e`.

- Filter legal SAN candidates by piece and destination before using the existing
  formatter for final matching. Skip check/mate suffix calculation when input
  omits it; keep coordinate moves, castling, promotions and disambiguation rules.
- Add a reference-formatting equivalence check covering 319,542 spellings across
  967 positions, including special moves, malformed input and suffixes. An
  independent PGN oracle passes 80 games / 3,650 annotated variation nodes.
- Validation: application builds, full headless regression passes, and all 3,865
  downloaded opening records validate through the existing PGN/rules adapter.
- On the existing 200-ply / 676-node annotated fixture, three paired optimized
  builds measured median validate/replay times of 574 ms before and 462 ms after.
  This is a PGN parsing improvement, not the database import acceptance result.
- Revise the database proposal for review: P13 hashes in the existing two integer
  key columns; U17 Date/ECO/Elo metadata; F3 a single-pass mode of the existing
  parser without per-game trees, a fixed 100k full-game benchmark and a measured
  500 games/sec gate. Preserve C4/C5 recovery and the existing GUI/infrastructure.
  Shared database implementation awaits review; chess gfDatabase stays disabled.
- Correct the port-status snapshot: C5 is already fixed in cf76b39; the pending
  SAN optimization was not R1. FEN diagnostics were implemented separately below.

### Chess FEN diagnostics (R1) — 2026-10-29

Commit: `11789a0`.

- Explain rejected chess FENs at the existing validator's call sites: placement,
  king counts, side, castling, en passant, counters and piece limits. Retain the
  EConvertError exception, validation rules and transactional position updates.
  Existing callers display the reason without GUI or shared-core changes.
- Add 39 diagnostic cases, including both colours and failed-load preservation
  of the current position and legal-move cache; focused rules checks pass (460).
- Validation: application builds, full headless regression passes, and the
  existing GTK setup/preferences suite passes all 207 checks.

### Reviewed database crash recovery (C5) — 2026-10-29

Commit: `cf76b39`.

- Allow SQLite to recover a hot rollback journal during database preflight,
  as approved in review. Schema inspection still executes queries only, before
  closing the current database or running migrations, and rolls back afterward.
- Add an interrupted-writer child-process regression: verify a hot journal is
  present, reopen successfully, and confirm all uncommitted game rows disappear.
  Retain the foreign-file byte-preservation/current-database checks.
- Validation: application builds and the full headless regression suite passes
  on an isolated copy excluding the pending chess parsing optimization. The
  new recovery test fails with the previous read-only flag and passes with this
  fix. Database recovery, worker, import-performance and source-audit checks pass.

### Chess opening database test collection — 2026-10-29

Commit: `5eeb693`.

- Download the CC0 Lichess opening catalogue at commit
  `e76b8b4ec5c8aeeba41dac6caf4a60b938f652db` into `testdata/openings`.
  Include its five original tables, licence, provenance and checksums, plus a
  reproducible PGN conversion containing 3,865 named lines across A00–E99.
- Validate every PGN entry through the existing chess reader/rules interfaces
  and independently with python-chess: 37,700 legal plies. All results are
  unfinished; repeated positions and transpositions are intentional.

### Database preflight protection (C4) — 2026-10-29

Commit: `7fb1e72` (also the swatch-caption fix below).

- Inspect existing databases through a separate connection before closing the
  current database or running migrations. Reject foreign schemas without
  modifying their bytes; retain supported draughts upgrades and explicit creation.
- Add a focused foreign-file/current-connection preservation check.

### Score-history swatch captions — 2026-10-29

- Clear the score-history swatch panel captions after assigning their control
  names, so the colour squares display no text. Preserve their size and colours.

### Chess database design review — 2026-10-29

- Prepare a proposal against `a48eb28` for Claude: reuse the existing database
  window, SQLite/import worker, queries and recovery machinery, with explicit
  chess schema/format boundaries, exact position keys, existing PGN adapters
  and preserved GUI layout. Retain the legacy draughts schema and behavior.
- Record intermittent setup repaint QA separately. An isolated input/paint
  probe did not reproduce the delay; no speculative application fix added.
- Capture the exact Clear/black-pawn/a7/b7 reproduction and delayed visible FEN
  observation. Native mouse probes also remain inconclusive; keep the issue open.
- User confirms the delay occurs through RustDesk and not locally on the laptop;
  classify it as remote-session-specific without changing application behavior.
- Documentation only; shared database and additional repaint changes await review.

### Reviewed chess setup and score-history preferences — 2026-10-29

Commit: `abf927e`.

- Implement the approved position setup adapters in the existing dialog and
  enable chess setup. Keep its outer layout and draughts palette, and fit twelve
  chess pieces into the existing palette region. Reuse board geometry, artwork,
  preferences, FEN validation and standalone acceptance/replacement paths.
- Keep incomplete chess drafts outside the playable-position interface. U14:
  retain castling rights still supported by home-square kings/rooks; never add
  rights through placement. Clear en passant on placement or side changes and
  reset the halfmove counter on placement while retaining the fullmove number.
- U15: keep the setup window, draft and text when replacement is cancelled or
  saving fails. U16: consume typed FEN on explicit Paste FEN/Apply only; prompt
  once, defaulting to Cancel, before board edits discard pending typed text.
  Keep the inherited draughts FEN behavior and database setup callback behavior.
- Add the approved Score history Preferences tab using the existing colour
  chooser, swatches, Save, Close and global Defaults. Persist eight colour roles
  with legacy-compatible defaults; update embedded and popout graphs immediately
  outside the score-signature cache. Score interpretation and data are unchanged.
- Apply the reviewed PV Escape key-preview fix while preserving Auto Play's
  stop-first priority. T4: restore Clear pairing confirmation for chess results
  by passing the profile format to the existing parser.
- Update the manual for setup metadata, cancellation, orientation, FEN edits,
  colour preferences and PV Escape. Detailed chess FEN diagnostic messages (R1)
  remain a separate approval item; the authoritative validator is unchanged.
- Validation: application builds; full headless regression, all eight GTK GUI
  suites and both tournament suites pass (101 chess tournament checks). The 199
  focused setup/preferences checks cover
  incomplete drafts, minimum/scaled palettes, cancellation/failed saves,
  persistence and unchanged-score colour delivery, plus PV Escape through LCL
  application/form key dispatch. Baseline comparisons verify pixel-identical
  draughts setup at default/minimum sizes, default line/bar graphs and chess
  boards (eight bitmap fixtures).

### Score-history colour preferences design review — 2026-10-29

- Prepare the requested Preferences tab for Claude's review: reuse existing
  colour pickers and Save/Cancel/Defaults for score sources, missing-score marks
  and the selected-ply marker. Preserve default colours and deliver changes to
  both score-history views without changing score data or parsing.
- Proposal only; shared preferences/rendering changes await review as required
  by AGENTS.md.

### Score-history colour key — 2026-10-29

- Add the playing-engine and annotator colour key to the manual, including
  missing-score marks, paired bar order and the selected-ply indicator.

### Chess position setup design review — 2026-10-29

- Prepare a proposal against `a410a3d` for Claude: reuse the existing position
  setup form and acceptance path, preserve its outer layout, and fit a chess
  palette into the existing region. Propose dialog-local draft adapters,
  strict FEN validation, explicit metadata/text-editing policies and a narrow
  shared rendering seam for incomplete chess setups.
- Record the reported PV Escape problem separately for review: main-form key
  preview appears to consume Escape before the focused PV memo can unlock
  updates. Propose a focused routing fix and native key-dispatch regression.
- Documentation only; no application behavior or GUI changes in this step.

### Reviewed chess engine tournaments — 2026-10-29

Commit: `433b035`.

- Implement Claude's approved tournament integration using the existing dialog,
  pairings, scheduler, game runner, clocks, reservations, standings and recovery
  paths. Enable the existing tournament action for chess, with UCI participants,
  chess FEN/clock defaults and validated settings; preserve the GUI layout.
- T2: parse results by file format. Chess displays 1/0.5/0 and scaled SB values,
  including quarter points, while preserving internal scoring, pairing and
  tie-break arithmetic and the exact legacy draughts result set.
- D5: force tournament pondering off at runtime through the approved setup flag
  and engine hook, without changing saved options or ordinary games. D8: log
  ponder-miss acknowledgements distinctly from actual early ponder completions.
- Publish PGN through the existing capture and ownership/recovery pipeline.
  Preserve comments, variations, manual-result provenance and attempt history.
  P12: retain Seven Tag Roster order and the game's start date. Store explicit
  chess/PGN metadata in version 3; retain existing JSON keys and reject
  cross-variant loads before changing the dialog. Legacy draughts stays version 2.
- D6: warn about tournament participants sharing an executable/options file.
  Document that limitation, CPU/hash contention, the single opening FEN, inherited
  Swiss BYE/tie-break conventions and unfinished `*` results after engine errors.
  Per-registration options and opening-file support remain separate work.
- Validate numeric/FEN settings before pairing, saving and starting; pause new
  scheduling on an invalid concurrency edit while active games finish. Busy
  participants show a temporary waiting reason in the existing row column.
- Validation: application build, full headless regression, all seven existing
  GTK GUI suites and legacy tournament preservation checks pass. New checks cover
  chess results/pairings/records/storage (42 checks), concurrent games, Swiss advancement,
  Stop/crash handling, manual results, rescheduling, runtime ponder-off and PGN
  preservation, including a Stockfish 19/Arasan 26.1 double round robin (123 GUI
  checks). Independent python-chess checks verify PGN roster/date, result,
  comments, variations and clock annotations.

### Tournament start failure review (T1) — 2026-10-29

Commit: `ce8a78d`.

- Apply Claude review 909d6ce's standalone fix before chess tournament changes.
  Check executable availability and contain throwing or rejected start callbacks
  in the existing scheduler. Persist/log one unfinished row reason and allow
  independent rows to continue; timer ticks do not repeatedly retry failures.
- Validation: application compiles and the existing tournament preservation
  suite passes, including missing executables, throwing/nil callbacks and
  repeated ticks. GUI layout and game/engine infrastructure remain unchanged.

### Chess engine tournament design review — 2026-10-29

- Prepare a proposal against `909d6ce` for Claude's review. Reuse the existing
  tournament dialog, pairings, scheduler, standings, game runner, clocks, engine
  factory, reservations, records and recovery paths while preserving GUI layout.
- Identify proposed shared boundaries for profile defaults/validation, chess
  result display, PGN capture/publication, versioned storage and tournament-only
  runtime ponder-off policy. Include compatibility and failure/recovery tests.
- Documentation only; no application code or GUI behaviour changed.

### Reviewed UCI pondering and annotator information — 2026-10-28

Commit: `481aa77`.

- Implement the approved UCI pondering design and M4/M5/D5 through the existing
  engine adapter, game orchestrator, clocks, snapshots and process worker.
  Enable only a saved true Ponder check option in game sessions; discovery and
  analysis keep it off without overwriting the saved choice. INI editing remains.
- Start background work only after move acceptance. Match full root/history and
  the engine's own clock fields for ponderhit; ignore stale opponent clock fields.
  On a miss, stop/fence the predicted search before searching the actual position.
  Charge reconciliation to the real turn and retain its original total deadline.
- M4: retain a legal early ponder bestmove, return it on a hit without ponderhit,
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
- Validation: application build, full headless regression and all seven GTK GUI
  suites pass. Checked deterministic pondering tests cover hit/miss, early output,
  both colours, periods, history/clock mismatches, >64 KiB idle output, faults,
  Stop during hit/miss, analysis transitions and idle shutdown without leaks.
  Real Stockfish 19, Arasan 26.1, RubiChess 20240817 and Igel 3.8.0 pondering
  games exercise actual hits/misses without protocol failures. The GUI tests
  verify saved opt-in and the annotator header's values, navigation and clearing.
  Final checked runs pass 160 deterministic pondering checks / 165 with Stockfish
  and 86 focused GUI checks. Miss-stop waits are bounded by the real deadline;
  deadline expiry and cancellation during reconciliation are covered explicitly.

### Reviewed pondering infrastructure — 2026-10-28

Commit: `267d14c`.

- Apply the shared seams approved in Claude review b833e78: one default-no-op
  accepted-move notification and a reused side-specific clock-record builder.
  Notify only the mover after accepted nonterminal moves without a stop request.
- Add an optional owner-thread idle callback to the existing process worker.
  Preserve the infinite-wait path for Hub/DXP; add no process reader or worker.
  Leave platform-process reads unchanged, as requested in the review.
- Validation: application build, full headless regression suite and all seven
  GTK GUI suites pass with the integration. Existing Hub worker and clocked
  command streams remain byte-identical to their recorded baselines.

### Local UCI engine installation — 2026-10-28

- Install Stockfish 19, Koivisto 9.0, Arasan 26.1, RubiChess 20240817 and
  Igel 3.8.0 in engine1 through engine5 and register them using the existing
  registry API. Keep executables, networks and machine-specific configuration
  locally ignored. Record official sources, licenses and SHA-256 checksums.
- Use official Linux releases for the first four; build Igel from its release
  source/network. Its benchmark matches the reference 2325568 nodes. Configure
  one thread and 64 MB hash per engine; pondering remains disabled.
- Validation: all five initialize, analyze and play legal clocked moves as both
  colours through the existing UCI adapter/orchestrator. Registry save/reload
  and executable checks pass; the checked harness reports no memory leaks.
  No application source or GUI changes.

### UCI pondering design review — 2026-10-28

- Prepare a proposal against `b833e78` for Claude to review before implementation.
  Reuse the existing engine, game, clock and process infrastructure and preserve
  GUI layout. Explicitly identify the accepted-move notification, idle worker
  servicing and bounded process-read extensions requiring shared-code approval.
- Specify opt-in configuration, legal predictions, hit/miss completion fences,
  clock attribution, speculative-output isolation, failure handling and tests.
  No production code or GUI behaviour changed in this proposal step.

### Reviewed clocked UCI games — 2026-10-28

Commit: `62b20b9`.

- Apply Claude review bc177c4 through the existing New game dialog, game runner,
  orchestrator, clocks, snapshots, actors, engine factory and process worker.
  Preserve GUI layout; no replacement game loop, clock, tree or process manager.
- Add a complete two-sided clock value with a default bridge to the existing
  single-side virtual method. Hub/DXP remain on their existing protocol paths.
  Independently record a clocked Hub go-think trace against bc177c4; old and new
  API paths match its exact bytes, alongside the original worker trace.
- Extend UCI with explicit game/analysis context, both clocks/increments and
  moves-to-go, fresh-clock validation, mode-aware deadlines and AnalyseMode.
  Keep finite analysis, exact primary PV tuples, option persistence and INI editing.
  Remove duplicate first-game ucinewgame (D4). Retain live search-info updates
  when the existing game runner hides raw stdout.
- M1: distinguish real deadline expiry from cancellation/process failure. Guard
  both orchestrator return and exception paths before timeout adjudication.
  Stop retains * and charges elapsed engine time without accepting a move.
  M2: a crash/protocol failure stops with an explicit error and unfinished *;
  it is not awarded as a time loss.
- M3: use one available-time policy for moves, engine deadlines and idle-human
  expiry, retaining the inherited increment/period semantics. Adjudicate terminal
  starting positions with existing rules. Add view-only snapshot clock anchors
  and update existing labels through the existing GUI timer, including quiet
  engines; U12 uses the runner's anchor with no new orchestrator event.
- U13: supply chess 5+3 sudden-death defaults through the GUI profile. Validate
  FEN, numeric fields, player kinds and engine definitions through one shared
  setup path before creating a game; keep invalid dialogs open. Enable only
  gfNewGame; pondering, Auto Play, setup, tournaments and databases stay guarded.
- Validation: application compiles; full headless regression and all seven GTK GUI
  suites pass. New game tests pass 69 deterministic checks / 73 with Stockfish 16;
  expanded UCI GUI tests pass 54 deterministic checks / 80 with Stockfish. Cover
  both colours, period transitions, custom roots, promotion, Stop, idle flags,
  crash policy, quiet clocks, live PVs, reservations, two engines and PGN reload.
  Checked UCI game/GUI runs report no unfreed heap blocks.


### PGN recovery and actor validation cache review — 2026-10-28

Commit: `d7bc078`.

- Fix P11: require a real tag-line prefix for damaged-game recovery; keep column-1
  embedded commands inside comments. Indent bracket/percent comment continuation
  lines on export and cover raw wrapped comments plus ZGUI's own round trip.
- Implement the approved F1(b)/G2 one-position actor cache. Key it by node identity
  and structural generation; annotation-only mutations retain the entry. Fall
  back to existing replay on a miss and invalidate on rebuild/header/topology
  changes. No validation bypass or alternate import/tree model.
- Validation: 123 PGN checks pass with range/overflow/heap checks; full headless
  regression passes. An optimized 137.1 MB listing takes 484 ms; validation plus
  replay of the 200-ply / 676-node fixture takes 608 ms. Append/store/append
  replay-count regression confirms annotations do not defeat the cache.


### Clocked UCI games proposal — 2026-10-28

- Prepare a local proposal for Claude against bc177c4, reusing the existing game
  runner, orchestrator, clocks, engine worker, snapshots and New game dialog.
- Request review of the two-sided clock contract, UCI game/analysis contexts,
  cancellation classification, idle-human expiry, initial outcomes, clock display
  anchors and existing-dialog/profile bindings. Preserve GUI layout and defer
  pondering, Auto Play, tournaments, databases and position setup.
- Documentation only; no production changes or compile/test run in this step.


### Reviewed UCI configuration and analysis — 2026-10-28

Commit: `76ea792`.

- Apply Claude review c0493e3 with D1–D3 through the existing engine factory,
  extracted process worker, analysis runner, coordinator, tree and GUI. No new
  game, clock, tournament, database, navigation or analysis controller.
- Add the UCI protocol adapter: handshake/readiness, advertised options, new-game
  notification, root FEN plus played moves, finite analysis and bestmove/stop
  fences. A missing completion or known protocol violation makes the session
  unusable; cancellation interrupts discovery and shutdown waits.
- D1: publish coherent exact primary PV/score/depth/time tuples only. Keep the
  last exact tuple on bounds/secondary lines; validate legal PV prefixes and
  normalize pawn/mate scores to White. Unchanged-PV score/depth updates reach
  the existing tree, PV views and score history without becoming played moves.
- D2: match saved option names without regard to case and send advertised spelling.
  Retain separate UCI JSON settings, defaults/ranges/choices, custom identities
  and INI editing; preserve Hub/DXP settings and ordinals. Discover options and
  invoke buttons on the existing engine worker, with timer-delivered UI updates
  and Cancel. Buttons are one-shot and never replayed on launch.
- Keep existing widget bounds and layout. Enable the existing chess engine editor
  and annotator; filter the analysis picker by profile. Keep clocked games,
  pondering, Auto Play, Hub MCTS, setup, tournaments and databases disabled.
- D3 extraction was committed and verified independently before UCI implementation.
  The final Hub wire trace still matches the pre-extraction fixture.
- Validation: application compiles; full headless and all seven GTK GUI suites
  pass, including preserved layout/Hub lifecycle checks. UCI range/overflow/heap
  checks pass (59 fake/registry checks, 62 including Stockfish 16). The UCI GUI
  checks pass (29 deterministic checks, 34 including real Stockfish initial and
  custom Black-root analysis). No unfreed heap blocks in the UCI checks.


### Reviewed Hub worker extraction (D3) — 2026-10-28

Commit: `35113f8`.

- Extract Hub's existing process worker, command completion, line framing,
  bounded reply queue, launch preparation and shutdown into a neutral helper
  owned by the existing engine. Preserve Hub inheritance and protocol policy.
- Record the pre-extraction wire stream and retain an exact regression fixture
  for launch, analysis, navigation/stop, MCTS and quit. No UCI code in this commit.
- Validation: recorded wire bytes match; full headless and all six GUI suites
  pass, including Hub fences, analyzer shutdown/position and process isolation.
  Application compiles; range/overflow/heap-checked wire test passes.

### PGN review follow-up — 2026-10-28

Commit: `a0a925b`.

- P8: recover collection entries at a fresh tag line after movetext, including
  unclosed comments/variations and missing results; keep later games reachable.
- F2: index byte offsets and decode only header prefixes, without copying or
  converting every movetext byte. Keep per-game validation deferred.
- F1: reuse successful validation of identical entry bytes for replay; changed
  bytes still require a new candidate. The proposed shared actor cache awaits
  a separate review and is not implemented here.
- P9/P10/U11: retain evaluation depth, document evaluation-source and comment-order
  normalization, and show traditional NAG symbols on screen while files keep $n.
- C3: remove tracked references to ignored design-document paths.
- Validation: 110 PGN checks pass with range/overflow/heap checking; application
  compiles. Listing 137.1 MB / 20,000 entries takes 445 ms; validation plus cached
  replay of 200 plies / 676 nodes takes 2,000 ms in an optimized build.

### UCI integration proposal — 2026-10-28

Approved with D1–D3 in Claude review c0493e3; implementation follows separately.

- Inspect the existing engine factory, Hub process worker, analysis runner,
  configuration editor and GUI composition policy. Prepare a local review
  proposal for UCI configuration and analysis through those existing components.
- Specify the shared extractions and interfaces needing review, protocol stop
  fences, coherent PV/score publication, option persistence, retained INI editing,
  unchanged GUI layout and staged capability guards. Include fake-engine and
  Stockfish acceptance tests; leave game running and pondering for later steps.
- Documentation only; no production changes, compilation or test run in this step.

### Reviewed PGN integration — 2026-10-28

Commit: `435d6de`.

- Apply Claude's approved proposal with G1/P2–P7/U9 changes: preserve existing
  tree/actor, notation traversal, file browser and atomic append/save workflow.
- Add owned header-tag arrays, typed NAGs and leading comments. Merge repeated
  variations and their annotations with warnings; keep one child per move (G1).
  Import comments literally through typed node data, never free-text draughts
  score recognition (P3).
- Read and write PGN with legal SAN, custom FENs, nested variations, all results,
  unknown tags, escaped strings and UTF-8. Convert CP1252 with a warning (P5).
  Reject null moves clearly; accept e.p. only after en passant (P7).
- Add standard evaluation/clock/elapsed-time commands without projection prose;
  keep unknown commands literal. Offer an API option for lossless typed metadata,
  preserving PV/depth without turning analysis into variations (P2).
- Validate in a temporary existing tree, then replay immutable text through the
  displayed actor before one refresh (P4). Invalid input preserves tree identity.
  A checked 200-ply two-pass import takes about four seconds with debug checks.
- Reuse the existing multi-game browser and deferred selection, with a 16 MiB
  per-game limit. Supply file capabilities, reader/export policy, board factory
  and click policy through a GUI composition profile (U9); enable PGN Open/Save
  while keeping the existing layout and other pending chess features disabled.
- Use the Seven Tag Roster, matching termination result, paired SetUp/FEN tags,
  numeric NAGs and token-boundary wrapping near column 80 (P6). Indivisible
  comments/tokens may exceed that width; their literal text is preserved.
- Extend headless and existing GUI tests for round trips, literal annotations,
  metadata isolation, malformed imports, deferred collections, save/append,
  replacement/close cancellation and failed saves. Reuse the existing standalone
  display transition; cancelled saves retain the browsed position and view.
  Update README and manual.
- Validation: application compilation, full headless regression and all six GUI
  suites pass (691 chess GUI checks). The 96 PGN adapter checks also pass with
  range/overflow/heap checks and zero unfreed blocks. Independent python-chess
  comparison matches 80 games / 3,650 nodes, including SAN, headers, comments,
  NAGs, variations, evaluations and clocks.

### PGN adapter foundation — 2026-10-28

Commit: `d082285`.

- Start the chess PGN file adapter with an independent text scanner for tags,
  comments, move symbols/numbers, NAGs, variations and results. Retain UTF-8,
  report source locations and bound token sizes. This is syntax scanning;
  semantic game parsing and GUI Open/Save are not enabled yet.
- Add 1,193 scanner checks to the normal regression suite, including escaped
  strings, line endings, traditional annotations, malformed input and bounded
  progress. The standalone suite also passes range/overflow and heap checks.
- Prepare the local PGN proposal (review d082285) for Claude: extend existing
  metadata/actor seams, notation export, file browser and GUI policy (U9).
  Shared production code remains unchanged in this step, pending that review.
- Validation: full headless regression sweep, source audit, build-info/archive
  checks and application compilation pass.

### Review fix U10 — 2026-10-28

Commit: `bf35f0a`.

- U10: add an optional Cancel-default setting to the existing confirmation
  dialog. Chess discard prompts select and initially focus Cancel, so Enter
  keeps the exploration; explicit Discard remains available. Existing save
  and OK prompts retain their accept-button default.
- Clarify the question as “Discard the current board and its moves?” to cover
  custom root FENs as well as explored moves.
- Test actual modal dialogs and their default/focused buttons, both discard
  entry points, explicit discard, and unchanged legacy save/OK defaults.
- Validation: all six GUI suites pass (673 chess checks, range/overflow
  checking, zero unfreed heap blocks), plus application build and source audit.

### Review fixes U7 and U8 — 2026-10-28

Commit: `202e173`.

- U7: reuse the existing confirmation dialog to ask Discard / Cancel before
  replacing or closing a chess exploration. Protect moves, variations and
  custom FEN roots without offering unavailable PDN saving. Cancel leaves the
  tree, node identities, navigation selection and displayed position intact;
  an untouched standard board does not prompt. Draughts save prompts remain.
- U8: choose black or white chess-coordinate text from the actual square
  background, preserving layout and improving contrast with custom themes.
- Extend GUI tests for cancellation, explicit discard, invalid replacement,
  custom roots and rendered coordinate contrast in both orientations.
- Validation: application build, all six GUI suites (647 chess checks with
  range/overflow checking and zero unfreed heap blocks), manual document checks
  and the source audit pass. Existing draughts save/close tests remain intact.
- U9 remains deferred to PGN integration, as agreed with Claude's review.

### Select standalone chess exploration — 2026-10-28

Commit: `236c904`.

- C1: explicitly select chess in `zgui.lpr` before form creation, retaining the
  selected variant until all forms/views are destroyed. ZGUI opens an 8×8 board
  with the existing GUI layout, board/list input, promotions, FEN and navigation.
- Document working exploration features and the disabled pending chess adapters
  in README and the manual. State that exploration is not yet saved as games.
- Add the chess GUI suite to the standard GUI runner; retain all five existing
  draughts suites. Record the original vector artwork's GPLv3 licence.
- Validation: application compilation/startup smoke test, full headless suite,
  all six GTK GUI suites, and eight nonblank reference bitmap comparisons pass.
  The 534-check chess GUI suite also passes range/overflow checking with zero
  unfreed heap blocks. Native Windows GUI execution was not tested.

### Reviewed chess board and shared PV integration — 2026-10-28

Commit: `f7e2e5e`.

- Address U1/U2/A1: bind the main/mini/popout views to owned game-position
  snapshots and adapt the existing PV browser, retaining its navigation,
  pending-update freeze, selection offsets and invalid-prefix behaviour.
  Show SAN and variant-provided move numbers; clear incompatible PV bases.
- U3/U4: add original GPLv3 Canvas vector chess artwork and edge coordinates
  that follow board orientation. No external piece font/assets are required.
- U5/U6: retain the existing move router and promotion/capture chooser, with
  neutral wording and an optional GUI interaction flag so chess always waits
  for a destination click. Draughts retains its one-move source shortcut.
- C1/P1: centralize GUI capability guards for not-yet-connected chess features,
  including automatic database search and PDN save/replace/close paths. Keep
  all existing controls and layout. Standalone exploration is this step's scope.
- C2: migrate GUI assertions to the shared position interface. Harden bitmap
  capture against stale raw-image caches; nonblank saved fixtures match the
  previous renderer exactly. The new chess GUI suite passes 534 checks,
  including equal control bounds across both games. Existing GUI and full
  headless suites pass. Score history is retained and tested unchanged.
- Keep trees, runners, clocks, tournaments, databases and engine process
  implementations unchanged; these are view bindings, not replacement systems.

### Shared board presentation extraction — 2026-10-28

Commit: `f421f5b`.

- Address Claude U1/U2/U4: extract the existing board rendering shell, themes,
  flip mapping and highlights into `TGameBoardControl`, with owned position
  snapshots and game-specific geometry/piece/coordinate hooks.
- Preserve `TDraughtsBoardControl.Board` for existing setup/database consumers;
  refresh its legacy board snapshot before paint so pieces and marker agree.
- C2 validation: eight rendered bitmap fixtures match the `42e0d54` renderer
  byte-for-byte. All five existing GTK GUI suites and the application build pass
  with draughts still selected. No game/tree/runner/database logic changed.
- Remove the inherited GWDGUI changelog entries through version 3.4 as requested.

### Chess board integration review — 2026-10-28

Recorded in commit: `f421f5b`.

- Inspect the board, legal-move routing and PV view connections. The move
  selection and legal list already use the existing game interfaces, but the
  main/mini board bindings and PV browser still require draughts types.
- Prepare the local board proposal (review U1/U2) for Claude's review before
  changing the shared board presentation or PV browsing. No production code
  or GUI behaviour changed during this review.

### Chess position and rules adapter — 2026-10-28

Commit: `42e0d54`.

- Add `uChessPosition.pas` implementing the existing position, variant and rules
  interfaces for orthodox chess: transactional six-field FEN, legal UCI moves,
  SAN, castling, en passant, promotions and repetition identity.
- Add checkmate/stalemate, automatic acceptance of available threefold/50-move
  claims (including intended moves), fivefold/75-move outcomes, and standard
  insufficient-material and timeout handling. Arbitrary dead-position
  fortresses are not solved; FEN checks do not prove historical reachability.
- Keep chess opt-in and unregistered: no GUI, default-variant, game runner,
  tree, tournament, database or engine infrastructure changes.
- Extend the existing interface contract tests with chess/perft fixtures and
  add focused rules and shared-core integration tests to the regression suite.
  Supply an optional independent python-chess differential check.
- Validation: application build and full regression suite passed, including
  643238 interface-contract checks and 226 focused chess checks. Range/overflow
  and heap checks passed. The independent oracle matched 6143 positions and
  180183 legal moves, SAN strings and resulting FENs. All existing production
  Pascal units and application composition remain byte-for-byte unchanged.

### ZGUI baseline — 2026-10-28

Commits: `b844e0b` (upstream import), `19f767d` (ZGUI branding and adapter plan).

- Import GWDGUI 3.4 from upstream commit
  `61c6cef894e18544d18e7e761143de47ef492226` as an exact, separately committed
  baseline.
- Rename the application, Lazarus project and executable to ZGUI / `zgui`;
  update build scripts, help branding and existing branding checks.
- Document the prepared chess/engine interfaces and remaining adapter boundaries
  in `CHESS_PORT_REVIEW.md`. Preserve existing GUI layout and game behaviour.
- Record the requirement to reuse shared game, tournament and database code;
  any necessary generic code change must be reverted for Claude to review.
- Validation: Linux GTK2 build, full headless regression suite (before and after
  branding), and all five existing GTK GUI suites passed. The inherited
  experimental SynEdit warning remains. Native Windows execution was not tested.
