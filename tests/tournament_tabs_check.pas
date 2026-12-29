program tournament_tabs_check;
{$mode objfpc}{$H+}
uses {$IFDEF UNIX}cthreads,{$ENDIF} uTournamentFixture, uEngineInstallationFixture, Interfaces,uGuiLayoutTestWatch,
  {$IFDEF MSWINDOWS}Windows,{$ENDIF}
  {$IFDEF LCLgtk2}Gtk2,Gtk2Proc,Graphics,{$ENDIF} Forms,Classes,SysUtils,Controls,
  StdCtrls,ExtCtrls,ComCtrls,CheckLst,Grids,Dialogs,LCLIntf,FPJSON,JSONParser,uMainForm,
  uTournamentEngineQueue,uTournamentHostForm,uTournamentDialog,uTournamentGridModel,uGamePosition,
  uChessPosition,uDraughtsPosition,uGameGuiProfile,uEngineRegistry,uGameSetupTypes,
  uGameOrchestrator,uRunningGame,uDraughtsEngine,uDraughtsHubEngine,uEngineParamsJson,uGuiDialogs,uGameTree,uTournamentStorage;
type TControlAccess=class(TControl);
var Chess,Draughts:TGameVariant;Checks:Integer=0;LayoutWatch:TGuiLayoutTestWatch;
procedure Check(B:Boolean;const S:string);
begin
 Inc(Checks);
 if not B then begin
  WriteLn(StdErr,'FAILED: ',ExtractFileName(ParamStr(0)),' check ',Checks,' - ',S);
  Flush(StdErr);
  raise Exception.Create(S);
 end;
end;
procedure Peer;
var L,Mode,Move,Fen,Raw,Whites,Blacks:string;P:TGamePosition;Parts:TStringList;I,N:Integer;Active:Boolean;
begin
  Mode:=ParamStr(2);Parts:=TStringList.Create;Active:=False;
  if Mode='uci' then P:=TChessPosition.Create else P:=TDraughtsPosition.Create;
  try
    while not EOF(Input) do begin
      ReadLn(L);
      if L='uci' then begin WriteLn('id name Mixed UCI');WriteLn('uciok');end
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
        Move:='';if P.LegalMoveCount>0 then Move:=P.LegalMove(0);
        if (Mode='uci') and P.IsLegal('f7g7') then Move:='f7g7';
        Active:=True;
        if Mode='uci' then WriteLn('info depth 8 score cp 42 pv '+Move)
        else WriteLn('info depth=8 score=0.42 pv="'+Move+'"');
        Flush(Output);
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

function Button(F:TForm;const Caption:string):TButton;
var I:Integer;
begin
 for I:=0 to F.ComponentCount-1 do if (F.Components[I] is TButton) and
  (TButton(F.Components[I]).Caption=Caption) then Exit(TButton(F.Components[I]));
 raise Exception.Create('Button missing: '+Caption);
end;
function Grid(D:TTournamentDialog):TStringGrid;
begin Result:=TStringGrid(D.FindComponent('TournamentPairings'));end;
procedure Pump;
begin LayoutWatch.Step('');Application.ProcessMessages;Sleep(10);end;
function Contents(const Name:string):string;
var L:TStringList;
begin if ExtractFileExt(Name)='.zgt' then Exit(TournamentText(Name)); L:=TStringList.Create;try L.LoadFromFile(Name);Result:=L.Text;finally L.Free;end;end;
type TDecisions=class
public
 Answers:array of Integer;Index:Integer;
 procedure Show(Sender:TObject);
end;
type TRevealObserver=class
public
 Host:TTournamentHostForm;
 Original:TNotifyEvent;
 Changes:Integer;
 {$IFDEF MSWINDOWS}HiddenIntact:Boolean;{$ENDIF}
 procedure Changed(Sender:TObject);
 {$IFDEF MSWINDOWS}
 procedure ClosingHide(Sender:TObject);
 {$ENDIF}
end;
{$IFDEF MSWINDOWS}
procedure TRevealObserver.ClosingHide(Sender:TObject);
var D:TTournamentDialog;
begin
 D:=TTournamentDialog(Sender);
 HiddenIntact:=not (csDestroying in D.ComponentState) and
   (D.FindComponent('TournamentStartingFEN')<>nil);
end;
{$ENDIF}
procedure TRevealObserver.Changed(Sender:TObject);
var D:TTournamentDialog;
 procedure NativeReady(C:TWinControl);
 var I:Integer;
 begin
  Check(C.HandleAllocated,'A revealed native control has already been constructed');
  for I:=0 to C.ControlCount-1 do
   if C.Controls[I].Visible and (C.Controls[I] is TWinControl) then NativeReady(TWinControl(C.Controls[I]));
 end;
begin
 Inc(Changes);
 if Assigned(Original) then Original(Sender);
 Check(TControlAccess(TControl(Host)).AutoSizingLockCount=0,
  'The new tab is selected only after alignment is resumed');
 Check(Host.Pages.ActivePage.ControlCount=1,'The new page contains its complete dialog');
 D:=TTournamentDialog(Host.Pages.ActivePage.Controls[0]);
 NativeReady(D);
 Check((D.Parent.ClientWidth>=D.Constraints.MinWidth) and
  (D.Parent.ClientHeight>=D.Constraints.MinHeight),
  'The new tab is selected only after its measured bounds are ready');
end;
type TStarts=class
public
 Original:TTournamentStartGameEvent;
 Owners:TList;
 procedure Start(Sender:TObject;const Setup:TGameSetup;const Prefix:string;out Game:TObject);
end;
procedure TStarts.Start(Sender:TObject;const Setup:TGameSetup;const Prefix:string;out Game:TObject);
begin
 Original(Sender,Setup,Prefix,Game);
 if Game<>nil then Owners.Add(Sender);
end;
procedure TDecisions.Show(Sender:TObject);
const Captions:array[0..2] of string=('Save','Discard','Cancel');
var F:TForm;I,N,RightEdge:Integer;B:TButton;
begin
 F:=TForm(Sender);N:=0;RightEdge:=0;
 for I:=0 to F.ComponentCount-1 do if F.Components[I] is TButton then begin
  B:=TButton(F.Components[I]);
  Check((N<3) and (B.Caption=Captions[N]),'Save, Discard, Cancel in order');
  Check(B.Width=DialogCommitWidth(F),'Tournament close uses standard button width');
  Check((B.Left>RightEdge) and (B.Left+B.Width<=F.ClientWidth),'Close buttons fit without overlap');
  RightEdge:=B.Left+B.Width;Inc(N);
 end;
 Check(N=3,'All three close actions present');
 Check(Index<Length(Answers),'No unexpected extra close prompt');
 Check((TForm(Sender).ActiveControl is TButton) and
  (TButton(TForm(Sender).ActiveControl).Caption='Cancel'),'Close defaults to Cancel');
 TForm(Sender).ModalResult:=Answers[Index];Inc(Index);
