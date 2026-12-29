program chess_tournament_check;
{$mode objfpc}{$H+}
{$IFNDEF GWDGUI_NONINTERACTIVE_TEST}{$FATAL Use the LPI}{$ENDIF}
uses {$IFDEF UNIX}cthreads,{$ENDIF} uTournamentFixture, uEngineInstallationFixture, Interfaces,SynEdit,SynEditMiscClasses,Graphics,Forms,Controls,Classes,SysUtils,StdCtrls,
 Clipbrd,Menus,ExtCtrls,Grids,CheckLst,FPJSON,JSONParser,uChessPosition,uGamePosition,uGameGuiProfile,
 uEngineRegistry,uEngineParamsJson,uTournamentDialog,uTournamentGridModel,uTournamentResults,
 uTournamentStorage,uGameSetupTypes,uMainForm,uRunningGame,uGameOrchestrator,uChessUciEngine,
 uChessPgn,uGameFileReader,uGameTreePdn,uDraughtsPosition,uGuiDialogs;
type
 TErrors=class
  Viewed:Boolean;
  procedure View(Sender:TObject);
  procedure Report(Sender:TObject;E:Exception);
 end;
 THost=class
  Main:TMainForm;
  Games:TList;
  Starts:Integer;
  procedure Start(Sender:TObject;const Setup:TGameSetup;const Title:string;out Game:TObject);
 end;
var Checks:Integer=0;V:TChessVariant;Directory,RegistrySaved,ParamsSaved,ParamsFile:string;
 HadRegistry,HadParams:Boolean;
procedure TErrors.View(Sender:TObject);
var I:Integer;
begin
 with TForm(Sender) do begin
   if DefaultControl.Width<>DialogCommitWidth(TForm(Sender)) then
     raise Exception.Create('Diagnostics OK button width');
   for I:=0 to ComponentCount-1 do if Components[I] is TMemo then
     Viewed:=Pos('fixture initialization failed',TMemo(Components[I]).Text)>0;
   ModalResult:=mrOk;
 end;
end;
procedure TErrors.Report(Sender:TObject;E:Exception);
begin WriteLn('FAIL: ',E.Message);DumpExceptionBackTrace(Output);Flush(Output);Halt(1);end;
procedure Check(B:Boolean;const S:string);
begin Inc(Checks);if not B then raise Exception.Create(S);end;
function Contents(const Name:string):string;
var L:TStringList;
begin if ExtractFileExt(Name)='.zgt' then Exit(TournamentText(Name)); L:=TStringList.Create;try L.LoadFromFile(Name);Result:=L.Text;finally L.Free;end;end;
procedure WriteFile(const Name,Text:string);
var L:TStringList;
begin if ExtractFileExt(Name)='.zgt' then begin WriteTournamentFixture(Name,Text);Exit;end; L:=TStringList.Create;try L.Text:=Text;L.SaveToFile(Name);finally L.Free;end;end;
procedure THost.Start(Sender:TObject;const Setup:TGameSetup;const Title:string;out Game:TObject);
begin
 Check(Setup.ForcePonderOff,'Tournament setup enforces runtime ponder-off');
 Game:=Main.StartGameFromSetup(Setup,Title);Games.Add(Game);Inc(Starts);
end;
procedure Peer;
var Mode,Line,Fen,Move:string;Words:TStringList;P,Q:TChessPosition;F:TextFile;I,N:Integer;
begin
 Mode:=ParamStr(2);AssignFile(F,ParamStr(4));Rewrite(F);Words:=TStringList.Create;P:=TChessPosition.Create;
 try
  while not EOF(Input) do begin
   ReadLn(Line);WriteLn(F,Line);Flush(F);
   if Line='uci' then begin
    if Mode='init-stop' then Sleep(1200);
    WriteLn('id name Tournament Peer');WriteLn('option name Ponder type check default true');
    WriteLn('option name Threads type spin default 1 min 1 max 32');
    WriteLn('option name Hash type spin default 16 min 1 max 1024');WriteLn('uciok');
   end else if Line='isready' then begin
    if (Mode='launch-crash') or ((Mode='launch-once') and (ParamStr(3)='1') and
       not FileExists(ParamStr(4)+'.failed')) then begin
      if Mode='launch-once' then WriteFile(ParamStr(4)+'.failed','once');
      WriteLn(StdErr,'readyok');Write(StdErr,'fixture initialization failed');Flush(StdErr);Halt(42);
    end;
    WriteLn('readyok');
   end
   else if Copy(Line,1,9)='position ' then begin
    Words.Clear;ExtractStrings([' '],[],PChar(Line),Words);N:=Words.IndexOf('moves');
    if Words[1]='startpos' then P.LoadFromFEN(ChessStartingFEN) else begin
     Fen:='';for I:=2 to 7 do begin if I>2 then Fen+=' ';Fen+=Words[I];end;P.LoadFromFEN(Fen);
    end;
    if N>=0 then for I:=N+1 to Words.Count-1 do P.PlayMove(Words[I]);
   end else if Copy(Line,1,3)='go ' then begin
    if Mode='crash' then begin
      Write(StdErr,'discard old output',StringOfChar('x',70000),'FATAL during search');Flush(StdErr);
      Write('info string last output');Flush(Output);Halt(43);
    end;
    if Mode='silent' then Continue;
    if Mode='slow' then Sleep(1800);
    if Mode='launch-once' then Sleep(600);
    Move:=P.LegalMove(0);if P.IsLegal('g6g7') then Move:='g6g7';
    WriteLn('info depth 8 score cp 37 time 10 pv '+Move);
    Q:=TChessPosition(P.Clone);
    try Q.PlayMove(Move);if Q.LegalMoveCount>0 then WriteLn('bestmove '+Move+' ponder '+Q.LegalMove(0)) else WriteLn('bestmove '+Move);finally Q.Free;end;
   end else if Line='stop' then WriteLn('bestmove 0000') else if Line='quit' then Break;
   Flush(Output);
  end;
 finally P.Free;Words.Free;CloseFile(F);end;
