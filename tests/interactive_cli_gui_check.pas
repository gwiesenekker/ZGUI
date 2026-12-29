program interactive_cli_gui_check;
{$mode objfpc}{$H+}
uses {$IFDEF UNIX}cthreads,{$ENDIF} uTournamentFixture, uGameRunnerThread,uGameOrchestrator,uAnalyzerRunnerThread,uEngineInstances,uEngineInstallationFixture, uCliProtocolOutput,Interfaces,SynEdit,Forms,Classes,SysUtils,Controls,StdCtrls,
 ExtCtrls,Grids,Dialogs,Menus,uEnginesDialog,FPJSON,JSONParser,uMainForm,uSprtPanel,uSprt,uTournamentDialog,uTournamentHostForm,
 uTournamentEngineQueue,uTournamentStorage,uGamePosition,uChessPosition,uDraughtsPosition,uGameGuiProfile,
 uEngineRegistry,uEngineParamsJson,uGameSetupTypes,uDraughtsHubEngine,uChessUciEngine,uGuiDialogs,
 uStartupCommand,uRunningGame,uGameTree,uAtomicFile,FileUtil,uTournamentGridModel,uTournamentBallot;
var Chess,Draughts:TGameVariant;Checks:Integer=0;Directory:string;Main:TMainForm;
procedure Check(B:Boolean;const S:string);
begin Inc(Checks);if not B then raise Exception.Create(S);end;
procedure Peer;
var Gate:string;Slot:Integer;Deadline:QWord;
    L,Mode,Move,Fen,Raw,Whites,Blacks:string;P:TGamePosition;Parts:TStringList;I,N:Integer;Active,Hang:Boolean;
begin
  Hang:=False;Mode:=ParamStr(2);Parts:=TStringList.Create;Active:=False;
  if Mode='uci' then P:=TChessPosition.Create else P:=TDraughtsPosition.Create;
  try
    Gate:='';Slot:=-1;
    if FileExists('test-capacity') then begin
      // Only the first two private slots can initialise. Hold both games
      // until the test releases slot zero for a fresh successful launch.
      Slot:=StrToInt(Copy(GetCurrentDir,LastDelimiter('-',GetCurrentDir)+1,MaxInt));
      if Slot>=2 then Halt(42);
      Parts.LoadFromFile('test-capacity');Gate:=Parts[0];
    end;
    while not EOF(Input) do begin
      ReadLn(L);
      if ((L='init') or (L='isready')) and FileExists('fail-test-init') then Halt(42);
      if L='level depth=99' then Hang:=True;
      if L='uci' then begin WriteLn('id name Mixed UCI');WriteLn('option name Hash type spin default 16 min 1 max 128');WriteLn('uciok');end
      else if L='hub' then begin WriteLn('id name=Mixed version=1');WriteLn('wait');end
      else if L='init' then WriteLn('ready') else if L='isready' then WriteLn('readyok')
      else if Copy(L,1,9)='position ' then begin
        Parts.Clear;ExtractStrings([' '],[],PChar(L),Parts);N:=Parts.IndexOf('moves');
        if Parts[1]='startpos' then P.LoadFromFEN(Chess.DefaultStartingFEN) else begin
          Fen:='';for I:=2 to 7 do begin if I>2 then Fen+=' ';Fen+=Parts[I];end;P.LoadFromFEN(Fen);
        end;
        if N>=0 then for I:=N+1 to Parts.Count-1 do P.PlayMove(Parts[I]);
      end else if Copy(L,1,4)='pos ' then begin
        Raw:=ExtractHubArgument(L,'pos');Whites:='';Blacks:='';
        for I:=2 to Length(Raw) do begin
          if Raw[I] in ['w','W'] then begin if Whites<>'' then Whites+=',';if Raw[I]='W' then Whites+='K';Whites+=IntToStr(I-1);end;
          if Raw[I] in ['b','B'] then begin if Blacks<>'' then Blacks+=',';if Raw[I]='B' then Blacks+='K';Blacks+=IntToStr(I-1);end;
        end;
        P.LoadFromFEN(Raw[1]+':W'+Whites+':B'+Blacks);Parts.Clear;
        Raw:=ExtractHubArgument(L,'moves');ExtractStrings([' '],[],PChar(Raw),Parts);
        for I:=0 to Parts.Count-1 do P.PlayMoveText(Parts[I]);
      end else if Copy(L,1,3)='go ' then begin
        if FileExists('fail-test-play') then Halt(43);
        // A wedged search never reads stop or quit. Only process termination releases it.
        if Hang or (L='go depth 99') then Sleep(30000);
        Move:='';if P.LegalMoveCount>0 then Move:=P.LegalMove(0);
        if (Mode='uci') and P.IsLegal('f7g7') then Move:='f7g7';
        Active:=True;
        if Mode='uci' then WriteLn('info depth 8 score cp 42 pv '+Move)
        else WriteLn('info depth=8 score=0.42 pv="'+Move+'"');
        Flush(Output);
        if Gate<>'' then begin
          if (Slot<>0) or FileExists(Gate+'.used') then Continue;
          Deadline:=GetTickCount64+35000;
          while not FileExists(Gate) do begin
            if GetTickCount64>=Deadline then Halt(44);
            Sleep(20);
          end;
          RenameFile(Gate,Gate+'.used');
        end;
        if (Pos('analyze',L)=0) and (ParamStr(3)<>'hold') then begin
          Sleep(180);
          if Mode='uci' then WriteLn('bestmove '+Move) else WriteLn('done move='+Move);
          Active:=False;
        end;
      end else if L='stop' then begin
        if Active then begin if Mode='uci' then WriteLn('bestmove '+Move) else WriteLn('done move='+Move);Active:=False;end;
      end else if L='quit' then Break;
      Flush(Output);
    end;
  finally P.Free;Parts.Free;end;
end;


procedure RegisterPeers;
var L:TExternalEngineList;E:TExternalEngineDefinition;I:Integer;
begin
 L:=TExternalEngineList.Create;
 try
  for I:=0 to 3 do begin
   E:=TExternalEngineDefinition.Create;E.ExePath:=InstallEngineFixture(ExpandFileName(ParamStr(0)),'peer-'+IntToStr(I));
   if I<2 then begin E.Kind:=eekUci;E.UciId:='CLI Chess '+IntToStr(I);E.Arguments:='--peer uci';end
   else begin E.Kind:=eekHub;E.HubId:='CLI Draughts '+IntToStr(I);E.Arguments:='--peer hub';end;
   E.Arguments:=E.Arguments+' '+IntToStr(I);L.Add(E);
  end;
  SaveExternalEngines(EnginesJsonFileName,L);
 finally L.Free;end;
end;

function Response(const Command,ExpectedStatus:string;const Code:string=''):TJSONObject;
var Text:string;
begin
 Text:=Main.InteractiveCommand(Command);
 Result:=TJSONObject(GetJSON(Text));
 Check(Result.Get('status','')=ExpectedStatus,Command+' returned '+Text);
 if Code<>'' then Check(Result.Get('code','')=Code,'Error code '+Code+' for '+Text);
end;
procedure Error(const Command,Code:string;const ExpectedMessage:string='');
var J:TJSONObject;
begin
 J:=Response(Command,'ERROR',Code);
 try
  if ExpectedMessage<>'' then Check(J.Get('message','')=ExpectedMessage,'Unexpected diagnostic: '+J.AsJSON);
 finally J.Free;end;
end;
procedure CheckListedReason(Engine:TExternalEngineDefinition;const Reason:string);
var J,Item:TJSONObject;I:Integer;
begin
 J:=Response('list_engines','OK');
 try
  for I:=0 to J.Arrays['engines'].Count-1 do begin
   Item:=J.Arrays['engines'].Objects[I];
   if Item.Get('key','')<>EngineIdentityKey(Engine) then Continue;
   Check(Item.Get('available',False) and (Item.Get('error','missing')=''),'Busy state leaves executable availability intact');
   Check(Item.Get('busy',Reason='')=(Reason<>''),'List reports current busy state');
   Check(Item.Get('busy_reason','missing')=Reason,'List reports exact reason: '+Item.AsJSON);
   Exit;
  end;
  Check(False,'Missing engine in list: '+EngineRegistrationName(Engine));
 finally J.Free;end;
end;
procedure CheckBusyReason(Engine:TExternalEngineDefinition;const Activity:string);
var J:TJSONObject;Reason:string;
begin
 Reason:=Main.EngineConfigurationInUse(Engine);
 Check(Pos(Activity,Reason)>0,'GUI identifies '+Activity+': '+Reason);
 CheckListedReason(Engine,Reason);
 J:=Response('configure_engine engine="'+EngineRegistrationName(Engine)+'" feature_flags=''[]''','ERROR','BUSY');
 try Check(J.Get('message','')=Reason,'CLI returns the GUI reservation reason: '+J.AsJSON);
 finally J.Free;end;
 J:=Response('configure_engine engine="'+EngineRegistrationName(Engine)+'" options=''{"UnknownOption":1}''','ERROR','BUSY');
 try Check(J.Get('message','')=Reason,'Busy takes precedence over option validation');
 finally J.Free;end;
end;
procedure Pump;
begin Application.ProcessMessages;Main.TestDrainGuiEvents(True);Sleep(10);end;
procedure StopByCli(Id:Integer;D:TTournamentDialog);
var Tick:QWord;J:TJSONObject;Count:Integer;SavedName:string;
begin
 Count:=Main.TournamentHost.Count;SavedName:=D.SaveFileName;
 J:=Response('stop_tournament id='+IntToStr(Id),'OK');
 try Check(J.Get('tournament',0)=Id,'Stop acknowledges the same CLI tournament');finally J.Free;end;
 J:=Response('stop_tournament id='+IntToStr(Id),'OK');J.Free;
 Tick:=GetTickCount64;
 while D.IsRunning and (GetTickCount64-Tick<5000) do Pump;
 Check(not D.IsRunning,'Shared stop path drains match asynchronously');
 Check((Main.TournamentHost.Count=Count) and (D.SaveFileName=SavedName),'Stop preserves tournament tab and file identity');
 J:=Response('query_tournament id='+IntToStr(Id),'OK');
 try Check(J.Get('games_active',-1)=0,'Stopped tournament remains queryable with no active games');finally J.Free;end;
end;
function CliLine(const DisplayLine:string):string;
begin
 Result:=StringReplace(DisplayLine,' [INFO] ',' ',[]);
 Result:=StringReplace(Result,' [WARNING] ',' Warning: ',[]);
 Result:=StringReplace(Result,' [ERROR] ',' Error: ',[]);
