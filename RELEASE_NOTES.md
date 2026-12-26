# ZGUI 1.4

**AI agents and scripts can run chess and international draughts engine tests
through the command-line interface while you watch the games live.** ZGUI 1.4
adds parallel matches between two registered engines, automatic recovery from
launch failures and structured JSON replies for every CLI command.

## Automate an engine comparison

Start `./zgui --cli` on Linux or `zgui.exe --cli` on Windows. The normal GUI
opens. You can type commands in the terminal or have an agent send them through
a pipe and read the replies.

For example, suppose `list_engines` shows your candidate and baseline as Hub
engines 3 and 4. With a 79-position draughts ballot, this command schedules
158 games, reversing colours for each opening and running up to eight games
at once.

```text
run_tournament engine1_id=3 engine2_id=4 ballot="ballot2.fen" time=600 moves=75 concurrent=8
```

The command returns immediately. Use the returned `tournament` ID in subsequent
queries. For ID 1, the agent can poll the match as follows.

```text
query_tournament id=1 pairs=true sprt=true
```

The agent can inspect individual opening pairs, check how many games are
running and read the same paired GSPRT analysis shown in the tournament tab.
It can request the event history with `log=true`. If the test reaches a decision
boundary, the agent can send `stop_tournament id=1`. ZGUI leaves that stopping
decision to the agent or referee. The same workflow works with two UCI chess
engines and a chess ballot.

**Breaking change for scripts upgrading from 1.3.** Each interactive or piped
reply is now one JSON object per line. Parse the entire line and read
`"status":"OK"` or `"status":"ERROR"`. Remove any code that strips a leading
`OK` or `ERROR` prefix. For tournament queries, also check `state` to see how
the match is progressing. A successful query can report a failed tournament.

## Parallel play and recovery

- **Private engine instances.** Register each UCI or Hub engine once. ZGUI
  prepares separate working directories for concurrent games while keeping
  the original engine names in results and SPRT statistics. Use
  `gui-readonly-data` to share immutable files such as tablebases and
  `gui-exclude-data` to skip unnecessary files such as old logs.
- **Adaptive concurrency is on by default.** Three launch failures in the last
  five attempts halve the effective limit, or trigger a 30-second pause at
  one game. Failures confined to one engine that has never started successfully
  in this run do not slow down other pairings. ZGUI tries one more slot after
  a successful launch streak or ten minutes of stable play. A failed trial
  restores the previous limit and delays another attempt. Running games
  finish normally. Clear **Adaptive** or use
  `adaptive_concurrency=false` to keep a fixed limit.
- **Automatic retries.** ZGUI retries confirmed launch failures once at the
  end of the schedule or Swiss round. Crashes during play and referee stops
  are reported separately. The tournament log and CLI show retry outcomes.
- **Fixed-depth tournaments.** UCI chess and Hub draughts engines can play
  without clocks using `fixed_depth=N`. Set `fixed_depth_timeout` in seconds
  to limit each search. Zero means no timeout.

## Engine management and interface

- The GUI and CLI share engine registrations. `list_engines` reports which
  engines are busy and why. Stopped tournaments pick up edits on the next Play.
- Tournament files record engine options for each side. ZGUI warns when settings
  change and flags SPRT comparisons that mix configurations. Environment
  overrides and options with recognised credential names are omitted.
- Tournament files retain the complete timestamped event log. Filter game
  logs by source and tournament logs by severity, choose fonts and colours
  in Preferences, and right-click either log to save the visible entries.
- Two-line clocks align remaining and used time. The Preferences dialog now offers
  **OK**, **Cancel** and **Apply**.
- `zgui --help` and `zgui help run_tournament` print terminal help without
  opening the GUI. See **Help → Manual** for the CLI reference and examples.

## Downloads

Choose the Linux or Windows x86_64 portable archive for the application,
manual, changelog, licence and build information. The Windows archive includes
64-bit `sqlite3.dll` for database operations. If you download the standalone
Windows executable, put the DLL beside `zgui.exe`. Linux requires GTK2 and
`libsqlite3.so`.

Engines, networks, books and tablebases are installed separately. Back up
your settings and tournaments before upgrading. **SHA1SUMS** and **SHA256SUMS**
cover the executables, DLL and portable archives.

ZGUI is based on GWDGUI 3.4 and distributed under GPLv3. The bundled SQLite
runtime is public domain. See SQLITE-NOTICE.txt in the Windows archive.