end;
function Button(F:TForm;const Caption:string):TButton;
var I:Integer;
begin
 for I:=0 to F.ComponentCount-1 do if (F.Components[I] is TButton) and
  (TButton(F.Components[I]).Caption=Caption) then Exit(TButton(F.Components[I]));
 raise Exception.Create('Missing button '+Caption);
end;
function Timer(F:TForm):TTimer;
var I:Integer;
begin for I:=0 to F.ComponentCount-1 do if F.Components[I] is TTimer then Exit(TTimer(F.Components[I]));raise Exception.Create('Missing timer');end;
procedure Pump(H:THost;D:TTournamentDialog);
begin Application.ProcessMessages;H.Main.TestDrainGuiEvents(True);Timer(D).OnTimer(Timer(D));Sleep(10);end;
procedure RegisterPeers(Count:Integer;const Mode:string;Real:Boolean=False);
var List:TExternalEngineList;D:TExternalEngineDefinition;I:Integer;P:TEngineParamArray;
begin
 List:=TExternalEngineList.Create;
 try
  for I:=1 to Count do begin
   D:=TExternalEngineDefinition.Create;D.Kind:=eekUci;D.UciId:='Peer '+IntToStr(I);
   D.ExePath:=InstallEngineFixture(ExpandFileName(ParamStr(0)),'peer-'+IntToStr(I));
   D.Arguments:='--peer '+Mode+' '+IntToStr(I)+' "'+Directory+'/peer-'+IntToStr(I)+'.trace"';
   if Real then begin
    D.ExePath:=ExpandFileName(ParamStr(I));
    D.ExecutableName:=ExtractFileName(D.ExePath);D.Arguments:='';
   end;
   if not Real then begin P:=nil;AddOrUpdateParam(P,'Ponder','check','true',False);
    SaveEngineParamsToJson(EngineParamsFileName(D.ExePath),'uci',P);end;
   List.Add(D);
  end;
  D:=TExternalEngineDefinition.Create;D.Kind:=eekHub;D.ExePath:=InstallEngineFixture(ExpandFileName(ParamStr(0)),'not-chess');D.HubId:='Not chess';List.Add(D);
  SaveExternalEngines(EnginesJsonFileName,List);
  if not Real then begin
   P:=nil;AddOrUpdateParam(P,'Ponder','check','true',False);SaveEngineParamsToJson(ParamsFile,'uci',P);
  end;
 finally List.Free;end;
end;
procedure Configure(D:TTournamentDialog;Concurrency:Integer;const Root:string);
begin
 TEdit(D.FindComponent('TournamentStartingFEN')).Text:=Root;
 TEdit(D.FindComponent('TournamentMinutes')).Text:='0.2';
 TEdit(D.FindComponent('TournamentIncrement')).Text:='0.1';
 TEdit(D.FindComponent('TournamentConcurrentGames')).Text:=IntToStr(Concurrency);
 Button(D,'Create pairing').Click;
end;
procedure CheckTournament(Real:Boolean);
var H:THost;D,Reloaded:TTournamentDialog;Grid:TStringGrid;Keys:TStringList;Tick:QWord;
 I,MaxBusy,Expected:Integer;Data:TJSONObject;Reader:TChessPgnReader;Game:TRunningGame;
 Saved,Text,FileName:string;BeforeRows:Integer;Raised,CheckedLiveEdit:Boolean;Setup:TGameSetup;