end;

procedure CheckAdaptiveRecovery;
const Mate='7k/5Q2/6K1/8/8/8/8/8 w - - 0 1';
var Engines:TExternalEngineList;Fixture:array[0..1] of string;
 Gate,Ballot,Query,Lines:string;J:TJSONObject;Entries:TJSONArray;Found:Boolean;D:TTournamentDialog;
 I,Id,Stage:Integer;Started:QWord;
begin
 Engines:=TExternalEngineList.Create;
 try
  LoadExternalEngines(EnginesJsonFileName,Engines);
  for I:=0 to 1 do Fixture[I]:=ExtractFilePath(Engines[I].ExePath)+'test-capacity';
 finally Engines.Free;end;
 Gate:=Directory+'/release-one';Ballot:=Directory+'/capacity.fen';
 Lines:='';for I:=1 to 6 do Lines+=Mate+LineEnding;
 WriteTextFileAtomically(Ballot,Lines);
 try
  for I:=0 to 1 do WriteTextFileAtomically(Fixture[I],Gate);
  TestTournamentQueueTick:=10000;
  J:=Response('run_tournament engine1_id=1 engine2_id=2 ballot="'+Ballot+'" concurrent=4 time=600','OK');
  try Id:=J.Get('tournament',0);finally J.Free;end;
  Query:='query_tournament id='+IntToStr(Id)+' log=true';
  D:=Main.TournamentHost.Dialogs[Main.TournamentHost.Count-1];
  Started:=GetTickCount64;Stage:=0;
  repeat
   Pump;
   J:=Response(Query,'OK');
   try
    // Slots 0 and 1 are held. Let each injected failure reach the GUI
    // before advancing the launch stagger again. Otherwise a fourth failure
    // can already be in flight when the third halves capacity, correctly
    // preventing the timed recovery this fixture is meant to exercise.
    if (Stage<>0) or (J.Get('games_active',0)<=2) then
      Inc(TestTournamentQueueTick,100);
    case Stage of
     0: if J.Get('effective_concurrency',0)=2 then begin
       Check(J.Get('launch_failures',0)=3,'Three initial failures halve capacity');
       WriteTextFileAtomically(Gate,'release');Stage:=1;
     end;
     1: if (J.Get('games_completed',0)=1) and (J.Get('games_active',0)=2) then begin
       Inc(TestTournamentQueueTick,600000);Stage:=2;
     end;
     2: if J.Get('trouble_level',0)=3 then begin
       Check((J.Get('launch_failures',0)=4) and (J.Get('effective_concurrency',0)=2) and
         (J.Get('games_active',0)=2),'Failed trial restores two active games');
       Stage:=3;
     end;
    end;
    if not D.IsRunning or (GetTickCount64-Started>30000) then
      raise Exception.Create('Recovery stalled at '+IntToStr(Stage)+' '+J.AsJSON);
   finally J.Free;end;
  until Stage=3;
  StopByCli(Id,D);
  J:=ReadTournamentDocument(D.SaveFileName,GameGuiProfileFor(Chess).FileFormat);
  try
   Entries:=J.Arrays['event_log'];Found:=False;
   for I:=0 to Entries.Count-1 do
     if Pos('Concurrent games back to 2',Entries.Objects[I].Get('message',''))>0 then
       Found:=Entries.Objects[I].Get('severity','')='warning';
   Check(Found and (Pos('Ten minutes without launch failures',Entries.AsJSON)>0),
     'Saved timed recovery and step-back warning');
  finally J.Free;end;
 finally
  TestTournamentQueueTick:=0;
  for I:=0 to 1 do DeleteFile(Fixture[I]);
 end;
end;

procedure CheckAdaptiveLaunch(V:TGameVariant; First:Integer);
var Engines:TExternalEngineList;Fixture,SecondFixture,Query,Ballot:string;J:TJSONObject;
 D:TTournamentDialog;Tick:QWord;Paused:Boolean;
begin
 Engines:=TExternalEngineList.Create;
 try
  LoadExternalEngines(EnginesJsonFileName,Engines);
  Fixture:=ExtractFilePath(Engines[First-1].ExePath)+'fail-test-init';
  SecondFixture:=ExtractFilePath(Engines[First].ExePath)+'fail-test-init';
 finally Engines.Free;end;
 Ballot:=Directory+'/adaptive-'+GameVariantId(V)+'.fen';
 WriteTextFileAtomically(Ballot,V.DefaultStartingFEN+LineEnding+V.DefaultStartingFEN+LineEnding);
 WriteTextFileAtomically(Fixture,'fail');
 try
  // Both fail on initialisation. Reversing colours changes which one fails first.
  WriteTextFileAtomically(SecondFixture,'fail');
  TestTournamentQueueTick:=10000;
  J:=Response(Format('run_tournament engine1_id=%d engine2_id=%d ballot="%s" concurrent=2',[First,First+1,Ballot]),'OK');
  try Query:='query_tournament id='+IntToStr(J.Get('tournament',0))+' log=true';finally J.Free;end;
  D:=Main.TournamentHost.Dialogs[Main.TournamentHost.Count-1];
  Tick:=GetTickCount64;Paused:=False;
  while D.IsRunning and (GetTickCount64-Tick<30000) do begin
   Pump;
   J:=Response(Query,'OK');
   try
    if J.Get('cooldown_seconds',0)>0 then begin
     Check((J.Get('launch_failures',0)=6) and (J.Get('effective_concurrency',0)=1) and
       (J.Get('concurrency',0)=2) and J.Get('adaptive_concurrency',False),'Cooldown after reduction '+J.AsJSON);
     Check(Pos('Effective: 1 (',TLabel(D.FindComponent('TournamentEffectiveConcurrency')).Caption)=1,
       'GUI and query agree about cooldown');
     Paused:=True;
     Inc(TestTournamentQueueTick,30000);
    end else Inc(TestTournamentQueueTick,1100);
   finally J.Free;end;
  end;
  J:=Response(Query,'OK');
  try
   Check(Paused and not D.IsRunning and (J.Get('launch_failures',0)=8) and
     (J.Get('launch_retries_failed',0)=4) and (J.Get('cooldown_seconds',-1)=0) and
     (Pos('Concurrent games reduced from 2 to 1',J.Arrays['log'].AsJSON)>0),
     'Adaptive retry pass finishes for '+V.Name+': '+J.AsJSON);
  finally J.Free;end;
 finally TestTournamentQueueTick:=0;DeleteFile(Fixture);DeleteFile(SecondFixture);end;
end;

procedure CheckHubLaunchFailure;
var Engines:TExternalEngineList;Fixture,Query,Msg:string;D:TTournamentDialog;
 Grid:TStringGrid;J,Item:TJSONObject;Tick:QWord;Overridden:Boolean;Attempt,I:Integer;
 Entries:TJSONArray;Events:TSynEdit;FirstLine:string;
begin
 Engines:=TExternalEngineList.Create;
 try
  LoadExternalEngines(EnginesJsonFileName,Engines);
  Fixture:=ExtractFilePath(Engines[2].ExePath)+'fail-test-init';
 finally Engines.Free;end;
 WriteTextFileAtomically(Fixture,'fail');
 try
  J:=Response('run_tournament engine1_id=3 engine2_id=4 fixed_depth=3','OK');
  try Query:='query_tournament id='+IntToStr(J.Get('tournament',0))+' pairs=true log=true';
  finally J.Free;end;
  D:=Main.TournamentHost.Dialogs[Main.TournamentHost.Count-1];
  Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  Tick:=GetTickCount64;Overridden:=False;
  while D.IsRunning and (GetTickCount64-Tick<15000) do begin
   Pump;
   if not Overridden and (Pos('CLI Draughts',Grid.Cells[TournamentColReason,1])>0) then begin
    J:=Response(Query,'OK');
    try Check(J.Get('launch_retries_pending',-1)=1,'One failed launch waiting for retry');finally J.Free;end;
    Grid.Row:=1;D.SetSelectedResult('1-1');Overridden:=True;
    J:=Response(Query,'OK');
    try Check(J.Get('launch_retries_pending',-1)=0,'Referee result removes pending retry');finally J.Free;end;
   end;
  end;
  Check(Overridden and not D.IsRunning,'Hub launch retries finish after referee decision');
  J:=Response(Query,'OK');
  try
   Check((J.Get('games_crashed',-1)=0) and (J.Get('games_stopped_by_referee',-1)=0),
     'Failed launches and manual results are not play interruptions');
   Check((J.Get('launch_failures',0)=3) and (Pos('Delaying further launches',J.Arrays['log'].AsJSON)=0),
     'One never-ready registration stays visible without triggering cooldown');
   Check(J.Get('launch_retries_pending',-1)=0,'Second launch failure is final');
   Check((J.Get('launch_retries_succeeded',-1)=0) and (J.Get('launch_retries_failed',-1)=1),
     'Only the automatic failure counts');
   Check((J.Get('state','')='attention') and (J.Get('referee_results',0)=1) and
    (J.Get('unresolved_games',0)=1) and (J.Get('pairs_completed',-1)=0),'Hub retry preserves referee score');
   Check((Pos('Error: Game 2 failed to launch after rescheduling',J.Arrays['log'].AsJSON)>0) and
     (Pos('Rescheduled game 1',J.Arrays['log'].AsJSON)=0),'Only unresolved Hub failure retried');
  finally J.Free;end;
  Tick:=GetTickCount64;
  repeat Pump until GetTickCount64-Tick>=1100;
  J:=ReadTournamentDocument(D.SaveFileName);
  try
    Entries:=J.Arrays['event_log'];
    Check(Entries.Objects[Entries.Count-1].Get('message','')='Play ended - no more eligible games',
      'Autosave includes the final event');
    FirstLine:=Entries.Objects[0].Get('timestamp','')+' '+Entries.Objects[0].Get('message','');
    for I:=1 to 2010 do begin
      Item:=TJSONObject.Create;Entries.Add(Item);
      Item.Add('timestamp','2026-12-25 01:02:03.004');
      Item.Add('severity','warning');Item.Add('message','Past event '+IntToStr(I));
    end;
    WriteTournamentFixture(D.SaveFileName,J.AsJSON);
  finally J.Free;end;
  D.LoadTournamentFromFile(D.SaveFileName);
  Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
  Check((Events.Lines.Count>2010) and (CliLine(Events.Lines[0])=FirstLine) and
    (Events.Lines[Events.Lines.Count-1]='2026-12-25 01:02:03.004 [WARNING] Past event 2010'),
    'Full history displayed beyond 2000 entries');
  Events.PopupMenu.Items[6].Click;
  Check(Pos('Past event',Events.Text)=0,'Warning filter applies to restored entries');
  J:=Response(Query,'OK');
  try Check(Pos('Past event 2010',J.Arrays['log'].AsJSON)>0,'Filtering never changes CLI history');
  finally J.Free;end;
  Events.PopupMenu.Items[6].Click;
  Grid.Row:=2;D.RescheduleSelectedGame(nil);
  J:=Response(Query,'OK');
  try Check((J.Get('launch_retries_succeeded',-1)=0) and (J.Get('launch_retries_failed',-1)=1),
    'Reload and manual reschedule preserve the original retry outcome');finally J.Free;end;
 finally DeleteFile(Fixture);end;
 Fixture:=ExtractFilePath(Fixture)+'fail-test-play';
 WriteTextFileAtomically(Fixture,'fail');
 try
  for Attempt:=1 to 2 do begin
   Check(D.StartTournament(Msg,True)=tsrStarted,'Restart failed Hub game: '+Msg);
   Tick:=GetTickCount64;
   while D.IsRunning and (GetTickCount64-Tick<10000) do Pump;
   Check(not D.IsRunning,'Crashed Hub match drains');
   Check((Pos('CLI Draughts 2',Grid.Cells[TournamentColReason,2])>0) and
     (Pos('exit code 43',Grid.Cells[TournamentColReason,2])>0),'Hub crash attribution');
   D.LoadTournamentFromFile(D.SaveFileName);
   J:=Response(Query,'OK');
   try
    Entries:=J.Arrays['log'];
    Check((Entries.Count>2010) and (Entries.Strings[0]=FirstLine) and
      (Entries.Count=Events.Lines.Count) and
      (Entries.Strings[Entries.Count-1]=CliLine(Events.Lines[Entries.Count-1])) and
      (Pos('Error: Game 2 failed to launch after rescheduling',Entries.AsJSON)>0),
      'CLI retains full event history through reload and resumption');
    Check((J.Get('games_crashed',-1)=1) and (J.Get('games_stopped_by_referee',-1)=0)
      and (J.Get('launch_retries_failed',-1)=1),'Hub crash counted once across replays: '+J.AsJSON);
   finally J.Free;end;
   if Attempt=1 then begin Grid.Row:=2;D.RescheduleSelectedGame(nil);end;
  end;
 finally DeleteFile(Fixture);end;
