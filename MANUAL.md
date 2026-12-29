# ZGUI User Manual

Updated 29 December 2026.

ZGUI plays, analyses and stores orthodox chess and international 10×10 draughts.
Chess uses UCI engines and PGN files; draughts uses Hub/DXP engines and PDN files.
The shared windows provide game clocks, analysis, tournaments and databases.
Choose the game through Game History or the Game choice in the game dialogs.

## Chess and draughts in one window

Use the Chess board and International draughts board entries in Game History
to select the independent standalone documents. New Game also has a Game choice.
Running games retain their own rules, clocks and engines while another game is
shown. UCI registrations belong to chess; Hub and DXP registrations belong to
draughts. The engine list shows this derived Game value.

Each game has one annotator slot. Switching games pauses the hidden slot's live
search without closing its engine; returning resumes analysis of the selected
position. Auto Play stops on navigation. Loaded hidden annotators still reserve
their engines. DXP is for playing games and cannot be an annotator.

For Hub engines that advertise a `ponder` Boolean option, enable that option in
the existing engine parameters dialog to allow pondering. ZGUI uses `go ponder`
and `ponder-hit` through the existing game engine hooks. A prediction is never
played as a move. A miss stops and drains the old search; Hub may also finish
early, in which case its result is held until the actual position matches.
Speculative evaluations do not enter game history. Engines that do not advertise
the option continue with ordinary clocked searches. UCI retains its existing
Ponder option and protocol-specific handling.

The Tournaments window holds named tabs, each with its own settings, pairings
and standings. Several chess and draughts tournaments can run at once. The Game
choice beside the tournament name changes the current tab after protecting its
existing data. Set concurrency and engine thread counts with available CPU and memory
in mind: games, annotators and tournaments can all be active together.

Open accepts PGN and PDN. When a file's game is ambiguous, choose it explicitly.
Database and tournament files are checked before changing contexts. New databases
ask for their game. Each document saves in its own format. Closing ZGUI offers to
save both standalone documents and tournament records; Cancel leaves them open.
Finish or stop a database import before replacing its window or closing ZGUI.
Board colours, notation fonts/styles, evaluation ranges and score-history colours
are independent for chess and draughts. ZGUI restores the last selected game on startup.

## 1. Getting started

When ZGUI starts, the main window shows:

- the selected chess or draughts board and clocks;
- **Game History** and the legal moves for the displayed position;
- player names, result, FEN, and the game notation;
- the engine and annotator analysis areas;
- a score-history graph and evaluation bar;
- buttons for **Engines...**, **New game...**, **Tournament...**, analysis time,
  and **Auto Play**.

In a timed game the clock beside each player’s name shows the time remaining.
The **Used** line below shows time spent. Both use `HH:MM:SS`. In a fixed-depth
game the clock area shows the requested depth.

Both logs show the timestamp in bold and the text inside the first pair of
brackets in italics. Text exports keep the labels without formatting.

Right-click the main game log or a tournament log to **Copy** selected text,
**Select All**, or **Save As...**. Save As writes the entire displayed log to a
UTF-8 text file, even if only part is selected. It includes entries present
when you click Save As. Review engine output for sensitive details before sharing.

Right-click the main game log to show or hide **Orchestrator**, **Runner**
and **Engine** messages. All three are visible by default. Engine lines
keep the engine name after `[engine]`. Runner includes GUI stop and shutdown
notices. The game's existing stdout setting still controls raw engine output.
Filters affect the display and text export only.

The bottom status bar counts engine sessions and active games across chess,
draughts and all tournament tabs. For example, eight engine-versus-engine
games with no annotators show **Engines in use: 16 — Playing: 16, Annotators: 0 — Active games: 8**.

**Engines in use** adds **Playing** and **Annotators**. **Playing** counts
each engine player, including idle and pondering opponents. **Active games**
counts each game once, even when one or both players are human. Queued
pairings contribute to neither count.

Annotators include hidden game slots and the MCTS annotator. Auto Play reuses its
annotator and adds no separate engine. Starting and stopping sessions count until
their owners finish releasing them. Remote DXP opponents are included; temporary
engine-configuration probes are excluded. This is a session count to help judge
oversubscription, not a thread count or a measurement of CPU usage. Hover over the
readout for its counting rules.

The splitters let you resize the notation and analysis areas. Ten notation lines
are preferred when space permits; smaller windows can reduce the notation to
three lines. The initial main-window height is limited to the screen's work area.

Chess uses an 8×8 board and SAN game notation; its legal-moves list uses UCI
coordinates. Draughts uses a 10×10 board and numbered-square notation. Click a
piece and destination to play, or choose a legal move. Chess promotion opens the
existing move chooser. Press **F** to flip the board. Both games draw their
pieces directly; no external piece font is required.

Before playing against an engine or running a tournament, register the engine
through **Engines...**. Human-versus-human games can be started immediately.

The standard international-draughts starting position is:

```text
W:W31-50:B1-20
```

## 2. Configuring engines

Open **Engines...** from the toolbar. The engine list shows each executable and
its Hub, UCI or DXP identity. The executable and ID columns fit
their titles and values using their respective fonts, plus a margin; the path column fills the remaining width. Resize the
window or columns as needed. Hover over a data cell to see its complete value,
including the engine path even when it fits in the column.

A grey row means the registration is in use. Hover over the row to see which
game, annotator or tournament is using it. Editing and deletion become available
again automatically when the engine is released. Other rows remain available.

Right-click the list to:

- **Add engine**;
- **Delete engine**.

Double-click an existing entry to edit it. Engine names must be unique
across UCI, Hub and DXP. Capitalization and surrounding spaces do not distinguish
names. New Game, the annotator menus and tournament tabs show the registered
name alone. Older registrations with matching names show a number such as **GWD #9**
until you give them distinct names. DXP engines must not be configured to use the same
local port at the same time.

Engine executables may live outside the ZGUI directory. ZGUI launches the
registered path, with the engine's own directory as its working directory.
Only one engine registration is allowed per installed directory, across all
protocols. This is the directory containing the registered executable. A shared
executable is also a conflict, regardless of different names,
arguments, private UCI options or environment overrides. Filesystem aliases such
as symlinks, junctions and hard links do not create separate installations. To
compare versions or configurations, install separate actual copies in separate
directories. Changing a registration's own settings remains supported.

Existing conflicting registrations are retained for inspection and removal, but
cannot launch games, annotators, tournaments or editor probes. **Engines...** marks
them as registration conflicts; hover over the executable name for the explanation.
Keep one registration per installation or point each retained registration at its
own installed copy.
No settings or archived tournaments are automatically deleted. UCI registration
options and environments retain their current storage format; Hub/DXP settings
and unmigrated UCI registrations use executable-side parameters (section 2.6).

### 2.1 UCI engines (chess)

Register a chess engine through the existing editor:

1. Open **Engines...**, add an engine, choose **UCI**, and select its executable.
2. Enter any required launch arguments. Use the INI/configuration editor if the
   engine needs a configuration file; ordinary UCI engines need no startup script.
3. Click **Launch engine**. Discovery runs in the background; **Cancel** interrupts
   an unresponsive handshake. The parameter grid retains saved values and shows
   advertised check, spin, combo, string and button options. Double-click a button
   option's value cell to invoke it once. Buttons are never replayed on startup.
4. Click **OK** to save, then right-click the analysis area and
   select the engine under **Open Annotator**. The existing seconds field controls
   each finite analysis search. Browsing a different position stops the old search
   before starting another. Use **Close Annotator** to release the engine.

The line above the annotator PV shows its score, depth and time using the same
information format as the engine PV. It follows the displayed PV and clears
when the annotator closes.

Scores are from White's point of view: pawn units for ordinary evaluations and
`#N` for mate. The score history maps positive/negative mate scores to its configured
maximum/minimum while preserving their mate distance in tooltips. Only exact primary-line scores with a legal PV are stored; bounded and
secondary lines remain in the engine log. A score/depth update still appears when
its PV is unchanged. PVs and hints use existing navigation and never become
played moves or variations. Ponder is forced off for discovery and analysis;
UCI_Chess960 stays off, MultiPV is 1, and UCI_AnalyseMode is on for analysis and
off for games when advertised. Other saved options match
names without case sensitivity, while commands use the engine's spelling.
Unknown saved options are retained but not sent. Initialization accepts only
empty lines, `debug on`, `debug off` or `register later`; use the grid for options.
Saved UCI options belong to their engine registration. Hub/DXP options and
legacy UCI files retain their separate JSON protocol sections (section 2.6).

Pondering in ordinary games is described in section 5.7. Tournament policy is
covered in section 7.

### 2.2 Hub engines (draughts)

In the engine editor:

1. Select the engine executable with **Browse**.
2. Set **Type** to `hub`.
3. Enter the Hub ID and any required launch arguments.
4. Click **Launch engine**.
5. Review the startup log and parameters reported by the engine.
6. Click **OK** to save the registration and parameter values.

ZGUI starts the executable in the executable's own directory, initiates the
Hub protocol, applies the configured non-GUI parameters, and initializes the
engine. Hub initialization is automatic: ZGUI sends `hub`, applies the engine parameters,
then sends the mandatory `init` command and waits for `ready`. The retired
`gui-hub-init` setting is no longer shown or used; old values are ignored.
Closing the editor stops an engine that was launched for this test.

Hub engines can be used as players and annotators. A Hub engine can also be
offered as an MCTS annotator when `gui-engine-supports-mcts` is enabled.

### 2.3 DXP engines (draughts)

For a DXP engine:

1. Select the executable.
2. Set **Type** to `DXP`.
3. Enter a DXP ID.
4. Set the host, normally `127.0.0.1` for a local engine.
5. Set the port, commonly `27531` unless the engine requires another port.
6. Choose the role:
   - `listen`: ZGUI waits for the DXP peer to connect;
   - `connect`: ZGUI connects to the configured host and port.
7. Enter any required launch arguments.
8. Click **Launch engine** and inspect the connection log.
9. Click **OK** after the test succeeds.

Use a separate port for each simultaneously active DXP connection. Enable
`gui-dxp-supports-fischer` only when the engine really supports Fischer
increment through DXP.

DXP host fields accept dotted IPv4 addresses and `localhost` (mapped to
`127.0.0.1`); DNS names and IPv6 are not supported. A listener bound to loopback
accepts only local peers. `gui-dxp-peer-ip` can further restrict the peer of a
live game listener and the registration connection test.

For a client engine such as Scan, choose ZGUI's **listen** role: ZGUI opens its
listener before starting the executable. Configure Scan to connect as a client;
Scan's `dxp-server = true` mode is not supported by Scan. In ZGUI's **connect**
role, the peer must provide the listening socket. Consult the engine's own
configuration for its DXP command-line arguments or startup mode.

DXP is for playing games and cannot be selected as an annotator. DXP game
messages do not themselves carry analysis PVs.

A received DXP game-end reason means: `0` unspecified, `1` resignation,
`2` draw claim, `3` win claim. Stop code `0` permits another game; `1` requests
that the session end. Only resignation directly concedes a result. Other claims
are checked by the shared game rules; a log entry with `result=*` means no final
result was assigned by the DXP adapter. The tournament Reason column preserves the
engine's name and colour, interpreted termination reason and raw code, for example
**GWD (Black) claimed draw (DXP reason 2)** or
**GWD (White) ended game (DXP reason 0)**. Unknown codes retain their number. A draw or win claim
may therefore have result `*` and a known reason; the reason is not acceptance
of the claim. Actual game errors take precedence. The raw code and source also remain in the log.

### 2.4 Launch arguments and configuration files

An engine may have an associated INI or configuration file. The editor can
open and edit its contents. The following placeholders are expanded in launch
arguments and supported configuration text:

- `{ip}` or `{host}`: the configured host;
- `{port}`: the configured port.

This is useful for engines that need their socket settings in a command-line
argument or generated configuration file.

### 2.5 Engine parameters

Hub and UCI options appear in the parameter grid after a successful launch.
Values are applied through the selected engine protocol. Names beginning with
`gui-` belong to ZGUI and are never sent as engine options. Current UCI options
are saved per registration; Hub/DXP and legacy UCI parameter files keep separate
protocol sections, as described in section 2.6.

Important GUI parameters include:

| Parameter | Meaning |
| --- | --- |
| `gui-readonly-data` | Read-only files/folders declared as a JSON list of paths relative to the engine directory; click to edit the table or JSON. Linux and Windows try symbolic links and use private copies when needed. |
| `gui-exclude-data` | Files to omit and folders to recreate empty in private tournament instances. Click to edit relative paths or JSON. |
| `gui-environment` | Private per-registration environment overrides as a JSON object; click its name or value to edit Variables or multi-line JSON |
| `gui-feature-flags` | GUI compatibility flags as a JSON string; click its name or value to edit checkboxes |
| `gui-engine-type` | Engine protocol: `hub`, `dxp` or `uci` |
| `gui-uci-id` | UCI identity used by ZGUI |
| `gui-uci-launch-arguments` | UCI command-line arguments |
| `gui-hub-id` | Hub identity used by ZGUI |
| `gui-hub-launch-argument` | Hub command-line arguments |
| `gui-dxp-id` | DXP identity used by ZGUI |
| `gui-dxp-ip` | DXP dotted IPv4 host, or `localhost` |
| `gui-dxp-peer-ip` | Optional allowed peer IPv4 for game listeners and the registration connection test |
| `gui-startup-timeout-ms` | Engine startup timeout; 0 means 60,000 ms; effective range 1,000–300,000 ms |
| `gui-dxp-socket` | DXP port |
| `gui-dxp-role` | `listen` or `connect` |
| `gui-dxp-launch-arguments` | DXP command-line arguments |
| `gui-dxp-supports-fischer` | Whether the DXP engine supports increment |
| `gui-ini-file` | Optional engine configuration file |
| `gui-send-starting-position` | Whether the starting position is sent explicitly |
| `gui-engine-supports-mcts` | Makes a Hub engine available as an MCTS annotator |
| `gui-score-perspective` | Perspective of scores reported by a Hub engine |

`gui-score-perspective` tells ZGUI how to convert an engine score to White's
perspective:

- `side-to-move`: a score is good for the side to move; scores are negated when
  Black is to move;
- `white`: the reported score is already from White's perspective;
- `black`: the reported score is from Black's perspective and is negated.

Choose this setting to match the engine's protocol output. An incorrect choice
causes the evaluation graph to change sign on the wrong moves.

Hub parameter values cannot contain a double quote (`"`); the protocol has no
escape for it. ZGUI rejects double quotes and line breaks in Hub parameters
before saving the engine settings and names the parameter to correct. Command-line
arguments are separate settings and may contain quotes. Hub initialization is
automatic; there is no configurable Hub initialization field.

Older parameter files may contain `gui-single-captures-include-captured-square`;
it does not control current capture notation. Capture paths are determined from
the legal position. The retained `gui-evaluation-bar-depth-min` and
`gui-evaluation-bar-score-max` entries do not control the current graph.

The current score graph takes its display maximum and scale from **File >
Preferences**. The seeded per-engine `gui-evaluation-bar-*` values are retained
in parameter files for compatibility but are not the current graph controls.

The `gui-feature-flags` value is a JSON array of names, for example
`["no-ponder-hit", "dxp-pv"]`. Its checkbox editor preserves additional unknown
flags; Cancel leaves the original value unchanged. These flags are GUI settings,
not advertised engine options:

- **no-pondering**: disable speculative searches for this Hub or UCI engine,
  even when its saved Ponder option is enabled. This takes precedence over
  **no-ponder-hit**.
- **no-ponder-hit**: allow pondering, but stop and restart from the actual position
  even when the predicted reply matches. Do not send `ponderhit` (UCI) or
  `ponder-hit` (Hub).
- **dxp-pv**: during a DXP match, read Hub-format `info` lines from the local
  engine's stdout for PV, evaluation, depth and time. This works with GWD's
  Hub-format stdout; it does not parse arbitrary other engine formats. Moves and
  game-end claims still come exclusively from the DXP socket. This does not make
  a DXP engine an annotator. Scores use `gui-score-perspective`, as for Hub.

The earlier development spelling `gui-gwd-dxp-pv` remains readable and is saved
as `dxp-pv` when accepted in the checkbox editor. All flags default to off.



#### Engine environment overrides

Click **gui-environment** in an engine's parameter grid to edit a name/value
**Variables** table or the multi-line **JSON** tab. For example, a GWD policy test
can use (replace the policy filename with your actual file):

```json
{
  "GWD_LMR_POLICY_BENCHMARK": "path/to/policy-file",
  "GWD_LMR_POLICY_LOGIT_THRESHOLD": "0.0"
}
```

ZGUI inherits its current environment and applies these overrides only to that
registration's child process. Separate installed copies in separate directories
can use different values concurrently. Sharing an executable or installed
directory between registrations is prohibited. The overrides also apply to
**Launch engine** in
the editor, annotators, games and tournaments, for UCI, Hub and locally launched
DXP engines. A remote DXP engine's environment is controlled on its own computer.
Restart an existing engine session to apply changed values.

Values must be JSON strings, including numbers such as `"0.0"`. Names use ASCII
letters, digits and underscores and start with a letter or underscore. Duplicate
names and NUL characters are rejected. Names are case-sensitive on Linux and
case-insensitive on Windows (saved in uppercase there). Empty strings set empty
variables; they do not unset them. Remove a row, or use `{}`, to restore normal
inheritance. Values are literal: ZGUI does not run a shell or expand variable
references. Relative paths are interpreted by the engine in its working directory.

Environment overrides are saved privately in that registration's `environment`
object in **engines.json**, for all three protocols. They are not shared through
`.params.json`, not sent as engine protocol options, and never change ZGUI's own
environment. They are part of engine identity: changing them can require matching
or reselecting engines when loading a saved tournament. Existing registrations
with no overrides retain their earlier identity.


#### Read-only engine data declarations

Click **gui-readonly-data** in the engine parameter grid to edit **Files and
folders** or multi-line **JSON**, for example:

```json
["data", "networks/eval.nnue"]
```

Only declare files or folders that the engine is guaranteed never to modify.
Paths are relative to its installed directory. A listed folder includes its
contents. Use explicit paths, not wildcards. Absolute paths, parent traversal,
duplicate or overlapping entries and control characters are rejected. Forward
slashes work on both systems; backslashes are normalized. The default is `[]`
for UCI, Hub and DXP: ZGUI never guesses that books or networks are read-only.

When preparing tournament instances on Linux or Windows, ZGUI tries to create
a symbolic link from each instance to each declared file or folder in the
original installation. The engine must treat the data as read-only. Writing
through a link changes the original data for every instance.

On Windows, Developer Mode can allow symbolic links without administrator
privileges. If Windows denies a link or the filesystem cannot support it,
ZGUI automatically uses a private copy for that item. You can run ZGUI with
your usual permissions. Only items that need copying count toward the copy
budget. The same check applies when you increase concurrency during play.