begin
 if Real then begin RegisterPeers(2,'',True);Expected:=2;end else begin RegisterPeers(5,'slow');Expected:=10;end;
 H:=THost.Create;H.Games:=TList.Create;H.Main:=TMainForm.Create(nil);
 D:=TTournamentDialog.Create(H.Main,DefaultGameVariant);Reloaded:=nil;Keys:=TStringList.Create;
 try
  Check(TEdit(D.FindComponent('TournamentStartingFEN')).Text=ChessStartingFEN,'Chess FEN comes from profile');
  Check((TEdit(D.FindComponent('TournamentMoves')).Text='0') and
   (TEdit(D.FindComponent('TournamentIncrement')).Text='3'),'Profile chess clock defaults');
  Check(TCheckListBox(D.FindComponent('TournamentEngines')).Items.Count=2+3*Ord(not Real), 'Chess tournament filters protocols');
  D.OnStartGame:=@H.Start;
  if Real then for I:=0 to D.ComponentCount-1 do
   if D.Components[I] is TRadioGroup then TRadioGroup(D.Components[I]).ItemIndex:=1;
  Configure(D,2,'7k/8/5KQ1/8/8/8/8/8 w - - 0 1');
  Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  Check(Grid.RowCount=Expected+1,'Existing round-robin pairing count');
  FileName:=Directory+'/tournament-'+BoolToStr(Real,True)+'.zgt';D.SaveTournamentToFile(FileName);Saved:=Contents(FileName);
  BeforeRows:=Grid.RowCount;
  WriteFile(Directory+'/wrong.json','{"storage_version":2,"starting_fen":"W:W31-50:B1-20"}');
  Raised:=False;try D.LoadTournamentFromFile(Directory+'/wrong.json');except on E:Exception do Raised:=True;end;
  Check(Raised and (Grid.RowCount=BeforeRows) and (D.SaveFileName=FileName),'Wrong-variant load leaves UI and storage unchanged');
  TEdit(D.FindComponent('TournamentConcurrentGames')).Text:='0';
  Raised:=False;try D.SaveTournamentToFile(FileName);except on E:Exception do Raised:=True;end;
  Check(Raised and (Contents(FileName)=Saved),'Invalid concurrency cannot overwrite saved tournament');
  TEdit(D.FindComponent('TournamentConcurrentGames')).Text:='2';
  Raised:=D.GameSetupForRow(1,Setup);
  Check(Raised and Setup.ForcePonderOff,'Existing row setup passes chess validation and runtime policy: '+
    Grid.Cells[TournamentColReason,1]+'; policy='+BoolToStr(Setup.ForcePonderOff,True));
  GuiTestConfirmationResult:=mrYes;
  try Button(D,'Play').Click;finally GuiTestConfirmationResult:=0;end;
  if not Real then Check(D.IsRunning,'Separate installed peers start without a shared-executable override');
  Tick:=GetTickCount64;MaxBusy:=0;CheckedLiveEdit:=False;
  repeat
   Pump(H,D);H.Main.CollectBusyEngineKeys(Keys);if Keys.Count>MaxBusy then MaxBusy:=Keys.Count;
   if not Real and (Keys.Count=4) and not CheckedLiveEdit then begin
    TEdit(D.FindComponent('TournamentConcurrentGames')).Text:='invalid';Pump(H,D);
    Check(D.StorageError<>'','Invalid runtime concurrency pauses scheduling without repeated exceptions');
    TEdit(D.FindComponent('TournamentConcurrentGames')).Text:='2';
    GuiTestConfirmationResult:=mrYes;try Button(D,'Play').Click;finally GuiTestConfirmationResult:=0;end;
    CheckedLiveEdit:=True;
   end;
  until not D.IsRunning or (GetTickCount64-Tick>45000);
  Check(not D.IsRunning and (H.Starts=Expected),'Existing scheduler completes all chess rows');
  if not Real then Check(MaxBusy=4,'Two disjoint games use four reservations with five engines');
  H.Main.CollectBusyEngineKeys(Keys);Check(Keys.Count=0,'Completed workers release engine reservations');
  for I:=1 to Expected do Check(Grid.Cells[TournamentColResult,I]='1-0','Chess result reaches standings');
  Check(ExtractFileExt(D.PdnFileName)='.pgn','Existing projection path uses PGN extension');
  Data:=ReadTournamentDocument(FileName,gffPgn);
  try
   Check(Data.Get('notation_format','')='pgn','Explicit chess notation format');
   if Data.Find('instance_generations')<>nil then
    Check(Data.Get('storage_version',0)=6,'Private chess instances require storage version 6')
   else Check(Data.Get('storage_version',0)=3,'Ordinary chess tournament requires storage version 3');
   Check(Data.Get('force_ponder_off',False) and (Data.Find('pdn_file_name')<>nil) and
    (Data.Find('game_file_name')=nil),'D5 persisted; reviewed existing JSON keys retained');
  finally Data.Free;end;
  Reader:=TChessPgnReader.Create(V);
  try
   Reader.OpenFile(D.PdnFileName);Check(Reader.Entries.Count=Expected,'Projection contains one actual game per pairing');
   for I:=0 to Reader.Entries.Count-1 do begin TGameFileEntry(Reader.Entries[I]).Validate;Check(TGameFileEntry(Reader.Entries[I]).ErrorText='','Tournament PGN validates through existing chess parser');end;
  finally Reader.Free;end;
  Text:=Contents(D.PdnFileName);Game:=TRunningGame(H.Games[0]);
  Check(Pos('[Date "'+FormatDateTime('yyyy.mm.dd',Game.StartedAt)+'"]',Text)>0,'P12 start date survives completed-game capture');
  Check(PgnTournamentFileMatchesId(D.PdnFileName,'')=False,'Ownership rejects an empty requested identity');
  Reloaded:=TTournamentDialog.Create(H.Main,DefaultGameVariant);Reloaded.LoadTournamentFromFile(FileName);
  Check((TStringGrid(Reloaded.FindComponent('TournamentPairings')).RowCount=Expected+1) and not Reloaded.IsRunning,'Reload retains completed rows without launching');
  if not Real then begin
   for I:=1 to 5 do begin
    Text:=Contents(Directory+'/peer-'+IntToStr(I)+'.trace');
    Check((Pos('setoption name Ponder value false',Text)>0) and (Pos('setoption name Ponder value true',Text)=0),'Tournament runtime overrides saved Ponder=true');
    Check((Pos('go ponder',Text)=0) and (Pos('ponderhit',Text)=0),'No speculative search in tournament');
   end;
   Text:=Contents(ParamsFile);Check(Pos('true',Text)>0,'Saved per-executable Ponder option remains unchanged');
  end;
  // External companion edits are preserved rather than overwritten.
  FileName:=D.PdnFileName;Saved:=Contents(FileName)+'; external edit'+LineEnding;WriteFile(FileName,Saved);
  D.SetSelectedResult('1/2-1/2');
  Check((D.PdnFileName<>FileName) and (Contents(FileName)=Saved),'Externally edited PGN survives publication');
 finally Reloaded.Free;D.Free;H.Main.Free;H.Games.Free;H.Free;Keys.Free;end;