end;

procedure OptionAndRenameCheck;
var J,Doc,First,Second:TJSONObject; D:TTournamentDialog; Grid:TStringGrid;
    Id:Integer; Msg,Query,FileName:string;
  procedure Rename(const Name:string);
  var Draft:TExternalEngineList;
  begin
    Draft:=CurrentEngineRegistry.Draft;
    try
      Draft[0].UciId:=Name;
      SaveExternalEngines(EnginesJsonFileName,Draft);
    finally Draft.Free;end;
  end;
  procedure PlayThenStop;
  var I:Integer;Start:QWord;History:TListBox;Game:TRunningGame;
  begin
    History:=TListBox(Main.FindComponent('GameHistoryList'));
    Start:=GetTickCount64;
    repeat
      Pump;
      for I:=0 to History.Count-1 do if History.Items.Objects[I] is TRunningGame then begin
        Game:=TRunningGame(History.Items.Objects[I]);
        if (Game.TournamentOwner=D) and Game.IsEngineReservationActive and Game.EnginesReady then begin
          StopByCli(Id,D);
          Exit;
        end;
      end;
    until GetTickCount64-Start>10000;
    Check(False,'Both engines must initialize before checking recorded options');
  end;
begin
  J:=Response('run_tournament engine1="CLI Chess 0" engine2="CLI Chess 1" fixed_depth=7','OK');
  try Id:=J.Get('tournament',0);finally J.Free;end;
  Query:='query_tournament id='+IntToStr(Id)+' sprt=true pairs=true log=true';
  D:=Main.TournamentHost.Dialogs[Main.TournamentHost.Count-1];
  Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  PlayThenStop;
  Grid.Row:=1;D.SetSelectedResult('1/2-1/2');
  Rename('Renamed');
  J:=Response('configure_engine engine=" Renamed " options=''{"Hash":77}''','OK');J.Free;
  Check(D.StartTournament(Msg,True)=tsrStarted,'Name-only edit permits Play: '+Msg);
  PlayThenStop;
  Grid.Row:=2;D.SetSelectedResult('1/2-1/2');
  FileName:=D.SaveFileName;
  Doc:=ReadTournamentDocument(FileName,GameGuiProfileFor(Chess).FileFormat);
  try
    First:=Doc.Arrays['games'].Objects[0].Objects['record'];
    Second:=Doc.Arrays['games'].Objects[1].Objects['record'];
    Check((First.Objects['white_options'].Strings['Hash']='16') and
      (Second.Objects['black_options'].Strings['Hash']='77') and
      (First.Find('white_option_hashes')=nil),'Actual UCI settings recorded by colour');
    Check(Pos('options changed since game 1: Hash 16 → 77',Doc.Arrays['event_log'].AsJSON)>0,'Hash change logged');
    Check(Pos('is now called Renamed',Doc.Arrays['event_log'].AsJSON)>0,'Rename logged');
  finally Doc.Free;end;
  Rename('CLI Chess 0');
  D.LoadTournamentFromFile(FileName);
  J:=Response(Query,'OK');
  try
    Check(J.Objects['sprt'].Get('mixed_options',False) and (J.Get('pairs_completed',0)=1),
      'Mixed options and original CLI binding survive rename and reload');
  finally J.Free;end;
  J:=Response('configure_engine engine="CLI Chess 0" options=''{"Hash":16}''','OK');J.Free;
end;

procedure CheckDepthTimeout(First:Integer);
var J:TJSONObject;D:TTournamentDialog;Grid:TStringGrid;Id,I:Integer;Tick:QWord;Reason:string;
begin
 J:=Response('run_tournament engine1_id='+IntToStr(First)+' engine2_id='+IntToStr(First+1)+
   ' fixed_depth=99 fixed_depth_timeout=1','OK');
 try Id:=J.Get('tournament',0);finally J.Free;end;
 D:=Main.TournamentHost.Dialogs[Main.TournamentHost.Count-1];
 Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
 Tick:=GetTickCount64;
 while D.IsRunning and (GetTickCount64-Tick<15000) do Pump;
 Check(not D.IsRunning,'Two unresponsive games finish without manual Stop');
 Check(Grid.RowCount=3,'Both colours scheduled');
 for I:=1 to 2 do begin
   Reason:=Grid.Cells[TournamentColReason,I];
   Check((Grid.Cells[TournamentColResult,I]='*') and (Pos('Fixed-depth search timeout',Reason)>0) and
     (Pos(Grid.Cells[TournamentColWhite,I],Reason)>0) and (Pos('after 1 s',Reason)>0),'Unresolved timeout with player and limit: '+Reason);
   Grid.Cells[TournamentColReason,I]:='Waiting for engine allocation';
 end;
 J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true log=true','OK');
 try
   Check(Pos('Fixed-depth search timeout',J.Get('reason',''))>0,'CLI reason comes from the game record');
   Check((Pos('Games 1, 2 interrupted by a search timeout',J.Arrays['log'].AsJSON)>0) and
     (Pos('ended without a result -',J.Arrays['log'].AsJSON)=0),'Timeout summary groups both games: '+J.Arrays['log'].AsJSON);
   Check((J.Get('games_crashed',-1)=0) and (J.Get('games_stopped_by_referee',-1)=0),'Timeout excludes both interruptions');
   Check((J.Get('state','')='attention') and (J.Get('unresolved_games',0)=2) and
     (J.Get('games_active',-1)=0) and (J.Get('games_completed',-1)=0) and
     (J.Get('pairs_completed',-1)=0),'Timeout releases slots without awarding games or pairs: '+J.AsJSON);
 finally J.Free;end;
end;

procedure LocaleSettings;
var D:TTournamentDialog;Engines:TExternalEngineList;Settings:TTournamentMatchSettings;Old:Char;
begin
 Engines:=TExternalEngineList.Create;D:=nil;Old:=DefaultFormatSettings.DecimalSeparator;
 try
  LoadExternalEngines(EnginesJsonFileName,Engines);D:=TTournamentDialog.Create(nil,Chess);
  Settings:=Default(TTournamentMatchSettings);Settings.Engine1Key:=EngineIdentityKey(Engines[0]);Settings.Engine2Key:=EngineIdentityKey(Engines[1]);
  Settings.HasTime:=True;Settings.Seconds:=90.5;Settings.HasIncrement:=True;Settings.Increment:=0.25;
  DefaultFormatSettings.DecimalSeparator:=',';D.ConfigureNewTournament(Settings);
  Check(TEdit(D.FindComponent('TournamentMinutes')).Text='90,5','Typed CLI time uses local GUI number format');
  Check(TEdit(D.FindComponent('TournamentIncrement')).Text='0,25','Fractional increment survives decimal comma');
 finally
  DefaultFormatSettings.DecimalSeparator:=Old;
  if D<>nil then begin Check(D.AbandonUnpublished,'Locale setup remains unpublished');D.Free;end;
  Engines.Free;
 end;
end;
function RecoveryFiles:string;
var L:TStringList;
begin
 L:=TStringList.Create;
 try FindAllFiles(L,IncludeTrailingPathDelimiter(GetAppConfigDir(False))+'tournaments','*',True);
  L.Sort;Result:=L.Text;
 finally L.Free;end;
end;
procedure RelativeBallot;
var Launch,FileName,Before:string;L:TStringList;J:TJSONObject;OriginalMain:TMainForm;
begin
 OriginalMain:=Main;
 Launch:=GetCurrentDir;FileName:='cli-relative-'+IntToStr(GetProcessID)+'.fen';L:=TStringList.Create;
 try
  L.Add(Chess.DefaultStartingFEN);L.SaveToFile(FileName);Main:=TMainForm.Create(nil);SetCurrentDir(Directory);
  Before:=RecoveryFiles;
  J:=Response('run_tournament engine1="CLI Chess 0" engine2="CLI Chess 1" ballot='+FileName,'OK');
  try Check(J.Get('games_total',0)=2,'Relative ballot resolves from launch directory');finally J.Free;end;
  Main.TournamentHost.Dialogs[0].StopTournament;Pump;
 finally
  SetCurrentDir(Launch);if Main<>OriginalMain then Main.Free;Main:=OriginalMain;
  DeleteFile(FileName);L.Free;
 end;