Both editor views reject the executable or a folder containing it when you click **OK**.
Each instance needs its own executable so it can locate its private configuration. Do not
list configuration, experience, learning, log or other writable files.

The declaration is saved in the registration's `readonly_data` array in
**engines.json**, independently of its native protocol settings. It is not sent
to the engine and does not change its name or identity. Cancel leaves the setting
unchanged. Adding a new registration starts with an empty list.

#### Excluding engine files from private copies

In the engine parameter grid, click **gui-exclude-data**. On **Files and
folders**, use **Add file...** or **Add folder...** to choose an existing
item under the engine directory. Use **Add** to type a relative path, even
for a file the engine has yet to create. You can also paste a list on the
**JSON** tab. For example, to start each new GWD instance without old logs
or runtime reports, enter

```json
["logs", "args.txt", "version.txt"]
```

ZGUI skips the two files and creates an empty, writable `logs` directory
in each new instance if that directory exists in the installation. Missing
entries are ignored. Reusing an instance during a tournament preserves new
files it has written. ZGUI leaves the original installation untouched.

Excluded content does not count towards the copy budget. Changes to that
content do not change the snapshot fingerprint. Changing the exclusion
list itself changes the fingerprint. The default is `[]`. The setting is
stored as `exclude_data` in **engines.json**. It only affects private
tournament copies. Engines running from their original directory, including
DXP engines, still have their original files.

Use literal relative paths. Do not select symbolic links. ZGUI rejects
overlap with **gui-readonly-data**, the executable, the configured INI file,
the engine parameter file or folders containing them. Keep any other files
the engine requires, including configuration files it opens on its own.
Use **gui-readonly-data** for data the engine still needs to read.

### 2.6 Where engine settings are stored

New Game, annotators, tournaments and the interactive CLI share one engine
registry. ZGUI stores it in `engines.json` beside the ZGUI executable.
Games and annotators keep the settings they started with. Stop an engine’s
active games, annotators and tournaments before editing or deleting it.

- **UCI:** after accepting the engine editor, option values are saved in that
  registration's `uci_options` array in `engines.json`. Registrations in
  separate installed directories can use different Hash, Threads or strength settings. Identity,
  launch arguments and INI text remain in the registration's existing fields.
- **Existing UCI registrations:** if `uci_options` is absent, ZGUI reads the old
  executable-side `.params.json` file's `uci` section. Saving that registration
  in the editor migrates only its values; the legacy file is left unchanged.
  An explicitly empty private array uses defaults rather than inheriting the file.
- **Hub and DXP:** parameters remain beside the engine executable, using its
  name with extension `.params.json` and separate `hub` and `dxp` sections.
  Each registration must have its own installed directory and executable.

Back up `engines.json`, any legacy/Hub/DXP parameter files and external INI files
when moving an installation. Older ZGUI builds ignore private UCI options, so
update the Windows and Linux executables together. Private options do not isolate
files an engine writes beside its executable; use separate directories if that
engine's logs or learning files cannot safely be shared.
Engine paths in `engines.json` belong to one operating system; a copy from
another system has to be re-registered (see section 12).

## 3. Starting and playing a game

Click **New game...**. Configure:

- the starting FEN;
- White and Black as **Human** or a registered engine;
- moves per period (`0` means sudden death);
- minutes per period;
- increment in seconds;
- increment mode, **From start** or **After move limit**.

Defaults depend on the game: chess starts at **0 moves / 5 minutes / 3 seconds
increment**; draughts starts at **75 moves / 5 minutes / 0 seconds increment**.
“0 moves in 5 minutes” gives five minutes for the whole game, plus the configured
increment after each completed move. A positive move count uses repeating periods.
The Starting FEN field selects the initial position; leave the game's default
FEN for the normal start. Only compatible engines are offered.

The same engine instance cannot play both sides, and an engine that is already
busy is not available. Choose **OK** to create the game or **Cancel** to leave
the current game unchanged. Enter activates **OK** by default. Escape cancels.

Engine startup and initialization happen before the game clock is charged. The
playing clock starts when the game itself starts, so engine load time is also
excluded in tournament games.

The fullmove number in a custom chess FEN does not count as moves already
played in the new clock session. Unreadable or invalid time fields are reported;
they are not silently replaced by defaults. Busy engine registrations stay out
of the player lists, including an engine already used as an annotator.

The existing board, legal-moves list, promotion chooser, game list, clocks,
**Stop**, replay and PGN save paths are reused. Engine PVs can update during a
search with raw stdout hidden; they remain analysis rather than played moves.
Both human and engine clocks count down, including for an engine that emits no
output. Viewing clocks never changes game-tree data or adjudicates a flag.

The inherited clock policy adds the increment due on a completed move before
checking expiry; the idle-human allowance uses that same policy. **After move
limit** starts increment credit at the threshold move and keeps it thereafter.
A new period is earned only by an on-time completed move. Human flags are checked
on the existing polling cadence. Stopping a search retains an unfinished `*`
result and accounts for elapsed engine time without accepting a move. An engine
crash or invalid protocol response stops the game with an error and `*`, with
the reason in the game log; it is not awarded as a time loss. Ordinary flag
results use the existing chess timeout/material rules.

Initial terminal positions finish without waiting for a move. The existing chess
rules automatically accept threefold/50-move draw claims as soon as available,
including a legal intended move; there is no new claim dialog. The dead-position limits are explained below.

### 3.1 Making a human move

Click the source square and then the destination square. ZGUI accepts only a
legal move for the displayed position. You can also click a move in the
**Legal moves** list.

When several captures share a source and destination, board clicks open a chooser
showing their distinct PDN paths. Select a path and choose **Play move**, or
**Cancel** to leave the position unchanged. The legal-move list also lets you
select the exact move.

Press `F` to flip the board.

### 3.2 Managing games

The **Game History** list can hold multiple live, stopped, and finished games.
Right-click a game to use the available actions:

- **New game...**;
- **Replay game**;
- **Show stdout**;
- **Stop game**;
- **Remove game**.

Replay starts another game with the same players and setup when the required
engines are available. Stopping a game makes it available for browsing and
analysis features such as Auto Play.

Selecting a running game follows its current position. Selecting a stopped or
finished game lets you inspect its game tree and move history.

When a new background game is posted, ZGUI automatically selects it only if all
three conditions held before its row was added:

- the selected game was the last entry in Game History;
- that game had fully finished, including runner shutdown; and
- its view was in live-follow mode, without move/variation/PV browsing.

Clicking in the move list pauses automatic switching, **even when the clicked
move is the last move**. Return to live-follow mode with Escape in the main move
view to allow following again. Selecting an earlier game, an earlier position,
a variation or a PV preserves that view when another game arrives. An ongoing or
still-stopping game also remains selected. After newer games have arrived during
browsing, select the latest list entry and resume live following to follow
subsequent arrivals. This rule applies across tournament
tabs and across chess and draughts, using the existing game and board selection.
An explicit **New game...** or replay action still selects its new game normally.

### 3.3 How games end

ZGUI uses the selected game's legal position and clocks. The game log records
why play ended. Stopping a game leaves it unfinished unless a final result was
already established; engine/protocol errors are reported rather than silently
awarded as time losses.

For long moves, **engine still searching** appears after 10 seconds, one
minute and five minutes, then at doubling intervals. These notices do not
change the clock or search limit. On a search timeout the engine log
identifies the expected reply and the limit in milliseconds. The
orchestrator records the game result and reason together.

In **chess**, checkmate wins and stalemate draws. Fivefold repetition and the
75-move rule are automatic draws. ZGUI also accepts available threefold and
50-move claims immediately, including claims through an intended legal move;
there is no separate claim button. Checkmate takes precedence on the last move.
A timeout is a draw if the opponent cannot mate under the implemented material
checks. Insufficient-material checks cover the supported simple dead positions;
arbitrary locked-pawn fortresses and all possible dead positions are not solved.

In **draughts**, having no legal move loses. The implemented draw rules are:

- the same position, including the side to move, occurring three times;
- 25 moves by each side consisting only of non-capturing king moves; a capture
  or a man move resets this counter;
- a 16-move limit per side once three pieces, including at least one king,
  face a lone king;
- a five-move limit per side once one or two pieces, including a king,
  face a lone king.

The endgame limits start when the material condition is first reached; captures
do not restart an already active 16-move count. A win by leaving the opponent
without a legal move takes precedence on the final allowed move.

A DXP resignation concedes the game. A peer's other win/draw claims do not award
an official result; if communication ends without an independently established
result, the game can remain `*`. Stopping a game also leaves it unfinished;
Stop does not replace an already completed result.

## 4. Browsing games and variations

Click a move in the notation to display the position after that move. Place the
caret before the first move to display the starting position. A click to the right
of a line's end places the caret at the end of that line.

While the move list has focus:

- `Left Arrow` moves to the previous game position;
- `Right Arrow` moves to the next game position;
- `Escape` returns to the live or final game position.

Engine PVs, annotator PVs, and imported PGN/PDN variations are displayed between
parentheses with move numbers. Clicking a move in a variation enters variation
browsing. The arrow keys then cycle through all variation positions, including
the position before its first move. Press `Escape` to leave variation browsing.

Analysis may continue for the position being browsed, but browsing an engine or
annotator PV does not add its moves to the structural game tree.

Board moves at the end of an unfinished standalone or stopped game extend its
mainline. Moves from an earlier position create or follow a variation. After a
completed result, further board moves are saved as continuation variations;
the official mainline and result remain unchanged.

### 4.1 Move-list display options

Right-click the move notation to show or hide:

- comments and annotations;
- engine scores;
- annotator scores;
- the engine PV move or full PV;
- the annotator PV move or full PV;
- clock information;
- the Game Tree window.

If both full PV options are enabled, the two variations can appear next to each
other. They remain separate analysis lines.

Analysis lines, including first-move-only displays, appear **after the actual move
played** from their source position. If no continuation has been played yet, the
analysis remains at the end of the notation (or at the initial position for an
empty game). Clicking a displayed PV still replays from its original source
position; moving its text does not change the game or saved game data.

### 4.2 The Game Tree window

The Game Tree window shows each line as a column of moves. Variations are marked
and nest under the move they replace, so indentation follows variation depth
rather than move count. The context menu can switch to the original layout,
"Show each move under the previous move"; this choice lasts for the current
session. Selection and expanded branches are retained when the view refreshes.

Nodes can show engine scores and PVs, annotator scores and PVs, Auto Play PVs,
and clock information.

Click a node to show its position on the main board and select its move in the
notation. The tree window, notation and board share the same selection. Use
Left/Right to follow parents and continuations; stepping back and forward retains
the chosen branch. Press `Escape` to resume following the current game. If a
selected branch is removed, selection returns to its nearest surviving ancestor.
The tree window's context menu can copy the tree in its PGN or PDN format.

### 4.3 Delete from here

Open **Show game tree**, select a real move and use **Delete from here...** in
its popup menu. Confirm to delete that move and every continuation beneath it,
including nested variations. The parent becomes selected. Other siblings and
all earlier moves, comments, clocks, evaluations and the header result remain.
The result is not automatically changed after this edit. Save the edited game
through the existing PGN/PDN save action when wanted.

The root cannot be deleted. The action is available for standalone games and
fully finished game runners, never while playing or stopping or viewing a
virtual PV. Auto Play and active analysis are stopped before confirmation;
annotation resumes for the retained position. Cancel leaves the moves intact.
There is no undo for a confirmed deletion. Old runner snapshots cannot restore
removed moves when switching away and back in Game History. Editing the history
tree does not rewrite an already archived tournament game automatically.

## 5. Analysis

### 5.1 Loading an annotator

Right-click the annotator analysis area and choose a registered engine from
the **Open Annotator** submenu (UCI for chess, Hub for draughts). Use
**Close Annotator** to stop it.

The annotator analyzes the position currently displayed on the main board,
including a position selected while browsing. Its score and PV are stored as
analysis attached to the relevant game-tree node.

Only engines compatible with the selected game are offered. An annotator engine
is reserved while loaded and therefore cannot simultaneously be selected for an unrelated
game that requires the same engine instance.

### 5.2 Analysis time

The edit box between **Tournament...** and **Auto Play** contains the analysis
time in seconds. Its default is `1`. This value controls UCI annotator analysis
and one-move requests such as Auto Play searches (`go movetime`). A missing,
invalid, or non-positive value is treated as one second. When analysis finishes,
the annotator stays loaded and its final score and PV remain visible. Changing
the position or editing this time starts a new analysis search.
Long analysis budgets are not capped by the game engine's move timeout: the
annotator watchdog allows the requested duration plus its stop allowance. Clocked
games retain their own move deadline.