end;
procedure CheckSwissAndValidation;
var D,Reloaded:TTournamentDialog;Grid:TStringGrid;I,J,Byes:Integer;P:TRadioGroup;
 Before,Name:string;Raised:Boolean;Data:TJSONObject;
begin
 RegisterPeers(5,'fast');D:=TTournamentDialog.Create(nil,DefaultGameVariant);Reloaded:=nil;
 try
  P:=nil;for I:=0 to D.ComponentCount-1 do if D.Components[I] is TRadioGroup then P:=TRadioGroup(D.Components[I]);
  Check(P<>nil,'Existing pairing radio group');P.ItemIndex:=2;
  Button(D,'Create pairing').Click;Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  Check(Grid.RowCount=4,'Existing Swiss pairing produces two games and a BYE');Byes:=0;
  for I:=1 to Grid.RowCount-1 do if Grid.Cells[TournamentColBlack,I]='BYE' then begin
   Inc(Byes);Check(Grid.Cells[TournamentColResult,I]='1-0','Swiss BYE has chess result spelling');
  end;
  Check(Byes=1,'One Swiss BYE');
  Name:=Directory+'/swiss.zgt';D.SaveTournamentToFile(Name);
  GuiTestConfirmationResult:=mrOk;
  try Button(D,'Create pairing').Click;finally GuiTestConfirmationResult:=0;end;
  Check(Grid.RowCount=4,'Unknown chess results block Swiss advancement');
  for I:=1 to Grid.RowCount-1 do if Grid.Cells[TournamentColBlack,I]<>'BYE' then begin
   Grid.Row:=I;D.SetSelectedResult('1/2-1/2');
  end;
  GuiTestConfirmationResult:=mrNo;
  try Button(D,'Clear pairing').Click;finally GuiTestConfirmationResult:=0;end;
  Check((Pos('Start a new tournament',GuiTestLastConfirmationText)>0) and
   (Grid.RowCount=4),'T4 Clear pairing confirms before discarding chess results');
  Before:=Contents(D.PdnFileName);
  Check(Pos('[Black "BYE"]',Before)=0,'BYE never becomes an invented played PGN');
  GuiTestConfirmationResult:=mrYes;try Button(D,'Create pairing').Click;finally GuiTestConfirmationResult:=0;end;
  Check(Grid.RowCount=7,'Existing Swiss algorithm advances using chess results');
  Before:=Contents(Name);TEdit(D.FindComponent('TournamentMinutes')).Text:='not a number';Raised:=False;
  try D.SaveTournamentToFile(Name);except on E:Exception do Raised:=True;end;
  Check(Raised and (Contents(Name)=Before),'Bad numbers cannot silently replace saved time controls');
  TEdit(D.FindComponent('TournamentMinutes')).Text:='5';
  Data:=ReadTournamentDocument(Name,gffPgn);
  try Data.Strings['starting_fen']:='invalid FEN';WriteFile(Directory+'/bad-fen.json',Data.AsJSON);finally Data.Free;end;
  Raised:=False;try D.LoadTournamentFromFile(Directory+'/bad-fen.json');except on E:Exception do Raised:=True;end;
  Check(Raised and (Grid.RowCount=7),'Invalid loaded root is rejected before changing the dialog');
  Data:=ReadTournamentDocument(Name,gffPgn);
  try
   Data.Arrays['event_log'].Objects[0].Strings['severity']:='invalid';
   WriteFile(Directory+'/bad-log.json',Data.AsJSON);
   Data.Delete('event_log');
   WriteFile(Name,Data.AsJSON);
  finally Data.Free;end;
  Before:=TSynEdit(D.FindComponent('TournamentEventLog')).Text;
  Raised:=False;try D.LoadTournamentFromFile(Directory+'/bad-log.json');except on E:EConvertError do Raised:=True;end;
  Check(Raised and (TSynEdit(D.FindComponent('TournamentEventLog')).Text=Before),'Bad log leaves current tournament intact');
  Reloaded:=TTournamentDialog.Create(nil,DefaultGameVariant);Reloaded.LoadTournamentFromFile(Name);
  Check(Trim(TSynEdit(Reloaded.FindComponent('TournamentEventLog')).Text)='','Legacy files start with an empty log');
  Check(TStringGrid(Reloaded.FindComponent('TournamentPairings')).RowCount=7,'Swiss rounds survive JSON reload');
 finally Reloaded.Free;D.Free;end;