end;
procedure ConfigurationChecks;
var L:TExternalEngineList;Params:TEngineParamArray;J:TJSONObject;Text:TStringList;
 RegistryBefore,ParamsBefore,ParamFile,ConfigFile,Args,Key:string;I,K:Integer;
 Item:TMenuItem;Popup:TPopupMenu;Tick:QWord;EngineDialog:TEnginesDialog;
begin
 L:=TExternalEngineList.Create;Text:=TStringList.Create;
 try
  LoadExternalEngines(EnginesJsonFileName,L);
  // Captured schemas are the same metadata saved after a GUI handshake.
  for I:=0 to 2 do begin
   Params:=nil;
   if I<2 then begin
    AddOrUpdateParam(Params,'Hash','spin','16',False);Params[0].MinValue:='1';Params[0].MaxValue:='128';
    AddOrUpdateParam(Params,'Ponder','check','false',False);
   end else AddOrUpdateParam(Params,'threads','int','1',False);
   SaveEngineDefinitionParams(L[I],Params);
  end;
  SaveExternalEngines(EnginesJsonFileName,L);Text.LoadFromFile(EnginesJsonFileName);RegistryBefore:=Text.Text;
  J:=Response('configure_engine engine_id=1','OK');
  try Check(not J.Get('changed',True),'Inspect has no writes');Check(TJSONObject(J.Find('options')).Get('Hash','')='16','Inspect exposes captured options');finally J.Free;end;
  J:=Response('configure_engine engine_id=1 options='' {"Hash":64,"Ponder":true} '' dry_run=true','OK');
  try Check(J.Get('dry_run',False) and not J.Get('changed',True),'Dry run validates without saving');finally J.Free;end;
  Text.LoadFromFile(EnginesJsonFileName);Check(Text.Text=RegistryBefore,'Dry run retains exact registry bytes');
  Error('configure_engine engine_id=1 options=''{"Hash":129}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 options=''{"Missing":1}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 options=''{"Hash":1,"hash":2}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 options=''{"Ponder":"maybe"}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 options=''{"gui-uci-id":"renamed"}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 environment=''{"INVALID-NAME":"x"}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 environment=''{"TEST":null}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 feature_flags=''{"no-pondering":true}''','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 dry_run=yes','BAD_ARGUMENT');
  Error('configure_engine engine_id=1 engine="CLI Chess 0"','BAD_ARGUMENT');
  Text.LoadFromFile(EnginesJsonFileName);Check(Text.Text=RegistryBefore,'Invalid patches preserve registry bytes');
  J:=Response('configure_engine engine_id=1 options=''{"Hash":64,"Ponder":true}'' feature_flags=''["NO-PONDERING"]''','OK');
  try Check(J.Get('changed',False),'UCI patch persisted');finally J.Free;end;
  LoadExternalEngines(EnginesJsonFileName,L);Params:=nil;LoadEngineDefinitionParams(L[0],'uci',Params);
  Check((EngineParamValue(Params,'Hash','')='64') and (EngineParamValue(Params,'Ponder','')='true'),'GUI loader reads CLI UCI changes');
  Check(EngineHasFeatureFlag(Params,'no-pondering'),'Feature flags canonicalized and saved');
  ParamFile:=EngineParamsFileName(L[2].ExePath);Text.LoadFromFile(ParamFile);ParamsBefore:=Text.Text;
  Error('configure_engine engine_id=3 options=''{"threads":"bad\nline"}''','BAD_ARGUMENT');
  Text.LoadFromFile(ParamFile);Check(Text.Text=ParamsBefore,'Invalid Hub patch retains parameter file');
  ConfigFile:=Directory+'/configuration.json';Text.Text:='{"options":{"threads":2},"feature_flags":["no-ponder-hit"]}';Text.SaveToFile(ConfigFile);
  J:=Response('configure_engine engine_id=3 file="'+ConfigFile+'"','OK');J.Free;
  LoadExternalEngines(EnginesJsonFileName,L);Params:=nil;LoadEngineDefinitionParams(L[2],'hub',Params);
  Check((EngineParamValue(Params,'threads','')='2') and EngineHasFeatureFlag(Params,'no-ponder-hit'),'Hub GUI loader reads file patch');
  Error('configure_engine engine_id=3 file="'+ConfigFile+'" options=''{}''','BAD_ARGUMENT');
  Text.Text:='{"unexpected":true}';Text.SaveToFile(ConfigFile);
  Error('configure_engine engine_id=3 file="'+ConfigFile+'"','BAD_ARGUMENT');
  DeleteFile(ConfigFile);
  // Environment changes configuration identity: use returned ID thereafter.
  Key:=EngineIdentityKey(L[0]);
  J:=Response('configure_engine engine="CLI Chess 0" environment=''{"ZGUI_TEST":"one","EMPTY":""}''','OK');
  try I:=J.Get('id',0);Check((I>4) and (J.Get('key','')<>Key),'Changed environment returns a fresh identity/ID');finally J.Free;end;
  Error('configure_engine engine_id=1','UNKNOWN_ENGINE');
  J:=Response('configure_engine engine_id='+IntToStr(I)+' environment=''{}''','OK');J.Free;
  // Return fixtures to their original defaults before match/identity assertions.
  for I:=0 to 2 do begin
   Args:='';if I<2 then Args:='options=''{"Hash":16,"Ponder":false}'' ';
   J:=Response('configure_engine engine="'+L[I].IdText+'" '+Args+'feature_flags=''[]''','OK');J.Free;
  end;
  for K:=0 to 1 do begin
   if K=0 then Main.SelectGameVariant(Chess) else Main.SelectGameVariant(Draughts);
   Item:=nil;for I:=0 to Main.ComponentCount-1 do if (Main.Components[I] is TMenuItem) and
    (TMenuItem(Main.Components[I]).Caption='Open Annotator') then Item:=TMenuItem(Main.Components[I]);
   Check(Item<>nil,'Annotator menu available');Popup:=TPopupMenu(Item.GetParentMenu);Popup.OnPopup(Popup);Item.Items[0].Click;
   Tick:=GetTickCount64;repeat Pump;until (Main.TestAnalyzerRunner<>nil) or (GetTickCount64-Tick>5000);
   Check(Main.TestAnalyzerRunner<>nil,'Real annotator started');
   CheckBusyReason(L[K*2],'Annotator');
   CheckListedReason(L[K*2+1],'');
   if K=0 then Args:='CLI Chess 0' else Args:='CLI Draughts 2';
   J:=Response('configure_engine engine="'+Args+'"','OK');J.Free;
   Item:=nil;for I:=0 to Main.ComponentCount-1 do if (Main.Components[I] is TMenuItem) and
    (TMenuItem(Main.Components[I]).Caption='Close Annotator') then Item:=TMenuItem(Main.Components[I]);
   Check(Item<>nil,'Close annotator available');Popup.OnPopup(Popup);Item.Click;
   Tick:=GetTickCount64;repeat Pump;until (Main.TestAnalyzerRunner=nil) or (GetTickCount64-Tick>5000);
   Check(Main.TestAnalyzerRunner=nil,'Annotator stopped');
   CheckListedReason(L[K*2],'');
  end;
  Main.SelectGameVariant(Chess);
  for I:=0 to Main.ComponentCount-1 do if (Main.Components[I] is TButton) and
   (TButton(Main.Components[I]).Caption='Engines...') then TButton(Main.Components[I]).Click;
  EngineDialog:=nil;for I:=0 to Main.ComponentCount-1 do if Main.Components[I] is TEnginesDialog then EngineDialog:=TEnginesDialog(Main.Components[I]);
  Check((EngineDialog<>nil) and EngineDialog.Visible,'Engine settings window opened');
  J:=Response('configure_engine engine_id=1 feature_flags=''[]''','ERROR','BUSY');
  try Check(J.Get('message','')='Close the Engines dialog before configuring CLI Chess 0','Editor lock identifies dialog and engine');
   CheckListedReason(L[0],J.Get('message',''));
  finally J.Free;EngineDialog.Hide;end;
 finally L.Free;Text.Free;end;
end;

procedure RegistryChecks;
var Engines:TExternalEngineList;Clone:TExternalEngineDefinition;SavedArgs,Key:string;J:TJSONObject;
begin
 Engines:=TExternalEngineList.Create;
 try
  LoadExternalEngines(EnginesJsonFileName,Engines);SavedArgs:=Engines[0].Arguments;Key:=EngineIdentityKey(Engines[0]);
  Engines[0].Arguments:=SavedArgs+' changed';SaveExternalEngines(EnginesJsonFileName,Engines);
  J:=Response('run_tournament engine1_id=1 engine2_id=2','ERROR','UNKNOWN_ENGINE');
  try Check(J.Get('message','')='Engine registration no longer exists','Removed session ID retains precise message');finally J.Free;end;
  J:=Response('run_tournament engine1_key="'+Key+'" engine2_id=2','ERROR','UNKNOWN_ENGINE');
  try Check(J.Get('message','')='Engine registration no longer exists','Removed registration key retains precise message');finally J.Free;end;
  Engines[0].Arguments:=SavedArgs;SaveExternalEngines(EnginesJsonFileName,Engines);
  Clone:=TExternalEngineDefinition.Create;Clone.Assign(Engines[0]);Clone.Arguments:=SavedArgs+' clone';Engines.Add(Clone);
  SaveExternalEngines(EnginesJsonFileName,Engines);
  Error('run_tournament engine1="CLI Chess 0" engine2_id=2','AMBIGUOUS_ENGINE');
  Error('run_tournament engine1_id=1 engine2_id=2','CONFIGURE');
  Error('run_tournament engine1_id=1 engine2_id=2 allow_shared_executable=true','CONFIGURE');
  Error('run_tournament engine1="CLI Chess 0" engine1_id=1 engine2_id=2','BAD_ARGUMENT');
  Engines.Delete(Engines.Count-1);SaveExternalEngines(EnginesJsonFileName,Engines);
  J:=Response('run_tournament engine1_key="'+Key+'" engine2_id=2 time=0','ERROR','CONFIGURE');J.Free;
 finally Engines.Free;end;