end;
var Main:TMainForm;Host:TTournamentHostForm;Defs:TExternalEngineList;
    Tabs:array[0..3]of TTournamentDialog;I,J:Integer;Started:QWord;
    Directory,SaveName,Before,Published,Identity:string;D,Other:TTournamentDialog;
    Root:TGameTree;Page:TTabSheet;Rejected,CanClose:Boolean;L:TStringList;
    Probe:TForm;ProbePanel:TPanel;Decisions:TDecisions;Data:TJSONObject;Combo:TComboBox;Starts:TStarts;
procedure CheckTabReady(H:TTournamentHostForm;D:TTournamentDialog);
{$IFDEF LCLGTK2}var Selector:TComboBox;Wrapper:PGtkWidget;{$ENDIF}
begin
 {$IFDEF MSWINDOWS}
 if H.Visible then
   Check((Windows.GetWindowLong(H.Handle,Windows.GWL_EXSTYLE) and Windows.WS_EX_COMPOSITED)<>0,
     'Windows buffers the tournament window and its native child controls together');
 {$ENDIF}
 {$IFDEF LCLGTK2}
 if H.Visible then begin
  Selector:=TComboBox(D.FindComponent('TournamentVariant'));
  Wrapper:=PGtkWidget(Selector.Handle);
  if GTK_IS_EVENT_BOX(Wrapper) then
   Check(TGdkColorToTColor(gtk_widget_get_style(Wrapper)^.bg[GTK_STATE_NORMAL])=ColorToRGB(clForm),
     'Embedded tournament selector matches the form background');
 end;
 {$ENDIF}
 Check((TControlAccess(TControl(H)).AutoSizingLockCount=0) and
  (TControlAccess(TControl(H.Pages)).AutoSizingLockCount=0) and
  (TControlAccess(TControl(D)).AutoSizingLockCount=0),
  'Alignment is resumed before a completed tab returns');
 if H.Visible then Check((D.Parent.ClientWidth>=D.Constraints.MinWidth) and
  (D.Parent.ClientHeight>=D.Constraints.MinHeight),
  'Completed tab has its final measured bounds before pumping events');
 if H.Visible then Check(IsWindowVisible(H.Pages.Handle),
  'Native tab drawing is restored after assembly');
end;
{$IFDEF MSWINDOWS}
type TWidthWatch=class
  Field:TControl;
  InitialWidth:Integer;
  Changed:Boolean;
  procedure BoundsChanged(Sender:TObject);
end;
procedure TWidthWatch.BoundsChanged(Sender:TObject);
begin
 if TControl(Sender).Width<>InitialWidth then Changed:=True;
end;
procedure CheckStableWidths(D:TTournamentDialog);
var Watches:array of TWidthWatch;I,N:Integer;C:TControl;W:TWidthWatch;
begin
 N:=0;SetLength(Watches,D.ComponentCount);
 try
  for I:=0 to D.ComponentCount-1 do begin
   if not (D.Components[I] is TControl) then Continue;
   C:=TControl(D.Components[I]);
   if not C.IsVisible or not ((C is TEdit) or (C is TComboBox) or (C is TButton)) then Continue;
   W:=TWidthWatch.Create;W.Field:=C;W.InitialWidth:=C.Width;
   Watches[N]:=W;Inc(N);
   C.AddHandlerOnChangeBounds(@W.BoundsChanged,True);
  end;
  Check(N>=10,'Observe visible tournament inputs and buttons');
  // An unchanged final width alone misses a shrink and re-expansion.
  Pump;D.RefreshLayout;Pump;
  for I:=0 to N-1 do begin
   W:=Watches[I];
   Check(not W.Changed,W.Field.ClassName+' '+W.Field.Name+' keeps its measured width after reveal');
  end;
 finally
  for I:=0 to N-1 do begin
   W:=Watches[I];
   W.Field.RemoveHandlerOnChangeBounds(@W.BoundsChanged);
   W.Free;
  end;
 end;
end;
{$ENDIF}
procedure CheckRevealOrder;
var Observer:TRevealObserver;D:TTournamentDialog;OldOptions:TCTabControlOptions;
begin
 Observer:=TRevealObserver.Create;Observer.Host:=Host;
 Observer.Original:=Host.Pages.OnChange;OldOptions:=Host.Pages.Options;
 Host.Pages.Options:=OldOptions+[nboDoChangeOnSetIndex];
 Host.Pages.OnChange:=@Observer.Changed;
 try
  D:=Host.NewTournament(Draughts);
  {$IFDEF MSWINDOWS}CheckStableWidths(D);{$ENDIF}
  Check(Observer.Changes=1,'Adding a tab makes one transition to the completed page');
  Host.Pages.OnChange:=Observer.Original;
  {$IFDEF MSWINDOWS}D.OnHide:=@Observer.ClosingHide;{$ENDIF}
  Check(Host.CloseTournament(D),'The completed test tab closes normally');
  {$IFDEF MSWINDOWS}
  Check(Observer.HiddenIntact,'The outgoing dialog hides before control destruction');
  CheckTabReady(Host,Host.Dialogs[0]);
  {$ENDIF}
 finally
  Host.Pages.OnChange:=Observer.Original;Host.Pages.Options:=OldOptions;Observer.Free;
 end;
end;
procedure CheckHiddenHost;
var H:TTournamentHostForm;D:TTournamentDialog;W,Ht,I:Integer;
begin
 LayoutWatch.Step('hidden-host assembly and laptop sizing');
 H:=TTournamentHostForm.Create(Main);
 W:=H.Width;Ht:=H.Height;
 try
  D:=H.NewTournament(Chess);CheckTabReady(H,D);
  Check((H.Width=W) and (H.Height=Ht),Format('Hidden initial layout preserves normal size: %dx%d became %dx%d',[W,Ht,H.Width,H.Height]));
  Check(not H.Visible and not IsWindowVisible(H.Handle),
   'Assembling a hidden host does not accidentally show it');
  D:=H.NewTournament(Draughts);CheckTabReady(H,D);
  Check((H.Width=W) and (H.Height=Ht),'Adding a hidden tab does not inflate window chrome');
  Check(not H.Visible and not IsWindowVisible(H.Handle),
   'Another hidden tab does not reveal the host');
  H.Show;Pump;
  Check((H.WindowState=wsNormal) and (H.Width=W) and (H.Height=Ht),
   Format('Opening the host keeps normal size: %dx%d became %dx%d',[W,Ht,H.Width,H.Height]));
  H.NewTournament(Chess);Pump;
  Check((H.Width=W) and (H.Height=Ht),Format('Adding a tab preserves size: %dx%d became %dx%d min=%dx%d',[W,Ht,H.Width,H.Height,H.Constraints.MinWidth,H.Constraints.MinHeight]));
  for I:=0 to H.Count-1 do begin
   LayoutWatch.Step('default-font tournament tab '+IntToStr(I));
   H.Pages.ActivePageIndex:=I;D:=H.Dialogs[I];Pump;H.Height:=690;Pump;
   WriteLn('U26 default tournament tab ',I,': system_font=',Screen.SystemFont.Name,' system_size=',Screen.SystemFont.Size,
    ' form_font=',H.Font.Name,' size=',H.Font.Size,
    ' height=',H.Height,' minimum=',H.Constraints.MinHeight);Flush(Output);
   Check(H.Height<=700,Format('U26 default-font tournament host fits laptop work area: height=%d minimum=%d',[H.Height,H.Constraints.MinHeight]));
   CheckTabReady(H,D);
  end;

 finally LayoutWatch.Step('destroy default-font hidden host');H.Free;end;