During UCI annotation and Auto Play, an engine's advertised `OwnBook` check
option is temporarily disabled so it searches and reports a scored PV. Some
engines, such as Arasan, otherwise return an opening-book move without analysis.
Clocked games restore the saved book setting (or the engine's advertised default);
the saved option values are unchanged.

### 5.3 Engine and annotator PVs

The engine PV belongs to the engine playing the game. The annotator PV belongs
to the separately loaded annotator. Both are attached to their source nodes and
can be displayed as browsable notation variations.

Right-click the main board and choose **Show hints from main PV**, **Show hints
from annotator PV**, or **Do not show hints**. These three options are mutually
exclusive; main PV is the default. Hints appear only when the selected PV belongs
to the displayed position. **Do not show hints** clears the PV hints while keeping
the last-move marker and normal move-selection highlights.

Each hinted move outlines both its source and destination squares. The first PV
move uses the configured **PV move** color; the opponent's reply uses the configured
**Hint move** color. The two squares of a move share its color, for both main and
annotator PVs.

Click a move in a PV or use Left/Right to inspect its position. The line stays
frozen while you browse; press Escape in the PV to resume updates. If a PV
contains an illegal move, the memo identifies that move and the board and
selection stop at the last legal position.

### 5.4 MCTS annotator

MCTS annotation is available for draughts, not chess. Right-click the MCTS
analysis area to open or close an MCTS annotator. The
selection lists Hub engines whose `gui-engine-supports-mcts` parameter is true.
Statistics reported by that engine are displayed in the MCTS panel.

The annotator status and PV areas reserve space using the active font. Engine
parameter name and type columns fit their longest text plus a margin. The value
column fills the remaining grid width as the dialog resizes; manual column
resizing remains available.

### 5.5 Auto Play

**Auto Play** is enabled only when:

- the selected game is stopped; and
- an annotator engine is loaded.

Auto Play starts from the currently selected real position and asks the annotator
for one move at a time, using the configured analysis seconds. For both chess and
draughts it adds real moves at the mainline tip. Elsewhere it follows an existing
matching child, or adds a variation, preserving the existing continuations.
Created nodes retain **Auto Play** origin metadata with the annotator name,
visible in the tree details. Move notation shows the analysis without repeating
that origin label. Existing nodes retain their origin.

Each searched source position receives the final annotator PV, score, depth and
time, unless it already has annotator analysis of greater depth. Unknown incoming
depth does not replace a known depth; equal-depth analysis may replace it. Playing
engine analysis is unchanged. These real moves and position evaluations use the
normal game tree, score history, PGN and database paths.

While active, the same toolbar button reads **Stop** and remains enabled. Click
**Stop** or press `Escape` to stop. Accepted moves remain in the tree, and late
replies cannot add further moves. Navigating away from the node being extended
also stops Auto Play. Leave virtual PV browsing with Escape before starting;
starting from a real variation is supported.

Auto Play changes the game, so the existing save/discard prompts apply. To remove
an unwanted continuation after stopping Auto Play, open **Show game tree**, select
its first unwanted move and choose **Delete from here...** (section 4.3). This
removes that move and its descendants after confirmation; there is no undo.
Save a copy first if you need the original. Reloading a previously saved game
and declining to save the changed copy is another way to discard changes.
Auto Play never changes the game result or creates clock records.

For chess, Auto Play checks the existing rules before the first search and after
each accepted move, with the real root-to-start history (including variations).
It stops on checkmate, stalemate, insufficient mating material, repetition and
the 50/75-move rules. As in engine games, available threefold/50-move claims are
accepted immediately, including claims by an intended legal move. The annotator
log shows **Auto Play stopped; reason=…**. Annotation resumes when Auto Play stops.
Draughts retains its previous stop policy: no legal moves or a user stop, without
rule-based draw stopping.

Older saved **Auto Play PVs** remain readable, browsable and preserved by lossless
PGN export. New Auto Play runs do not change or extend those metadata lines.
Real mainline moves are indexed by the database; real variations follow its
existing mainline-only indexing policy. No separate Auto Play storage mode exists.

### 5.6 Larger analysis boards

Right-click the engine mini-board and choose **Pop out mini-board**, or right-click
the annotator mini-board and choose **Pop out annotator mini-board**. Double-clicking
one of these boards opens the same larger view. The pop-out follows that browser's
selected analysis position and offers copying its FEN from the context menu.

### 5.7 Pondering in chess games

To enable pondering for a game engine, save **Ponder = true** in its existing
parameter grid. Without a saved true value, pondering is off even when the
engine advertises a true default. An engine must advertise the Ponder check
option. This choice is per engine; discovery and analysis never ponder and do
not replace the saved choice with their runtime false value.

Pondering searches a predicted opponent reply in the background. A matching
actual reply reuses that search through `ponderhit`; a different reply stops the
old search before starting from the actual position. A valid early ponder result
is retained for a hit and discarded for a miss. Predictions and speculative
scores/PVs never become played moves or annotations. Ponder time is not charged
to the engine's clock; actual-turn time, including stopping a missed search, is.

Pondering is most useful against a human or engines on separate machines. Two
engines pondering on one computer compete for CPU resources; leave it off for
ordinary engine comparisons unless resources are deliberately separated.
At very fast time controls, the engine's advertised **Move Overhead** option
can leave a margin for communication and scheduling.

## 6. Scores, score history, and evaluation bar

All scores displayed by the score history and evaluation bar are normalized to
White's perspective:

- a positive score favors White;
- a negative score favors Black;
- zero is approximately equal.

The graph can contain both the playing engine's score and the annotator score.
For each played ply, the annotator score attached to that node is used; when it
is absent, the preceding node's annotator score can supply that point.

The default score-history colours identify the source and sign of each score:

| Colour | Meaning |
|---|---|
| Dark green | Playing-engine score of zero or above |
| Dark red | Negative playing-engine score |
| Light green | Annotator score of zero or above |
| Light red/pink | Negative annotator score |
| Dark blue | Missing playing-engine score in bar mode |
| Light blue | Missing annotator score in bar mode |

In bar mode, the playing-engine bar is on the left and the annotator bar on the
right for each ply. In line-graph mode, a blue-grey mark indicates that neither
score is available. Missing-score marks do not mean an evaluation of zero.
The grey vertical line marks the currently selected ply.

Mate scores reach the configured score limit: `#5` reaches the positive maximum
and `#-4` the negative minimum. The tooltip retains the mate distance rather than
replacing it with a pawn score. This applies in both graph and bar modes.

Choose **File > Preferences > Score history** to change the eight colours,
including missing-score marks and the selected-move line. These settings apply
to both the main graph and its popout, and can help distinguish scores when the
default red/green colours are difficult to tell apart. Choose **Apply** or **OK** to save
changes for both games. **Chess defaults** or **Draughts defaults** resets
all tabs for the selected game.

The evaluation bar uses the displayed game position's score, including the root
and real variations, preferring its annotator score and then its playing-engine
score. It does not substitute a different position's score when none is available.
When browsing an engine or annotator PV, it uses that PV's source score throughout
the line. Legacy Auto Play PV lines have no separate stored score, so their previews show
a neutral bar. White occupies the lower part of the bar and Black the upper
part. A large positive score makes White fill upward from below; a large
negative score makes Black fill downward from above.

Hover over the score history to inspect the score at a ply. Right-click it to
open the larger score-history window.

The graph's maximum score and **Linear** or **Logarithmic** scale are configured
under **File > Preferences**. These are display settings; they do not change the
score received from an engine.

When a PV text view is focused, **Escape** exits its browsing mode and resumes
live PV updates. If Auto Play is active, the first Escape stops Auto Play;
a subsequent Escape exits PV browsing. Separate popout board windows retain
their existing key handling.

## 7. Running a tournament

Click **Tournament...** to open the shared Tournaments window. It selects the
last-used tab for the main board's game, or creates one if needed. **New tournament**
creates another named tab (Tournament1, Tournament2, and so on). Edit its tournament
name to rename the tab. Each tab has independent pairings, standings and files.
Chess offers UCI engines; draughts offers Hub/DXP engines.

The Game choice changes the settings in the current tab. Save / Discard / Cancel
protects existing data and running games before replacing incompatible settings.
Other tabs and the main board's selected game remain unchanged.

The tournament lists engines by name. If older registrations share a name,
the number in **GWD #9** is its position in the complete engine registry.
Adding or removing registrations can change this number.
Tournament records identify engines using their saved configuration identity.

Tournament settings use six rows:

1. Chess/Draughts selector and tournament name.
2. Starting FEN, ballot file/path, Clear ballot and position count.
3. Time controls.
4. Time forfeit and adjudication inputs.
5. Pairing options, with Create pairing above Clear pairing beside the radio group.
6. Play, concurrent games, Adaptive, the effective limit, Stop, Save and Load.

Labels, inputs and buttons are vertically aligned using their measured sizes.
The FEN minimum width follows its text and font; the FEN and ballot-path fields
share additional space as the window grows.

### 7.1 Tournament settings

Enter:

- a tournament name;
- a starting FEN;
- moves per period;
- time, with a **minutes / seconds** selector (minutes is the default);
- increment in seconds;
- increment mode;
- maximum concurrent games;
- pairing type;
- at least two engines from the checklist.

Short numeric fields have font-measured widths: three digits for move and
concurrent-game counts, with additional room for decimals where appropriate.
These widths do not change which values the controls accept. New Game,
Database limits, evaluation preferences and annotator time use the same sizing.

The time-control row reads **Time control: X moves in Y minutes/seconds with Z
second increment** followed by the increment mode. A zero move count means the
whole game; the existing from-start / after-move-limit increment policies still
apply. Files store duration in minutes plus the display-unit choice. Older files
open in minutes without changing their actual duration.

For chess tournaments with UCI engines and draughts tournaments with Hub engines,
enter a whole number of 1 or more in **Fixed depth**. ZGUI sends `go depth N` to
UCI engines or `level depth=N` to Hub engines. In chess, N counts half-moves
(plies). For example, depth 8 requests eight plies. Pondering, time controls
and time-forfeit adjudication are disabled. DXP engines remain visible but are
unchecked and greyed out. Clear the field to restore timed play and make DXP
engines selectable again. Select them again if you want to include them.

The clock labels show the requested depth. The PV shows the engine's reported
search depth. The tournament file saves the fixed depth. Hub engines must
support this optional command.

**Timeout (s)** limits each fixed-depth search independently. Enter a whole
number from 0 to 2147483 seconds. The default **0** allows unlimited time.
You can still use **Stop**. ZGUI saves the limit with the tournament.

If a search times out, ZGUI sends stop and quit and forces the engine to exit
if it does not respond. Cleanup can take a few more seconds. The game stays
`*` for the referee and the tournament continues with eligible games. The pair
does not count toward SPRT until both results are known. This timeout never
awards a time forfeit.

Available pairing types are:

- **Single round-robin**: each pair meets once;
- **Double round-robin**: each pair meets twice with reversed colors;
- **Swiss**: one round is generated at a time from the current standings.

Click **Create pairing**. Single and double round-robin creation builds the
complete schedule. For Swiss tournaments, all results in the current round must
be known before the next round can be created. ZGUI warns when avoiding a
repeat pairing is impossible.

Changing accepted tournament settings after creating pairings invalidates the
schedule. Choose **Apply change** to clear the existing pairings and results, or
**Revert** to restore the accepted settings.

### Opening ballots (chess and draughts)

To play the same set of opening positions with both engine colours:

1. Select the engines in the tournament window.
2. Click **Ballot file...** and select a text `.fen` file with one complete FEN
   per line, using the selected game's notation. Chess also accepts `.epd`
   opening files, described below. Blank lines and lines
   beginning with `#`, `;` or `//` are ignored. A UTF-8 BOM is accepted. Invalid
   positions report the source line; no partial ballot is installed. New ballots
   reject positions that the existing game rules would end immediately, including
   checkmate, stalemate and supported dead-position/move-counter draws. Draughts
   men on their own promotion row are invalid; use kings there. Valid terminal
   starting positions in existing saved tournament archives remain readable.
3. Optionally check **Shuffle opening pairs** in the pairing row before creating
   the pairing. It defaults to off and is available only with a loaded ballot.
4. Click **Create pairing**. Ballots select **Double round-robin** automatically.
   Every pair of selected engines plays each position twice, in consecutive rows,
   with White and Black reversed. The position itself, including side to move and
   chess move counters, stays the same. Round is the entry number in the scheduled
   order.
5. Set time controls/concurrency and click **Play** as usual.

**Chess EPD input:** EPD uses the first four FEN fields (pieces, side to move,
castling rights and en passant), followed by optional operations. The ballot
loader supplies move counters `0 1` for a four-field EPD position and ignores
all trailing operations, including `bm`, `id`, `hmvc` and `fmvn`. It does not run
best-move tests. For example:

```text
rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - bm e4; id "Start";
```

Full six-field FEN lines keep their original counters. EPD support is limited
to chess opening ballots (including the CLI `ballot` parameter); ordinary FEN
boxes still require full FEN, and **Open game** still opens PGN/PDN.

For two engines and 79 positions this creates **158 games**. By default, positions
are used in file order, including repeated entries. With **Shuffle opening pairs**,
Create pairing randomly permutes the opening entries first, then the existing
pairing generator creates the colour-reversed games for each entry. Both games
stay together; with several engines, every engine pairing uses the same scheduled
opening order. Duplicate entries retain their frequency. A random permutation can
occasionally be the same as the source order.

Shuffling can reduce bias from favourable openings occurring early in a sequential
test; it does not guarantee that a curated ballot is an independent random sample.
The option is locked once pairings exist. Clearing pairings allows a new schedule;
explicitly creating pairings with shuffling enabled generates a fresh permutation.
Loading or starting a saved tournament, replaying a game, viewing SPRT, and
querying it from the CLI never reshuffle the schedule.

Interactive CLI example (substitute your engine IDs):

```text
run_tournament engine1_id=1 engine2_id=2 ballot="ballot2.fen" shuffle_opening_pairs=true time=600 moves=75
```

The shuffle option uses the same GUI pairing path. Each game remains a normal
tournament row with the existing engine reservations, clock, result, reason and
replay rules.
This does not apply a ballot to Swiss pairings.

While a ballot is loaded, the ordinary Starting FEN field shows the first
position and is disabled. **Ballot file...** and **Clear ballot** are available
only before pairings exist: clear the pairing first to change the opening set.
Clearing the ballot restores ordinary single-FEN operation. Switching between
chess and draughts clears the ballot with the other game-specific settings.

Save/recovery files embed the actual scheduled position order, the shuffle option,
and each game's starting FEN. The saved order is authoritative; no random seed or
original ballot file is needed to reconstruct it. Existing files without the
shuffle option load with it unchecked, preserving their saved order. Reopening
or replaying uses those saved positions even if the
original ballot file was moved, edited or removed. PGN/PDN exports retain the
appropriate starting FEN for each recorded game. Ballot tournaments use save-file
version 4; older ZGUI versions reject them rather than ignoring the openings.
Ordinary tournaments retain their existing save formats.

### 7.2 Playing the tournament

**Play** becomes available after creating or loading pairings. Clearing the
pairings disables it again. Click **Play** to start pending games. ZGUI starts
games up to the configured
concurrency limit while respecting engine availability. Each simultaneous game
needs its own available engine instances and non-conflicting DXP resources.

#### Tournament log

Each tab has a read-only event log at the bottom. It stays visible. Drag
the divider above the log to change its height. Right-click to copy text,
select all displayed entries or save them. **Save As...** suggests the current
tournament name with a `.txt` extension. For example, a tournament named
**GWD Trial** suggests `GWD Trial.txt`.

Right-click the tournament log and choose **Edit engines...** to open the
Engines dialog for that tab’s game. Double-click a registration to edit it.

After saving, click **Play** in the same stopped tab. ZGUI checks the paired
engines and any time-forfeit adjudicator against the current registry before
preparing instances. For example, after a copy-budget error you can correct
**gui-readonly-data** or **gui-exclude-data** and retry without recreating
the pairing. Updated UCI options also apply on the next Play.

You can rename a registered engine. ZGUI checks the other identity fields,
updates the tournament labels and logs the rename. The pairing keeps its
original keys so an existing CLI session and SPRT comparison still work.

After both engines start, the tournament database records each side's options in
`white_options` and `black_options`. Values are plain text strings. ZGUI uses
the UCI settings sent for the game, Hub parameters and registered DXP parameters.
If an engine's options change, the log compares them with its previous game,
even when the colours have swapped. For example, you might see
`Logger options changed since game 1: Hash 16 → 77 (game 2)`.

These records exclude GUI settings, environment overrides, button actions
and options whose names suggest passwords, licence keys, tokens or similar
credentials. This name check cannot recognise every private value. Review the
file before sharing it, particularly for paths or custom text options.
The comparison does not inspect the contents of executable or data files.

Older games with option fingerprints can still be compared, but their
warnings only name the changed options. Games with no option record are skipped.

**Mixed engine options** means that at least one of the two selected engines
used different settings across games with results against the other engine.
The comparison still includes the games in the usual order. For a controlled
test, run a new tournament with consistent settings.

If a registration was deleted or its identity changed (for example, new
arguments or environment overrides), restore the original registration or
start a new pairing. ZGUI does not substitute a different engine by name
or list position. Played games and their SPRT evidence remain intact. For a
benchmark, start a separate tournament when changing playing strength so
the results refer to one configuration.

By default, **[INFO]** is green, **[WARNING]** is blue
and **[ERROR]** is red. Right-click the log and uncheck **INFO**, **WARNING**
or **ERROR** to hide that type in this tab. All three are checked by default.
Check a type again to restore its entries in their original order.

Entries start with the local date and time down to milliseconds, just like
the main game log. They identify game starts, results and reasons, errors,
and referee actions such as changing a result or rescheduling a game.
Closing a tournament logs each game stopped by the close as **[WARNING]**.
Its result stays `*`. Engine crashes still appear as **[ERROR]**.
The summary groups game numbers by cause, including crashes and search
timeouts. See each game's result line for the engine, side and details.

The tournament database keeps the complete event log, including the final
summary when play finishes or the referee stops the tournament. Each entry
in the JSON export’s `event_log` has a `timestamp`, a `severity` (`info`, `warning` or `error`)
and a `message`. Game results, reasons and engine diagnostics remain separate.

ZGUI normally queues new events for saving within about a second.
When a game starts, its launch details and log entries can wait up to
three seconds to share a save. A busy disk can delay completion.
Closing the tournament waits for pending writes. A log-only save
leaves the PGN or PDN file unchanged. A log-only failure is reported
separately unless a tournament save failure is already active. Repeated
attempts with the same save error produce one message. The next successful
tournament save adds a recovery notice. While the tab stays
open, ZGUI keeps the pending entries and retries when another event arrives
or you save the tournament.

Loading a tournament restores the original timestamps and colours. Opening
it for inspection leaves the log unchanged. Resuming play appends new events.
Older files without a log start with an empty history. Replacing the pairings
starts a new log. Adding a Swiss round keeps the previous rounds’ entries.

The pane and **Save As...** include all matching entries, with no line limit.
Filters leave the tournament database and CLI replies unchanged.

#### Automatic engine instances

With **Concurrent games** above 1, ZGUI prepares private UCI/Hub execution
locations before starting the tournament. Every UCI/Hub player uses a private
instance, including the first: its tournament games do not mix the original
directory with copies. DXP registrations keep their existing exclusive locations
and endpoints. A registration remains one named participant. The cross-table, PGN/PDN,
CLI results, opening pairs and SPRT continue to refer to the original engines.
Instances never appear as extra registrations in **Engines...**.

Preparation runs in the background. Pending rows show progress and copied byte
counts. `query_tournament` reports `state="preparing"` and an
`instance_preparation` object with capacity, ready, done_bytes, total_bytes,
detail and error. The GUI and CLI use the same setup, preparation and game runner.
**Stop**, `stop_tournament`, and closing the tab can cancel preparation.
Preparation failures leave games unplayed (`*`) and explain the error; they do
not award a win/loss or silently lower the requested concurrency.

You can still change concurrency while playing. Increasing it prepares additional
capacity together while existing games continue. Decreasing it lets running games
finish and limits new starts. A tournament started at 1 uses its original engine
locations. Changing it above 1 waits for those locations to become idle, freezes
templates, then uses private copies for subsequent games. After preparation,
reducing the value to 1 continues to use its private instances. Resuming a saved
tournament that used private instances also retains that policy, even at 1, and
checks the current generation. A settings/template change after play began marks SPRT evidence
amended; it does not change the calculation or recorded opening order.

If an original engine is busy, the **Reason** column identifies the engine
and its current use. For example,
`Waiting for Scan 3.1 (engine6) (Playing black in Game 42 against Human)`
means Scan is playing in a separate game.
For a tournament game, the message includes the tournament name and game
number. If the message says **Annotator**, choose **Close Annotator** in
the analysis area to release it. ZGUI shows one busy engine at a time and
resumes preparation automatically when all required engines are available.
The tournament log records the reason as a warning when the wait begins
and again if the blocking engine or its activity changes. Byte counts appear
once the copy size is known.

Options, environment, feature flags and internal INI paths are copied from one
snapshot per registration. Adjudicators get dedicated instances, including when
one is also a player. Writable files stay private. Private instances are reused
within that run; engine-written learning/experience state can accumulate in each
instance and is discarded when that run ends. Disable engine learning/experience
for comparisons that require a fixed engine state. Settings snapshots and source
file metadata identify generations; saved tournaments contain those fingerprints,
not private directories or an installation archive. JSON exports with instance
fingerprints use storage version 6 or later. This number is separate from the
SQLite schema version.

The engine must support relocation. Selected INI/config files must be inside
its directory and are rebound to the copy. Undeclared filesystem links are
rejected. Absolute paths embedded inside engine arguments, environment values or
configuration text are not rewritten: configure writable paths relative to the
engine working directory. Read-only data can be shared as described above.
Automatic DXP multiplication is currently unsupported because endpoints cannot
yet be rebound safely. A two-engine match containing a DXP player therefore
requires concurrency 1. Existing multi-engine schedules can still run independent
DXP registrations in parallel when their directories/endpoints are free, while
each DXP registration remains exclusive. `dxp-port=0` is unchanged.

Before copying, ZGUI estimates the space for each private instance plus one
template per copied engine. Declared data goes directly into each instance
through a link or a fallback copy. All tournaments in this ZGUI session share a
**1024 MiB (1 GiB)** default budget. To change it, right-click the engine list
in **Engines**, choose **Engine instance copy budget...** and enter a positive
whole number of MiB. ZGUI saves the setting in `prefs.json` as
`engine_instance_budget_mib` for both games.

The new limit applies to subsequent preparations and increases in concurrency.
Lowering it leaves active games running. If preparation exceeds the budget,
the Reason column and tournament log show the additional space needed,
each engine’s share and the space already reserved in MiB, the same
unit as the configured budget. Each engine’s total includes its new instances
and any new template. For example, four instances at 50.9 MiB each plus a
50.9 MiB template need 254.5 MiB. Increasing concurrency only adds the
new copies. If some instances need more fallback copies than others, ZGUI
shows their average size. Totals are calculated before rounding.

After each successful batch of copies, the tournament log shows the same
breakdown in one **[INFO]** entry. If you increase concurrency, the next
entry covers only the additional copies.

To reduce copying, use
**gui-readonly-data** to mark files and directories the engine never
modifies, such as endgame tablebases (EGTBs).
If symbolic links are unavailable, private copies still count against the
budget. You can also raise the budget or reduce concurrency, then click **Play** to retry
the same pairing. Files written later by engines can use additional space.

Cache location: **$XDG_CACHE_HOME/ZGUI/engine-instances**, or
**~/.cache/ZGUI/engine-instances** on Linux; **%LOCALAPPDATA%\ZGUI\engine-instances**
on Windows. Workspaces are private and locked. Normal stop/completion removes
unused workspaces after all users finish. The Engines list's context menu has
**Clear engine instance cache** for orphaned idle workspaces; active workspaces
and unrelated directories are left intact. Windows may scan or block copied
executables: launch diagnostics include the actual failure and executable path.
Native Windows QA is still needed for this feature.

Reservations apply across all tournaments, ordinary games and annotators. A busy
row identifies its engine and the tournament using it. Competing tournaments use
**oldest-waiting-first** allocation: a waiting turn keeps its place through timer
updates. After a game starts or finishes, the tab waits one second before
launching another game. If several delays expire between updates, the earliest
eligible turn goes first. Ties follow queue registration order.
Both engines must be available together. After starting one game, that
tournament rejoins behind existing waiters for its next game. A younger turn
normally cannot take an engine needed by an older waiting turn. If that older
turn cannot start because one of its engines is already in use, one younger game
may borrow its otherwise idle shared engines. This allowance is spent only when
a game actually starts, survives timer updates, and applies once per older turn.
Further conflicting games wait until that older turn starts or leaves the queue.
This bounded backfill avoids stranding all idle engines without permitting
unlimited bypass. Games using unrelated engines can continue. Stop or Close removes the tournament's waiting turn.
Separate engine registrations represent separate instances; DXP endpoint conflicts
still count as shared resources.

The pairing grid shows game number, round, White, Black, result, and reason.
Click a running row to display and follow that game's current tree in the main
window. Finished games can be selected and browsed in the same way as other
completed games.

Starting a game selects its row. Rows that already fit stay in their current
place; the grid scrolls only when needed to reveal a started row. Between starts,
you can scroll the list manually without it snapping back on each timer update.

Double-click a saved tournament game to load it into **Game History** and display
its board, moves, comments, variations and effective result. If that game is
already present, ZGUI selects the existing entry; reopening the same event does
not add another copy. Identity includes the tournament, game number and replay
attempt, so distinct ballot games are retained. A referee's changed result updates
the existing history header without replacing its moves or annotations. Live games
retain their existing selection path. Unplayed rows have no saved game to open.
Viewing saved games starts no engines, reserves no engines and does not rewrite
the tournament file. Entries remain available after the tournament tab closes.

Click **Stop** to stop the tournament's active games and pending scheduling.
Incomplete games keep result `*` with **Referee stopped tournament**, including
when stopped during engine initialization. Already completed games retain their
result and reason; actual engine errors remain diagnostic errors. Play and Stop
are disabled while shutdown completes. Incomplete games remain available for
review or rescheduling.

### 7.3 Results and rescheduling

Right-click a pairing to set its result manually. The result spelling depends
on the tournament's game:

| Result | Chess | Draughts |
|---|---|---|
| White wins | `1-0` | `2-0` |
| Draw | `1/2-1/2` | `1-1` |
| Black wins | `0-1` | `0-2` |
| Unfinished/unknown | `*` | `*` |

Chess standings award one point for a win and half a point for a draw.
Draughts standings award two points for a win and one point for a draw.

**Clear pairing** starts a fresh pairing/tournament after confirmation and keeps
the earlier tournament files. It is unavailable while games are running or
stopping. Use rescheduling to retry an individual game.

The **Reason** column shows the actual rule or clock cause when available:
checkmate, stalemate, repetition, move-count/endgame draw rules, or which side's
clock expired. Rules-based endings identify the orchestrator, for example
**Orchestrator declared draw by repetition; repetitions=3**. A chess timeout can still be a draw when the opponent cannot mate;
the explanation is retained. Engine endings identify the engine and colour, with
the raw protocol reason code when supplied. An unspecified engine ending does
not identify a rule-based cause. These descriptions preserve the existing result
and are saved with the tournament. Older completed rows retain their saved text.

A referee result edit retains the original reason and appends, for example,
**GWD (Black) claimed win (DXP reason 3). Referee declared win for Black**.
The same wording applies to both games: **Referee declared win for White**,
**Referee declared win for Black**, or **Referee declared draw**. With no original
reason, only the declaration is shown. Further edits replace that declaration.
Clearing the override with `*` restores the played result and its reason,
even after saving and reopening the tournament. ZGUI stores the original
reason separately from the referee decision. The wording in the **Reason**
column does not determine whether a game can start again.
Older numeric “Operator set result to …” annotations are recognized on loading.
Use **Reschedule selected game** to clear a game's result and make it pending again.

#### Adaptive concurrency

**Concurrent games** sets the maximum for this tournament. **Adaptive** is
checked by default for both games. **Effective** shows the current limit on
new starts. A reduction lets games already running finish normally.

- Each tournament adapts independently. At an established limit, three
  qualifying failures in the last five attempts halve the effective limit,
  rounding down. For example, 8 becomes 4.
- The failures must involve at least two registrations or an engine that
  previously started a game successfully during this run. If only one engine
  fails and it has never started successfully, ZGUI still reports and retries
  its failed games. Those failures alone cannot lower the limit, trigger a
  cooldown or interrupt recovery for healthy pairings.
- At a limit of 1, three such failures delay further launches for 30 seconds.
  The countdown appears next to **Effective**. Play resumes automatically.
- ZGUI tries one more slot after a run of successful launches equal to the
  current limit, with a minimum of three. Moving from 2 to 3 takes three
  successes. Moving from 5 to 6 takes five. A qualifying failure resets the
  streak.
- For long games ZGUI can also try one more slot after ten minutes at the
  same limit if at least one game launched successfully there and no
  qualifying launch failed. Each increase needs a fresh success. Neither
  route can exceed your configured maximum.
- Every increase is a trial. One qualifying failure during the trial returns
  to the previous limit. The trial ends after as many successes as the new
  limit, with a minimum of three. The initial limit and limits reached by
  reducing concurrency are already established.
- ZGUI remembers a failed trial as the **trouble level**. At first it requires
  four times the usual successes to try that level or higher, and the
  ten-minute shortcut is disabled for those increases. For example, after
  stepping back from 5 to 4, the next target is 16 successful launches.
  Repeated failed trials double the multiplier up to 16. Every ten minutes
  without a qualifying failure halves it. At 1, ZGUI forgets the trouble
  level. Halving concurrency or establishing a limit above the trouble
  level also clears it.

Each game attempt, including an automatic retry, counts once. Success means
both engines initialized. A crash during play, time forfeit or referee stop
does not count as a launch failure. ZGUI uses launch outcomes only. Heavy
CPU load alone will not trigger a reduction, and the copy budget still
needs to cover the configured maximum. The log shows reductions and cooldowns
as warnings and increases as information.

Clear **Adaptive** to keep a fixed limit. Changing the maximum or toggling
**Adaptive** restores the configured limit and clears the recovery history, trouble
level and cooldown. Tournament files save the maximum and checkbox. Older files default
to Adaptive on. Each new Play or reload starts fresh with no previous launch
failures counted for adaptation. Saved game records and retry history remain.

#### Automatic retry after an engine launch failure

If an engine fails to start or initialize on the first attempt, the game
remains `*` while the other scheduled games play. Once all eligible games
have finished, ZGUI automatically reschedules those launch failures once.
In a Swiss tournament this happens at the end of the current round.

The retry uses the same game number, opening, colours and tournament settings.
Only the current result counts in the standings and SPRT. ZGUI archives the
first attempt and its diagnostics in the saved tournament. At the end of the
retry pass the log lists the affected games. For example:

```text
Warning: Games 11, 21 launched after rescheduling
Error: Game 31 failed to launch after rescheduling
```

A second launch failure leaves the result at `*` for the referee. Crashes
during play, referee stops and games with referee results do not trigger
automatic retries. When play ends, the log lists games stopped by the
referee in blue. Crashes during play appear in red with the reason reported
by the engine connection. A timeout or disconnection retains its own reason.
After **Stop**, the summary appears once the active games have stopped.
To try again manually, use **Reschedule selected game** and **Play**.

#### Diagnosing an engine launch failure or crash

For a failed launch or confirmed crash during play, right-click the game in the
tournament list and choose **Show diagnostics...**. The command is available
when the current attempt has a report. Older tournament files may
contain only a reason.

The launch report identifies the side, registration, runtime directory, executable,
PID (if available), startup stage, elapsed time and timeout. It records the
process status **before** ZGUI cleans up the game. An exit code or signal
describes how the process ended. A timeout with the process still running
means ZGUI was waiting for a response. An exit code alone may not explain
why the engine stopped.

If an engine exits unexpectedly during play, the Reason column names the engine
and its colour. **Show diagnostics...** gives the process ID, exit code or signal
when available, and the last part of each output stream. For a remote DXP
engine ZGUI cannot confirm a process exit from a disconnect alone.

Both reports retain up to 16 KiB per stream by default. Change the limit under
**Preferences > Engines**. Only stdout is interpreted as engine protocol traffic.
Use **Launch engine** in the engine editor to investigate a repeatable failure.

The JSON export stores launch reports under `record.launch_diagnostics` and
crash reports under `record.interruption.diagnostics`. The interruption also
identifies the side, registration, engine key and exit status for a crash.
Rescheduling moves the report into that record's attempt history. Review
the file before sharing it because engine output can include local paths
and sensitive settings.

#### Reason reference

These are the fixed reason families currently produced by ZGUI. Names, sides,
counters, protocol codes and error details vary; saved older rows can retain
legacy wording. Engine claims describe what the engine reported, rather than
asserting an independently verified rule cause.

| Source | Reason text / meaning |
|---|---|
| Chess rules | **Orchestrator declared checkmate**; **Orchestrator declared draw by stalemate**, **insufficient mating material**, **75-move rule**, or **fivefold repetition**. |
| Accepted chess claims | **Orchestrator declared draw by 50-move rule (claim accepted)** or **threefold repetition (claim accepted)**, including the **intended** variants. |
| Draughts rules | **Orchestrator: White has no legal move** or **Black has no legal move**; **Orchestrator declared draw by 5-move endgame rule**, **16-move endgame rule**, **repetition; repetitions=N**, or **25-move rule; reversible_plies=N**. |
| Adjudication | **Adjudicator engine evaluation score comparison threshold cp (White perspective)** plus the flag-fall cause; failure leaves * for referee attention. |
| Clocks | **Orchestrator: Flag fell for white/black**, optionally with **engine move deadline expired** or **idle move deadline expired**. A chess timeout draw adds **opponent has insufficient mating material**. |
| Engine reports | **Name (White/Black) claimed draw**, **claimed win**, **resigned**, or **ended game**, with raw **DXP reason N** when provided. Unrecognized details are preserved. A fallback can say **Engine ended game** with side or no-move information. |
| Referee actions | **Referee stopped tournament**; **Referee declared win for White/Black**; **Referee declared draw**. A declaration follows the original cause when present. |
| Closing | **Stopped: tournament closed**. Click **Play** after loading to start this game again. |
| Crash recovery | **Interrupted before a result was saved**. Check the game and use **Reschedule selected game** to replay it. |
| Scheduling | **Running**, **Waiting for engine Name**, optionally **in use by …**, **Waiting for engine allocation**, optionally naming a tournament, **Stopping**, **Stopped**, or a blank pending row. |
| Configuration / failures | **Missing engine**, **Could not start: …**, **Capture failed: …**, or the actual runtime diagnostic, for example an unexpected process exit. Details are open-ended. |
| Fixed-depth timeout | **Orchestrator: Fixed-depth search timeout for GWD (white) after 120 s**. The result remains `*`. |
| Fallback / imported records | **Game finished**, **Draw**, **Unknown result**, **Played result**, legacy **Manual result**, or the saved reason. **Bye** identifies an unplayed Swiss bye. |

This reference describes displayed causes; it does not add adjudication rules.

The cross table ranks engines by points, wins, Sonneborn-Berger score, and then
name. Drag any column divider, including the one after **Engine**, to change its
width. Result refreshes retain those widths; statistics widths also survive
participant changes. It also shows the individual matchup results. In a head-to-head event
with only two engines, their SB totals are equal; use Points to read the match
score.

### 7.4 Saving and loading tournaments

**Upgrading from 1.4.** Use **Load…** to import an existing tournament JSON
file. ZGUI keeps the original and saves ongoing play in a SQLite tournament
file (`.zgt`). On Windows, install a thread-safe `sqlite3.dll` beside
`zgui.exe`. ZGUI 1.4 cannot open a `.zgt` file. To share the games with
someone using 1.4, export PGN for chess or PDN for draughts.

- **Save…** and **Load…** are disabled while this tab is running or stopping.
  Other tournament tabs can continue running while an idle tab loads a file.
  During play, the tournament tab sends results to a background writer.
  Scores can appear in the grid before the database and game file are updated.
- Changes and results save automatically. Use **Save** to choose the `.zgt` file.
  **Load** opens a saved tournament in its own tab without starting it. Opening
  the same file or tournament identity again selects its existing tab. Other
  tournaments may continue running; two tabs cannot write the same database or
  publication file.
- The tournament PGN/PDN is created beside the database as games finish.
  Move the database and its linked PGN/PDN together.
- An older or externally changed PGN/PDN is preserved rather than overwritten.
- Engine definitions must match the saved identities. Renaming the tournament
  is safe; changing an engine's executable, registered protocol ID/name, arguments
  or INI contents can leave old rows without a matching engine. See below.

Before a file is chosen, recovery files live in the per-user application
configuration directory. Save errors appear in the tournament title and pause
scheduling so the error can be resolved without losing results.

Closing a tab with **Close tournament** (or its X where available) offers **Save / Discard / Cancel**
and warns that its running tournament will stop. Save chooses a file, then stops
and captures the games before writing the final state. Discard stops and closes
without an explicit save; existing recovery and published files remain. Cancel,
including cancelling the save-file picker, leaves the tournament running.
A final save failure leaves the stopped tab open so you can recover its data.

Closing the Tournaments window applies this to every tab. All choices and save
locations are collected before any tournament is stopped; cancelling any prompt
leaves them all open. Minimize keeps tournaments running. Closing ZGUI also
protects every tournament. There are no hidden tournament sessions after closing.
On exit, ZGUI captures running games before the final save. Clearing Game
History during shutdown leaves unchanged, finalized tournaments on disk
without rewriting them.

**Resume a saved tournament.** Open **Tournaments**, click **Load…**, select
the `.zgt` file and click **Play**. ZGUI does not automatically reopen the
tournament when you restart the application.

| What happened before saving | What happens when you click Play |
|---|---|
| A game was pending, preparing or waiting for an engine | It remains eligible to start. |
| Closing the tournament stopped a game | **Stopped: tournament closed** rows start again from their scheduled opening. |
| You clicked **Stop**, a game failed during play or a crash interrupted a saved running game | The result stays `*` for review. Set a result or use **Reschedule selected game** before playing it again. |
| A game finished or received a referee result | The result is preserved. |

### 7.5 Chess tournament details

Chess engine tournaments use **Tournament...**. Select
registered UCI engines, a starting FEN, time control, pairing type and concurrent
game count, then use **Create pairing** and **Play**. The default is 5+3 sudden
death. Single and double round-robin and the existing Swiss pairing heuristic
are available. With no ballot, every game uses the supplied starting FEN.
Alternatively, load an opening ballot to play every position with colours
reversed; optional shuffling keeps each two-game opening pair together (section 7.1).

Chess standings show one point for a win and half a point for a draw. The
existing tie-break order is points, wins, Sonneborn-Berger, then name. A Swiss
BYE awards one point and counts as a win in that tie-break; it starts no engine
and creates no played PGN. This retains the existing tournament conventions,
which are not a claim of compliance with FIDE Swiss regulations. Finish or
resolve the current Swiss round before creating the next one.

Tournament games force Ponder off at runtime, even when an engine has it saved
as true. Saved options and ordinary games keep their own choice. Saving a UCI
registration stores its options with that registration in `engines.json`.
Comparisons require separate installed directories and executable copies; different
private options or environments cannot bypass that rule. Existing registrations
without private options still read their executable-side `.params.json` file until
saved in the engine editor. The storage format is retained; this is an installation
uniqueness rule, not an automatic settings migration.

Automatic private instances let a two-engine UCI/Hub match run more than one
game at a time; the participant count no longer limits it to one game. Rows waiting for a busy engine say so. Concurrent active
searches still share CPU capacity, and both players' processes retain their Hash
memory. Choose Threads, Hash and concurrency to fit the machine; ZGUI does not
allocate cores automatically or claim that such games are isolated measurements.

Completed games, manual results and attempt history use the existing recovery
workflow. Chess saves a `.zgt` tournament and a companion **PGN** with
the game's start date, actual moves, comments and variations. Externally changed
PGNs are preserved. Loading restores records without starting processes; use
**Play** to continue pending rows. A stopped or failed row remains unfinished
with an explicit reason. Only initial engine launch failures qualify for the
automatic retry in section 7.3. Use a manual result or **Reschedule selected
game** for unresolved rows. A flag fall uses the selected **Time forfeit**
policy. The default remains a normal rules-based result. Loading a draughts file opens/selects a draughts tab;
loading a chess file opens/selects a chess tab.

### 7.6 Tournament files in detail

Each chess or draughts tournament has its own **.zgt** SQLite database.
It contains the settings, engine identities, opening order, pairings, results,
reasons, game records, SPRT settings and complete event log. ZGUI commits
a result and its log entries together. Normal results update the affected
rows, so previously finished games do not have to be written again.

Each tournament has its own writer. While it saves one batch, ZGUI can
display more results and collect changes for the next batch. It keeps log
entries in order and updates the live PGN or PDN after the database commit.
A crash can lose changes still waiting to be committed.

Explicit saves, exports, switching tournaments in a tab and closing can
take longer because they wait for outstanding writes. If a result save fails,
ZGUI pauses scheduling and reports the error in the tournament log and title.
Keep the tab open, resolve the storage problem and use **Save** to retry.
Check the saved results before resuming play.

**Recover after a crash.** Open **Tournaments**, create a new tab and click
**Load**. The file picker starts in the per-user recovery folder for an
unnamed tournament. Choose the most recent matching file, for example
`Tournament1.2026-12-29_14-03-08.123456.zgt`. If you already used **Save**,
open the file you chose. Check the results and use **Play** to resume pending
games. A saved running game appears as interrupted. Use **Reschedule selected
game** to replay it. A launch still awaiting its first save may appear pending.

Two running copies of ZGUI can both create Tournament1. Automatic filenames
include the local date and time down to six fractional digits. If the name
is taken, ZGUI waits one millisecond and tries again. The internal tournament
ID stays the same when you rename or save the tournament. A file lock prevents
another process from writing the same tournament. SQLite may create a temporary
`-journal` file. Leave it in place after a crash so SQLite can recover.

**Save** chooses a named database. The first successful save outside recovery
removes the old recovery files. Later saves under a different name leave the
previous database and its games in place. Save errors pause scheduling and
appear in the tournament title. Replacing a pairing with played records starts
a separate tournament and preserves the earlier files.

**Import an older tournament.** Select the original `.json` file in **Load**.
ZGUI saves a separate `.zgt` beside it when the folder is writable. It preserves
the JSON, any existing database and the older PGN or PDN. Use the new database
for subsequent sessions. Older standings without game records cannot restore
missing moves. Keep the original game archive.

Engines are matched by saved identity keys based on
the executable, protocol ID, arguments, initialization text, INI path/contents
and DXP connection settings. The registered protocol ID is also the name shown
in engine selection; changing it can change the identity. Renaming the tournament
does not. Changing identity fields can leave older rows showing **Missing engine**;
restore the earlier engine configuration to resume those rows.

ZGUI records reportable UCI option values for comparison (section 7.2).
They do not form part of the engine identity key. Resumed or replayed games
use the matching registration's current options. Keep a copy of the engine configuration used for
a comparison, and avoid changing it during a fixed match or SPRT experiment.

**Live game file.** As games finish, ZGUI appends them to a companion
PGN for chess or PDN for draughts. Games may appear out of order. Use the
`GameNo` and `Round` headers to identify them. Byes are omitted. A referee
correction or reschedule rebuilds the file from the current attempts.
The database keeps the original played result, comments, variations and
previous attempts. Move the database and companion file together after
closing the tab. Loading repairs missing or stale publications. If ZGUI
detects an external edit, it preserves that file and chooses another name.

**Export a copy.** Right-click the games grid and choose **Export tournament...**.
Choose a new filename. Exporting waits for pending writes and leaves the live
database and companion file in place.

- Choose **Games** for a chess `.pgn` or draughts `.pdn` in pairing order.
  The export includes the current attempts and omits byes.
- Choose **Tournament JSON** for a snapshot of the tournament, including
  settings, game records, earlier attempts and the log. Loading the JSON
  follows the import procedure above. Keep the `.zgt` file for ongoing play.

In a JSON export, each game's `reason` is the displayed explanation.
New records keep `record.row_state` and `record.played_reason` separately.
`record.manual_result` holds the referee override, if any. Older files
can lack these fields. For live progress, use `query_tournament` (section 11).

### Time forfeit adjudication

The tournament's **Time forfeit** selector defaults to **Orchestrator**. This keeps
the normal rules-based timeout result: usually a loss for the side whose flag fell,
with the chess insufficient-mating-material exception still able to give a draw.

Alternatively, choose a registered **Hub** engine for draughts or **UCI** engine
for chess. DXP engines cannot adjudicate arbitrary positions. The analysis-time
and cp-threshold edits then become enabled. Defaults are **1.0 seconds** and
**200 cp**. The time must be positive and at most 3600 seconds; the threshold
must be positive and at most 1000000000 cp.

When a flag falls, ZGUI first checks the existing game rules for a result already
decided on the board, such as checkmate, stalemate, or a rules-declared draw.
That result and its reason take precedence; no adjudicator is started.
Otherwise, both players shut down and ZGUI analyzes the unchanged final position
in a fresh instance of the selected engine. A playing engine may also
be the adjudicator. Its suggested move is never added to the game. The budget
applies to the search, excluding startup/shutdown; an engine may return early.
All comparisons use the adapters' normalized **White-perspective** evaluation:

| Evaluation | Result |
| --- | --- |
| Score >= +threshold | White wins. |
| Score <= -threshold | Black wins. |
| Score inside the band | Draw. |

This evaluation policy is symmetric: either side can win, including the side
whose flag fell. It is not capped at a draw for that side. The separate
**Orchestrator** policy continues to use the normal timeout rules.

The **Reason** column names the adjudicator and records the comparison, for
example `Adjudicator Scan evaluation 300 >= 200 cp (White perspective)` or
`Adjudicator Scan evaluation -100 > -200 cp (White perspective)`, followed by the
original flag-fall cause. Positive/negative mate scores adjudicate a White/Black
win; absent or ambiguous scores do not become zero. Failed, unavailable or
cancelled analysis leaves `*` and an explicit reason for referee attention.
Engine crashes and other non-clock failures retain their existing handling.

The existing reservations protect the adjudicator alongside the two players for
the whole game, across tournaments and annotators. A shared adjudicator can
therefore limit tournament concurrency. It starts only after both players stop;
the GUI remains responsive during its search. Stopping the tournament also
cancels adjudication. This policy is optional and should be fixed before play if
you intend to treat a comparison as a preplanned SPRT experiment.

Interactive CLI examples:

```text
run_tournament engine1="GWD" engine2="Kingsrow" time_forfeit=loss
run_tournament engine1="GWD" engine2="Kingsrow" time_forfeit="Scan" adjudication_time=1.0 adjudication_threshold=200
```

`time_forfeit=loss` selects the normal orchestrator rules, including timeout-draw
exceptions; it is the default. Otherwise `time_forfeit` is a unique engine name.
The matching `time_forfeit_id` or `time_forfeit_key` selector can disambiguate
registrations, using the IDs/keys from `list_engines`; supply only one selector.
`adjudication_time` is seconds and `adjudication_threshold` is cp. Supplying either
requires an engine policy. Decimal CLI values use a dot. The policy is configured
through the same tournament controls and execution used by the GUI.

An adjudicated tournament saves its engine identity, display name, time and
threshold in the database. JSON exports require storage version 5 or later.
Existing older files retain the orchestrator policy. Loading a file with a
missing adjudicator displays **Missing engine** and prevents starting those games
until that registration is restored or the policy is explicitly changed. Changing
the policy on a paired event uses the existing Apply/Revert settings workflow;
it does not silently reinterpret completed game records.

### 7.7 Live SPRT comparison

Expand **SPRT comparison** below the tournament games table. Choose **Candidate**
and **Baseline** using its independent selectors; **Swap** reverses them. The
existing engine checkboxes continue to filter standings. They do not change this
comparison once pairings exist. Drag the splitter to resize the pane, or collapse
it to give the space back to the games table.

Use **SPRT settings...** to set H0/H1 in **logistic Elo** and alpha/beta as
fractions. Defaults are 0 and 5 Elo with alpha=beta=0.05. H0 must be below H1;
alpha and beta must each be positive and their sum below 1. This is a paired
**generalized sequential probability ratio test (GSPRT)**, labelled SPRT in the
interface. It estimates the five outcome probabilities under each Elo hypothesis;
it does not assume a fixed draw rate. Normalized Elo is not supported in this model.

Alpha is the target risk of supporting H1 when H0 is true; beta is the target
risk of supporting H0 when H1 is true. For H0=0 and H1=+5 Elo, 0.05/0.05 targets
5% errors at those hypotheses. Lower rates generally require more evidence.
They do not mean a 95% probability that the candidate is better.

The left table counts two-game scores from the candidate's perspective:

| Pair score | Outcomes |
| --- | --- |
| 0 | Two losses (LL). |
| 0.5 | Loss and draw (LD/DL). |
| 1 | Two draws or a win and loss (DD/WL/LW). |
| 1.5 | Win and draw (WD/DW). |
| 2 | Two wins (WW). |

Only games against the selected opponent count, for chess and draughts. Each
scheduled opening must have exactly two games with colours reversed and the same
starting FEN. A double round-robin ballot provides these pairs; duplicate ballot
FEN entries remain separate. Without a ballot, a double round robin gives one
pair per selected opponent. Single legs and Swiss schedules are unavailable for
this view; an explanation is shown instead of a misleading calculation.

The graph shows the generalized log-likelihood ratio (LLR) and H0/H1 boundaries.
Hover over a graph point to see its opening-pair number, LLR, estimated logistic Elo difference from the candidate's
results through that point, and whether it is
the first crossing. All-win/all-loss samples have an infinite Elo estimate; this
is an empirical estimate, not an H0/H1 setting or a confidence bound. Positive evidence favours H1; negative evidence favours H0. Pairs enter in
scheduled opening order. If pair 8 finishes before pair 7, it waits. The view
replays this sequence and freezes its evidence sample at the **first crossing**.
The comparison uses one descriptive status line:

- **Running:** “SPRT inconclusive so far — 42 of 79 opening pairs included.”
- **Waiting for an earlier result:** “SPRT waiting for opening pair 43 — 42 of 79 pairs included.”
- **All selected opening pairs complete, no crossing:** “SPRT inconclusive — all 79 opening pairs included.”
- **Stopped with missing results:** “SPRT incomplete — 42 of 79 opening pairs included.”
- **Boundary reached:** “SPRT favours H1 (+5 Elo) — boundary reached after 57 opening pairs.” H0 shows its own Elo hypothesis.

The line stays on one row; narrow views shorten its drawing with an ellipsis,
without a status hover hint. For a finished tournament, the view
replays saved pairs using the current settings: it asks whether and when that
sequential test would have reached a boundary. An inconclusive result does not
establish that the engines are equal. Complete pairs outside the evidence sample
remain in the records. A missing or corrected result causes the view to
reconstruct the current sample and crossing from the saved effective results.

This display never stops a tournament. A fixed match can
continue after crossing, and an external runner can query `sprt=true` and issue
`stop_tournament` using the same calculation.

**Example: stopping early versus finishing the tournament.** Before playing,
choose H0 = 0 Elo, H1 = +5 Elo, alpha = 5% and beta = 5%. Under the test's
assumptions, alpha is the approximate long-run chance of favouring H1 when the
candidate is actually 0 Elo stronger; beta is the approximate long-run chance
of favouring H0 when it is actually +5 Elo stronger. These are error rates over
repeated tests, not a 95% probability that a particular conclusion is correct.

| Tournament behaviour | Example | SPRT interpretation |
| --- | --- | --- |
| Stop early | First H1 crossing at opening pair 42; stop playing. | H1 favoured at pair 42. |
| Finish all 79 pairs | First H1 crossing at pair 42; play the remaining pairs anyway. | The same SPRT decision at pair 42; all games remain in the full-match results. |
| Finish without crossing | Neither boundary reached after all 79 pairs. | Inconclusive; this does not establish equal strength. |

The error-rate interpretation is the same for the first two cases: continuing
play does not change the recorded first-crossing decision. A finished tournament
can replay the same specified test. Changing settings recalculates the analysis;
trying settings after seeing results until one gives a favourable answer does
not preserve the same 5% error claim. Running versus finished is not the relevant
statistical distinction; keeping the test fixed is.

The underlying saved/CLI provenance remains **configured_before_play** for a
complete design explicitly applied before play, **exploratory** for defaults or
settings chosen/changed afterward, and **amended** for referee changes or replayed
attempts. This records history; it is not independent proof of experimental
pre-registration. The alpha/beta rates are nominal, asymptotic GSPRT targets, not
exact finite-sample guarantees. Choosing hypotheses after seeing results does not
support the same error-rate claim as a preplanned test. A fixed, curated ballot
also differs from independent random sampling.

Explicit comparison settings are saved in optional versioned `sprt_view` metadata
inside the tournament database. Reopening reconstructs the graph and first crossing.
Older tournament files without this block open with exploratory defaults. Older
ZGUI versions may drop this view metadata when resaving; game records are unaffected.
In **SPRT settings**, **OK** accepts the values and closes the dialog. **Cancel**
leaves the settings unchanged. Accepting unchanged settings preserves the
existing design declaration.

The calculation is independently implemented and checked against the logistic
likelihood reference in [Fishtest's statistical documentation](https://official-stockfish.github.io/docs/fishtest-wiki/Fishtest-Mathematics.html).
Fishtest is a reference, not a runtime dependency.

## 8. PGN, PDN and FEN

### 8.1 Opening game files

Choose **File > Open game** (**Ctrl+O**) for PGN or PDN. If the game cannot be
determined unambiguously, choose Chess or Draughts. ZGUI lists games with White,
Black, event, and result. Double-click a game to load it into the main window.
Games are validated on selection, with import warnings shown in the browser.

For draughts PDN, a malformed variation may be skipped while preserving the
surrounding game and later games. A variation whose numbered start lies outside
its parent line is skipped rather than moved to another position. For chess PGN,
an illegal move or malformed variation rejects that game; the current document
is retained rather than being partly replaced.

The loader reconstructs the starting position, mainline, and variations in
the game tree. Invalid moves are reported with their ply so a damaged game can
be located.

### 8.2 Saving game files

Choose **File > Save PGN** for chess or **Save PDN** for draughts (**Ctrl+S**)
to save the displayed game tree. ZGUI appends the game to the selected file; it does not replace games already in that file.
Choose a new filename when a one-game file is required.

The Game Tree window can also copy the current tree in its game file format.
Closing or replacing a changed standalone document offers to save it; Cancel or
a failed save keeps the current game and display.

### 8.3 PGN and PDN compatibility

For chess:

PGN preserves tag values (including custom tags), comments, NAGs and nested
variations. Repeated moves from the same position merge their comments, NAGs
and continuations, with a warning. Formatting and comment delimiters may be
normalized. Comments after a variation are associated with the preceding move
and may be printed before that variation on saving. Orthodox chess PGN is supported; null moves are rejected, and an
optional **e.p.** suffix is accepted after en passant. Legacy CP1252 files are
converted to UTF-8 with a warning; saved PGN uses UTF-8 without a BOM.

The chess reader accepts a spelling only when it identifies one legal move.
It tolerates redundant source file/rank/square disambiguation (`Ngf3`, `N1f3`,
`Ng1f3`), missing or incorrect `+`/`#`, promotion without `=`, long algebraic
or UCI coordinates (`e2-e4`, `e2e4`), a missing capture `x`, and lower-case
`n`, `r`, `q` or `k`. Lower-case `b` always means the b-file, never a bishop;
use upper-case `B` for bishops. Castling may use zeroes (`0-0`). Ambiguous or
illegal moves, a spurious capture `x` on a non-capture and an invalid promotion
piece remain errors. A different legal promotion piece means a different move;
the reader never substitutes one for another.

File/Open and database import report **Non-standard SAN normalised** at most once
per game, including spellings in variations. Normal GUI saving writes canonical
SAN with correct check/mate suffixes, so opening and saving cleans up those
spellings without changing the played moves.

Standard `[%eval ...]`, `[%clk ...]` and `[%emt ...]` annotations are read and
written as typed evaluation/clock data; unknown commands stay in the comments.
The standard evaluation command includes depth when known and reloads as the
engine score, including when its source was an annotator. The lossless export
option retains the original source. The normal export omits ZGUI-specific PV/depth and secondary annotator metadata.
An optional lossless mode is available through the export API using the existing
node-data extension. Analysis PVs never become played variations. Movetext wraps
at token boundaries near column 80; an indivisible comment or token may be longer.
Each imported game is limited to 16 MiB, individual tokens to 1 MiB and variation
nesting to 128 levels. Large collections are indexed a game at a time, with move
validation deferred until selection.

For draughts:

ZGUI exports standard result spellings `1-0`, `1/2-1/2` and `0-1`; the tournament
window uses draughts point results `2-0`, `1-1` and `0-2`. Both forms are accepted
on import. The special result `0-0` is preserved; `*` denotes an unfinished game.

Scores and clocks appear as readable comments. Additional `[%gwd ...]` comments
preserve typed node metadata for ZGUI round trips. Other programs may show
these extensions as ordinary comments or ignore their meaning. Literal user
comments resembling metadata are escaped on export. Equivalent capture spellings
are merged; conflicting metadata keeps the first value and generates a warning
naming the discarded fields. Comments and different continuations are retained.

### 8.4 Working with FEN

Chess FEN includes piece placement, side to move, castling rights, en passant,
and halfmove/fullmove counters. The normal chess starting position is:

```text
rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1
```

Draughts FEN lists the side to move and occupied numbered squares; for example:

```text
W:W31-50:B1-20
```

The FEN field shows the displayed position. Right-click the main board to:

- copy its FEN;
- choose **Paste FEN position from clipboard** to load a position;
- open **Setup position**;
- search that position in an open database.

In **Setup position**, select a piece type and click board squares to place or
remove it. Choose the side to move. **Start** restores the normal starting
position, **Clear** empties the board, and the FEN action parses the text entered
in the FEN box. **OK** sends the resulting position back to the main window and closes the dialog.
**Cancel** leaves the current position unchanged.

For chess, the same window has twelve pieces in two columns (White and Black).
The setup board always faces White, even if the main board is flipped. Incomplete
boards are allowed while editing, but **OK** requires a valid chess FEN. No
playable position or running game changes until replacement is accepted.

The FEN box is also the editor for castling rights, en passant and move counters.
**Paste FEN** reads this box, rather than the clipboard. In chess, **OK** also reads
pending text edits; draughts retains its existing behavior of requiring Paste FEN
first. Invalid text stays available for correction. If board editing would
replace pending typed text, a confirmation defaults to Cancel. After cancelling,
use Paste FEN or **OK** to read the text, edit the text to reconsider, or use
Start/Clear to replace it; further square clicks do not repeat the prompt.

Placing/removing a chess piece clears en passant and resets the halfmove counter,
while retaining the fullmove number. Castling rights are removed only when the
required king or rook is missing from its home square; edits never add rights.
Changing side clears en passant and preserves the other fields. Start restores
all starting fields; Clear sets no rights and counters 0/1. Enter any other
rights, en passant or counters explicitly in FEN. Validation checks the existing
chess rules and FEN structure, without proving full historical reachability.

Cancelling replacement or failing to save the current game leaves the setup
window open with its draft and text intact. Cancel/closing the setup window
leaves the main game unchanged. An accepted setup replaces the standalone board
through the existing save/discard workflow; it does not edit a running game or
its clock.

## 9. Game database

ZGUI uses SQLite databases for collections of chess PGN or draughts PDN games
and position search. The window layout, filters and import controls are shared.
New chess databases use schema 8, with explicit variant, key-format and game-identity
metadata. Existing schema-7 chess databases remain readable and writable without
automatic migration. Chess and draughts databases are separate files; one file
does not mix the games. **Open database** detects and validates the file's game,
then selects that game context. Each game retains its own database window;
opening another database for that game replaces its existing window after
validation. Unsupported or invalid files are rejected without replacing the
current window. Create a new database through **Create database**, rather than
opening an empty file.

Choose **Database > Create database** for a new `.sqlite` or `.db` file, or
**Database > Open database** for an existing one.

### 9.1 Importing games

In the database window, right-click and choose **Import PGN** for chess or
**Import PDN** for draughts. The progress view shows imported games, errors and
duplicates, and allows the import to be stopped. An `.import.log` file is written
beside the imported file. Chess log entries identify the game number and its
ending byte offset in the source; parser line/column numbers are relative to that
game. Fatal import errors include the failing PGN record. An invalid chess
mainline or variation rejects that
game; other valid games can still be imported. Column-one tag-like lines are
collection recovery boundaries even inside a damaged comment or variation;
indent literal tag-like lines in multiline comments. Draughts logs also record nonfatal
warnings for skipped malformed variations.

Duplicate detection compares complete canonical game content, including comments
and variations. Changed comments or branches remain separate records. Chess
schema-8 identity is the complete game with canonical legal SAN moves, including
correct check/mate suffixes. Original tag values, comments, NAGs and variations
are retained; source move spellings and whitespace outside those tokens are
normalized. Stored text uses conventional move numbers and parentheses.

Schema 7 retains its original token text, spacing, hash version and metadata,
including source move spellings such as `0-0`. Equivalent source spellings may
therefore remain separate games in schema 7. Its stored token layout is internal
data, not the GUI export format. Each database uses one identity policy; versions
are never mixed within a file. Older executables that support only schema 7
refuse schema 8. Position search and continuation statistics use the same keys,
tables and queries in both schemas.

Date (or UTCDate), ECO, WhiteElo and BlackElo also have typed database columns.
Unknown or malformed values become NULL in those columns while the original
PGN tags remain intact; the existing filters are unchanged.

For draughts, equivalent capture spellings identify the same game. Older
database identities are compared and upgraded as matching games are encountered,
so the first import against an older database may take longer. Opening a
supported older draughts database upgrades its internal format. An older ZGUI
that cannot understand the newer format refuses to open it. Keep a backup before
upgrading when you need to continue using an older executable.

The import progress window is modal: main-window menu shortcuts, including Quit,
are unavailable while it is open. Use its Stop action to cancel. Closing the main
window during import also requests cancellation and waits for the worker; games
already committed remain in the database.

Use **Rebuild position summary** only when the position index needs to be
recreated, for example after repairing or migrating a database.

### 9.2 Finding games

The game filters include White, Black, Event, Player, and a maximum number of
rows. Click **Apply filter** after changing them. Click the White, Black, or
Event column heading to sort; click it again to reverse the order. Double-click
a game to load it in the main window. Chess loads the complete PGN, including
comments and variations, through the same Save / Discard / Cancel protection as
opening a PGN file.

### 9.3 Searching for a position

The database board's context menu also offers **Paste FEN position from clipboard**.

Enter or paste a FEN in the position panel and click **Search**. The result lists
continuation moves with game, win, draw, and loss counts and provides matching
games where practical. Chess moves are shown in SAN. Only mainline positions
are indexed, including the starting and final positions; variations remain
available when loading the complete game. Position matching includes side to
move, castling rights and legally usable en passant, and ignores move counters.
Transpositions therefore find the same position.

The continuation grid counts occurrences: a repeated position in one game can
contribute more than once. The matching-game list counts distinct games. Wins
and losses are from the side-to-move perspective. Games with result `*` contribute
to occurrences but not to wins, draws or losses. A final position without a next
move can appear in the matching-game list without a continuation row.

Double-click a continuation row to play that move on the database miniboard and
search the resulting position. The FEN, continuation statistics and matching
games update together, so you can keep double-clicking to explore an opening.
This browsing leaves your main game unchanged. After editing the FEN or applying
position setup, click **Search** before choosing a continuation. If a stored
continuation is illegal, it is marked `(?)` and cannot be played.

The database board's context menu can copy or paste FEN and open the position
setup window.

When a database is open, enable **Search position in database** from the main
board's context menu. The database search then follows the position displayed
while you play or browse. If this option is enabled, the next main-board
navigation also replaces any position you explored inside the database window.

## 10. Preferences

Choose **File > Preferences**. Select **Chess** or **Draughts** at the top to edit
that game's appearance. The existing pages are reused for each game; switching
sections keeps both drafts and does not change the main board's selected game.
The dialog initially selects the game currently shown in the main window.

- **OK** saves changes for both games and closes Preferences. Enter activates
  OK by default.
- **Cancel** or Escape discards edits made since opening Preferences or last
  choosing **Apply**. The window's **X** asks for confirmation if edits remain.
- **Apply** saves changes for both games and keeps Preferences open. It is
  available only while there are unsaved changes.

On **Logs**, the game and tournament logs each have a **Font...** button and
a **Size** dropdown. Choose `<System size>` to follow the interface font size
without changing the typeface or colours. For a fixed size, select a preset
or type a positive whole number such as `17` or `17 pt`. Click **Apply** or **OK**.
Changing one log leaves the other unchanged.

Both logs default to the system size, using Consolas on Windows and DejaVu Sans
Mono on Linux. A fixed-width font gives the most even spacing in SynEdit.

Click **Choose...** beside a colour sample to change it.
**Game log** has separate colours for Orchestrator (green), Runner (blue)
and Engine (black). **Tournament log** has Info (green), Warning (blue)
and Error (red). Saving applies the new colours to existing log entries
as well as new ones.

Windows and dialogs adapt their rows, labels and minimum sizes to the active font.
Resize or maximize them to give boards, lists and text areas more room. Toolbars
and database filters wrap when needed; preferences pages scroll when their content
needs more space. The main FEN field fits a full chess FEN and expands for longer
displayed positions. The game-moves pane prefers ten lines at its active
notation font when space permits, with a usable three-line minimum in smaller
windows. Smaller windows compact the score graph and log space while retaining
readable PV/status text and the complete MCTS statistics table. Existing splitters
still let you adjust the main panes.

In tables, the mouse wheel scrolls the view without changing the selected row.
Use a click or the arrow keys to change selection. Dragging a horizontal or
vertical scrollbar updates the view while you drag, including in tournament
lists and engine parameters.

The appearance settings control:

- light and dark squares of the main board;
- light and dark squares of analysis boards;
- target, last-move, PV-move, and hint highlighting.

The evaluation settings control:

- maximum displayed score;
- linear or logarithmic score scaling.

The **Notation** tab controls the game moves window. Choose a colour and set
**Bold** and **Italic** independently for each category:

- **Played moves**: bold by default;
- **Variations**: green and italic by default;
- **Engine PVs**: blue by default;
- **Annotator PVs**: purple by default;
- **Auto Play PVs**: blue by default;
- **Comments / other text**: gray and italic by default, including move numbers,
  punctuation, scores and clocks outside move ranges.

Customised older shared PV styles are retained for the new source categories
until you change them; otherwise engine and annotator PVs get distinct defaults.

Use **Font...** on the Notation tab to choose the font for the moves window.
Monospaced fonts work best. In **Size**, choose `<System size>` to follow the
interface font size while keeping the chosen typeface, or select or type a
positive whole number of points. Chess and draughts remember their sizes
independently. Bold and italic remain independent per-category settings.
**Defaults** restores DejaVu Sans Mono 11 pt on
Linux or Consolas 11 pt on Windows.

The moves window uses SynEdit with wrapping and one font family/size. Changing
these settings affects only presentation: move/variation/PV clicks, Left/Right navigation, selection/copy and
saved game files keep their existing meaning. Colours and styles apply when you choose
**Apply** or **OK**. Editing the dialog or choosing **Defaults** alone does not apply them.

Use **Chess defaults** or **Draughts defaults** to reset only the selected game's
draft. Settings
for an inactive game take effect when you select that game in the main window.

Preferences are stored in `prefs.json` beside the ZGUI executable, under
`game_preferences.chess` and `game_preferences.draughts`. Existing root settings
remain as fallbacks for older files and are preserved when saving a game section.
Board orientation remains shared.

### Engine diagnostics

On **Engines**, set **Buffer per output stream (KiB)** from 1 to 256 and
choose **Apply** or **OK**. The default is 16. The setting is shared by chess and
draughts and stored as `engine_diagnostic_kib` in `prefs.json`. Changes
apply to newly launched engines. Running engines keep their original limit.

Each process keeps the most recent output separately for stdout and stderr.
For example, 32 KiB keeps up to 64 KiB across both streams per engine.
Use a higher value if verbose output pushes earlier errors out of the report.
Check reports for sensitive engine output before sharing a tournament file.

## 11. Command-line interface

For machine-readable replies, start ZGUI with `--cli`. All seven interactive
commands return one JSON object per line, including when piped. The
`status` field is `"OK"` on success or `"ERROR"` on failure.
See **Example replies for all seven interactive commands** below.

### Getting help in a terminal

Run these commands from your shell. Each writes plain text to standard
output and exits without opening a window. No graphical display is needed.

```text
zgui help
zgui --help
zgui help run_tournament
zgui --version
```

`help` and `--help` show the same overview. `help run_tournament` explains
how to resume a saved tournament and how to create a match in `--cli` mode.
An invalid help request such as `zgui help foo` writes usage to stderr and
exits with code 2 without opening a window.
To save the instructions, use `zgui help run_tournament > tournament-help.txt`.

Running `zgui` alone opens the normal GUI. Playing a tournament and using
`--cli` still require a graphical display.

### Starting a saved tournament

Use the normal ZGUI executable; the tournament opens live in the Tournaments
window, using the same Play action, clocks, engine reservations and scheduler as
manual play. Both games accept saved `.zgt` files and older JSON imports.

```text
zgui run_tournament file="GWD-Kingsrow.zgt"
zgui.exe run_tournament --file "C:\Tournaments\GWD versus Kingsrow.zgt"
zgui run_tournament "tournament.zgt"
```

Relative filenames use the directory from which you launch ZGUI. The saved file
supplies the engines, time control, concurrency, pairing and any embedded opening
ballot; the original ballot file is not needed. Configure these in the GUI and
save the tournament before launching it this way.

This starts pending games and those previously stopped by closing the
tournament. Completed results and referee decisions are preserved.
For referee stops and interrupted games, follow the replay steps in section 7.4.
An already-running tournament in the same window is selected without starting it
twice. The main board selects the tournament's game once. Later background games
follow the Game History rule: automatically switch only when the previously
selected game was last in the list, fully finished and in live-follow mode.
Browsing an earlier game or a clicked move preserves the current view. Select a
game row to watch its board and moves.

Tournament startup errors are shown in the GUI, including on Windows. The GUI stays
open after completion, and its Stop and Save/Discard/Cancel controls keep their
normal behavior. Launching another command starts another ZGUI process; engine
reservations coordinate tournaments and annotators within one process.

A tournament snapshot and its publication file are protected against simultaneous
writing by another ZGUI process. A second process reports that exclusive access
failed. Small `.lock` sidecar files remain after closing; their presence alone does
not block opening, and operating-system locks release automatically after a crash.
Playing and saving require writable directories. An archive in a read-only folder
opens for viewing with “read-only” in its tab and caption; Play, Save, pairing,
settings edits and referee changes are disabled. Closing that view does not save
or prompt to save. A file locked by another ZGUI is still refused. Older ZGUI
versions do not participate in this protection.

### Interactive terminal and pipe commands

Run `zgui --cli` to open the normal GUI with a `zgui>` terminal prompt. On Windows,
interactive input gets its own console window so it does not compete with cmd or
PowerShell. When input is redirected, ZGUI preserves the pipe/file handles and
prints no prompt. Use `shutdown` when idle or close the main GUI window.
The dedicated console's close menu is disabled.

The initial commands are:

```text
list_engines
run_tournament engine1="GWD multi-cut" engine2="GWD 8.1279" ballot="ballot2.fen" time=600 moves=75
query_tournament id=1
```

`list_engines` reports registered names, session-local numeric IDs, identity keys,
game/protocol, executable availability and current reservations. It does not launch engines.

- `available` and `error` describe the installation. A working engine can be busy.
- `busy` is true when the registration is in use. `busy_reason` gives the same
  explanation as a blocked `configure_engine` update, including an open editor.
  An idle registration has `busy: false` and an empty `busy_reason`.
  This is a snapshot. Listing engines does not reserve them.

Names must
be unambiguous. Instead of `engine1`/`engine2`, you can use `engine1_id`/`engine2_id`
or `engine1_key`/`engine2_key`; supply exactly one selector per participant. IDs are
not reused for a new identity; refresh the list after changing an engine's path,
protocol ID, arguments or INI configuration. Identity keys can be stored in
scripts, but those changes can invalidate them too. Saved UCI option values do
not change the key or its session ID; a key is not a snapshot of engine settings.

`run_tournament` creates a two-engine match in a normal visible tournament tab and
returns its tournament ID when the existing start action accepts it. It does not
wait for games to finish or engines to become free. Both engines must belong to
the same game: UCI is chess; Hub and DXP are draughts. Without a ballot it creates
an ordinary double round-robin; a ballot creates two colour-reversed game rows per
position, preserving the position's side to move and duplicate entries.

Optional settings: `name`, `ballot`, `shuffle_opening_pairs`, `fixed_depth`, `fixed_depth_timeout`, `time` (seconds per period), `moves` (zero for
sudden death), `increment` (fractional seconds allowed), `concurrent` and `adaptive_concurrency`. Omitted
clock settings use the selected game's existing GUI defaults. Use a decimal point
in commands even if GUI edits use a decimal comma. Relative paths use the launch
directory. Each participant must have its own installed directory and executable.
Conflicting registrations are rejected before pairing. The legacy
`allow_shared_executable` flag cannot override this rule.

For two UCI engines or two Hub engines, you can replace the clock settings with a fixed search depth.

```text
run_tournament engine1="GWD candidate" engine2="GWD baseline" ballot="ballot2.fen" fixed_depth=8 fixed_depth_timeout=120 concurrent=2
```

This interactive `run_tournament` form creates a match. The separate one-shot
startup form `zgui run_tournament file="saved.zgt"` opens a saved event. Do not
combine that startup command with `--cli`.

The `run_tournament` reply includes the session-local `tournament` number,
the persistent `uuid` and the path to the `.zgt` database in `file`.
Keep the path if you may need to reopen the tournament after restarting ZGUI.
An interactive ID only works in the process that issued it.

`query_tournament` reads the current event without changing its board or saved
files. Wins, draws and losses are from **engine1's perspective**, regardless of its
colour. `games_completed` counts known effective results; `*` is unresolved or
pending, never a draw. `pairs_completed` counts openings with both colour-reversed
results known. Thus 25 completed games can mean only 12 complete opening pairs.
Referee overrides count; archived replay attempts do not. Rescheduling or correcting
results can reduce these counts. IDs are valid for the current session; closed,
replaced or structurally changed events are reported explicitly.

Every successful query reports three automatic launch retry counts. A game
waiting for the retry pass counts toward `launch_retries_pending`. Once
rescheduled, it moves into the ordinary pending or active game counts.
During initialization it contributes to neither outcome yet.

When both engines initialize, `launch_retries_succeeded` increases immediately,
even if the game later crashes or the referee stops it. If an engine fails to
launch again, `launch_retries_failed` increases instead. Stopping during
initialization counts as neither outcome.

The two outcome counts survive saving and reloading the same tournament.
Manual reschedules and result edits do not change them. Older files without
retry markers contribute zero because their attempt histories cannot distinguish
manual from automatic rescheduling.

Every query also reports two counts of interrupted games. A confirmed engine
process exit during play increments `games_crashed`. Launch failures, timeouts
and lost connections without a confirmed exit are excluded. Stopping a running
game with **Stop** or `stop_tournament` increments `games_stopped_by_referee`
once the game stops. Games still waiting to start are excluded.

Each scheduled game counts at most once in each category, even after a replay,
a result edit or a reload. A game that crashes and is then stopped by the
referee on replay counts in both. Older saves without these markers start
at zero.

Use `log=true` to read the tournament tab's event log, including retry summaries:

```text
query_tournament id=1 log=true
query_tournament id=1 log=true pairs=true sprt=true
```

The `log` array contains the complete tournament history as timestamped
strings, oldest first. It includes restored and hidden entries.
Warnings and errors use the prefixes `Warning:` and `Error:`. Each query returns the full list, including
events you have already read. Omit `log` or specify `log=false` to leave
the field out of the reply.

Add `pairs=true` to request the complete pair snapshot:

```text
query_tournament id=1 pairs=true
```

Omitting pairs, or setting `pairs=false`, keeps the existing aggregate-only
response. The option accepts true or false. The extra `pairs` array contains
**every scheduled opening occurrence**, including incomplete pairs, ordered by
its saved opening number. For example, the added field can contain:

```json
{"pairs":[{"pair":1,"fen":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","games":[1,2],"results":[1,0.5]},{"pair":2,"fen":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","games":[3,4],"results":[null,0]}]}
```

This is an excerpt; the full response also contains the usual aggregate fields.
FENs use the stored starting-position spelling; ballot positions are normalized
when loaded. Each entry has:

| Pair field | Meaning |
| --- | --- |
| `pair` | One-based scheduled opening number. Duplicate FEN entries retain distinct pair numbers. |
| `fen` | Stored starting FEN shared by both games. |
| `games` | Two game numbers, in their stored scheduled row order. |
| `results` | Two corresponding scores from engine1's perspective: 1 for win, 0.5 for draw, 0 for loss, null for unfinished or unresolved. The scale is the same for chess and draughts. |

The current two-engine ballot generator schedules games 1/2, 3/4 and so on,
but pair membership is read from the saved opening number and validated against
the FEN and reversed engine colours. Completion order does not change it. Equal
FENs remain separate scheduled occurrences; no grouping or sorting by FEN is used.
Without a ballot, the two colour-reversed games form one pair.

Scores reflect the current effective results, including referee overrides;
rescheduling clears the affected score to null. Archived replay attempts are not
included. Each query rebuilds the snapshot from the existing tournament state,
and reloading the same saved event reconstructs its pair results. Session IDs
retain their existing lifetime; automatic reconnect or binding a saved event
after a ZGUI restart is separate functionality.

An external paired-SPRT runner should consume the **contiguous completed prefix**:
process pairs in pair-number order and wait when either result is null, even if
later pairs are complete. Keep the statistical hypotheses, pair-count categories,
likelihood calculation and stopping decision in that runner, or request the shared
calculation with `sprt=true` (see below). At its first boundary
crossing, record the deciding pair and call `stop_tournament`; any later finished
games remain in ZGUI's match record outside that decision sample. ZGUI does not
automatically stop at an external decision boundary.

Add `sprt=true` to include the live pane's calculation:

```text
query_tournament id=1 pairs=true sprt=true
```

The optional `sprt` object uses the candidate/baseline and hypotheses currently
selected in that tournament tab. Its perspective can differ from the ordinary
engine1 aggregate and `pairs` array. Omitted or false leaves the response unchanged.
`sprt` accepts true or false. Available reports contain:

| Field | Meaning |
| --- | --- |
| `available`, `model` | Availability and `paired-logistic-v1` (paired logistic-Elo GSPRT). An unavailable report contains `reason`. |
| `candidate_key`, `baseline_key` | Original pairing identities selected in the pane, retained across renames. |
| `mixed_options` | True when the selected opponents' scored games show different settings for the same engine. Older fingerprints are supported. Games without recorded options cannot establish a change. |
| `elo0`, `elo1`, `alpha`, `beta`, `mode` | Current design and provenance, described in section 7.7. |
| `counts` | Five counts in pair-score order: 0, 0.5, 1, 1.5, 2. Only the decision sample counts. |
| `pairs_total`, `pairs_complete`, `pairs_included`, `prefix_complete` | Scheduled, complete, included and contiguous-complete-prefix pair counts. |
| `waiting_at_pair` | First unfinished pair number, or 0 if none. |
| `later_complete` | Complete pairs outside the included sample. |
| `llr`, `lower_bound`, `upper_bound` | Current generalized log-likelihood ratio and decision boundaries. |
| `decision`, `decision_pair` | `continue`, `h0` or `h1`; first crossing's opening number (0 before crossing). |
| `automatic_stop` | Always false. The external runner may call `stop_tournament`. |

Querying does not edit saved files. The current interactive IDs still refer only
to CLI-created two-engine matches. The GUI pane also supports selecting a
head-to-head comparison inside a multi-engine tournament. Changing a CLI match's
schedule retains the existing `MATCH_CHANGED` protection.

While private engine instances are being prepared, the state can be `preparing`.
Other query states are `error`, `stopping`, `completed`, `running`, `waiting`, `attention`
or `stopped`, with that precedence. The response includes total/completed/active/
pending/unresolved games, complete pairs, wins/draws/losses, referee-result count and
a reason. `attention` means an unresolved stopped/failed row needs referee action.
GUI Stop and normal referee controls remain available. A GUI modal dialog causes
commands to return `BUSY`; retry after it closes. In `--cli` sessions, engine-failure
notices appear in the existing analysis log without a blocking popup. Ordinary
GUI sessions keep their engine-problem dialogs. New background games use the
same conditional automatic-follow rule as Game History.

`stop_tournament id=N` requests the same asynchronous Stop action as the GUI
button for that CLI-created tournament. The acknowledgement contains
`status` set to `"OK"`, `command` and `tournament`. ZGUI replies before the
engines finish. Poll
`query_tournament id=N` until `finalized` is true, checking `storage_error`
on each reply. Stopped active games use **Referee stopped tournament** and
remain unresolved for referee action; completed results and unplayed rows are
preserved. The tab stays open. Stopping a queued tournament removes its waiting
request without launching its games. Repeated stops are harmless. Other
tournaments continue. Unknown, closed or replaced tournament IDs are refused,
and an open modal dialog returns `BUSY`, just as for other commands.

#### Example — compare two engine versions and shut down

Install the two versions in separate directories and register them as
**GWD candidate** and **GWD baseline**. Start `./zgui --cli` on Linux or
`zgui.exe --cli` on Windows. Enter each command at the ZGUI prompt and
check for `"status":"OK"` before continuing.

```text
list_engines
```

Check that both registrations are available and idle. With the 79-position
`ballot2.fen` in the launch directory, start a fixed-depth match.

```text
run_tournament engine1="GWD candidate" engine2="GWD baseline" ballot="ballot2.fen" fixed_depth=10 concurrent=8
```

Each opening is played twice with colours reversed. At full concurrency,
the status bar shows 16 playing engines and 8 active games if this is the
only match. For chess, substitute two registered UCI versions and a chess
ballot. Use the returned tournament ID in place of `1` below.

```text
query_tournament id=1
```

Repeat every few seconds. If `storage_error` contains a message, investigate
the capture or save problem before exiting. Otherwise wait for
`"finalized":true`. The last score can arrive before ZGUI releases the
engine instances and finishes writing results, notation and log entries.
A reply with `state=completed` and `storage_pending=true` means the scores are
known while saving is still underway. Keep polling.

```text
query_tournament id=1 pairs=true log=true
```

Save this reply. For a complete match, verify `state` is `completed`,
`finalized` is still true, `storage_error` is empty, `games_completed` is 158
and `pairs_completed` is 79. Scores are from the candidate's perspective.
A stopped match can be finalized with unresolved games.

For this draughts match, use new filenames to save both copies before exiting.

```text
export_tournament id=1 format=pdn file="comparison.pdn"
export_tournament id=1 format=json file="comparison.json"
```

For chess use `format=pgn file="comparison.pgn"`. Check each reply for
`"status":"OK"`. The export is a snapshot taken when the command runs.

Once all tournaments are idle, enter the last command.

```text
shutdown
```

Read the JSON acknowledgement with `"state":"shutting_down"` and wait for
ZGUI to exit. In Python, call `p.wait()` after the successful reply.
If shutdown is refused, resolve the reported problem before retrying.

`shutdown` checks the whole application. It returns `BUSY` if a tournament
is waiting, playing or stopping, or if a game, annotator, import or modal
dialog is active. Close open engine, preference and setup editors first.
Close GUI tournaments with data, edited tabs and standalone
games or boards with content through the GUI first. ZGUI flushes outstanding
tournament writes and returns `STORAGE` if it cannot safely finish saving.
An error leaves the session open. There is no force option.

#### Reading CLI replies and handling errors

Each nonblank command receives one UTF-8 line containing a JSON object.
Lists are JSON arrays in that one response. Prompts go to stderr only
when input and output are terminals. Ordinary RTL/Lazarus stdout is redirected
to stderr before GUI initialization; only protocol responses use the original
stdout. Keep stderr separate from stdout in scripts (do not merge them with
`2>&1`). Engine processes retain their own protocol pipes.
For automation, keep stdin/stdout pipes open, send commands, read one response per
command and poll `query_tournament`. Input EOF detaches command input and leaves
ZGUI and its tournaments open; do not wait for application exit as a completion
signal. On Unix, Ctrl+C at the prompt cancels the input line while engines continue;
background terminal input waits until the job is foreground. Ctrl+D ends Unix
input; on Windows use Ctrl+Z then Enter. Closing the GUI cancels blocked terminal
I/O and follows the existing save/stop dialogs.

Command text accepts single and double quotes. Unquoted backslashes are literal,
so `ballot=C:\Matches\ballot2.fen` works. Inside double quotes only `\"` and `\\`
are escapes; other backslashes remain literal. Single quotes preserve all
backslashes, useful for UNC paths: `ballot='\\server\share\my ballot.fen'`.
Commands are single-line, at most 64 KiB, with LF or CRLF endings. Invalid UTF-8,
NUL bytes, malformed quoting and oversized lines are rejected; processing resumes
at the next line. There is no shell execution, completion/history or automatic
SPRT stopping in this version.

Stable error codes: `BAD_ARGUMENT`, `UNKNOWN_ENGINE`, `AMBIGUOUS_ENGINE`,
`GAME_MISMATCH`, `BUSY`, `CONFIGURE`, `PAIRING`, `STORAGE`,
`CONFIRMATION_REQUIRED`, `START`, `UNKNOWN_TOURNAMENT`, `TOURNAMENT_REPLACED`,
`MATCH_CHANGED`, `TRANSPORT`, `SHUTDOWN` and `INTERNAL`. Messages give details.
If a failure leaves an already-published event, its error response identifies the
retained tournament and file. Invalid unpublished setups are discarded.

Native Windows console/pipe validation remains outstanding for this release.

#### Configure an existing engine from the CLI

Use `configure_engine` to inspect or update one existing registration before a
benchmark. It uses the GUI's option schemas, validation and settings storage;
it does not launch an engine, create a registration, change its executable or
edit its INI file. Register the installed copy and use **Launch engine** and
**OK** once to capture its advertised options first. Separate
benchmark configurations require separate installed directories and executables.

```text
list_engines
configure_engine engine_id=1
configure_engine engine_id=1 options='{"Hash":256,"Threads":1}' dry_run=true
configure_engine engine_id=1 options='{"Hash":256,"Threads":1}'
configure_engine engine="GWD candidate" environment='{"GWD_EXPERIMENT":"1"}'
configure_engine engine="GWD candidate" feature_flags='["no-pondering"]'
```

Replace the example environment variable with one supported by your engine.
These are ZGUI prompt commands, also valid as lines in a piped command file on
Windows or Linux. Single quotes preserve the JSON double quotes. For paths in
JSON, escape each backslash as `\\`, or use forward slashes. When passing text
through a shell, its own quoting rules apply before ZGUI receives it; a command
file avoids that extra quoting layer.

| Parameter | Meaning |
| --- | --- |
| `engine="name"` | Select a unique registered engine name. |
| `engine_id=N` | Select an ID returned by `list_engines` in this session. |
| `engine_key="..."` | Select the exact current registration identity key. Supply exactly one engine selector. |
| `options='{"Threads":1}'` | Merge values into known engine options; names are case-insensitive. Accept strings, numbers and booleans. Unknown options, button actions and `gui-` metadata are rejected. Existing advertised types/ranges/choices are validated as in the GUI; Hub validation follows its protocol syntax. |
| `environment='{"NAME":"value"}'` | Replace the registration's complete environment overrides. Values must be strings; `{}` clears overrides, and `""` supplies an explicitly empty value. Other settings are preserved. |
| `feature_flags='["no-pondering"]'` | Replace GUI compatibility flags. `[]` clears the flags. |
| `file="candidate.json"` | Read a JSON object containing `options`, `environment` and/or `feature_flags`. Relative paths use ZGUI's launch directory. Maximum size: 1 MiB. Unknown fields or fields supplied both inline and in the file are rejected. |
| `dry_run=true` | Validate and return the proposed values without writing files. Accepts true/false; default false. |

For example, `candidate.json` can contain:

```json
{
  "options": {"nthreads-alpha-beta": 1},
  "environment": {"GWD_EXPERIMENT": "1"},
  "feature_flags": ["no-pondering"]
}
```

```text
configure_engine engine="GWD candidate" file="candidate.json"
run_tournament engine1="GWD candidate" engine2="GWD baseline" ballot="ballot2.fen"
```

Omitting all three setting groups and `file` inspects current settings without
writing. A successful response reports `changed`, `dry_run`, the current engine
`id`/`key`/`name`/`protocol`, option values, captured `option_definitions`, environment
overrides and feature flags. Option values are returned as strings, matching GUI
storage. Dry-run responses retain the current registration identity.

Changing environment overrides changes registration identity. Use the ID/key
returned by the successful update, or run `list_engines` again; old IDs/keys are
not silently redirected. Names remain unchanged. Native engine option changes
keep the current identity. Stopped tournaments pick up updated options on
the next **Play** when the saved engine identities still match. Use a new
tournament to benchmark a different configuration separately.

For updates, ZGUI checks whether the engine is busy before validating option
names or values. Inspection and `dry_run=true` remain available.
Updates are refused with `BUSY` while the engine is reserved by a game or
annotator, while a running/stopping tournament references it (including its
adjudicator), or while the Engines dialog holds its settings. The JSON
`message` gives the same reason as the engine row's hover hint, such as
`Reserved by tournament: Tournament1`, or asks you to close the Engines
dialog. Inspection and dry runs remain available.
Conflicting installations remain blocked. Invalid patches do not write settings;
`STORAGE` reports write failures. The existing settings serializers publish files
atomically; when updating both Hub/DXP parameters and the registry, a reported
failure restores their previous bytes. This is not a crash-safe multi-file
transaction.

#### Interactive CLI command and parameter reference

Start the normal GUI and its interactive command input with `zgui.exe --cli`
on Windows or `./zgui --cli` on Linux. The same commands work through pipes.

| Command | Parameters | Purpose |
| --- | --- | --- |
| `list_engines` | None | List registered engines, their session IDs, keys, names, protocols, game, executable availability, busy status and reason. Does not launch engines. |
| `configure_engine` | One engine selector; optional `options`, `environment`, `feature_flags`, `file`, `dry_run` | Inspect or update an existing engine using the GUI settings storage. |
| `run_tournament` | Two engine selectors; optional settings below | Create and start a two-engine match in a normal tournament tab. Returns immediately with a tournament ID. |
| `query_tournament` | Required `id=N`; optional `pairs=true`, `sprt=true`, `log=true` (all default false) | Read the current state of the CLI-created tournament with that returned ID. Repeat to monitor progress. |
| `stop_tournament` | Required `id=N` | Request the GUI Stop action for that tournament; return immediately and keep its tab/results. Query to monitor the stop. |
| `export_tournament` | Required `id=N`, `format=json`, `format=pgn` or `format=pdn`, and `file="path"` | Save a snapshot or games in pairing order. Use PGN for chess and PDN for draughts. The file must be new and have the matching extension. |
| `shutdown` | None | Finish pending tournament writes and close idle ZGUI after sending the reply. |

Parameters for `run_tournament` use `name=value` syntax. Quote values containing
spaces. Supply exactly one selector for each engine:

| Parameter | Value and meaning |
| --- | --- |
| `engine1="Name"` | First engine's unambiguous registered name. |
| `engine1_id=1` | Alternatively, first engine's session ID from list_engines. |
| `engine1_key="..."` | Alternatively, first engine's identity key from list_engines. |
| `engine2="Name"` | Second engine's unambiguous registered name. |
| `engine2_id=2` | Alternatively, second engine's session ID. |
| `engine2_key="..."` | Alternatively, second engine's identity key. |
| `name="Test match"` | Optional tournament name; generated automatically when omitted. |
| `ballot="C:\Matches\ballot2.fen"` | Optional opening-position file (`.fen` for either game; `.epd` also accepted for chess). Omit for a double round-robin from the game's default starting position. Relative paths use the launch directory; an explicitly empty filename is rejected. |
| `fixed_depth=8` | Search to a fixed depth with two UCI engines or two Hub engines. Use a positive integer. Omit time, moves, increment, time_forfeit and adjudication options. |
| `fixed_depth_timeout=120` | Maximum whole seconds per search. Requires `fixed_depth`. Zero or omitted means unlimited. |
| `shuffle_opening_pairs=true` | Shuffle ballot entries before creating pairings, keeping both colour-reversed games together. Accepts true or false; default: false. True requires a ballot. The actual order is saved and reused on load, resume and SPRT replay. |
| `time=300` | Positive finite number of seconds per time-control period, not minutes. Omitted: selected game's GUI default. |
| `moves=75` | Nonnegative integer moves per period; 0 means sudden death. Omitted: selected game's GUI default. |
| `increment=3` | Nonnegative finite increment in seconds; decimal values such as 0.5 are accepted. Omitted: selected game's GUI default. |
| `adaptive_concurrency=true` | Enable automatic reductions, cooldowns and recovery. Default true. Use false for a fixed limit. |
| `concurrent=1` | Positive integer maximum simultaneous games. Default: 1. Values above 1 prepare private UCI/Hub instances automatically; preparation and available resources can limit admission. DXP multiplication is currently unsupported. |
| `allow_shared_executable=true` | Deprecated compatibility syntax (true/false). It does not permit sharing an installed directory or executable. |
| `time_forfeit=loss` | Default rules-based timeout policy, including chess timeout draws. Alternatively, use a unique compatible Hub/UCI engine name for symmetric evaluation adjudication. |
| `time_forfeit_id=3` | Select the adjudicator by session ID instead of its name; supply only one time-forfeit selector. |
| `time_forfeit_key="..."` | Select the adjudicator by identity key instead of its name or ID. |
| `adjudication_time=1.0` | Positive finite analysis time in seconds, at most 3600; default 1.0 when an adjudicator is selected. Requires an engine policy. |
| `adjudication_threshold=200` | Positive finite evaluation threshold in cp, at most 1000000000; default 200 when an adjudicator is selected. Requires an engine policy. |

Both registrations must be distinct and belong to the same game: UCI means chess;
Hub and DXP mean draughts. A ballot creates two colour-reversed games per position.
Without a ballot, the match has two colour-reversed games. Use decimal points in
commands, regardless of the GUI's local decimal separator.

```text
list_engines
run_tournament engine1_id=1 engine2_id=2 name="Test match" time=300 moves=0 increment=3 concurrent=1
query_tournament id=1
```

Replace the engine IDs and use the tournament ID returned by run_tournament.
Query response fields are:

| Field | Meaning |
| --- | --- |
| `status` | Whether the command succeeded (`"OK"`) or failed (`"ERROR"`). |
| `command`, `tournament` | Command name and tournament's session ID. |
| `state`, `reason` | Current state and its explanation. |
| `finalized` | True when scheduling and stopping are idle, games and private instance cleanup have finished, and the results, live game file and log are saved. Resuming play can change this back to false. |
| `storage_pending` | True while starts, results, log entries or the live PGN/PDN are waiting to be saved or being written. Also check `storage_error`. |
| `storage_error` | Empty string on success. A capture or save problem prevents finalization, even when the query itself succeeds. |
| `games_total`, `games_completed`, `games_active`, `games_pending`, `unresolved_games` | Counts of all games, known effective results, active games, pending games and unresolved stopped/failed games. |
| `concurrency`, `effective_concurrency` | Configured maximum and current limit for new starts. |
| `trouble_level` | Concurrency where a trial failed, or 0 when no such limit is remembered. |
| `adaptive_concurrency` | Whether automatic adjustment is enabled. |
| `launch_failures` | Confirmed failed game launch attempts in this run, including failed retries, even in fixed mode. |
| `cooldown_seconds` | Seconds left before automatic resumption, rounded up. Zero outside a cooldown. |
| `launch_retries_pending` | Games awaiting automatic rescheduling after an engine launch failure. |
| `launch_retries_succeeded` | Automatically retried games in which both engines initialized. |
| `launch_retries_failed` | Automatically retried games in which an engine failed to launch again. |
| `games_crashed` | Games with a confirmed unexpected engine process exit during play. |
| `games_stopped_by_referee` | Games interrupted by Stop or stop_tournament. |
| `pairs_total`, `pairs_completed` | Total opening pairs and pairs with both results known. |
| `wins`, `draws`, `losses` | Results from engine1's perspective, regardless of colour. |
| `referee_results` | Number of games with an effective referee result override. |
| `log` | With `log=true`, all timestamped tournament events, oldest first. |
| `sprt` | Present only with sprt=true: the live pane's current GSPRT design and evidence report (section 7.7). |
| `pairs` | Present only with pairs=true: all scheduled pairs with opening number/FEN, game numbers and normalized engine1 scores. |

Engine and tournament IDs are valid only in the current ZGUI session.

Separate startup forms, entered at the operating-system shell rather than at
the interactive prompt, are:

| Startup command | Purpose |
| --- | --- |
| `zgui.exe --version` | Print the version as plain text and exit. |
| `zgui.exe --cli` | Open the GUI and interactive terminal/pipe input. |
| `zgui.exe run_tournament file="C:\Matches\tournament.zgt"` | Open and start a saved tournament. Also accepts `--file "path"` or a positional filename. |
| `zgui.exe help` or `zgui.exe --help` | Print general help and exit. |
| `zgui.exe help run_tournament` | Print tournament usage and examples, then exit. |

Use `./zgui` instead of `zgui.exe` on Linux. Do not combine startup modes. The
interactive run_tournament command creates a match; its startup namesake takes
only a saved file. Use `stop_tournament` to stop one tournament and `shutdown`
to exit the application when all tournaments are idle.

Interactive `run_tournament` also accepts `time_forfeit=loss` (default) or a unique
Hub/UCI engine name, `adjudication_time=1.0` (seconds), and
`adjudication_threshold=200` (cp). The last two require a selected adjudicator.
Use `time_forfeit_id` or `time_forfeit_key` instead of its name if ambiguous.
See **Time forfeit adjudication** in section 7 for the outcome and reason rules.

#### Example replies for all seven interactive commands

Parse the entire line as JSON and check `status`. If you used an older
version of ZGUI, remove any code that splits off a leading status word.
Read fields by name. The order of JSON fields and the spaces between them
can change.

In Python, if you started ZGUI with `subprocess.Popen` and captured stdout,
read one reply after sending a command:

```python
import json

reply = json.loads(process.stdout.readline())
if reply["status"] == "ERROR":
    print(reply["code"], reply["message"])
```

A successful query can report a failed tournament. In that case `status`
is `"OK"` because the query succeeded, and `state` is `"error"`. A log-only
write failure can leave `state` unchanged. Always check `storage_error`.

These examples show one session with two Hub engines. Engine keys
are shortened for readability. Use the actual IDs or full keys
from your session. Each block shows what you type followed by ZGUI's reply.

**List engines.** Both registrations are available. Use their IDs 1 and 2
to avoid typing names with spaces.

```text
list_engines
{ "command" : "list_engines", "engines" : [{ "id" : 1, "key" : "hub|...A", "name" : "GWD candidate", "protocol" : "hub", "game" : "draughts", "available" : true, "error" : "", "busy" : true, "busy_reason" : "Engine in use: Annotator" }, { "id" : 2, "key" : "hub|...B", "name" : "GWD baseline", "protocol" : "hub", "game" : "draughts", "available" : true, "error" : "", "busy" : false, "busy_reason" : "" }], "status" : "OK" }
```

**Preview a configuration change.** The reply shows the proposed environment.
With `dry_run=true`, nothing is saved. This example assumes an engine with no
advertised options. Other engines can return long option lists.

```text
configure_engine engine_id=1 environment='{"GWD_EXPERIMENT":"1"}' dry_run=true
{ "changed" : false, "dry_run" : true, "environment" : { "GWD_EXPERIMENT" : "1" }, "feature_flags" : [], "options" : {}, "option_definitions" : [], "command" : "configure_engine", "id" : 1, "key" : "hub|...A", "name" : "GWD candidate", "protocol" : "hub", "status" : "OK" }
```

**Start a match.** Without a ballot, the engines play one pair. Use the
returned `tournament` number for subsequent commands. The reply arrives
while play is still in progress.

```text
run_tournament engine1_id=1 engine2_id=2 name="Trial" time=300 moves=0
{ "command" : "run_tournament", "tournament" : 1, "uuid" : "{7BBDAB50-1F91-40F2-B706-7030225D59EB}", "file" : "/home/alex/Trial.2026-12-29_14-03-08.123456.zgt", "engine1" : 1, "engine2" : 2, "state" : "running", "games_total" : 2, "pairs_total" : 1, "status" : "OK" }
```

**Check progress.** Here game 1 is active and game 2 is waiting. Neither
has a result yet. This query includes the opening pair and event log.
Add `sprt=true` to include the `sprt` object described above.

```text
query_tournament id=1 pairs=true log=true
{ "state" : "running", "reason" : "", "games_total" : 2, "storage_pending" : false, "storage_error" : "", "finalized" : false, "games_completed" : 0, "games_active" : 1, "games_pending" : 1, "concurrency" : 1, "adaptive_concurrency" : true, "effective_concurrency" : 1, "trouble_level" : 0, "launch_failures" : 0, "cooldown_seconds" : 0, "launch_retries_pending" : 0, "launch_retries_succeeded" : 0, "launch_retries_failed" : 0, "games_crashed" : 0, "games_stopped_by_referee" : 0, "unresolved_games" : 0, "wins" : 0, "draws" : 0, "losses" : 0, "referee_results" : 0, "pairs_total" : 1, "pairs_completed" : 0, "pairs" : [{ "pair" : 1, "fen" : "W:W31-50:B1-20", "games" : [1, 2], "results" : [null, null] }], "log" : ["2026-12-25 10:00:00.010 Pairing created. Games scheduled: 2", "2026-12-25 10:00:00.020 Play started - Trial", "2026-12-25 10:00:00.050 Game 1 started: GWD candidate vs GWD baseline"], "command" : "query_tournament", "tournament" : 1, "status" : "OK" }
```

**Request a stop.** The reply acknowledges the request. Query again until
`finalized` is true, checking for a nonempty `storage_error` first.

```text
stop_tournament id=1
{ "command" : "stop_tournament", "tournament" : 1, "status" : "OK" }
```

**Export a tournament.** Use the ID from `run_tournament`. Relative paths
use the launch directory. Wait for `finalized=true` to include the final
results and log.

```text
export_tournament id=1 format=json file="results.json"
{ "command" : "export_tournament", "tournament" : 1, "file" : "/home/alex/results.json", "format" : "json", "status" : "OK" }
```

**Exit when idle.** This is the last reply in a successful session.

```text
shutdown
{ "command" : "shutdown", "state" : "shutting_down", "status" : "OK" }
```

**Handle an error.** If the session has no tournament 99, the reply includes
an error code for scripts and a message for the user. Some errors occur
before ZGUI can identify a command, so `command` can be absent.

```text
query_tournament id=99
{ "code" : "UNKNOWN_TOURNAMENT", "message" : "Unknown tournament ID", "command" : "query_tournament", "status" : "ERROR" }
```

#### Testing the interactive CLI on Windows

These steps are a native Windows QA checklist; they do not imply that Windows
validation has already been completed. Rebuild the latest ZGUI with `build.bat`
before testing. Register two available engines for the same game through
**Engines...** first.

1. Open PowerShell in the ZGUI directory and start:

   ```powershell
   .\zgui.exe --cli
   ```

   Expect the normal GUI and a separate console with a `zgui>` prompt. Enter the
   following commands in that new console, not at the PowerShell prompt.

2. List the registered engines:

   ```text
   list_engines
   ```

   Check that `status` is `"OK"` in the JSON reply. Choose two available engines of the same game
   and use their returned IDs in place of `1` and `2` below.

3. Start a short tournament:

   ```text
   run_tournament engine1_id=1 engine2_id=2 name="Windows CLI test" time=30 moves=0 increment=0 concurrent=1
   ```

   This creates two colour-reversed games, each with 30 seconds per player and
   no increment. Expect a normal tournament tab and an immediate JSON reply with `status` set to `"OK"`
   containing `"tournament":N`; the command does not wait for completion.
   Use separate installed directories and executables for the two registrations.
   A directory/executable conflict is rejected; the legacy shared-executable flag
   does not bypass it.

4. Query the returned tournament ID (replace `1` if necessary):

   ```text
   query_tournament id=1
   ```

   Repeat while it runs. Check `state`, `games_completed`, `pairs_completed`,
   `wins`, `draws` and `losses`. Results are from engine1's perspective. After
   both games finish with known results, expect two completed games and one
   completed pair. Unresolved `*` results do not count as completed.
   Check that `storage_error` stays empty and keep polling until
   `finalized` is true. At that point `storage_pending` should be false.

5. To test an opening ballot, use an existing file and suitable engine IDs:

   ```text
   run_tournament engine1_id=1 engine2_id=2 name="Ballot test" ballot="C:\Matches\ballot2.fen" time=600 moves=75 increment=0 concurrent=1
   ```

   Each position produces two games with colours reversed. This works with
   either chess or draughts ballots and two engines for that game. Add the
   appropriate engine IDs, then query the new returned ID.

6. Check interaction with the live GUI:

   - Click a tournament game row to watch its board, moves and PV.
   - Enter `stop_tournament id=N`, substituting the returned ID, then query again.
     Active games should drain to zero; the tab and results remain available.
     Repeat the stop to check that it is harmless. Test the GUI **Stop** button
     with another match as well.
   - Open Preferences and issue a command. Expect `status` set to `"ERROR"` with code `BUSY`.
     Close Preferences and retry successfully.
   - Once the CLI matches have finalized, close any GUI-created tournaments
     and editors. Enter `shutdown`. Expect an `"OK"` reply with
     `"state":"shutting_down"`, followed by application exit.
   - In a fresh `--cli` session, press **Ctrl+Z**, then Enter in the CLI
     console. Input should end while the GUI stays open. Close ZGUI normally.

7. Test pipes from **cmd.exe**, in the ZGUI directory:

   ```bat
   echo list_engines | zgui.exe --cli > replies.txt 2> diagnostics.txt
   ```

   `replies.txt` should contain one JSON object with `status` set to `"OK"`, without a prompt,
   banner or Lazarus messages. Diagnostics belong in `diagnostics.txt`; do not
   merge stderr into stdout with `2>&1`. Input EOF should leave the GUI open.
   Close it normally before the next test.

   For a multi-command test, create a UTF-8 text file without a BOM named
   `commands.txt`, with the following lines, substituting the two engine IDs. In this fresh process,
   the first successfully created CLI tournament has ID 1:

   ```text
   list_engines
   run_tournament engine1_id=1 engine2_id=2 name="Pipe test" time=30 moves=0 increment=0 concurrent=1
   query_tournament id=1
   ```

   Then run from cmd:

   ```bat
   type commands.txt | zgui.exe --cli > replies.txt 2> diagnostics.txt
   ```

   Expect exactly three complete response lines. The query is an immediate
   snapshot, not a wait for completion. For repeated polling, a client must keep
   stdin/stdout pipes open and send further queries in the same ZGUI process.
   Launching a new process does not retain the previous session's IDs.

For the stdout-isolation regression check, create and query at least five
successful tournaments in one pipe session. Every stdout line, including through
normal GUI shutdown, must be a JSON object with a `status` field and no
partial diagnostic text. Also check GUI close with idle input or a client that
stops reading responses. The transport helper and further Windows checks are
described in `tests/CLI_WINDOWS_TRANSPORT_CHECK.md`.

## 12. Common problems

### An engine does not appear in a game dialog

Check the selected game first: UCI engines are offered for chess; Hub/DXP for
draughts. The engine may also be reserved by another game or loaded as an annotator.
Stop the other use or register a separate engine instance. Also check that the
registration was saved with **OK** after testing the engine.

### An engine does not start

When an engine or annotator cannot be started, ZGUI writes the reason to the
log and also shows it in a dialog. If the executable is missing, nothing is
launched; the Engines dialog marks such an engine with **(not found)** in the
executable column.

A message that the path "was written on another operating system" means that
`engines.json` was copied from, for example, a Linux installation to Windows.
Engine paths are not portable: register the engines again on this computer
with **Engines...**.

### A DXP engine cannot connect

Check the `listen`/`connect` role, host, and port. Confirm that the peer uses the
opposite role and the same port, and that no other configured DXP engine is
using that local port.

### Scores have the wrong sign

Edit the Hub engine and set `gui-score-perspective` to match what the engine
reports: side to move, White, or Black. ZGUI's display itself always uses
White's perspective.

### The score history is empty

For chess, use a UCI engine that reports a scored legal PV. The DXP socket does
not carry analysis scores; an engine that writes Hub-format analysis to stdout
can supply them with the **dxp-pv** feature flag (section 2.5). Other DXP engines
need a separate compatible annotator for an analysis score. For Hub engines, confirm
that the engine reports score information and
that `gui-score-perspective` matches its output. Loading a Hub annotator can
provide a separate annotator score.

### Auto Play is disabled

Stop the selected game and load an annotator (UCI for chess, Hub for draughts).
Auto Play requires the selected game to be in the stopped state; it is unavailable
while waiting to start, running, completed by a game result, or without an annotator.
While Auto Play is active, its button becomes an enabled **Stop** button. Click it
or press Escape to stop and restore the Auto Play caption.

### A tournament will not start all requested games

The concurrency value is an upper limit. Actual concurrency is also restricted
by available engine instances and DXP port conflicts.

### A saved PGN or PDN contains more than one game

**Save PGN** and **Save PDN** append. Select a new file when you do not want to add the current
game to an existing collection.

### A database will not open on Windows

Tournaments and game databases require **64-bit `sqlite3.dll`** for the x86_64 ZGUI build.
Place it beside `zgui.exe` so ZGUI can find it without relying on another program's
installation or PATH. Building ZGUI does not copy this library into the folder.
The SQLite command-line program `sqlite3.exe` is not a replacement for the DLL.

ZGUI checks for SQLite on normal GUI startup. Tournaments need a thread-safe
build of the DLL. If ZGUI cannot load the library or verify thread support,
an interactive match request returns `STORAGE`. Test a tournament and
**Create database** on Windows before distributing an installation.
If it already works with no DLL in the ZGUI folder, the library is being found
elsewhere on that computer. With a database open, PowerShell can show its location:

```powershell
(Get-Process zgui).Modules |
  Where-Object ModuleName -eq 'sqlite3.dll' |
  Select-Object FileName
```

## 13. Installation and developer notes

ZGUI is an Object Pascal application built with Lazarus/LCL 3.0 or later (GTK2
on Linux), its bundled SynEdit package, and Free Pascal 3.2.2 or later. The
boards draw their pieces directly; no external piece font is required.

**Runtime libraries:** Linux needs GTK2 and SQLite3. This build's SQLite loader
looks for `libsqlite3.so`; having only `libsqlite3.so.0` without the expected
library name may be insufficient.
Windows tournaments and game databases need the matching 64-bit `sqlite3.dll`; include it beside
`zgui.exe` in a portable release. Tournaments require a thread-safe SQLite
build (`SQLITE_THREADSAFE=1` or `2`) because each tournament saves from its
own thread. ZGUI warns at startup if it cannot verify this support.
SQLite is loaded separately from
ZGUI. Engines and their networks, books or tablebases are installed separately.

A typical source build is:

```bash
bash build.sh
```

`build.sh` embeds the current Markdown manual as an RCDATA resource and records
the Git build identity. It uses `fpcres` from the FPC installation (on PATH for
Linux; beside Lazarus’s configured compiler for Windows). On Windows, run
`build.bat` from the source directory. As in SCU, it calls `build.ps1` through
PowerShell; a cmd-only fallback retains the same build/publish path on minimal
hosts. It finds `lazbuild.exe` on PATH or in a
standard Lazarus folder (or takes its path as an argument), builds `zgui.exe`
with the **Windows** build mode in `lib\candidate`, and replaces `zgui.exe`
only after a successful build, so a failed or interrupted build keeps the
previous executable. Alternatively, open `zgui.lpi` in Lazarus, select the **Windows** build
mode under Project → Project Options → Build modes, then choose **Build**. Both
use the build mode's pre-build step, which uses
Lazarus’s configured compiler to embed the manual and Git identity; Python is
not required. Git is optional: when available, it records the full identity and
tracked-file modification status. Without Git, both generators read this
checkout's HEAD/reference metadata, including packed refs and linked worktrees.
Keep `.git` with a shared checkout to identify the commit on Windows. About
explicitly says when working-tree modification status cannot be determined.

Direct IDE builds in the **Default** mode or
`lazbuild zgui.lpi` builds remain supported, but report that the commit is
unavailable and load `MANUAL.md` from beside the executable. Builds from source
archives created by `git archive` embed the archived commit. Other copies without
Git metadata report an unknown commit rather than guessing one.

The repository's regression checks can be run with:

```bash
bash tests/run_regression_checks.sh
```

They need FPC, Python 3 and ripgrep. The other suites in `tests/`
(`run_gui_checks.sh`, `run_tournament_checks.sh`, `run_lifecycle_checks.sh` and
`run_dxp_checks.sh`) also need Lazarus/GTK2 and a display.

The source separates the game from the rest of the program. Game-neutral units
(game tree, notation walker, analysis state, orchestrator and game runner) reach
the game only through `uGamePosition`; international draughts is implemented in
units named `uDraughts*`. `tests/source_audit_check.sh` enforces the separation.

For DXP details, see [DXP Protocol.md](DXP%20Protocol.md). A local Scan
distribution includes `protocol.txt` for its Hub handshake and commands.

### 13.1 File locations and portability

- `engines.json` and `prefs.json` live beside the ZGUI executable. Keep that
  directory writable. Private UCI options and per-registration environment overrides are in `engines.json`. Hub/DXP and legacy
  UCI `.params.json` files live beside the engine executable (section 2.6);
  launch/INI paths remain part of engine configuration.
- PGN/PDN, database and saved tournament files live where you choose them. Import logs
  use the imported game file's filename with the `.import.log` extension beside it.
- Unsaved tournament recovery is the exception to portable storage: it uses the
  operating system's per-user application configuration directory, under
  `tournaments` (normally `~/.config/zgui/tournaments` on Linux). The tournament
  **Load** dialog opens that recovery directory for an unnamed tournament.

## 14. Keyboard reference

Use **Alt+F** for File, **Alt+D** for Database and **Alt+H** for Help. Keyboard
shortcuts are also shown beside their menu items:

| Action | Shortcut |
|---|---|
| Open game (PGN/PDN) | Ctrl+O |
| Save game (PGN/PDN) | Ctrl+S |
| Preferences | Ctrl+, |
| Create database | Ctrl+Shift+N |
| Open database | Ctrl+Shift+O |
| Quit | Ctrl+Q |
| Manual | F1 |
| About ZGUI | Shift+F1 |
| Flip the main board | F |
| Browse the focused move list, tree or PV | Left / Right Arrow |
| Stop Auto Play | Stop toolbar button or Escape |
| Leave game/PV browsing | Escape |
| Find text in the manual | Ctrl+F |
| Next manual match | F3 or Enter |
| Previous manual match | Shift+F3 |
| Close the manual | Escape |

**File → Quit** uses the same save prompts and safe shutdown as closing the main
window. Choose Cancel in a save prompt to keep working.


## 15. Help and version

Choose **Help → Manual** (F1) to open this manual inside ZGUI. The manual is
read-only and available offline in builds made with `build.sh` or the Windows
Lazarus build mode.

The manual window shows the contents on the left and the formatted manual on the
right: headings, bold labels, `highlighted` names and values, bulleted and
numbered lists, and tables with aligned columns. Click a section or subsection in
the contents to show it at the top; while you scroll, the contents mark the
section you are reading. Drag the divider to change the width of the contents.
The text is laid out again for the width of the window, so long lines never need
horizontal scrolling (only example code keeps its original lines). You can select
and copy text as usual.

Type in **Find** to search. Searching ignores the case of the letters A–Z and
treats any run of spaces and line breaks as one space, so a phrase is found even
where the layout breaks it across lines. The first match is highlighted and the
result count is shown. **Next** / **Previous** move between matches and wrap at
the ends; use **F3** / **Shift+F3** for the same actions. **Ctrl+F** focuses and
selects the search query. **Enter** finds the next match, and **Escape** closes
the manual window.

`zgui --version` (or `zgui.exe --version` on Windows) prints one line and exits
without opening the GUI, using SCU's release-number–short-commit format, for
example `1.4-abc1234`. It also works with redirected output. Unidentified source
builds print `1.4-unknown`. The release number is maintained in `uAppInfo.pas`.

When using `zgui --version` or a help command from a Windows command prompt,
cmd can display its prompt before the output arrives. This can make it look as though ZGUI is
hanging, even though it has already exited normally. Pressing **Enter** redraws
the prompt.

**Help → About ZGUI** shows the same version, build description and full Git commit
captured when the executable was built. A build made from modified tracked files is
marked as including uncommitted changes. This identifies the running executable;
it does not query whichever checkout happens to be on disk later.