end;
function PairEntry(J:TJSONObject;Index:Integer):TJSONObject;
begin Result:=TJSONArray(J.Find('pairs')).Objects[Index];end;
function PairScores(J:TJSONObject;Index:Integer):TJSONArray;
begin Result:=TJSONArray(PairEntry(J,Index).Find('results'));end;
procedure PairDetails(Id:Integer;D:TTournamentDialog;V:TGameVariant;const Engine1:string);
var J,Plain,Disabled:TJSONObject;Entries:TJSONArray;I:Integer;Grid:TStringGrid;Setup:TGameSetup;
 Base,Round2,Round4,OpeningFen:string;Events:TSynEdit;
 procedure SetLoss(Row:Integer);
 begin
  Grid.Row:=Row;D.GameSetupForRow(Row,Setup);
  if Setup.WhiteEngine.IdText=Engine1 then D.SetSelectedResult(V.ResultText(goBlackWins))
  else D.SetSelectedResult(V.ResultText(goWhiteWins));
 end;
begin
 Grid:=TStringGrid(D.FindComponent('TournamentPairings'));OpeningFen:=NormalizeBallotFEN(V,V.DefaultStartingFEN);
 Plain:=Response('query_tournament id='+IntToStr(Id),'OK');
 Disabled:=Response('query_tournament id='+IntToStr(Id)+' pairs=false sprt=false log=false','OK');
 try
  Check((Plain.Get('launch_retries_pending',-1)=0) and
    (Plain.Get('launch_retries_succeeded',-1)=0) and (Plain.Get('launch_retries_failed',-1)=0),
    'Plain query includes all three retry counts');
  Check((Plain.Find('sprt')=nil) and (Plain.Find('pairs')=nil) and (Plain.Find('log')=nil) and (Plain.AsJSON=Disabled.AsJSON),'Omitted/false options preserve the existing response');
 finally Disabled.Free;Plain.Free;end;
 Error('query_tournament id='+IntToStr(Id)+' log=1','BAD_ARGUMENT');
 J:=Response('query_tournament id='+IntToStr(Id)+' log=TRUE','OK');
 try
  Entries:=TJSONArray(J.Find('log'));
  Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
  Check((Entries.Count>0) and (Entries.Count=Events.Lines.Count),'All retained events returned');
  for I:=0 to Entries.Count-1 do Check(Entries.Strings[I]=CliLine(Events.Lines[I]),'Log matches tab in order');
 finally J.Free;end;
 J:=Response('query_tournament id='+IntToStr(Id)+' sprt=TRUE','OK');
 try
  Check(TJSONObject(J.Find('sprt')).Get('available',False),'Optional SPRT report available');
  Check(TJSONObject(J.Find('sprt')).Get('model','')=SprtModel,'Explicit paired logistic GSPRT model');
  Check(Abs(TJSONObject(J.Find('sprt')).Get('llr',0.0)-TSprtPanel(D.FindComponent('TournamentSprt')).Report.LLR)<1e-12,'CLI and GUI share GSPRT result');
  Check(not TJSONObject(J.Find('sprt')).Get('automatic_stop',True),'GSPRT never automatically stops games');
 finally J.Free;end;
 J:=Response('query_tournament id='+IntToStr(Id)+' pairs=TRUE','OK');
 try
  Entries:=TJSONArray(J.Find('pairs'));Check(Entries.Count=13,'All opening occurrences, including duplicate FENs and incomplete pairs');
  for I:=0 to Entries.Count-1 do begin
   Check((Entries.Objects[I].Get('pair',0)=I+1) and (Entries.Objects[I].Get('fen','')=OpeningFen),'Pair number and normalized opening FEN');
   Check((TJSONArray(Entries.Objects[I].Find('games')).Integers[0]=2*I+1) and
     (TJSONArray(Entries.Objects[I].Find('games')).Integers[1]=2*I+2),'Scheduled game numbers accompany both scores');
  end;
  Check((PairScores(J,0).Floats[0]=1) and (PairScores(J,0).Floats[1]=0),'Both colours use engine1 perspective');
  Check((PairScores(J,1).Floats[0]=0.5) and (PairScores(J,1).Floats[1]=0.5),'Draw scores normalized to half a point for both games');
  Check((PairScores(J,12).Floats[0]=0.5) and (PairScores(J,12).Items[1].JSONType=jtNull),'Unfinished/unresolved score is JSON null');
  Base:=TJSONArray(J.Find('pairs')).AsJSON;
 finally J.Free;end;
 // W,L / D,D and W,D / D,L have identical aggregate WDL, but distinct pairs.
 Grid.Row:=2;D.SetSelectedResult(V.ResultText(goDraw));SetLoss(4);
 J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true','OK');
 try
  Check((J.Get('wins',0)=1) and (J.Get('draws',0)=23) and (J.Get('losses',0)=1),'Alternative grouping keeps aggregate WDL');
  Check((PairScores(J,0).Floats[0]=1) and (PairScores(J,0).Floats[1]=0.5) and
    (PairScores(J,1).Floats[0]=0.5) and (PairScores(J,1).Floats[1]=0),'Pair evidence distinguishes equal aggregate WDL');
  Check(TJSONArray(J.Find('pairs')).AsJSON<>Base,'Pair snapshot changes when aggregate does not');
 finally J.Free;end;
 SetLoss(2);Grid.Row:=4;D.SetSelectedResult(V.ResultText(goDraw));
 // A valid interleaved schedule: pair 1 has rows 1/4; pair 2 rows 2/3.
 Round2:=Grid.Cells[TournamentColRound,2];Round4:=Grid.Cells[TournamentColRound,4];
 try
  Grid.Cells[TournamentColRound,2]:=Round4;Grid.Cells[TournamentColRound,4]:=Round2;
  J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true','OK');
  try
   Check((TJSONArray(PairEntry(J,0).Find('games')).Integers[1]=4) and
     (TJSONArray(PairEntry(J,1).Find('games')).Integers[0]=2),'Saved opening number defines membership, not adjacency or equal FEN');
  finally J.Free;end;
 finally Grid.Cells[TournamentColRound,2]:=Round2;Grid.Cells[TournamentColRound,4]:=Round4;end;
 J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true','OK');
 try Check(TJSONArray(J.Find('pairs')).AsJSON=Base,'Restored schedule has identical full snapshot');finally J.Free;end;
end;
type THumanGameObserver=class
 Running:LongInt;
 procedure Snapshot(Sender:TObject;Value:TGameRunnerSnapshot);
end;
procedure THumanGameObserver.Snapshot(Sender:TObject;Value:TGameRunnerSnapshot);
begin
 if Value.State=gosRunning then InterlockedExchange(Running,1);
 Value.Free;
end;
procedure ConcurrentMatch(V:TGameVariant;const A,B:string);
var Ballot:TStringList;FileName,Args,State,PairText,SprtText,SavedName:string;J,Snapshot:TJSONObject;
 Fixture,MessageText:string;Stream:TFileStream;Analyzer:TAnalyzerRunnerThread;
 HumanSetup:TGameSetup;Runner:TGameRunnerThread;Observer:THumanGameObserver;Expected:string;Events:TSynEdit;Warnings:Integer;
 Setup:TGameSetup;Id,I,Active,BeforeGames:Integer;D:TTournamentDialog;Concurrency:TEdit;Grid:TStringGrid;Tick:QWord;
 Original:IEngineRegistryView;Draft:TExternalEngineList;Params:TEngineParamArray;
 procedure SetExclusion(const Value:string);
 var Player:TExternalEngineDefinition;
 begin
  Draft:=CurrentEngineRegistry.Draft;
  try
   Player:=FindEngineByIdentityKey(Draft,EngineIdentityKey(Setup.WhiteEngine));
   Player.ExcludeDataJson:=Value;
   SaveExternalEngines(EnginesJsonFileName,Draft);
  finally Draft.Free;end;
 end;
 procedure CheckCopyReports(ExpectedCount:Integer);
 var Index,Count:Integer;Line:string;
 begin
  Count:=0;
  for Index:=0 to Events.Lines.Count-1 do begin
   Line:=Events.Lines[Index];
   if Pos('[INFO] Engine instances prepared',Line)=0 then Continue;
   Inc(Count);
   if Count=1 then Check((Pos(A+': 2 instances at ',Line)>0) and
    (Pos(B+': 2 instances at ',Line)>0) and (Pos('MiB template',Line)>0),'Preparation breakdown: '+Line)
   else Check((Pos(A+': 1 new instance at ',Line)>0) and
    (Pos(B+': 1 new instance at ',Line)>0) and (Pos('MiB template',Line)=0),'Growth breakdown: '+Line);
  end;
  Check(Count=ExpectedCount,'One INFO per successful copy batch');
 end;
 procedure CheckDepthLabels;
 var Bounds:TRect;K,Found:Integer;
 begin
  Bounds:=Grid.CellRect(0,1);
  Grid.OnMouseDown(Grid,mbLeft,[],Bounds.Left+2,Bounds.Top+2);
  Pump;
  Found:=0;
  for K:=0 to Main.ComponentCount-1 do
   if (Main.Components[K] is TLabel) and (Pos('  depth 7',TLabel(Main.Components[K]).Caption)>0) then Inc(Found);
  Check(Found=2,'Selecting a live fixed-depth row shows depth on both clocks');
  Check(not Main.ActiveGameTree.HasTimeControl,'Fixed depth does not record an inactive time control');
 end;
 procedure WaitActive(Target:Integer);
 begin
  Tick:=GetTickCount64;Active:=0;
  repeat
   Pump;J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true sprt=true','OK');
   try Active:=J.Get('games_active',0);State:=J.Get('state','');
    Check(State<>'error','Concurrent preparation/start: '+J.Get('reason',''));
   finally J.Free;end;
  until (Active>=Target) or (GetTickCount64-Tick>12000);
  Check(Active>=Target,'Prepared instances actually overlap '+IntToStr(Target)+' games for '+V.Name);
 end;