end;
procedure CheckLogMenu(Memo:TWinControl;const Name:string);
var Menu:TPopupMenu;Snapshot:string;Stream:TFileStream;Saved:string;
begin
 Memo.HandleNeeded;
 Menu:=Memo.PopupMenu;
 Check(Menu<>nil,'Log has a context menu');
 if Memo is TSynEdit then Snapshot:=TSynEdit(Memo).Text else Snapshot:=TMemo(Memo).Text;
 Check(Length(Snapshot)>4,'Log populated before exporting');
 if Memo is TSynEdit then TSynEdit(Memo).SelStart:=1
 else begin TMemo(Memo).SelStart:=0;TMemo(Memo).SelLength:=0;end;
 Menu.OnPopup(Menu);
 Check(not Menu.Items[0].Enabled,'Copy disabled without selection');
 Menu.Items[1].Click;
 if Memo is TSynEdit then begin
  Check(TrimRight(TSynEdit(Memo).SelText)=TrimRight(Snapshot),'Select all tournament events');
  TSynEdit(Memo).SelStart:=1;TSynEdit(Memo).SelEnd:=5;
 end else begin
  Check(TMemo(Memo).SelText=Snapshot,'Select all game log');
  TMemo(Memo).SelStart:=0;TMemo(Memo).SelLength:=4;
 end;
 Menu.OnPopup(Menu);
 Menu.Items[0].Click;
 Check(Clipboard.AsText=Copy(Snapshot,1,4),'Copy exports selection only '+Name);
 GuiTestFileName:=Directory+'/'+Name+'.txt';
 try
  GuiTestFileDialogResult:=0;Menu.Items[3].Click;
  Check(not FileExists(GuiTestFileName),'Cancel leaves no export');
  GuiTestFileDialogResult:=1;Menu.Items[3].Click;
  Stream:=TFileStream.Create(GuiTestFileName,fmOpenRead);
  try SetLength(Saved,Stream.Size);Stream.ReadBuffer(Saved[1],Length(Saved));finally Stream.Free;end;
  Check((Saved=Snapshot) and ((GuiTestFileExtension='txt') or (GuiTestFileExtension='.txt')),'Save As exports the entire displayed log');
 finally GuiTestFileDialogResult:=-1;GuiTestFileName:='';end;
end;

procedure CheckLogColour(Log:TSynEdit;const Part:string;Colour:TColor);
var I:Integer;Special:Boolean;Markup:TSynSelectedColor;
begin
 for I:=0 to Log.Lines.Count-1 do if Pos(Part,Log.Lines[I])>0 then begin
  Markup:=TSynSelectedColor.Create;
  try
   Special:=False;Log.OnSpecialLineMarkup(Log,I+1,Special,Markup);
   Check(Special and (Markup.Background=clNone) and (Markup.Foreground=Colour),'Colour of '+Part);
  finally Markup.Free;end;
  Exit;
 end;
 Check(False,'Missing log line '+Part+' in '+Log.Text);
end;

procedure CheckLogStyles(Log:TSynEdit;const ExpectedTag:string);
const Stamp='2026-12-25 01:02:03.004';
begin
 with Log.Highlighter do begin
   SetLine(Stamp+' ['+ExpectedTag+'] payload [more]',0);
   Check((GetToken=Stamp) and (GetTokenAttribute.Style=[fsBold]),'Bold timestamp');
   Next;
   Check((GetToken=' [') and (GetTokenAttribute.Style=[]),'Upright opening bracket');
   Next;
   Check((GetToken=ExpectedTag) and (GetTokenAttribute.Style=[fsItalic]),'Italic source or severity');
   Next;
   Check((GetToken='] payload [more]') and (GetTokenAttribute.Style=[]),'Closing bracket and payload stay plain');
 end;
end;

procedure CheckLogFilters(Log:TSynEdit);
var Items:TMenuItem;Original:string;
begin
 Items:=Log.PopupMenu.Items;Original:=Log.Text;
 Check(Items[5].Checked and Items[6].Checked and Items[7].Checked,'All severities initially shown');
 Items[5].Click;
 Check((Pos('[INFO]',Log.Text)=0) and (Pos('[WARNING]',Log.Text)>0),'Hide info');
 Items[6].Click;
 Check(Pos('[WARNING]',Log.Text)=0,'Hide warnings');
 CheckLogColour(Log,'[ERROR] Game 1 result *',clRed);
 Items[7].Click;
 Check(Trim(Log.Text)='','All levels hidden');
 Items[5].Click;
 CheckLogColour(Log,'[INFO] Play started',clGreen);
 Items[6].Click;Items[7].Click;
 Check(Log.Text=Original,'Restoring filters preserves order');
end;

procedure CheckSaveNotices(H:THost;D:TTournamentDialog;Events:TSynEdit;const FileName:string);
var Tick:QWord;Episode:Integer;
 function LinesWith(const Text:string):Integer;
 var I:Integer;
 begin
  Result:=0;
  for I:=0 to Events.Lines.Count-1 do if Pos(Text,Events.Lines[I])>0 then Inc(Result);
 end;
begin
 for Episode:=1 to 2 do begin
  Check(RenameFile(FileName,FileName+'.backup'),'Move fixture aside');
  try
   Check(CreateDir(FileName),'Block JSON replacement');
   try
    D.SetSelectedResult('1-0');D.SetSelectedResult('0-1');
    Tick:=GetTickCount64;
    repeat Pump(H,D) until GetTickCount64-Tick>=1200;
    Check((D.StorageError<>'') and (LinesWith('[ERROR] Save failed: ')=Episode) and
      (LinesWith('Could not save tournament log: ')=0),'One save error, including deferred flush');
   finally RemoveDir(FileName);end;
  finally Check(RenameFile(FileName+'.backup',FileName),'Restore fixture');end;
  D.SetSelectedResult('1/2-1/2');D.SaveTournamentToFile(FileName);
  Check((D.StorageError='') and (LinesWith('[INFO] Tournament saved again')=Episode),
    'One recovery notice per failure episode');
 end;
end;