end;
procedure ChangeGame(D:TTournamentDialog;Variant:TGameVariant);
var C:TComboBox;Index:Integer;
begin
 C:=TComboBox(D.FindComponent('TournamentVariant'));
 Index:=C.Items.IndexOfObject(Variant);Check(Index>=0,'Target game exists in selector');
 C.SetFocus;
 C.DroppedDown:=True;Pump;
 {$IFDEF LCLgtk2}
 // Use the native signal path: GTK continues accessing its widget after OnChange.
 gtk_combo_box_set_active(PGtkComboBox(GetWidgetInfo(Pointer(C.Handle))^.CoreWidget),Index);
 {$ELSE}
 C.ItemIndex:=Index;C.OnChange(C);
 {$ENDIF}
 C.DroppedDown:=False;
 Pump;
end;
type TSwitchPaintObserver=class
 Dialog:TTournamentDialog;
 VisibilityChanges,Removals:Integer;
 procedure Removed(Sender:TObject;Form:TCustomForm);
 procedure Revealed(Sender:TObject;Form:TCustomForm);
end;
procedure TSwitchPaintObserver.Removed(Sender:TObject;Form:TCustomForm);
begin if Form=Dialog then Inc(Removals);end;
procedure TSwitchPaintObserver.Revealed(Sender:TObject;Form:TCustomForm);
begin if Form=Dialog then Inc(VisibilityChanges);end;
procedure CheckSwitchPaintOrder;
var O:TSwitchPaintObserver;V:TGameVariant;K,J,N:Integer;C:TWinControl;
 Controls:TList;Handles:array of THandle;
begin
 LayoutWatch.Step('in-place game switch paint order');
 O:=TSwitchPaintObserver.Create;Controls:=TList.Create;O.Dialog:=Host.Dialogs[0];
 for J:=0 to O.Dialog.ComponentCount-1 do
  if (O.Dialog.Components[J] is TWinControl) and TWinControl(O.Dialog.Components[J]).HandleAllocated then
   Controls.Add(O.Dialog.Components[J]);
 N:=O.Dialog.ComponentCount;SetLength(Handles,Controls.Count);
 for J:=0 to Controls.Count-1 do Handles[J]:=TWinControl(Controls[J]).Handle;
 Screen.AddHandlerRemoveForm(@O.Removed);
 Screen.AddHandlerFormVisibleChanged(@O.Revealed);
 try
  for K:=0 to 1 do begin
   if O.Dialog.Variant=Chess then V:=Draughts else V:=Chess;
   ChangeGame(O.Dialog,V);
   {$IFDEF MSWINDOWS}CheckStableWidths(O.Dialog);{$ENDIF}
   Check((O.Removals=0) and (Host.Dialogs[0]=O.Dialog),'Game switch reuses the existing tournament dialog');
   Check((O.VisibilityChanges=0) and O.Dialog.Visible,'Game switch never hides or re-shows the dialog');
   Check(O.Dialog.Variant=V,'Existing controls select the requested game');
   Check(Pos('('+V.Name+')',Host.Pages.ActivePage.Caption)>0,
    'Tab title follows the selected game in both switch directions');
   Check(O.Dialog.ComponentCount=N,'Game switch reuses all existing components');
   Check(Grid(O.Dialog).PopupMenu.Items[1].Caption=V.ResultText(goWhiteWins),
    'Result menu switches to the target game spelling');
   Check(Grid(O.Dialog).PopupMenu.Items[2].Caption=V.ResultText(goDraw),
    'Draw menu switches to the target game spelling');
   Check(not O.Dialog.HasTournamentData,'Fresh game defaults are accepted without a spurious edited-state warning');
   for J:=0 to Controls.Count-1 do begin
    C:=TWinControl(Controls[J]);
    Check(C.HandleAllocated and (C.Handle=Handles[J]),'Game switch preserves native control handles');
   end;
  end;
 finally
  Screen.RemoveHandlerFormVisibleChanged(@O.Revealed);
  Screen.RemoveHandlerRemoveForm(@O.Removed);Controls.Free;O.Free;
 end;
end;
procedure Configure(D:TTournamentDialog;TwoRows:Boolean=False);
var I:Integer;
begin
 if D.Variant=Chess then TEdit(D.FindComponent('TournamentStartingFEN')).Text:='7k/5Q2/6K1/8/8/8/8/8 w - - 0 1'
 else TEdit(D.FindComponent('TournamentStartingFEN')).Text:='W:W32:B27';
 TEdit(D.FindComponent('TournamentMinutes')).Text:='1';
 for I:=0 to D.ComponentCount-1 do if D.Components[I] is TRadioGroup then TRadioGroup(D.Components[I]).ItemIndex:=Ord(TwoRows);
 Button(D,'Create pairing').Click;
 Check(Grid(D).RowCount=2+Ord(TwoRows),'Pairing uses the selected round-robin mode');
end;
procedure RegisterEngines(Hold:Boolean);
var I:Integer;D:TExternalEngineDefinition;
begin
 Defs.Clear;
 for I:=0 to 3 do begin
  D:=TExternalEngineDefinition.Create;D.ExePath:=InstallEngineFixture(ExpandFileName(ParamStr(0)),'peer-'+IntToStr(I));
  if I<2 then begin D.Kind:=eekUci;D.UciId:='Chess '+IntToStr(I);D.Arguments:='--peer uci';end
  else begin D.Kind:=eekHub;D.HubId:='Draughts '+IntToStr(I);D.Arguments:='--peer hub';end;
  if Hold then D.Arguments:=D.Arguments+' hold';Defs.Add(D);
 end;
 SaveExternalEngines(EnginesJsonFileName,Defs);