begin
 Ballot:=TStringList.Create;
 try
  FileName:=Directory+'/concurrent-'+GameVariantId(V)+'.fen';
  for I:=1 to 5 do Ballot.Add(V.DefaultStartingFEN);Ballot.SaveToFile(FileName);
  Args:='engine1="'+A+'" engine2="'+B+'" ballot="'+FileName+'" fixed_depth=7 fixed_depth_timeout=60 concurrent=2 adaptive_concurrency=false';
  BeforeGames:=Main.TestGameCount;
  J:=Response('run_tournament '+Args,'OK');try Id:=J.Get('tournament',0);finally J.Free;end;
  D:=Main.TournamentHost.Dialogs[Main.TournamentHost.Count-1];StopByCli(Id,D);
  Check(not TCheckBox(D.FindComponent('TournamentAdaptiveConcurrency')).Checked,'CLI disables adaptive concurrency');
  Check(Main.TestGameCount=BeforeGames,'Immediate Stop cancels preparation before any game starts');
  Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  for I:=1 to Grid.RowCount-1 do Check(Pos('Preparing engine instances',Grid.Cells[TournamentColReason,I])<>1,'Stopped preparation does not leave a preparing label');
  Check(D.GameSetupForRow(1,Setup),'Stopped match retains its engine definitions');
  Check((Grid.Cells[TournamentColWhite,1]=Setup.WhiteEngine.IdText) and
    (Grid.Cells[TournamentColBlack,1]=Setup.BlackEngine.IdText),'Tournament shows just the registered names');
  Check((Setup.FixedDepth=7) and (Setup.DepthTimeoutSeconds=60) and
    (TEdit(D.FindComponent('TournamentFixedDepth')).Text='7'),'CLI depth reaches the dialog and game setup');
  Fixture:=ExtractFilePath(Setup.WhiteEngine.ExePath)+'budget-test.bin';
  Stream:=TFileStream.Create(Fixture,fmCreate);
  try Stream.Size:=524288;finally Stream.Free;end;
  try
   SetInstanceBudgetMiB(1);
   Check(D.StartTournament(MessageText,True)=tsrStarted,'Start preflight for a constrained budget');
   Tick:=GetTickCount64;
   repeat Pump until not D.IsRunning or (GetTickCount64-Tick>10000);
   Check((not D.IsRunning) and (Main.TestGameCount=BeforeGames),'Failed preparation starts no games');
   State:=Grid.Cells[TournamentColReason,1];
   Check((Pos('MiB of additional space',State)>0) and (Pos(A+': 2 instances at ',State)>0) and
    (Pos(B+': 2 instances at ',State)>0),'Failure identifies both engines and the batch estimate');
   Check(Pos('[ERROR] Engine instance preparation failed: '+Copy(State,Pos('Engine instances need',State),MaxInt),
    TSynEdit(D.FindComponent('TournamentEventLog')).Text)>0,'Budget error logged with per-engine estimates');
   Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
   CheckCopyReports(0);
   Original:=CurrentEngineRegistry;
   Check(Original=CurrentEngineRegistry,'Readers share the same registry version');
   Check(Setup.WhiteEngine=FindEngineByIdentityKey(Original.Engines,EngineIdentityKey(Setup.WhiteEngine)),
     'Tournament shares the application registration');
   SetExclusion('["budget-test.bin"]');
   Check((Original<>CurrentEngineRegistry) and (Setup.WhiteEngine.ExcludeDataJson='[]'),
     'Publishing a copy policy leaves existing references intact');
   if V=Chess then begin
     J:=Response('configure_engine engine="'+A+'" options=''{"Hash":32}''','OK');J.Free;
   end;
   Analyzer:=nil;Runner:=nil;Observer:=THumanGameObserver.Create;
   try
    if V=Chess then begin
     Analyzer:=TAnalyzerRunnerThread.Create(Setup.WhiteEngine,nil,nil,nil);
     Analyzer.Start;Tick:=GetTickCount64;
     repeat Pump until Analyzer.Started or (GetTickCount64-Tick>5000);
     Check(Analyzer.Started,'Chess annotator is running');
     Expected:='Annotator';
    end else begin
     HumanSetup:=Default(TGameSetup);HumanSetup.Variant:=V;
     HumanSetup.StartingFEN:=V.DefaultStartingFEN;HumanSetup.TimeControl:=GameGuiProfileFor(V).DefaultClock;
     HumanSetup.WhitePlayer:=pkHuman;HumanSetup.BlackPlayer:=pkRegistered;HumanSetup.BlackEngine:=Setup.WhiteEngine;
     Runner:=TGameRunnerThread.Create(HumanSetup,42,@Observer.Snapshot,nil,V);Runner.Start;
     Tick:=GetTickCount64;
     repeat Pump until (InterlockedCompareExchange(Observer.Running,0,0)=1) or (GetTickCount64-Tick>5000);
     Check(Observer.Running=1,'Human vs Hub game is running');
     Expected:='Playing black in Game 42 against Human';
    end;
    Check(D.StartTournament(MessageText,True)=tsrStarted,'Play retries with the new exclusion under the same budget: '+MessageText);
    Check(D.GameSetupForRow(1,Setup) and (Pos('budget-test.bin',Setup.WhiteEngine.ExcludeDataJson)>0),
      'Same tournament uses the new copy policy');
    if V=Chess then begin
      LoadEngineDefinitionParams(Setup.WhiteEngine,'uci',Params);
      Check(EngineParamValue(Params,'Hash','')='32','New Play uses updated CLI options');
    end;
    CheckBusyReason(Setup.WhiteEngine,Expected);
    Expected:='Waiting for '+A+' ('+Expected+')';
    Tick:=GetTickCount64;
    repeat
     Pump;State:=Grid.Cells[TournamentColReason,1];
    until (Pos(Expected,State)>0) or (GetTickCount64-Tick>5000);
    Check((Pos(Expected,State)>0) and (Pos('0/0 bytes',State)=0),
     'Reason identifies busy engine and activity without empty progress: '+State);
    // Several scheduler ticks and ten waiting rows must produce one warning.
    Tick:=GetTickCount64;
    repeat Pump until GetTickCount64-Tick>=1100;
    Events:=TSynEdit(D.FindComponent('TournamentEventLog'));Warnings:=0;
    for I:=0 to Events.Lines.Count-1 do
     if Pos('[WARNING] '+State,Events.Lines[I])>0 then Inc(Warnings);
    Check(Warnings=1,'One log warning for the displayed busy-engine reason');
   finally
    if Analyzer<>nil then begin Analyzer.PostShutdown;Analyzer.WaitFor;Analyzer.Free;end;
    if Runner<>nil then begin Runner.PostStop;Runner.WaitFor;Runner.Free;end;
    Observer.Free;
   end;
   WaitActive(2);CheckCopyReports(1);
   CheckBusyReason(Setup.WhiteEngine,D.TournamentName);
   SetExclusion('[]');
   Check(D.GameSetupForRow(1,Setup) and (Pos('budget-test.bin',Setup.WhiteEngine.ExcludeDataJson)>0),
     'Active play keeps the original launch settings across registry replacement');
   CheckDepthLabels;
  finally
   SetInstanceBudgetMiB(DefaultInstanceBudgetMiB);
   DeleteFile(Fixture);
  end;
  Check(D.GameSetupForRow(1,Setup),'Logical setup remains available');
  Check((Setup.WhiteEngine.IdText=A) and (Setup.BlackEngine.IdText=B),'Results retain original logical participants');
  Error('configure_engine engine="'+A+'" feature_flags=''[]''','BUSY');
  Concurrency:=TEdit(D.FindComponent('TournamentConcurrentGames'));Concurrency.Text:='3';WaitActive(3);
  Concurrency.Text:='1';for I:=1 to 5 do Pump;
  CheckCopyReports(2);
  J:=Response('query_tournament id='+IntToStr(Id),'OK');
  try
   Check(J.Get('games_active',0)>=2,'Decreasing concurrency does not stop running games');
   Check((J.Get('concurrency',0)=1) and (J.Get('effective_concurrency',0)=1) and
     not J.Get('adaptive_concurrency',True),'Query reflects manual limit and fixed mode');
  finally J.Free;end;
  StopByCli(Id,D);
  SavedName:=D.SaveFileName;
  Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  for I:=1 to Grid.RowCount-1 do begin Grid.Row:=I;D.SetSelectedResult(V.ResultText(goDraw));end;
  Check(TStringGrid(D.FindComponent('TournamentCrossTable')).RowCount=3,'Copies do not create extra cross-table participants');
  J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true sprt=true','OK');
  try
   Check((J.Get('games_completed',0)=10) and (J.Get('pairs_completed',0)=5),'All copies contribute to the same five opening pairs');
   PairText:=TJSONArray(J.Find('pairs')).AsJSON;SprtText:=TJSONObject(J.Find('sprt')).AsJSON;
  finally J.Free;end;
  Ballot.Text:=TournamentText(SavedName);Snapshot:=TJSONObject(GetJSON(Ballot.Text));
  try
   Check(Snapshot.Find('instance_generations')<>nil,'Save persists logical configuration generations');
   Check(not Snapshot.Get('adaptive_concurrency',True),'Save persists fixed concurrency');
  finally Snapshot.Free;end;
  Check(Pos('run-{',Ballot.Text)=0,'Normal saved records contain no ephemeral instance directories');
  TCheckBox(D.FindComponent('TournamentAdaptiveConcurrency')).Checked:=True;
  D.LoadTournamentFromFile(SavedName);
  J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true sprt=true','OK');
  try
   Check(not J.Get('adaptive_concurrency',True),'Reload restores fixed concurrency');
   Check((TJSONArray(J.Find('pairs')).AsJSON=PairText) and
   (TJSONObject(J.Find('sprt')).AsJSON=SprtText),'Saved replay preserves pair evidence and the same SPRT analysis');
  finally J.Free;end;
  J:=Response('configure_engine engine="'+A+'" environment=''{"ZGUI_TEST":"changed"}''','OK');J.Free;
  Check((D.StartTournament(MessageText,True)=tsrFailed) and (Pos('identity changed',MessageText)>0),
    'An identity change cannot silently replace an existing participant: '+MessageText);
  J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true sprt=true','OK');
  try Check((J.Arrays['pairs'].AsJSON=PairText) and (J.Objects['sprt'].AsJSON=SprtText),
    'Changed identity leaves the match results and SPRT evidence intact');
  finally J.Free;end;
  J:=Response('configure_engine engine="'+A+'" environment=''{}''','OK');J.Free;
  if V=Chess then begin J:=Response('configure_engine engine="'+A+'" options=''{"Hash":16}''','OK');J.Free;end;
 finally Ballot.Free;end;
end;

procedure Match(V:TGameVariant;const A,B:string);
var J,Listed,Obj,Doc:TJSONObject;D:TTournamentDialog;Args,FenFile,Text,Before,Name,PairText:string;
 L:TStringList;I,Id,Count:Integer;Setup:TGameSetup;Grid:TStringGrid;Fens:TStringList;
 Menu:TPopupMenu;Editor:TEnginesDialog;
