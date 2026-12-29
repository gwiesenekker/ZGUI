"""Kill a GTK tournament between SQLite commit and PDN append, then reopen."""
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import time


def kill_at_checkpoint(command, marker):
    checkpoint = Path(work) / marker
    with subprocess.Popen([*command, checkpoint]) as child:
        try:
            deadline = time.monotonic() + 30
            while not checkpoint.exists():
                if child.poll() is not None:
                    raise RuntimeError(f'Child exited with {child.returncode} before {marker}')
                if time.monotonic() >= deadline:
                    raise TimeoutError(f'Timed out waiting for {marker}')
                time.sleep(0.01)
        finally:
            child.kill()
            child.wait()


exe = Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as work:
    os.environ.update(TMPDIR=work, XDG_CONFIG_HOME=work)
    db = Path(work) / 'test.zgt'
    pdn = db.with_suffix('.pdn')
    kill_at_checkpoint([exe, '--crash', db], 'Committed')
    first = pdn.read_bytes()
    assert first.count(b'[Result "1-0"]') == 1, (len(first), first[:360])
    # Leave an uncommitted transaction with dirty pages spilled to disk.
    kill_at_checkpoint([sys.executable, '-c', '''
import sqlite3, sys, time
conn = sqlite3.connect(sys.argv[1])
conn.execute('PRAGMA cache_size=2')
conn.execute("UPDATE games SET data=zeroblob(100000) WHERE position <= 5")
open(sys.argv[2], 'x').close()
while True: time.sleep(1)
''', db], 'Uncommitted')
    assert Path(str(db)+'-journal').exists()
    subprocess.run([exe, '--recover', db], check=True, timeout=30)
    recovered = pdn.read_bytes()
    assert recovered.startswith(first) and recovered.count(b'[Result "1-0"]') == 2
    with sqlite3.connect(db) as conn:
        assert conn.execute('PRAGMA integrity_check').fetchone() == ('ok',)
        assert conn.execute('PRAGMA journal_mode').fetchone() == ('delete',)
        states = conn.execute('SELECT state FROM games ORDER BY position LIMIT 4').fetchall()
        assert states == [('finished',), ('finished',), ('interrupted',), ('pending',)], states
        assert conn.execute("SELECT COUNT(*) FROM events WHERE data LIKE '%result 2-0%'").fetchone() == (2,)
    conn.close()
    # A correction must touch just the selected game and append its event.
    with sqlite3.connect(db) as conn:
        old_count = conn.execute('SELECT count(*) FROM events').fetchone()[0]
        for table, verb, condition in [('games', 'INSERT', 'NEW.position != 1'),
                                       ('games', 'DELETE', 'OLD.position != 1'),
                                       ('events', 'DELETE', '1')]:
            conn.execute(f"""CREATE TRIGGER guard_{table}_{verb}
                            BEFORE {verb} ON {table} WHEN {condition}
                            BEGIN SELECT RAISE(ABORT, 'unexpected rewrite'); END""")
    conn.close()
    subprocess.run([exe, '--referee', db], check=True, timeout=30)
    with sqlite3.connect(db) as conn:
        assert conn.execute('SELECT state FROM games WHERE position=1').fetchone() == ('referee',)
        assert conn.execute('SELECT count(*) FROM events').fetchone()[0] > old_count
        conn.execute('PRAGMA user_version=999')
    conn.close()
    before = db.read_bytes()
    subprocess.run([exe, '--reject-schema', db], check=True, timeout=30)
    assert db.read_bytes() == before
    print('Crash recovery, row-local corrections and database version checks passed.')