end;
procedure NewFour;
var I:Integer;
begin
 for I:=0 to 3 do begin
  if I<2 then Tabs[I]:=Host.NewTournament(Chess) else Tabs[I]:=Host.NewTournament(Draughts);
  Configure(Tabs[I],(I=0) and (Pos('hold',Defs[0].Arguments)>0));
  if (I=0) and (Grid(Tabs[I]).RowCount=3) then begin
    Grid(Tabs[I]).Row:=1;Tabs[I].SetSelectedResult('1-0');
  end;
 end;
 Check(Host.Count=4,'Two chess and two draughts tournaments have separate tabs');
 for I:=0 to 3 do begin
  Tabs[I].SaveTournamentToFile(Directory+'/tour'+IntToStr(I)+'.zgt');
  Check(Tabs[I].Owner=Main,'Main-form component owner is preserved');
  for J:=0 to I-1 do begin
   Check(Tabs[J].TournamentIdentity<>Tabs[I].TournamentIdentity,'Tournament IDs are independent');
   Check(Tabs[J].PublicationFileName<>Tabs[I].PublicationFileName,'Publication paths are independent');
  end;
 end;
 GuiTestConfirmationResult:=mrYes;
 try for I:=0 to 3 do Button(Tabs[I],'Play').Click;finally GuiTestConfirmationResult:=0;end;
end;
function RunningGame(D:TTournamentDialog):TRunningGame;
var H:TListBox;I:Integer;G:TRunningGame;
begin
 Result:=nil;H:=TListBox(Main.FindComponent('GameHistoryList'));
 for I:=0 to H.Items.Count-1 do if H.Items.Objects[I] is TRunningGame then begin
  G:=TRunningGame(H.Items.Objects[I]);
  if (G.TournamentOwner=D) and (G.State=gosRunning) and (G.Lifecycle<>rglFinished) then Exit(G);
 end;
end;
procedure WaitStarted(D:TTournamentDialog);
begin
 Started:=GetTickCount64;repeat Pump;until (RunningGame(D)<>nil) or (GetTickCount64-Started>8000);
 Check(RunningGame(D)<>nil,'Tournament reaches a running engine search');
end;
procedure Tick(D:TTournamentDialog);
var I:Integer;
begin
 for I:=0 to D.ComponentCount-1 do if D.Components[I] is TTimer then
  TTimer(D.Components[I]).OnTimer(nil);
end;
procedure CheckFairness(Variant:TGameVariant; Delayed:Boolean=False);
var K,N,Finished:Integer;T:TTimer;
begin
 Starts.Owners.Clear;
 Host.OnStartGame:=@Starts.Start;
 for K:=0 to 2 do begin
  Tabs[K]:=Host.NewTournament(Variant);Configure(Tabs[K],True);
  for N:=0 to Tabs[K].ComponentCount-1 do
   if Tabs[K].Components[N] is TTimer then begin T:=TTimer(Tabs[K].Components[N]);T.Enabled:=False;end;
 end;
 Finished:=0;
 if Delayed then TestTournamentQueueTick:=10000;
 try
  GuiTestConfirmationResult:=mrYes;
  try
   for K:=0 to 2 do begin
    Button(Tabs[K],'Play').Click;
    for N:=0 to Tabs[K].ComponentCount-1 do
     if Tabs[K].Components[N] is TTimer then TTimer(Tabs[K].Components[N]).Enabled:=False;
   end;
  finally GuiTestConfirmationResult:=0;end;
  Started:=GetTickCount64;
  repeat
   Pump;
   // Deliberately give the newest tournament the first scheduling opportunity.
   for K:=2 downto 0 do begin
    Tick(Tabs[K]);
    if Delayed and (K=Finished) and (Grid(Tabs[K]).Cells[TournamentColResult,1]<>'*') then begin
     Inc(Finished);
     Inc(TestTournamentQueueTick,100);
    end;
   end;
   if Delayed and (TestTournamentQueueTick<12000) then begin
    Check(Starts.Owners.Count<=3,'No second game during the stagger');
    // Skip every deadline in one step. The newest tab polls first, but
    // the three turns became eligible at 11000, 11100 and 11200.
    if Finished=3 then TestTournamentQueueTick:=12000;
   end;
  until (Starts.Owners.Count=6) or (GetTickCount64-Started>20000);
  Check(Starts.Owners.Count=6,Variant.Name+': all six competing games start');
  for K:=0 to 5 do Check(TObject(Starts.Owners[K])=Tabs[K mod 3],
   Variant.Name+': oldest waiting tournament gets the next complete engine pair');
 finally
  TestTournamentQueueTick:=0;
  Host.OnStartGame:=Starts.Original;
 end;
end;
procedure CheckPairingRequired(V:TGameVariant);
var D,R:TTournamentDialog;B:TButton;Name:string;
begin
 D:=TTournamentDialog.Create(nil,V);R:=nil;
 Name:=Directory+'/pairing-required-'+GameVariantId(V)+'.zgt';
 try
  B:=Button(D,'Play');Check(not B.Enabled,'Play disabled without pairings');
  B.OnClick(B);
  Check(not D.IsRunning and (D.SaveFileName=''),'Direct Play callback cannot start or save an unpaired tournament');
  Button(D,'Create pairing').Click;
  Check(not TournamentPairingGridIsEmpty(Grid(D)) and B.Enabled,'Creating a pairing enables Play');
  D.SaveTournamentToFile(Name);
  R:=TTournamentDialog.Create(nil,V);R.LoadTournamentFromFile(Name);
  Check(Button(R,'Play').Enabled,'Loading pairings enables Play');
  Button(R,'Clear pairing').Click;
  Check(TournamentPairingGridIsEmpty(Grid(R)) and not Button(R,'Play').Enabled,'Clearing pairings disables Play');
  R.SaveTournamentToFile(Name);D.LoadTournamentFromFile(Name);
  Check(not B.Enabled,'Loading an empty tournament disables Play');
 finally R.Free;D.Free;end;
end;
procedure CheckTimeControlRows(V:TGameVariant);
var D,R:TTournamentDialog;U:TComboBox;Value:TEdit;Data:TJSONObject;
 Name:string;I:Integer;C:TControl;Row,ForfeitRow,PairingRow:TWinControl;Rejected:Boolean;
const TimeNames:array[0..4]of string=('TournamentMoves','TournamentMinutes','TournamentTimeUnit',
 'TournamentIncrement','TournamentIncrementMode');