begin
 Fens:=TStringList.Create;
 try
  FenFile:=Directory+'/'+GameVariantId(V)+'.fen';
  for I:=1 to 13 do Fens.Add(V.DefaultStartingFEN);Fens.SaveToFile(FenFile);
  Args:='engine1="'+A+'" engine2="'+B+'" ballot="'+FenFile+'" shuffle_opening_pairs=true time=600 moves=75 increment=0.25 concurrent=1';
  Count:=Main.TournamentHost.Count;

  J:=Response('run_tournament '+Args+' allow_shared_executable=true','OK');
  try Id:=J.Get('tournament',0);Check(J.Get('games_total',0)=26,'Ballot expands to 26 ordinary games');Check(J.Get('pairs_total',0)=13,'Duplicate FENs remain separate opening pairs');finally J.Free;end;
  D:=Main.TournamentHost.Dialogs[Main.TournamentHost.Count-1];
  Error('configure_engine engine="'+A+'" feature_flags=''[]''','BUSY');
  J:=Response('configure_engine engine="'+A+'" feature_flags=''[]'' dry_run=true','OK');J.Free;
  Check(TCheckBox(D.FindComponent('TournamentShuffleOpeningPairs')).Checked,'CLI shuffle uses shared GUI setting');
  Check(D.GameSetupForRow(1,Setup),'Shared game setup available');
  Check((Setup.TimeControl.MovesPerPeriod=75) and (Abs(Setup.TimeControl.MinutesPerPeriod-10)<0.00001) and
    (Abs(Setup.TimeControl.IncrementSeconds-0.25)<0.00001),'Typed settings use existing clock validator and locale conversion');
  Check(Main.TournamentHost.Visible,'CLI creates visible ordinary tournament tab');
  for I:=1 to 30 do Pump;StopByCli(Id,D);Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  Menu:=TSynEdit(D.FindComponent('TournamentEventLog')).PopupMenu;
  Check(Menu.Items[Menu.Items.Count-1].Caption='Edit engines...','Engine settings action on tournament log');
  Menu.Items[Menu.Items.Count-1].Click;
  Editor:=nil;
  for I:=0 to Main.ComponentCount-1 do if Main.Components[I] is TEnginesDialog then begin
    Check(Editor=nil,'Reuse the existing engine dialog');
    Editor:=TEnginesDialog(Main.Components[I]);
  end;
  Check((Editor<>nil) and Editor.Visible and (Editor.TargetVariant=V),'Open engine settings for tournament game');
  Editor.Hide;
  for I:=1 to 25 do begin
    Grid.Row:=I;D.GameSetupForRow(I,Setup);
    if I<=2 then begin
      if (Setup.WhiteEngine.IdText=A)=(I=1) then Text:=V.ResultText(goWhiteWins) else Text:=V.ResultText(goBlackWins);
    end else Text:=V.ResultText(goDraw);
    D.SetSelectedResult(Text);
  end;
  L:=TStringList.Create;
  try
   Name:=D.SaveFileName;L.Text:=TournamentText(Name);Before:=L.Text;
   J:=Response('query_tournament id='+IntToStr(Id),'OK');
   try Check(J.Get('games_completed',0)=25,'25 resolved games');Check(J.Get('pairs_completed',0)=12,'Only 12 complete opening pairs');
    Check((J.Get('wins',0)=1) and (J.Get('draws',0)=23) and (J.Get('losses',0)=1),'Results follow engine1 perspective, including both colours and both formats');
   finally J.Free;end;
   L.Text:=TournamentText(Name);Check(L.Text=Before,'Query does not save/change document');
   J:=Response('stop_tournament id='+IntToStr(Id),'OK');J.Free;
   L.Text:=TournamentText(Name);Check(L.Text=Before,'Repeated Stop leaves stopped results and file unchanged');
   PairDetails(Id,D,V,A);
   Check(RenameFile(Name,Name+'.backup'),'Preserve tournament before blocking save');
   try
     Check(CreateDir(Name),'Block tournament JSON replacement');
     try
       Grid.Row:=1;D.SetSelectedResult(V.ResultText(goDraw));
       J:=Response('query_tournament id='+IntToStr(Id),'OK');
       try
         Check(not J.Get('finalized',True) and J.Get('storage_pending',False) and
           (J.Get('storage_error','')<>''),'Unsaved game and log block finalization');
       finally J.Free;end;
     finally RemoveDir(Name);end;
   finally Check(RenameFile(Name+'.backup',Name),'Restore tournament');end;
   D.SaveTournamentToFile(Name);
   J:=Response('query_tournament id='+IntToStr(Id),'OK');
   try Check(J.Get('finalized',False) and (J.Get('storage_error','missing')=''),'Saved idle tournament recovers');
   finally J.Free;end;
   Grid.Row:=1;D.RescheduleSelectedGame(nil);
   J:=Response('query_tournament id='+IntToStr(Id),'OK');
   try Check((J.Get('games_completed',0)=24) and (J.Get('pairs_completed',0)=11),'Counts decrease after GUI reschedule');finally J.Free;end;
   L.Text:=TournamentText(Name);Before:=L.Text;
   J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true','OK');
   try
    Check((PairScores(J,0).Items[0].JSONType=jtNull) and
      (PairScores(J,1).Items[0].JSONType<>jtNull) and (PairEntry(J,1).Get('pair',0)=2),
      'Earlier incomplete pairs stay ahead of later completed pairs');
    PairText:=TJSONArray(J.Find('pairs')).AsJSON;
   finally J.Free;end;
   L.Text:=TournamentText(Name);Check(L.Text=Before,'Detailed query does not save/change file');
   D.LoadTournamentFromFile(Name);
   J:=Response('query_tournament id='+IntToStr(Id)+' pairs=true','OK');
   try Check(TJSONArray(J.Find('pairs')).AsJSON=PairText,'Reloading the same saved event reconstructs pair results');finally J.Free;end;
   Doc:=ReadTournamentDocument(Name,GameGuiProfileFor(V).FileFormat);
   try
    Obj:=TJSONObject(TJSONArray(Doc.Find('games')).Objects[0].Find('record'));
    Obj.Strings['capture_error']:='Injected capture failure';WriteTournamentFixture(Name,Doc.AsJSON);
   finally Doc.Free;end;
   D.LoadTournamentFromFile(Name);
   J:=Response('query_tournament id='+IntToStr(Id),'OK');
   try
     Check((J.Get('state','')='error') and (Pos('Injected',J.Get('reason',''))>0),'Query exposes capture error and reason');
     Check(not J.Get('finalized',True) and (Pos('Injected',J.Get('storage_error',''))>0),'Failed capture prevents finalization');
   finally J.Free;end;
   Doc:=ReadTournamentDocument(Name,GameGuiProfileFor(V).FileFormat);
   try
     Obj:=TJSONObject(TJSONArray(Doc.Find('games')).Objects[0].Find('record'));
     Obj.Strings['black_engine_key']:=Obj.Get('white_engine_key','');WriteTournamentFixture(Name,Doc.AsJSON);
   finally Doc.Free;end;
   D.LoadTournamentFromFile(Name);Error('query_tournament id='+IntToStr(Id),'MATCH_CHANGED');
   Error('query_tournament id='+IntToStr(Id)+' pairs=true','MATCH_CHANGED');
   J:=Response('stop_tournament id='+IntToStr(Id),'OK');J.Free;
   D.ResetForVariant(V);Error('query_tournament id='+IntToStr(Id),'TOURNAMENT_REPLACED');
   Error('stop_tournament id='+IntToStr(Id),'TOURNAMENT_REPLACED');
  finally L.Free;end;
 finally Fens.Free;end;
end;
type TModalProbe=class
  Id:Integer;
  procedure Show(Sender:TObject);
  procedure Close(Data:PtrInt);
end;
procedure TModalProbe.Show(Sender:TObject);
begin
 Error('list_engines','BUSY');Error('run_tournament engine1_id=1 engine2_id=2','BUSY');
 Error('query_tournament id='+IntToStr(Id),'BUSY');Error('stop_tournament id='+IntToStr(Id),'BUSY');
 Application.QueueAsyncCall(@Close,PtrInt(Sender));
end;
procedure TModalProbe.Close(Data:PtrInt);
begin TForm(Data).ModalResult:=mrCancel;end;
type TSessionProbe=class
  Timer:TTimer;
  ReportName:string;
  Closing,Stopped,ChessViewed,DraughtsViewed,ModalSeen,ModalShowing,EngineNoticeSeen:Boolean;
  ModalDialog:TForm;
  ModalTimer:TTimer;
  Ticks:Integer;
  procedure ModalShown(Sender:TObject);
  procedure PollModalClose(Sender:TObject);
  procedure Tick(Sender:TObject);
end;
procedure TSessionProbe.ModalShown(Sender:TObject);
begin
 ModalDialog:=TForm(Sender);ModalTimer:=TTimer.Create(nil);ModalTimer.Interval:=25;ModalTimer.OnTimer:=@PollModalClose;
 WriteTextFileAtomically(ReportName+'.modal.ready','ready');
end;
procedure TSessionProbe.PollModalClose(Sender:TObject);
begin if FileExists(ReportName+'.modal.done') then ModalDialog.ModalResult:=mrOk;end;
procedure TSessionProbe.Tick(Sender:TObject);
var I,ChessPlies,DraughtsPlies:Integer;D:TTournamentDialog;G:TRunningGame;Grid:TStringGrid;Bounds:TRect;
 J:TJSONObject;