procedure CheckStopAndFailure(const Mode:string);
var H:THost;D:TTournamentDialog;Grid:TStringGrid;Tick:QWord;Keys:TStringList;I:Integer;
 Setup:TGameSetup;SawLiveRetry:Boolean;WhiteKey,BlackKey:string;
 Events:TSynEdit;FileName,Saved:string;Data,Rec:TJSONObject;Probe:TErrors;Reloaded:TTournamentDialog;Popup:TPopupMenu;
begin
 RegisterPeers(2,Mode);H:=THost.Create;H.Games:=TList.Create;H.Main:=TMainForm.Create(nil);
 D:=TTournamentDialog.Create(H.Main,DefaultGameVariant);Keys:=TStringList.Create;
 try
  Check(TSynEdit(D.FindComponent('TournamentEventLog')).Text='','Empty tournament log on startup');
  Check(TSynEdit(H.Main.FindComponent('GameLogMemo')).Text='','Empty game log on startup');
  D.OnStartGame:=@H.Start;
  if Mode='launch-once' then begin
   for I:=0 to D.ComponentCount-1 do
    if D.Components[I] is TRadioGroup then TRadioGroup(D.Components[I]).ItemIndex:=1;
   Configure(D,1,'7k/8/5KQ1/8/8/8/8/8 w - - 0 1');
  end
  else Configure(D,1,ChessStartingFEN);
  Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
  FileName:=Directory+'/'+Mode+'.zgt';D.SaveTournamentToFile(FileName);
  GuiTestConfirmationResult:=mrYes;try Button(D,'Play').Click;finally GuiTestConfirmationResult:=0;end;
  if (Mode<>'crash') and (Copy(Mode,1,7)<>'launch-') then begin
   Tick:=GetTickCount64;
   repeat
    Pump(H,D);H.Main.CollectBusyEngineKeys(Keys);
    if Mode='init-stop' then begin if Keys.Count=2 then Break;end
    else if (Keys.Count=2) and FileExists(Directory+'/peer-1.trace') and
      (Pos('go wtime ',Contents(Directory+'/peer-1.trace'))>0) then Break;
   until GetTickCount64-Tick>5000;
   Check(Keys.Count=2,'Both engines reserved before Stop');Button(D,'Stop').Click;
  end;
  SawLiveRetry:=False;
  if Mode='launch-once' then begin
   Check(D.GameSetupForRow(1,Setup),'Get retry participants');
   WhiteKey:=EngineIdentityKey(Setup.WhiteEngine);BlackKey:=EngineIdentityKey(Setup.BlackEngine);
  end;
  Tick:=GetTickCount64;
  repeat
   Pump(H,D);
   if (Mode='launch-once') and (H.Starts=3) and not SawLiveRetry then begin
    Data:=D.MatchSnapshot(WhiteKey,BlackKey);
    try
     SawLiveRetry:=(Data.Get('launch_retries_succeeded',-1)=1) and
       (Data.Get('games_active',-1)=1) and (Data.Get('launch_retries_failed',-1)=0);
    finally Data.Free;end;
   end;
  until not D.IsRunning or (GetTickCount64-Tick>12000);
  Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
  Check(not D.IsRunning and (H.Starts=1+Ord(Mode='launch-crash')+2*Ord(Mode='launch-once')),'Launch failures alone retry once: '+Mode+' '+Events.Text);
  if Mode='launch-once' then begin
   Check(SawLiveRetry,'Both engines initialized before the replay finished');
   Check((Grid.RowCount=3) and (Grid.Cells[TournamentColResult,1]='1-0') and
     (Grid.Cells[TournamentColResult,2]='1-0'),'Both games completed in original slots');
   Check((Pos('Game 2 result 1-0',Events.Text)>0) and
     (Pos('Game 2 result 1-0',Events.Text)<Pos('[WARNING] Rescheduled game 1',Events.Text)),
     'Ordinary schedule completes before retry');
   Data:=ReadTournamentDocument(FileName,gffPgn);
   try
    Rec:=Data.Arrays['games'].Objects[0].Objects['record'];
    Check((Rec.Get('attempt',0)=2) and (Rec.Find('launch_diagnostics')=nil) and
      (Pos('fixture initialization failed',Rec.Arrays['history'].AsJSON)>0),
      'Successful retry preserves original diagnostics in history');
    Check(Data.Arrays['games'].Objects[1].Objects['record'].Get('attempt',0)=1,'Only failed row retried');
   finally Data.Free;end;
   CheckLogColour(Events,'[WARNING] Game 1 launched after rescheduling',clBlue);
   D.BeginShutdown;
   Data:=ReadTournamentDocument(FileName,gffPgn);
   try Check(Pos('Play ended - no more eligible games',Data.Arrays['event_log'].AsJSON)>0,'Shutdown flushes final event');
   finally Data.Free;end;
   FreeAndNil(D);
   D:=TTournamentDialog.Create(H.Main,DefaultGameVariant);
   D.LoadTournamentFromFile(FileName);
   Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
   CheckLogColour(Events,'[WARNING] Game 1 launched after rescheduling',clBlue);
   CheckLogColour(Events,'Play ended - no more eligible games',clGreen);
   CheckLogColour(Events,'[ERROR] Game 1 result *',clRed);
   Data:=D.MatchSnapshot(WhiteKey,BlackKey);
   try Check((Data.Get('launch_retries_succeeded',-1)=1) and
     (Data.Get('launch_retries_failed',-1)=0),'Successful launch survives reload');
   finally Data.Free;end;
   Exit;
  end;
  Check(Grid.Cells[TournamentColResult,1]='*','Stop/error does not fabricate a forfeit');
  if Mode='launch-crash' then begin
   Check(Pos('exit code 42',Grid.Cells[TournamentColReason,1])>0,'Exit status in Reason: '+Grid.Cells[TournamentColReason,1]);
   Check(Pos('fixture',Grid.Cells[TournamentColReason,1])=0,'Reason excludes stderr');
  end else if Mode='crash' then Check(Pos('process exited',Grid.Cells[TournamentColReason,1])>0,'Crash has an explicit row error')
  else if Mode='silent' then Check(Grid.Cells[TournamentColReason,1]='Referee stopped tournament','Stop has an explicit unfinished row reason: '+Grid.Cells[TournamentColReason,1])
  else Check(Grid.Cells[TournamentColReason,1]='Referee stopped tournament','Stop during initialization retains the referee reason: '+Grid.Cells[TournamentColReason,1]);
  for I:=1 to 20 do Pump(H,D);Check(H.Starts=1+Ord(Mode='launch-crash'),'No repeated retry');
  H.Main.CollectBusyEngineKeys(Keys);Check(Keys.Count=0,'Stopped/failed workers release reservations');
  Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
  Check(Events.ReadOnly and (Pos('Game 1 started:',Events.Text)>0) and
    (Pos('Game 1 result *',Events.Text)>0),'Start and unresolved result recorded: '+Events.Text);
  if Mode='launch-crash' then begin
   Check(Pos('exit code 42',Events.Text)>0,'Failure logged');
   CheckLogColour(Events,'Play started',clGreen);
   CheckLogColour(Events,'[WARNING] Rescheduled game 1',clBlue);
   CheckLogColour(Events,'[ERROR] Game 1 failed to launch after rescheduling',clRed);
   { GTK needs a visible window to own the clipboard. }
   H.Main.Show;D.Show;Application.ProcessMessages;
   D.TournamentName:='GWD: Trial/2';
   CheckLogStyles(Events,'ERROR');
   CheckLogFilters(Events);
   CheckLogMenu(Events,'events');
   Check(GuiTestFileSuggestedName='GWD_ Trial_2.txt','Tournament log uses current safe name');
   Events:=TSynEdit(H.Main.FindComponent('GameLogMemo'));
   CheckLogStyles(Events,'engine');
   CheckLogMenu(Events,'match');
   for I:=5 to 7 do begin
     Check(Events.PopupMenu.Items[I].Checked,'All main sources shown by default');
     Events.PopupMenu.Items[I].Click;
   end;
   Check(Trim(Events.Text)='','All game log sources hidden');
   Events.PopupMenu.Items[7].Click;
   CheckLogColour(Events,'[engine] [Peer ',clBlack);
   Events.PopupMenu.Items[6].Click;
   CheckLogColour(Events,'[runner]',clBlue);
   Events.PopupMenu.Items[5].Click;
   CheckLogColour(Events,'[orchestrator]',clGreen);
   Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
   Check(GuiTestFileSuggestedName='game-log.txt','Main log retains its filename');
  end;
  if (Mode='silent') or (Mode='init-stop') then
   CheckLogColour(Events,'[WARNING] Game 1 stopped by the referee',clBlue);
  if (Mode='silent') or (Mode='init-stop') then begin
   FreeAndNil(D);
   D:=TTournamentDialog.Create(H.Main,DefaultGameVariant);
   D.LoadTournamentFromFile(FileName);
   Events:=TSynEdit(D.FindComponent('TournamentEventLog'));
   Grid:=TStringGrid(D.FindComponent('TournamentPairings'));
   CheckLogColour(Events,'[WARNING] Game 1 stopped by the referee',clBlue);
  end;
  if Mode='crash' then begin
   CheckLogColour(Events,'[ERROR] Game 1 result *',clRed);
   CheckLogColour(Events,'[ERROR] Game 1 interrupted by an engine crash',clRed);
   Check((Pos('process exited',Events.Text)>0) and (Pos('ended without a result -',Events.Text)=0),
     'Crash detail stays on the game result line');
   Saved:=Contents(FileName);
   Data:=ReadTournamentDocument(FileName,gffPgn);
   try
    Data.Strings['tournament_id']:='different';
    WriteFile(FileName,Data.AsJSON);
    Tick:=GetTickCount64;
    repeat Pump(H,D) until GetTickCount64-Tick>=1100;
    Check(D.StorageError='','Log-only failure leaves result storage status intact');
    Check(Pos('[ERROR] Could not save tournament log: Tournament identity changed',Events.Text)>0,
      'Failed deferred log write is reported separately');
    Check(Pos('different',Contents(FileName))>0,'Log flush respects tournament identity');
   finally Data.Free;WriteFile(FileName,Saved);end;
  end;
  if Mode='silent' then CheckSaveNotices(H,D,Events,FileName);
  D.SetSelectedResult('1/2-1/2');D.SaveTournamentToFile(FileName);
  if Mode='crash' then Check(Pos('Could not save tournament log',Contents(FileName))>0,
    'Next successful save includes pending log entries');
  Data:=ReadTournamentDocument(FileName,gffPgn);
  try
   Rec:=TJSONObject(TJSONObject(TJSONArray(Data.Find('games'))[0]).Find('record'));
   if Mode='crash' then begin
    with Rec.Objects['interruption'] do begin
     Check((Get('kind','')='crash') and (Get('side','')='white') and
       (Get('engine_key','')=Rec.Get('white_engine_key','-')) and
       (Pos('Peer ',Get('registration',''))=1),'Crash identifies white registration');
     Check((Pos('exit code 43',Get('exit_status',''))>0) and
       (Pos('FATAL during search',Get('diagnostics',''))>0) and
       (Pos('discard old output',Get('diagnostics',''))=0) and
       (Pos('last output',Get('diagnostics',''))>0),'Bounded stdout and stderr plus exit status');
    end;
   end;
   if Mode='launch-crash' then begin
    Check(Pos('fixture initialization failed',Rec.Get('launch_diagnostics',''))>0,'Saved diagnostics');
    Reloaded:=TTournamentDialog.Create(nil,DefaultGameVariant);Probe:=TErrors.Create;
    try
      Reloaded.LoadTournamentFromFile(FileName);
      Popup:=TStringGrid(Reloaded.FindComponent('TournamentPairings')).PopupMenu;
      Popup.OnPopup(Popup);GuiTestTextOnShow:=@Probe.View;
      Popup.Items.Find('Show diagnostics...').Click;
      Check(Probe.Viewed,'Reloaded diagnostic text');
    finally GuiTestTextOnShow:=nil;Probe.Free;Reloaded.Free;end;
   end;
   Check(Rec.Get('manual_result','')='1/2-1/2','Manual result remains durable after failure');
  finally Data.Free;end;
  D.RescheduleSelectedGame(nil);Data:=ReadTournamentDocument(FileName,gffPgn);
  Check((Pos('Referee set game 1 result to 1/2-1/2',Events.Text)>0) and
    (Pos('Referee rescheduled game 1',Events.Text)>0),'Referee actions logged');
  for I:=0 to Events.Lines.Count-1 do
    Check((Copy(Events.Lines[I],5,1)='-') and (Copy(Events.Lines[I],20,1)='.') and
      (Copy(Events.Lines[I],24,1)=' '),'Timestamp with milliseconds: '+Events.Lines[I]);
  try
   Rec:=TJSONObject(TJSONObject(TJSONArray(Data.Find('games'))[0]).Find('record'));
   if Mode='crash' then Check((Rec.Find('interruption')=nil) and
     (Pos('FATAL during search',Rec.Arrays['history'].AsJSON)>0),'Crash detail archived on replay');
   Check(Rec.Get('crashed',False)=(Mode='crash'),'Only an unexpected UCI exit counts as a crash: '+Mode);
   Check(Rec.Get('stopped_by_referee',False)=((Mode='silent') or (Mode='init-stop')),'Stop survives reschedule: '+Mode);
   if Mode='launch-crash' then Check((Rec.Find('launch_diagnostics')=nil) and
    (Pos('fixture initialization failed',Rec.Arrays['history'].AsJSON)>0),'Reschedule archives diagnostic');
   Check((Rec.Get('attempt',0)=2+Ord(Mode='launch-crash')) and (TJSONArray(Rec.Find('history')).Count=1+Ord(Mode='launch-crash')),'Reschedule keeps failed attempt history');
  finally Data.Free;end;
  Check((Grid.Cells[TournamentColResult,1]='*') and (Grid.Cells[TournamentColReason,1]=''),'Explicit reschedule clears the row for another attempt');
 finally D.Free;H.Main.Free;Keys.Free;H.Games.Free;H.Free;end;