begin
 D:=TTournamentDialog.Create(nil,V);R:=nil;Name:=Directory+'/units-'+GameVariantId(V)+'.zgt';
 try
  D.Show;Pump;D.RefreshLayout;Pump;
  U:=TComboBox(D.FindComponent('TournamentTimeUnit'));Value:=TEdit(D.FindComponent('TournamentMinutes'));
  Check((U.ItemIndex=0) and (U.Text='minutes'),'Minutes is the default time unit');
  Row:=Value.Parent;
  Check(TControl(D.FindComponent('TournamentPairingOptions')).Parent.Top>Row.Top,
   'Pairing options follow time controls and time-forfeit row');
  Check(Button(D,'Clear pairing').Parent.Top>Button(D,'Create pairing').Parent.Top,
   'Clear pairing is below Create pairing');
  for I:=0 to High(TimeNames) do begin
   C:=TControl(D.FindComponent(TimeNames[I]));
   Check(C.Parent=Row,'All time-control inputs share one row');
   Check(Abs(C.Top-Value.Top)<=4,'Time-control inputs align on one line');
  end;
  Check((Button(D,'Play').Parent=Button(D,'Stop').Parent) and
   (Button(D,'Play').Parent=TEdit(D.FindComponent('TournamentConcurrentGames')).Parent),
   'Play, concurrency and Stop share the action row');
  Check((Button(D,'Play').Parent.Top>Row.Top) and (Button(D,'Play').Left<Button(D,'Stop').Left),
   'Actions follow the time controls');
  ForfeitRow:=TControl(D.FindComponent('TournamentTimeForfeit')).Parent;
  PairingRow:=TControl(D.FindComponent('TournamentPairingOptions')).Parent;
  Check((ForfeitRow.Top>Row.Top) and (ForfeitRow.Top<PairingRow.Top) and
    (Button(D,'Play').Parent.Top>PairingRow.Top),'Six-row order ends with pairing and actions');
  for I:=0 to ForfeitRow.ControlCount-1 do begin
   C:=ForfeitRow.Controls[I];
   Check(Abs((2*C.Top+C.Height)-ForfeitRow.ClientHeight)<=3,'Time-forfeit labels and inputs are vertically centered');
  end;
  C:=TControl(D.FindComponent('TournamentPairingOptions'));
  Check((Button(D,'Create pairing').Parent.Parent.Parent=PairingRow) and
    (Button(D,'Clear pairing').Parent.Parent.Parent=PairingRow),'Pairing buttons share the radio-group row');
  Check(Abs((2*Button(D,'Create pairing').Parent.Parent.Top+Button(D,'Create pairing').Parent.Parent.Height)-(2*C.Top+C.Height))<=3,
    'Pairing action stack is centered beside the radio group');
  Check(not Button(D,'Play').Enabled and not Button(D,'Stop').Enabled,'Unpaired tournament disables Play and Stop');
  Check(Button(D,'Save...').Enabled and Button(D,'Load...').Enabled,'Idle file controls are available');
  TEdit(D.FindComponent('TournamentMoves')).Text:='40';Value.Text:='12.5';
  TEdit(D.FindComponent('TournamentIncrement')).Text:='0.75';
  TComboBox(D.FindComponent('TournamentIncrementMode')).ItemIndex:=1;
  U.ItemIndex:=1;U.OnChange(U);D.SaveTournamentToFile(Name);
  Data:=ReadTournamentDocument(Name,GameGuiProfileFor(V).FileFormat);
  try
   Check(Abs(Data.Get('minutes_per_period',0.0)*60-12.5)<1e-9,'Seconds convert to existing canonical minutes');
   Check((Data.Get('time_unit','')='seconds') and (Data.Get('increment_mode','')='after-move-limit') and
    (Abs(Data.Get('increment_seconds',0.0)-0.75)<1e-10),'Display unit and increment settings persist');
  finally Data.Free;end;
  R:=TTournamentDialog.Create(nil,V);R.LoadTournamentFromFile(Name);
  Check((TComboBox(R.FindComponent('TournamentTimeUnit')).ItemIndex=1) and
   (Abs(StrToFloat(TEdit(R.FindComponent('TournamentMinutes')).Text)-12.5)<1e-10),'Seconds reload without changing the clock');
  AddTournamentPairingRow(Grid(R),'White','Black',1);
  U:=TComboBox(R.FindComponent('TournamentTimeUnit'));U.ItemIndex:=0;U.OnChange(U);
  Check(TPanel(R.FindComponent('TournamentSettingsChanged')).Visible,'Unit-only edits protect accepted pairings');
  Button(R,'Revert').Click;
  Check((U.ItemIndex=1) and (TEdit(R.FindComponent('TournamentMinutes')).Text='12.5'),'Revert restores value and unit together');
  Data:=ReadTournamentDocument(Name,GameGuiProfileFor(V).FileFormat);
  try
   Data.Strings['time_unit']:='hours';L.Text:=Data.AsJSON;WriteTournamentFixture(Name,L.Text);
   Rejected:=False;try R.LoadTournamentFromFile(Name);except on E:EConvertError do Rejected:=True;end;
   Check(Rejected and (U.ItemIndex=1),'Invalid saved units are rejected before changing the dialog');
   Data.Delete('time_unit');L.Text:=Data.AsJSON;WriteTournamentFixture(Name,L.Text);R.LoadTournamentFromFile(Name);
   Check((U.ItemIndex=0) and (Abs(StrToFloat(TEdit(R.FindComponent('TournamentMinutes')).Text)*60-12.5)<1e-9),
    'Legacy files default to minutes with unchanged actual duration');
  finally Data.Free;end;
 finally R.Free;D.Free;end;
end;

procedure CheckRefereeStop(V:TGameVariant);
var D,R:TTournamentDialog;Name:string;G:TRunningGame;HistoryCount:Integer;
begin
 D:=Host.NewTournament(V);R:=nil;Configure(D);
 try
  GuiTestConfirmationResult:=mrYes;
  try Button(D,'Play').Click;finally GuiTestConfirmationResult:=0;end;
  WaitStarted(D);G:=RunningGame(D);HistoryCount:=Main.TestGameCount;Grid(D).Row:=1;
  Check(Assigned(Grid(D).OnDblClick),'Tournament double-click hook');Grid(D).OnDblClick(Grid(D));
  Check((Main.TestGameCount=HistoryCount) and (Main.ActiveGameTree=G.GameTree),'Live double-click reuses existing game and runner');
  Check(not Button(D,'Play').Enabled and Button(D,'Stop').Enabled,'Running tournament exposes separate Stop');
  Check(not Button(D,'Save...').Enabled and not Button(D,'Load...').Enabled,'File controls disabled while running');
  Button(D,'Stop').Click;
  Check((G.StopReason='Referee stopped tournament') and
   (Grid(D).Cells[TournamentColReason,1]='Referee stopped tournament'),'Stop records referee intent immediately');
  Check(not Button(D,'Play').Enabled and not Button(D,'Stop').Enabled,'Buttons prevent restart/repeated Stop during shutdown');
  Check(not Button(D,'Save...').Enabled and not Button(D,'Load...').Enabled,'File controls disabled while stopping');
  Started:=GetTickCount64;repeat Pump;until not D.IsRunning or (GetTickCount64-Started>8000);
  Check(not D.IsRunning,'Referee Stop drains existing engine workers');
  Check((Grid(D).Cells[TournamentColResult,1]='*') and
   (Grid(D).Cells[TournamentColReason,1]='Referee stopped tournament'),'Stopped games remain unfinished with the referee reason: '+V.Name+'; result='+
    Grid(D).Cells[TournamentColResult,1]+'; reason='+Grid(D).Cells[TournamentColReason,1]+'; stop='+G.StopReason);
  Check(Button(D,'Play').Enabled and not Button(D,'Stop').Enabled,'Idle controls return after shutdown');
  Check(Button(D,'Save...').Enabled and Button(D,'Load...').Enabled,'File controls return after shutdown');
  Name:=Directory+'/referee-stop-'+GameVariantId(V)+'.zgt';D.SaveTournamentToFile(Name);
  R:=TTournamentDialog.Create(nil,V);R.LoadTournamentFromFile(Name);
  Check(Grid(R).Cells[TournamentColReason,1]='Referee stopped tournament','Referee stop reason survives save/reload');
 finally
  R.Free;GuiTestConfirmationResult:=mrNo;
  try Check(Host.CloseTournament(D),'Stopped test tournament closes');finally GuiTestConfirmationResult:=0;end;
 end;
