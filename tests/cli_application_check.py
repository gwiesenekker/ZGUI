#!/usr/bin/env python3
"""Integrated stdin/stdout + GUI checks. Run only on tests/run_hidden_gui.py's display."""
import sqlite3,ctypes,json,os,pathlib,select,shutil,subprocess,sys,tempfile,time
helper=str(pathlib.Path(sys.argv[1]).resolve()); actual=str(pathlib.Path(sys.argv[2]).resolve()) if len(sys.argv)>2 else None
checks=0
def check(b,label):
 global checks
 checks+=1
 if not b: raise AssertionError(label)
def tournament_document(path):
 check(path.suffix=='.zgt','CLI returns native tournament path')
 with sqlite3.connect(path.as_uri()+'?mode=ro',uri=True) as db:
  check(db.execute('pragma user_version').fetchone()==(1,),'tournament schema version')
  check(db.execute('pragma journal_mode').fetchone()==('delete',),'rollback journal')
  doc=json.loads(db.execute('select settings from tournament').fetchone()[0])
  doc['event_log']=[json.loads(row[0]) for row in db.execute('select data from events order by seq')]
  doc['games']=[json.loads(row[0]) for row in db.execute('select data from games order by position')]
 return doc
class Client:
 def __init__(self,exe,args,folder):
  self.log=open(folder/'stderr.log','wb'); self.buffer=b''
  self.p=subprocess.Popen([exe,*args],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=self.log,
       env=dict(os.environ,XDG_CONFIG_HOME=str(folder/'config')),start_new_session=(os.name=='posix'))
 def command(self,line,expected='OK',timeout=6):
  self.p.stdin.write((line+'\n').encode());self.p.stdin.flush()
  end=time.monotonic()+timeout
  while b'\n' not in self.buffer:
   if time.monotonic()>end: raise AssertionError('No response for '+line)
   if select.select([self.p.stdout],[],[],.1)[0]:
    data=os.read(self.p.stdout.fileno(),65536)
    if not data: raise AssertionError('Unexpected stdout EOF for '+line)
    self.buffer+=data
  raw,self.buffer=self.buffer.split(b'\n',1)
  reply=json.loads(raw)
  check(reply['status']==expected,'response status for '+line+': '+raw.decode(errors='replace'))
  return reply
 def check_tail(self):
  tail=self.buffer;end=time.monotonic()+3;closed=False
  while time.monotonic()<end:
   if select.select([self.p.stdout],[],[],.1)[0]:
    data=os.read(self.p.stdout.fileno(),65536)
    if not data:closed=True;break
    tail+=data
  check(closed,'protocol stdout closes with the GUI')
  check(not tail,'no unsolicited or partial stdout bytes at shutdown: '+repr(tail[:300]))
 def cleanup(self):
  if self.p.poll() is None:
   self.p.terminate()
   try:self.p.wait(timeout=3)
   except subprocess.TimeoutExpired:self.p.kill();self.p.wait()
  for f in [self.p.stdin,self.p.stdout]:
   if f and not f.closed:f.close()
  self.log.close()
def report(path,predicate,timeout=7):
 end=time.monotonic()+timeout
 while time.monotonic()<end:
  try:
   data=json.loads(path.read_text())
   if predicate(data):return data
  except (OSError,json.JSONDecodeError):pass
  time.sleep(.05)
 raise AssertionError('GUI state did not reach expected condition: '+str(path))