end;

var Search:TSearchRec;Errors:TErrors;
begin
 if ParamStr(1)='--peer' then begin Peer;Halt;end;
 RequireDerivedFormResource:=False;Application.Initialize;Application.ShowMainForm:=False;
 Errors:=TErrors.Create;Application.OnException:=@Errors.Report;
 V:=TChessVariant.Create;RegisterDefaultGameVariant(V);RegisterGameGuiProfile(V,ChessGuiProfile);
 Directory:=GetTempFileName(GetTempDir(False),'ctour');DeleteFile(Directory);CreateDir(Directory);
 ParamsFile:=EngineParamsFileName(ExpandFileName(ParamStr(0)));
 HadRegistry:=FileExists(EnginesJsonFileName);if HadRegistry then RegistrySaved:=Contents(EnginesJsonFileName);
 HadParams:=FileExists(ParamsFile);if HadParams then ParamsSaved:=Contents(ParamsFile);
 try
  WriteLn('Chess Swiss/settings checks');Flush(Output);CheckSwissAndValidation;
  WriteLn('Chess Stop/error checks');Flush(Output);CheckStopAndFailure('silent');CheckStopAndFailure('init-stop');CheckStopAndFailure('crash');CheckStopAndFailure('launch-crash');CheckStopAndFailure('launch-once');
  WriteLn('Chess concurrent round robin');Flush(Output);CheckTournament(False);
  if ParamCount>=2 then begin
   WriteLn('Stockfish/Arasan double round robin');Flush(Output);CheckTournament(True);
  end;
  WriteLn('Chess tournament GUI checks passed (',Checks,' checks)');
 finally
  if HadRegistry then WriteFile(EnginesJsonFileName,RegistrySaved) else DeleteFile(EnginesJsonFileName);
  if HadParams then WriteFile(ParamsFile,ParamsSaved) else DeleteFile(ParamsFile);
  RegisterDefaultGameVariant(nil);V.Free;Errors.Free;
  if FindFirst(Directory+'/*',faAnyFile,Search)=0 then begin
   repeat if (Search.Name<>'.') and (Search.Name<>'..') then DeleteFile(Directory+'/'+Search.Name);until FindNext(Search)<>0;FindClose(Search);
  end;RemoveDir(Directory);
 end;
end.