end;

function LargeFontTab:TTournamentDialog;
begin
  LayoutWatch.Step('large-font tournament tab');
  Host.Font.Size:=18;Result:=Host.NewTournament(Chess);CheckTabReady(Host,Result);
  LayoutWatch.Step(Format('large-font tournament dispatch, host %dx%d minimum %dx%d',
    [Host.Width,Host.Height,Host.Constraints.MinWidth,Host.Constraints.MinHeight]));
  Pump;
  Check(Result.Font.Size=18,'New tab inherits the host font');
  Check((Result.Parent.ClientWidth>=Result.Constraints.MinWidth) and
    (Result.Parent.ClientHeight>=Result.Constraints.MinHeight),Format('Host accommodates measured child minimums: page %dx%d, minimum %dx%d',[Result.Parent.ClientWidth,Result.Parent.ClientHeight,Result.Constraints.MinWidth,Result.Constraints.MinHeight]));
end;

procedure DiscardAll;
begin
 LayoutWatch.Step('discard tournament tabs');
 GuiTestConfirmationResult:=mrNo;
 try Check(Host.PrepareCloseAll and Host.FinishCloseAll,'Discard explicitly closes remaining tournament tabs');
 finally GuiTestConfirmationResult:=0;end;
 Check(Host.Count=0,'Closed host has no hidden tournament sessions');
end;
procedure CheckBackfill(V:TGameVariant);
var Event:array[0..3] of TTournamentDialog;Base,K,N:Integer;Def:TExternalEngineDefinition;
 ChecksList:TCheckListBox;WantedA,WantedB:string;
 procedure MakeEvent(Index,A,B:Integer);
 var Radio:TRadioGroup;N:Integer;
 begin
  Event[Index]:=Host.NewTournament(V);Event[Index].TournamentName:='Backfill '+IntToStr(Index);
  ChecksList:=TCheckListBox(Event[Index].FindComponent('TournamentEngines'));
  WantedA:=Defs[A].IdText;WantedB:=Defs[B].IdText;
  for N:=0 to ChecksList.Items.Count-1 do begin
   Def:=TExternalEngineDefinition(ChecksList.Items.Objects[N]);
   ChecksList.Checked[N]:=(Def.IdText=WantedA) or (Def.IdText=WantedB);
  end;
  for N:=0 to Event[Index].ComponentCount-1 do
   if Event[Index].Components[N] is TRadioGroup then begin
    Radio:=TRadioGroup(Event[Index].Components[N]);Radio.ItemIndex:=1;
   end;
  Button(Event[Index],'Create pairing').Click;
  Check(Grid(Event[Index]).RowCount=3,'Backfill fixture has two colour-reversed games');
  Button(Event[Index],'Play').Click;
 end;
begin
 LayoutWatch.Step('bounded backfill '+V.Name);RegisterEngines(True);
 if V=Chess then Base:=0 else Base:=2;
 for K:=0 to 1 do begin
  Def:=TExternalEngineDefinition.Create;Def.Assign(Defs[Base]);Def.ExePath:=InstallEngineFixture(ExpandFileName(ParamStr(0)),'backfill-'+IntToStr(K));
  if V=Chess then Def.UciId:='Backfill chess '+IntToStr(K)
  else Def.HubId:='Backfill draughts '+IntToStr(K);
  Defs.Add(Def);
 end;
 SaveExternalEngines(EnginesJsonFileName,Defs);
 GuiTestConfirmationResult:=mrYes;
 try
  MakeEvent(0,Base,Base+1);WaitStarted(Event[0]);
  MakeEvent(1,Base+1,4);Pump;
  Check(RunningGame(Event[1])=nil,'Older request waits for the occupied engine');
  MakeEvent(2,4,5);WaitStarted(Event[2]);
  Check(RunningGame(Event[1])=nil,'Backfill does not start the blocked older match');
  Event[2].StopTournament;
  Started:=GetTickCount64;
  repeat Pump;until not Event[2].IsRunning or (GetTickCount64-Started>8000);
  MakeEvent(3,4,5);
  Started:=GetTickCount64;repeat Pump;until GetTickCount64-Started>800;
  Check(RunningGame(Event[3])=nil,'A second shared-key backfill cannot bypass the same waiting turn');
  Event[0].StopTournament;WaitStarted(Event[1]);
  Check(RunningGame(Event[3])=nil,'Older waiter takes priority when its missing engine is released');
 finally GuiTestConfirmationResult:=0;DiscardAll;RegisterEngines(False);end;
end;