with tempfile.TemporaryDirectory(prefix='zgui-cli-application-') as tmp:
 root=pathlib.Path(tmp)
 live=root/'live';live.mkdir();state=live/'state.json';c=Client(helper,['--session',str(state)],live)
 try:
  data=c.command('list_engines');check(len(data['engines'])==4,'session sees test registrations')
  check(all(e['busy'] is False and e['busy_reason']=='' for e in data['engines']),'idle engines have no busy reason')
  a=c.command('run_tournament engine1_id=1 engine2_id=2 name="Chess Ö" time=120 increment=0 allow_shared_executable=true')
  b=c.command('run_tournament engine1_id=3 engine2_id=4 name="Draughts" time=120 increment=0')
  check(a['tournament']!=b['tournament'],'distinct tournament handles')
  r=report(state,lambda x:x['chess_plies']>0 and x['draughts_plies']>0 and x['chess_viewed'] and x['draughts_viewed'])
  check(r['main_visible'] and r['host_visible'] and r['games']==2,'GUI stays live and rows select both running boards')
  check(all(e['busy'] is True and e['busy_reason'] and e['available'] for e in c.command('list_engines')['engines']),'both active tournaments report busy registrations over pipes')
  for match in [a,b]:
   q=c.command('query_tournament id='+str(match['tournament']));check(q['games_total']==2,'query actual ordinary match')
   check('pairs' not in q and 'log' not in q,'default query keeps its existing shape')
   detailed=c.command('query_tournament id='+str(match['tournament'])+' pairs=true sprt=true log=true')
   check(any('Play started - ' in entry for entry in detailed['log']),'pipe includes tournament events')
   check(detailed['sprt']['available'] and detailed['sprt']['model']=='paired-logistic-v1' and not detailed['sprt']['automatic_stop'],'pipe exposes shared GSPRT report for both games')
   check(len(detailed['pairs'])==1 and detailed['pairs'][0]['pair']==1 and
         detailed['pairs'][0]['games']==[1,2] and len(detailed['pairs'][0]['results'])==2,
         'both games expose a full pair without a ballot')
  pathlib.Path(str(state)+'.modal').touch()
  end=time.monotonic()+4
  while not pathlib.Path(str(state)+'.modal.ready').exists() and time.monotonic()<end:time.sleep(.05)
  check(pathlib.Path(str(state)+'.modal.ready').exists(),'real modal dialog opened')
  busy=c.command('list_engines','ERROR');check(busy['code']=='BUSY','pipe request refuses nested modal loop')
  busy=c.command('query_tournament id='+str(a['tournament']),'ERROR');check(busy['code']=='BUSY','pipe query refuses open modal')
  busy=c.command('stop_tournament id='+str(a['tournament']),'ERROR');check(busy['code']=='BUSY','stop refuses open modal without changing tournament')
  pathlib.Path(str(state)+'.modal.done').touch();end=time.monotonic()+4
  while not pathlib.Path(str(state)+'.modal.closed').exists() and time.monotonic()<end:time.sleep(.05)
  check(pathlib.Path(str(state)+'.modal.closed').exists(),'modal dialog closed normally')
  c.command('list_engines')
  extras=[]
  for i in range(3):
   extra=c.command(f'run_tournament engine1_id=1 engine2_id=2 name="Extra {i}" time=120 allow_shared_executable=true')
   extras.append(extra)
   check(extra['games_total']==2,'additional tournament uses normal pairing')
  report(state,lambda x:x['tabs']==5)
  pathlib.Path(str(state)+'.engine-problem').touch()
  report(state,lambda x:x['engine_notices'])
  c.command('list_engines')
  q=c.command('query_tournament id='+str(a['tournament']))
  check(q['games_total']==2,'queued engine notices do not block read-only CLI')
  queued=extras[-1]['tournament']
  ack=c.command('stop_tournament id='+str(queued));check(ack['tournament']==queued,'stop acknowledges queued tournament')
  q=c.command('query_tournament id='+str(queued)+' pairs=true')
  check(q['pairs'][0]['results']==[None,None],'unplayed results are explicit nulls')
  check(q['games_stopped_by_referee']==q['games_crashed']==0,'no games stopped before launch')
  check(q['state']=='stopped' and q['games_active']==0 and q['games_pending']==2,'queued stop releases waiting request without starting games')
  for match in [a,b]:
   ack=c.command('stop_tournament id='+str(match['tournament']))
   check(ack['command']=='stop_tournament' and ack['tournament']==match['tournament'],'both games stop through CLI')
   if match is a:
    other=c.command('query_tournament id='+str(b['tournament']))
    check(other['state']=='running','stopping chess leaves draughts running')
  state.with_suffix('.json.stop').touch()
  for match in [a,b]:
   end=time.monotonic()+6
   while True:
    q=c.command('query_tournament id='+str(match['tournament']))
    if q['state'] in ['attention','stopped','completed','error']:break
    if time.monotonic()>end:raise AssertionError('Stop not reflected by query')
    time.sleep(.1)
   check(q['games_active']==0,'CLI Stop drains games')
   check(q['games_stopped_by_referee']==1 and q['games_crashed']==0,'only active game counted as stopped')
   check('Referee stopped tournament' in q['reason'],'CLI Stop uses existing referee reason')
   c.command('stop_tournament id='+str(match['tournament']))
  check(report(state,lambda x:True)['tabs']==5,'stopping keeps all tabs visible')
  c.p.stdin.close();before=report(state,lambda x:True)['ticks'];time.sleep(.2)
  after=report(state,lambda x:x['ticks']>before)
  check(c.p.poll() is None and after['main_visible'],'input EOF leaves GUI and tournament window open')
  state.with_suffix('.json.close').touch();c.p.wait(timeout=5);check(c.p.returncode==0,'GUI close shuts down integrated session')
  c.check_tail();check(b'diagnostic-probe' in (live/'stderr.log').read_bytes(),'buffered diagnostics go to stderr')
 finally:c.cleanup()
 for blocked in [False,True]:
  folder=root/('blocked' if blocked else 'idle');folder.mkdir();state=folder/'state.json';c=Client(helper,['--session',str(state)],folder)
  try:
   r=report(state,lambda x:x['main_visible'])
   if blocked:
    c.p.stdin.write(b'list_engines\n'*200);c.p.stdin.flush();time.sleep(.25)
   state.with_suffix('.json.close').touch();c.p.wait(timeout=5)
   check(c.p.returncode==0,'GUI shutdown cancels '+('blocked output' if blocked else 'idle input'))
  finally:c.cleanup()
 if actual and os.name=='posix':
  # Keep stdin open through wait(). Only a successful shutdown ends the session.
  for engine,fen in [(1,'7k/5Q2/6K1/8/8/8/8/8 w - - 0 1'),(3,'W:W28:B23')]:
   folder=root/f'finish-{engine}';folder.mkdir();exe=folder/'zgui';shutil.copy2(actual,exe)
   shutil.copy2(pathlib.Path(helper).parent/'engines.json',folder/'engines.json')
   ballot=folder/'finish.fen';ballot.write_text(fen+'\n')
   c=Client(str(exe),['--cli'],folder)
   try:
    c.command('list_engines')
    check(c.command('shutdown force=true','ERROR')['code']=='BAD_ARGUMENT','shutdown takes no arguments')
    match=c.command(f'run_tournament engine1_id={engine} engine2_id={engine+1} ballot="{ballot}" concurrent=2 time=120 allow_shared_executable=true')
    check(c.command('shutdown','ERROR')['code']=='BUSY','active tournament refuses shutdown')
    end=time.monotonic()+25
    while True:
     q=c.command('query_tournament id=1 log=true')
     check(not q['storage_error'],'no storage errors during play')
     if q['finalized']:break
     if time.monotonic()>end:raise AssertionError(str(q))
     time.sleep(.08)
    check(q['state']=='completed' and not q['storage_pending'] and 'instance_preparation' not in q,'finalized after cleanup')
    saved=pathlib.Path(match['file'])
    doc=tournament_document(saved)
    check(doc['event_log'][-1]['message'].startswith('Play ended') and len(doc['event_log'])==len(q['log']),'last event persisted before finalized')
    kind='pgn' if engine==1 else 'pdn'
    archive=folder/'export.json'
    notation=folder/('export.'+kind)
    for fmt,target in [('json',archive),(kind,notation)]:
     request=f'export_tournament id=1 format={fmt} file="{target}"'
     check(c.command(request)['file']==str(target) and target.stat().st_size>0,'CLI tournament export')
     check(c.command(request,'ERROR')['code']=='STORAGE','export protects existing files')
    check(json.loads(archive.read_text())['games']==doc['games'],'legacy export includes both games')
    check(notation.read_text().count('[Result ')==2,'complete notation export')
    if engine==3:
     c.command('run_tournament engine1_id=3 engine2_id=4 concurrent=2 time=120')
     c.command('stop_tournament id=2')
     end=time.monotonic()+15
     while True:
      q=c.command('query_tournament id=2')
      if q['finalized']:break
      if time.monotonic()>end:raise AssertionError(str(q))
      time.sleep(.08)
     check(q['state'] in ('attention','stopped') and not q['games_active'],'stopped match can finalize without results')
    # Keep both original inodes alive. Atomic replacement with identical
    # bytes must fail this check even on a filesystem with coarse timestamps.
    publication=saved.parent/doc['pdn_file_name']
    saved_bytes=saved.read_bytes()
    with saved.open('rb') as original, publication.open('rb') as games:
     reply=c.command('shutdown')
     check(reply==dict(status='OK',command='shutdown',state='shutting_down'),'shutdown acknowledgement')
     check(c.p.wait(timeout=8)==0,'clean exit without EOF or dialogs')
     for stream in (original,games):
      check(os.path.samefile(stream.fileno(),stream.name),'shutdown rewrote finalized '+stream.name)
    c.check_tail()
    check(saved.read_bytes()==saved_bytes,'no in-place rewrite at shutdown')
    check(tournament_document(saved)==doc,'shutdown preserves finalized document')
   finally:c.cleanup()
  # Run the identical release binary in a private directory, never the user's configs.
  folder=root/'actual';folder.mkdir();exe=folder/'zgui';shutil.copy2(actual,exe)
  shutil.copy2(pathlib.Path(helper).parent/'engines.json',folder/'engines.json')
  c=Client(str(exe),['--cli'],folder)
  try:
   data=c.command('list_engines');check(len(data['engines'])==4,'actual zgui --cli reaches the GUI dispatcher')
   cfg=c.command('configure_engine engine_id=1')
   check(not cfg['changed'] and 'option_definitions' in cfg,'actual executable inspects configuration')
   cfg=c.command('configure_engine engine_id=1 environment=\'{"PIPE_TEST":"preview"}\' dry_run=true')
   check(cfg['dry_run'] and not cfg['changed'],'actual pipe dry run does not write')
   for engine in [1,3]:
    cfg=c.command(f'configure_engine engine_id={engine} feature_flags=\'[]\'')
    check(cfg['changed'],'actual pipe configures both protocols')
   matches=[]
   ballot=folder/'79.fen'
   ballot.write_text(('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1\n')*79)
   for i in range(5):
    opening=f' ballot="{ballot}"' if i==0 else ''
    match=c.command(f'run_tournament engine1_id=1 engine2_id=2 name="Real {i}" time=120 allow_shared_executable=true'+opening)
    matches.append(match)
    q=c.command('query_tournament id='+str(match['tournament'])+' pairs=true log=true')
    starts=[entry for entry in q['log'] if 'Play started - ' in entry]
    check(len(starts)==1 and starts[0].endswith(f'Play started - Real {i}'),'log belongs to the requested tab')
    expected_pairs=79 if i==0 else 1
    check(q['games_total']==2*expected_pairs and len(q['pairs'])==expected_pairs,
          'real binary creates five tournaments and returns the full 79-pair ballot')
    check([p['pair'] for p in q['pairs']]==list(range(1,expected_pairs+1)),
          'real pair response uses scheduled opening order')
   for match in [matches[0],matches[-1]]:
    ack=c.command('stop_tournament id='+str(match['tournament']))
    check(ack['tournament']==match['tournament'],'actual binary accepts Stop for active/queued tournaments')
    c.command('query_tournament id='+str(match['tournament']))
   c.command('query_tournament id=999','ERROR')
   bad=c.command('stop_tournament id=999','ERROR');check(bad['code']=='UNKNOWN_TOURNAMENT','actual Stop rejects unknown ID')
   bad=c.command('query_tournament id=1 pairs=invalid','ERROR');check(bad['code']=='BAD_ARGUMENT','actual query rejects invalid pairs boolean')
   c.p.stdin.close();time.sleep(.2);check(c.p.poll() is None,'actual executable keeps GUI alive at EOF')
   windows=[];end=time.monotonic()+3
   while not windows and time.monotonic()<end:
    found=subprocess.run(['xdotool','search','--all','--onlyvisible','--pid',str(c.p.pid),'--name','^ZGUI -'],capture_output=True,text=True)
    windows=found.stdout.split();time.sleep(.05)
   check(bool(windows),'actual GUI main window is visible on the isolated display')
   x=ctypes.CDLL('libX11.so.6');x.XOpenDisplay.argtypes=[ctypes.c_char_p];x.XOpenDisplay.restype=ctypes.c_void_p
   x.XInternAtom.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_int];x.XInternAtom.restype=ctypes.c_ulong
   class Data(ctypes.Union):_fields_=[('b',ctypes.c_char*20),('l',ctypes.c_long*5)]
   class Message(ctypes.Structure):_fields_=[('type',ctypes.c_int),('serial',ctypes.c_ulong),('send',ctypes.c_int),('display',ctypes.c_void_p),('window',ctypes.c_ulong),('message_type',ctypes.c_ulong),('format',ctypes.c_int),('data',Data)]
   class Event(ctypes.Union):_fields_=[('message',Message),('pad',ctypes.c_long*24)]
   x.XSendEvent.argtypes=[ctypes.c_void_p,ctypes.c_ulong,ctypes.c_int,ctypes.c_long,ctypes.POINTER(Event)]
   x.XFlush.argtypes=[ctypes.c_void_p];x.XCloseDisplay.argtypes=[ctypes.c_void_p]
   d=x.XOpenDisplay(None)
   try:
    e=Event();e.message.type=33;e.message.send=1;e.message.display=d;e.message.window=int(windows[0]);e.message.format=32
    e.message.message_type=x.XInternAtom(d,b'WM_PROTOCOLS',0);e.message.data.l[0]=x.XInternAtom(d,b'WM_DELETE_WINDOW',0)
    x.XSendEvent(d,e.message.window,0,0,ctypes.byref(e));x.XFlush(d)
   finally:x.XCloseDisplay(d)
   # Preserve the ordinary standalone Save/No/Cancel flow, if fresh boards
   # carry initial header data. This is UI automation on the hidden display.
   end=time.monotonic()+12
   while c.p.poll() is None and time.monotonic()<end:
    found=subprocess.run(['xdotool','search','--all','--onlyvisible','--pid',str(c.p.pid),'--name','^Close '],capture_output=True,text=True)
    if found.stdout.split():
     dialog=found.stdout.split()[0]
     geometry=subprocess.run(['xdotool','getwindowgeometry','--shell',dialog],capture_output=True,text=True)
     if geometry.returncode==0:
      values=dict(line.split('=',1) for line in geometry.stdout.splitlines() if '=' in line)
      # A dialog can disappear between discovery and clicking.
      title=subprocess.run(['xdotool','getwindowname',dialog],capture_output=True,text=True).stdout.strip()
      # Click the measured dialog's middle (Discard/No) button directly.
      # A toplevel focus change can restore the previous GTK control after
      # keyboard focus traversal, making Shift+Tab/Return nondeterministic.
      subprocess.run(['xdotool','mousemove','--window',dialog,str(int(values['WIDTH'])-150),str(int(values['HEIGHT'])-32),'click','1'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    time.sleep(.1)
   if c.p.poll() is None:
    remaining=subprocess.run(['xdotool','search','--all','--onlyvisible','--pid',str(c.p.pid)],capture_output=True,text=True)
    for window in remaining.stdout.split():
     title=subprocess.run(['xdotool','getwindowname',window],capture_output=True,text=True)
     print('Still visible during close:',window,title.stdout.strip(),flush=True)
   c.p.wait(timeout=1);check(c.p.returncode==0,'actual GUI close cancels terminal session normally')
   c.check_tail()
  finally:c.cleanup()
print(f'Integrated CLI application checks passed: {checks}')