begin
 if Closing then Exit;
 if ModalShowing then begin
  if FileExists(ReportName+'.modal.done') and (ModalDialog<>nil) then ModalDialog.ModalResult:=mrOk;
  Exit;
 end;
 if FileExists(ReportName+'.modal') and not ModalSeen then begin
  ModalSeen:=True;ModalShowing:=True;GuiTestConfirmationOnShow:=@ModalShown;
  try ShowGuiOkDialog(Main,'CLI modal test','Pipe commands must return BUSY');
  finally GuiTestConfirmationOnShow:=nil;FreeAndNil(ModalTimer);ModalDialog:=nil;ModalShowing:=False;
    WriteTextFileAtomically(ReportName+'.modal.closed','closed');end;
 end;
 if FileExists(ReportName+'.engine-problem') and not EngineNoticeSeen then begin
  EngineNoticeSeen:=True;
  Main.TestReportEngineProblem('Chess engine failed','Injected UCI failure');
  Main.TestReportEngineProblem('Draughts engine failed','Injected Hub failure');
 end;
 Inc(Ticks);ChessPlies:=0;DraughtsPlies:=0;
 // Buffered diagnostics with no newline must never share the protocol stream.
 if Ticks mod 3=0 then begin Write(Output,'diagnostic-probe ');Flush(Output);end;
 if FileExists(ReportName+'.stop') and not Stopped then begin
  Stopped:=True;
  if Main.TournamentHost<>nil then for I:=0 to Main.TournamentHost.Count-1 do
    TButton(Main.TournamentHost.Dialogs[I].FindComponent('TournamentStop')).Click;
 end;
 for I:=1 to Main.TestGameCount do begin
  G:=Main.FindGameById(I);if G=nil then Continue;
  if G.GameTree.Variant=Chess then ChessPlies:=ChessPlies+G.MainlineCount else DraughtsPlies:=DraughtsPlies+G.MainlineCount;
 end;
 if Main.TournamentHost<>nil then for I:=0 to Main.TournamentHost.Count-1 do begin
  D:=Main.TournamentHost.Dialogs[I];
  if ((D.Variant=Chess) and (ChessPlies>0) and not ChessViewed) or
     ((D.Variant=Draughts) and (DraughtsPlies>0) and not DraughtsViewed) then begin
   Grid:=TStringGrid(D.FindComponent('TournamentPairings'));Bounds:=Grid.CellRect(0,1);
   Grid.OnMouseDown(Grid,mbLeft,[],Bounds.Left+2,Bounds.Top+2);
   if D.Variant=Chess then ChessViewed:=Main.ActiveGameTree.Variant=Chess
   else DraughtsViewed:=Main.ActiveGameTree.Variant=Draughts;
  end;
 end;
 J:=TJSONObject.Create;
 try
  J.Add('engine_notices',(Pos('Injected UCI failure',Main.TestAnalyzerLog.Text)>0) and
    (Pos('Injected Hub failure',Main.TestAnalyzerLog.Text)>0));
  if Main.TournamentHost<>nil then J.Add('tabs',Main.TournamentHost.Count) else J.Add('tabs',0);
  J.Add('ticks',Ticks);J.Add('games',Main.TestGameCount);J.Add('chess_plies',ChessPlies);J.Add('draughts_plies',DraughtsPlies);
  J.Add('chess_viewed',ChessViewed);J.Add('draughts_viewed',DraughtsViewed);J.Add('main_visible',Main.Visible);
  J.Add('host_visible',(Main.TournamentHost<>nil) and Main.TournamentHost.Visible);
  WriteTextFileAtomically(ReportName,J.AsJSON);
 finally J.Free;end;
 if FileExists(ReportName+'.close') or (Ticks>1200) then begin
  Closing:=True;Timer.Enabled:=False;Main.Close;
 end;
end;
procedure Session;
var Probe:TSessionProbe;Request:TStartupCommand;
begin
 Directory:=ExtractFilePath(ParamStr(2));RegisterPeers;
 Application.CreateForm(TMainForm,Main);Probe:=TSessionProbe.Create;
 try
  Probe.ReportName:=ParamStr(2);Probe.Timer:=TTimer.Create(nil);Probe.Timer.Interval:=25;Probe.Timer.OnTimer:=@Probe.Tick;
  GuiTestConfirmationResult:=mrNo;Request:=Default(TStartupCommand);Request.Kind:=sckInteractive;
  Main.QueueStartupCommand(Request,'');Application.Run;
 finally Probe.Timer.Free;Probe.Free;Main.Free;end;
end;
var J:TJSONObject;Probe:TModalProbe;I:Integer;NewButton:TButton;
begin
 Chess:=TChessVariant.Create;Draughts:=TDraughtsVariant.Create;
 RegisterGame(Chess,ChessGuiProfile);RegisterGame(Draughts,DraughtsGuiProfile);RegisterDefaultGameVariant(Chess);
 if ParamStr(1)='--peer' then begin try Peer;finally RegisterDefaultGameVariant(nil);ClearRegisteredGames;end;Halt(0);end;
 if ParamStr(1)='--session' then begin PrepareCliProtocolOutput;Write(Output,'early diagnostic-probe ');end;
 RequireDerivedFormResource:=False;Application.Initialize;Application.CaptureExceptions:=False;
 if ParamStr(1)='--session' then begin Session;RegisterDefaultGameVariant(nil);ClearRegisteredGames;Halt(0);end;
 Directory:=GetTempDir+'zgui-interactive-'+IntToStr(GetProcessID);ForceDirectories(Directory);RegisterPeers;
 Main:=TMainForm.Create(nil);Probe:=TModalProbe.Create;
 try
  try
   J:=Response('list_engines','OK');try Check(TJSONArray(J.Find('engines')).Count=4,'List existing registrations');finally J.Free;end;
   J:=Response('run_tournament engine1="missing" engine2_id=2','ERROR','UNKNOWN_ENGINE');
   try Check(J.Get('message','')='No engine named "missing" (see list_engines)','Unknown name gives actionable message');finally J.Free;end;
   Error('run_tournament engine1_id=1 engine2_id=3','GAME_MISMATCH');
   Error('run_tournament engine1_id=1 engine2_id=1','BAD_ARGUMENT');
   Error('run_tournament engine1_id=1 engine2_id=2 fixed_depth=7 increment=0','BAD_ARGUMENT','Fixed depth cannot be combined with time controls or time-forfeit settings');
   Error('run_tournament engine1_id=1 engine2_id=2 fixed_depth_timeout=1','BAD_ARGUMENT','Fixed-depth timeout requires fixed depth');
   Error('run_tournament engine1_id=1 engine2_id=2 fixed_depth=7 fixed_depth_timeout=-1','BAD_ARGUMENT');
   Error('run_tournament engine1_id=3 engine2_id=4 fixed_depth=7 fixed_depth_timeout=1.5','BAD_ARGUMENT');
   Error('run_tournament engine1_id=3 engine2_id=4 fixed_depth=7 fixed_depth_timeout=2147484','BAD_ARGUMENT');
   Error('run_tournament engine1_id=3 engine2_id=4 fixed_depth=0','BAD_ARGUMENT','Fixed depth must be a whole number of 1 or more');
   Error('run_tournament engine1_id=3 engine2_id=4 fixed_depth=1.5','BAD_ARGUMENT');
   Error('run_tournament engine1_id=3 engine2_id=4 fixed_depth=7 time=60','BAD_ARGUMENT');
   Error('run_tournament engine1_id=3 engine2_id=4 fixed_depth=7 time_forfeit=loss','BAD_ARGUMENT');
   Error('run_tournament engine1_id=1 engine2_id=2 time=nan','BAD_ARGUMENT');
   Error('run_tournament engine1_id=1 engine2_id=2 ballot=','BAD_ARGUMENT');
   Error('run_tournament engine1_id=1 engine2_id=2 shuffle_opening_pairs=maybe','BAD_ARGUMENT');
   Error('run_tournament engine1_id=1 engine2_id=2 shuffle_opening_pairs=','BAD_ARGUMENT');
   Error('run_tournament engine1_id=1 engine2_id=2 shuffle_opening_pairs=true','BAD_ARGUMENT','Shuffle opening pairs requires an opening ballot');
   Error('run_tournament engine1_id=1 engine2_id=2 time=0','CONFIGURE');
   Error('run_tournament engine1_id=1 engine2_id=2 adaptive_concurrency=maybe','BAD_ARGUMENT');
   Error('run_tournament engine1_id=1 engine2_id=2 concurrent=0','CONFIGURE');
   Error('query_tournament id=999','UNKNOWN_TOURNAMENT');
   Error('query_tournament id=999 sprt=maybe','BAD_ARGUMENT');
   Error('query_tournament id=999 sprt=','BAD_ARGUMENT');
   Error('stop_tournament id=999 sprt=true','BAD_ARGUMENT');
   Error('query_tournament id=999 pairs=maybe','BAD_ARGUMENT');
   Error('query_tournament id=999 pairs=','BAD_ARGUMENT');
   Error('query_tournament id=999 pairs=true','UNKNOWN_TOURNAMENT');
   Error('stop_tournament id=999 pairs=true','BAD_ARGUMENT');
   Error('stop_tournament id=999','UNKNOWN_TOURNAMENT');
   Error('stop_tournament','BAD_ARGUMENT');
   Error('stop_tournament id=-1','BAD_ARGUMENT');
   Error('stop_tournament id=0','UNKNOWN_TOURNAMENT');
   Error('stop_tournament id=1 extra=true','BAD_ARGUMENT');
   Check(Main.TournamentHost.Count=0,'Invalid fresh setups leave no tabs');
   LocaleSettings;RelativeBallot;ConfigurationChecks;RegistryChecks;Check(Main.TournamentHost.Count=0,'Registry errors create no tabs');
   Match(Chess,'CLI Chess 0','CLI Chess 1');Match(Draughts,'CLI Draughts 2','CLI Draughts 3');
   ConcurrentMatch(Chess,'CLI Chess 0','CLI Chess 1');ConcurrentMatch(Draughts,'CLI Draughts 2','CLI Draughts 3');
   CheckAdaptiveLaunch(Chess,1);CheckAdaptiveLaunch(Draughts,3);CheckAdaptiveRecovery;
   OptionAndRenameCheck;CheckDepthTimeout(1);CheckDepthTimeout(3);CheckHubLaunchFailure;
   GuiTestConfirmationOnShow:=@Probe.Show;
   try ShowGuiOkDialog(Main,'Modal test','Commands must return BUSY');finally GuiTestConfirmationOnShow:=nil;end;
   J:=Response('list_engines','OK');J.Free;
   GuiTestConfirmationResult:=mrNo;
   Check(Main.TournamentHost.PrepareCloseAll and Main.TournamentHost.FinishCloseAll,'Normal GUI close policy still works');
   Error('query_tournament id=1','UNKNOWN_TOURNAMENT');Error('stop_tournament id=1','UNKNOWN_TOURNAMENT');
   NewButton:=nil;for I:=0 to Main.TournamentHost.ComponentCount-1 do
     if (Main.TournamentHost.Components[I] is TButton) and
       (TButton(Main.TournamentHost.Components[I]).Caption='New tournament') then NewButton:=TButton(Main.TournamentHost.Components[I]);
   Check(NewButton<>nil,'Existing New tournament toolbar remains available');NewButton.Click;
   Check(Main.TournamentHost.Count=1,'New tournament still works after closing command-created tabs');
   WriteLn('Interactive CLI GUI checks passed: ',Checks);
  except on E:Exception do begin WriteLn('FAIL: ',E.Message);DumpExceptionBackTrace(Output);Halt(1);end;end;
 finally Probe.Free;Main.Free;RegisterDefaultGameVariant(nil);ClearRegisteredGames;end;
end.