begin
 if ParamStr(1)='--peer' then begin
  Chess:=TChessVariant.Create;Draughts:=TDraughtsVariant.Create;
  try Peer;finally Chess.Free;Draughts.Free;end;Halt;
 end;
 RequireDerivedFormResource:=False;Application.Initialize;Application.CaptureExceptions:=False;
 if (ParamStr(1)='--watchdog-bounds-test') or (ParamStr(1)='--watchdog-timeout-test') then begin
  Probe:=TForm.Create(nil);Probe.Name:='WatchdogProbe';ProbePanel:=TPanel.Create(Probe);
  ProbePanel.Name:='LoopingPanel';ProbePanel.Parent:=Probe;Probe.Show;
  if ParamStr(1)='--watchdog-timeout-test' then LayoutWatch:=TGuiLayoutTestWatch.Create(200)
  else LayoutWatch:=TGuiLayoutTestWatch.Create;
  LayoutWatch.Step('deliberate '+ParamStr(1));
  if ParamStr(1)='--watchdog-bounds-test' then
   for I:=0 to 20000 do ProbePanel.Left:=I mod 2
  else repeat Application.ProcessMessages until False;
  Halt(1);
 end;
 LayoutWatch:=TGuiLayoutTestWatch.Create;
 RegisterGame(TChessVariant.Create,ChessGuiProfile);RegisterGame(TDraughtsVariant.Create,DraughtsGuiProfile);
 Chess:=RegisteredGame(0);Draughts:=RegisteredGame(1);RegisterDefaultGameVariant(Chess);
 Directory:=GetTempFileName(GetTempDir,'tabs');DeleteFile(Directory);ForceDirectories(Directory);
 Starts:=TStarts.Create;Starts.Owners:=TList.Create;
 Defs:=TExternalEngineList.Create;L:=TStringList.Create;Decisions:=TDecisions.Create;Main:=nil;
 try
  RegisterEngines(False);CheckPairingRequired(Chess);CheckPairingRequired(Draughts);
  CheckTimeControlRows(Chess);CheckTimeControlRows(Draughts);
  Main:=TMainForm.Create(nil);Main.Show;Pump;
  Button(Main,'Tournament...').Click;Host:=Main.TournamentHost;Check(Host.Count=1,'First open creates one tab');
  {$IFDEF MSWINDOWS}CheckStableWidths(Host.Dialogs[0]);{$ENDIF}
  if ParamStr(1)='--presentation-only' then begin
   CheckHiddenHost;CheckRevealOrder;CheckSwitchPaintOrder;DiscardAll;D:=LargeFontTab;DiscardAll;Host.Font.Size:=10;
  end else if ParamStr(1)='--controls-only' then begin
    Starts.Original:=Host.OnStartGame;RegisterEngines(True);
    CheckRefereeStop(Chess);CheckRefereeStop(Draughts);DiscardAll;
  end else begin
  CheckHiddenHost;CheckRevealOrder;CheckSwitchPaintOrder;
  Starts.Original:=Host.OnStartGame;
  D:=Host.Dialogs[0];CheckTabReady(Host,D);Check(Host.ShowForVariant(Chess)=D,'Reopen selects existing same-game tab');
  Page:=Host.Pages.ActivePage;Identity:=D.TournamentIdentity;
  ChangeGame(D,Draughts);D:=Host.Dialogs[0];
  Check(Host.Visible and D.Visible,'Changing Chess to Draughts keeps tournament visible');
  Check((Host.Count=1) and (Host.Pages.ActivePage=Page) and (D.Variant=Draughts),
    'Native selector replaces settings inside the same tab');
  Check(D.TournamentIdentity<>Identity,'Native game switch receives a fresh identity');
  ChangeGame(D,Chess);D:=Host.Dialogs[0];
  Check(Host.Visible and D.Visible and (D.Variant=Chess),'Reverse native switch keeps tournament visible');
  Check(Host.CloseTournament(D),'An empty tab closes directly');
  D:=Host.NewTournament(Chess);D.TournamentName:='Edited draft';
  GuiTestConfirmationResult:=mrCancel;
  try Check(not Host.CloseTournament(D),'Edited empty settings are protected by Cancel');
  finally GuiTestConfirmationResult:=0;end;
  DiscardAll;
  Root:=Main.ActiveGameTree;NewFour;
  Check((Pos('Waiting for engine ',Grid(Tabs[1]).Cells[TournamentColReason,1])=1) and
    (Pos(Tabs[0].TournamentName,Grid(Tabs[1]).Cells[TournamentColReason,1])>0),
    'Shared chess engine wait identifies engine and owning tournament');
  Started:=GetTickCount64;
  repeat
   Pump;Rejected:=False;for I:=0 to 3 do Rejected:=Rejected or Tabs[I].IsRunning;
  until not Rejected or (GetTickCount64-Started>16000);
  Check(not Rejected,'Shared registrations eventually finish all four tournaments');
  for I:=0 to 3 do Check(Grid(Tabs[I]).Cells[TournamentColResult,1]<>'*','Each tournament receives its own result');
  Check(Main.ActiveGameTree=Root,'Background starts and completions preserve main document');
  DiscardAll;
  CheckFairness(Chess);DiscardAll;CheckFairness(Draughts);DiscardAll;
  CheckFairness(Chess,True);DiscardAll;CheckFairness(Draughts,True);DiscardAll;
  CheckBackfill(Chess);CheckBackfill(Draughts);
  RegisterEngines(True);CheckRefereeStop(Chess);CheckRefereeStop(Draughts);
  NewFour;WaitStarted(Tabs[0]);WaitStarted(Tabs[2]);
  GuiTestConfirmationResult:=mrCancel;
  try Check(not Host.CloseTournament(Tabs[0]),'Cancel retains running tab');finally GuiTestConfirmationResult:=0;end;
  Check((Host.Count=4) and Tabs[0].IsRunning and Tabs[2].IsRunning,'Cancel does not stop either game');
  GuiTestConfirmationResult:=mrYes;GuiTestFileDialogResult:=0;
  try Check(not Host.CloseTournament(Tabs[0]),'Cancelled Save destination leaves tournament running');
  finally GuiTestConfirmationResult:=0;GuiTestFileDialogResult:=-1;end;
  Check(Tabs[0].IsRunning,'File-dialog cancellation sends no stop');
  SetLength(Decisions.Answers,2);Decisions.Answers[0]:=mrNo;Decisions.Answers[1]:=mrCancel;Decisions.Index:=0;
  GuiTestConfirmationOnShow:=@Decisions.Show;
  try Check(not Host.PrepareCloseAll,'Later Cancel abandons every close plan');
  finally GuiTestConfirmationOnShow:=nil;end;
  Check((Decisions.Index=2) and Tabs[0].IsRunning and Tabs[2].IsRunning,'Prepare-all cancellation stops nothing');
  SaveName:=Directory+'/closed.zgt';D:=Tabs[0];Identity:=D.TournamentIdentity;
  GuiTestConfirmationResult:=mrYes;GuiTestFileDialogResult:=1;GuiTestFileName:=SaveName;
  try Check(Host.CloseTournament(D),'Save stops, captures and closes one running tournament');
  finally GuiTestConfirmationResult:=0;GuiTestFileDialogResult:=-1;end;
  Check((Host.Count=3) and Tabs[1].IsRunning and Tabs[2].IsRunning and Tabs[3].IsRunning,
    'Closing one tab keeps the other three schedulers running');
  Before:=Contents(SaveName);Check(Pos('Stopped: tournament closed',Before)>0,'Saved row records explicit close-stop reason');
  Check(Pos('"result":"*"',StringReplace(Before,' ','',[rfReplaceAll]))>0,'Close-stopped result remains unfinished');
  D:=Host.OpenFile(SaveName,Chess);Check(D.TournamentIdentity=Identity,'Reopen retains saved tournament identity');
  with D.EventLogSnapshot do
  try
    Check(Pos('Warning: Game 2 result * - Stopped: tournament closed',AsJSON)>0,
      'Reopening preserves the warning for the game stopped on close');
  finally Free;end;
  Check(Grid(D).Cells[TournamentColResult,1]='1-0','Reopen keeps completed pairing result');
  Check(Host.OpenFile(SaveName,Chess)=D,'Opening same tournament again selects its tab');
  Check(Host.Count=4,'Reopening existing file does not duplicate its tab');
  // Release the shared engine so the saved stopped row can resume.
  GuiTestConfirmationResult:=mrNo;
  try Check(Host.CloseTournament(Tabs[1]),'Other shared tournament can close independently');
  finally GuiTestConfirmationResult:=0;end;
  GuiTestConfirmationResult:=mrYes;try Button(D,'Play').Click;finally GuiTestConfirmationResult:=0;end;
  WaitStarted(D);Check(D.IsRunning,'Only stopped/unplayed row resumes on Play');
  Check(Grid(D).Cells[TournamentColResult,1]='1-0','Resume does not replay a completed pairing');
  DiscardAll;
  RegisterEngines(False);D:=Host.NewTournament(Chess);Configure(D);
  SaveName:=Directory+'/ownership.zgt';D.SaveTournamentToFile(SaveName);Before:=Contents(SaveName);
  Other:=Host.NewTournament(Chess);Configure(Other);Rejected:=False;
  try Other.SaveTournamentToFile(SaveName);except on E:EInvalidOperation do Rejected:=True;end;
  Check(Rejected and (Contents(SaveName)=Before),'Save As rejects another tab file without changing bytes');
  Published:=D.PublicationFileName;Data:=TJSONObject(GetJSON(Before));
  try
   Data.Strings['tournament_id']:='different-id';Data.Strings['pdn_file_name']:=Published;
   L.Text:=Data.AsJSON;L.SaveToFile(Directory+'/conflict.json');
  finally Data.Free;end;
  Rejected:=False;
  try Host.OpenFile(Directory+'/conflict.json',Chess);except on E:EInvalidOperation do Rejected:=True;end;
  Check(Rejected,'A foreign session cannot claim an open publication file');
  D.TournamentName:='Same name';Other.TournamentName:='Same name';Pump;
  Check(Host.Pages.Pages[0].Caption<>Host.Pages.Pages[1].Caption,'Duplicate names have distinct visible labels');
  Page:=Host.Pages.ActivePage;Identity:=Other.TournamentIdentity;
  GuiTestConfirmationResult:=mrCancel;
  try ChangeGame(Other,Draughts);finally GuiTestConfirmationResult:=0;end;
  Check((Host.Count=2) and (Other.Variant=Chess),'Cancelled game switch preserves current tab and pairings');
  GuiTestConfirmationResult:=mrNo;
  try ChangeGame(Other,Draughts);finally GuiTestConfirmationResult:=0;end;
  Other:=Host.Dialogs[1];
  Check((Host.Count=2) and (Host.Pages.ActivePage=Page) and (Other.Variant=Draughts),
    'Game switch updates the same tab, not a new tab');
  Check((Other.TournamentName='Same name') and (Other.TournamentIdentity<>Identity),
    'Game switch keeps the name but gives incompatible data a fresh identity');
  Check(TEdit(Other.FindComponent('TournamentStartingFEN')).Text=Draughts.DefaultStartingFEN,
    'In-place game switch uses target-game defaults');
  Check(D.Variant=Chess,'Switching one tab leaves the other game intact');
  Check(Pos('('+Draughts.Name+')',Page.Caption)>0,
    'Second tournament tab title follows its new game');
  Check(Pos('('+Chess.Name+')',TTabSheet(D.Parent).Caption)>0,
    'Switching a second tab preserves the first tab title');
  Check(Other.SaveFileName='',
    'In-place switch clears the previous tournament storage path');
  Check((ExtractFileExt(Other.PdnFileName)='.pdn') and (Other.SaveFileName<>SaveName),
    'New recovery storage uses the target game publication format');
  Check(TournamentPairingGridIsEmpty(Grid(Other)),
    'In-place switch clears incompatible pairings and results');
  // A failed final Save leaves stopped tabs open and their prior files intact.
  ForceDirectories(Directory+'/directory-target');GuiTestConfirmationResult:=mrYes;
  GuiTestFileDialogResult:=1;GuiTestFileName:=Directory+'/directory-target';
  try Check(not Host.CloseTournament(D),'Failed final Save retains the tab');
  finally GuiTestConfirmationResult:=0;GuiTestFileDialogResult:=-1;end;
  Check(Host.Count=2,'Save failure does not silently discard a tab');
  Check(D.SaveFileName=SaveName,'Failed Save As retains the previous authoritative path');
  Data:=TJSONObject(GetJSON(Contents(SaveName)));
  try Check(Data.Get('tournament_id','')=D.TournamentIdentity,'Existing autosaved state remains readable after failed Save As');
  finally Data.Free;end;
  DiscardAll;
  D:=LargeFontTab;
  Other:=Host.NewTournament(Draughts);Pump;
  Check(Host.ShowForVariant(Chess)=D,'Reopening main game selects its last-used tab');
  D.Close;Pump;
  Check((Host.Count=1) and (Host.Dialogs[0]=Other),'Child close routes through tab removal');
  Host.Pages.OnCloseTabClicked(Host.Pages.ActivePage);Pump;
  Check(Host.Count=0,'Tab X removes its session rather than hiding it');
  Host.Font.Size:=10;
  D:=Host.NewTournament(Chess);D.OnContextRequested(D,Draughts,'');
  Check(Host.Dialogs[0]=D,'A game request keeps its sender alive until the native event returns');
  Check(Host.CloseTournament(D),'A tab with a queued game switch can close safely');Pump;
  Check(Host.Count=0,'A queued switch cannot recreate a closed tab');
  D:=Host.NewTournament(Chess);Configure(D);
  Other:=Host.NewTournament(Draughts);Configure(Other);
  GuiTestConfirmationResult:=mrCancel;CanClose:=True;
  try Main.OnCloseQuery(Main,CanClose);finally GuiTestConfirmationResult:=0;end;
  Check(not CanClose and (Host.Count=2),'Application Close protects all tournament tabs');
  GuiTestConfirmationResult:=mrNo;CanClose:=False;
  try Host.OnCloseQuery(Host,CanClose);finally GuiTestConfirmationResult:=0;end;
  Check(CanClose and (Host.Count=0),'Host Close retires every session after decisions');
  end;
  WriteLn('Tournament tabs checks passed (',Checks,' checks)');
 finally
  GuiTestConfirmationOnShow:=nil;GuiTestConfirmationResult:=0;GuiTestFileDialogResult:=-1;
  Main.Free;LayoutWatch.Free;Defs.Free;L.Free;Decisions.Free;Starts.Owners.Free;Starts.Free;DeleteFile(EnginesJsonFileName);
  RegisterDefaultGameVariant(nil);ClearRegisteredGames;
 end;
end.
