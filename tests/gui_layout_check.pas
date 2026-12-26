program gui_layout_check;
{$mode objfpc}{$H+}
uses {$IFDEF UNIX}cthreads,{$ENDIF} Interfaces,SynEdit,uGuiLayoutTestWatch,Forms,Classes,SysUtils,Controls,StdCtrls,
 Math,ComCtrls,Graphics,ExtCtrls,LCLIntf,LCLType,uGuiLayout,uGuiDialogs,uGamePosition,uChessPosition,
 uDraughtsPosition,uGameGuiProfile,uEngineEditForm,uEnginesDialog,uGameSetupForm,
 uTournamentDialog,uPreferencesForm,uDatabaseForm,uDraughtsPositionSetupForm,uMainForm,
 uPreferences,uManualForm,uPdnOpenDialog,uScoreHistoryForm;
type TErrors=class
  procedure Report(Sender:TObject;E:Exception);
end;
procedure TErrors.Report(Sender:TObject;E:Exception);
begin WriteLn('ERROR: ',E.Message);DumpExceptionBackTrace(Output);Flush(Output);Halt(1);end;
var Checks,Failures:Integer;Errors:TErrors;LayoutWatch:TGuiLayoutTestWatch;
procedure Check(B:Boolean;const Msg:string);
begin Inc(Checks);if not B then begin Inc(Failures);WriteLn('FAIL: ',Msg);end;end;
procedure Pump;
begin LayoutWatch.Step('');Application.ProcessMessages;end;
procedure Inspect(C:TWinControl;Root:TForm);
var I,J:Integer;Child:TControl;W,H:Integer;Path:string;Choice:TComboBox;
begin
 if (C=Root) and (Root is TPreferencesForm) then begin
  Child:=TControl(Root.FindComponent('PreferencesApply'));
  Check((Root.DefaultControl is TDialogCommitButton) and (Root.CancelControl is TDialogCommitButton)
    and (Child is TDialogCommitButton),'Preferences uses standard dialog buttons');
  Check((Root.DefaultControl.Width=Root.CancelControl.Width) and (Child.Width=Root.CancelControl.Width),
    'Preferences OK, Cancel and Apply have equal widths');
 end;
 for I:=0 to C.ControlCount-1 do begin
  Child:=C.Controls[I];if not Child.Visible then Continue;
  Path:=Root.Caption+' font='+IntToStr(Root.Font.Size)+' size='+IntToStr(Root.Width)+'x'+IntToStr(Root.Height)+'/'+C.ClassName+'/'+Child.ClassName+':'+Child.Name;
  if (Child is TGuiLayoutPanel) or ((C is TPreferencesForm) and (Child is TPanel) and (Child.Align=alBottom)) then
    Check((TPanel(Child).Color=clForm) and not TPanel(Child).ParentBackground,Path+' form background');
  if (Child is TDialogCommitButton) and (C.Align=alBottom) then begin
   Check(Child.Align=alRight,Path+' anchored at right');
   if (Child.Name='PreferencesApply') or ((Child=Root.CancelControl) and not (Root is TPreferencesForm)) then
     Check(Child.Left+Child.Width=C.ClientWidth,Path+' flush right');
   if Child=Root.DefaultControl then
     Check((Child.Left+Child.Width+Child.BorderSpacing.Left=Root.CancelControl.Left),Path+' adjacent OK and Cancel');
  end;
  if Child is TFlowPanel then
    Check((TFlowPanel(Child).Color=clForm) and not TFlowPanel(Child).ParentBackground,Path+' flow background');
  if not (C is TScrollBox) and not (C is TPageControl) then begin
   Check((Child.Left>=-2) and (Child.Top>=-2) and
    (Child.Left+Child.Width<=C.ClientWidth+2) and
    (Child.Top+Child.Height<=C.ClientHeight+2),Path+' bounds '+
    IntToStr(Child.Left)+','+IntToStr(Child.Top)+','+IntToStr(Child.Width)+','+IntToStr(Child.Height)+
    ' parent '+IntToStr(C.ClientWidth)+','+IntToStr(C.ClientHeight));
  end;
  if (Child is TLabel) and not TLabel(Child).WordWrap then begin
   W:=MeasureGuiText(TLabel(Child).Caption,Child.Font).cx;
   H:=MeasureGuiText(TLabel(Child).Caption,Child.Font).cy;
   Check((W<=Child.Width+2) and (H<=Child.Height+2),Path+' text clipped '+TLabel(Child).Caption+' width='+IntToStr(Child.Width)+' required='+IntToStr(W)+' min='+IntToStr(Child.Constraints.MinWidth)+' max='+IntToStr(Child.Constraints.MaxWidth));
  end;
  if Child.Name='EngineUsageStatusBar' then begin
   Check((Child is TStatusBar) and (Child.Top+Child.Height=C.ClientHeight) and
    (Child.BorderSpacing.Bottom=0),Path+' native status bar has no external bottom gap');
   Check(Child.Height>=MeasureGuiText(TStatusBar(Child).SimpleText,Child.Font).cy,
    Path+' status bar text fits the active font');
   {$IFDEF LCLGTK2}
   Check(Child.Height<=MeasureGuiText(TStatusBar(Child).SimpleText,Child.Font).cy+
     2*GetSystemMetrics(SM_CYEDGE),
    Path+' GTK status bar uses its measured height without a theme-sized blank strip');
   {$ENDIF}
  end;
  if Child is TGuiNumberEdit then begin
   W:=MeasureGuiText(TGuiNumberEdit(Child).WidthSample,Child.Font).cx;
   Check((Child.Width>=W) and
    (Child.Width<=W+Max(8,MeasureGuiText('M',Child.Font).cx)+2),Path+' numeric width follows sample and font');
   Check((Child.Constraints.MaxWidth>0) and (TEdit(Child).MaxLength=0),
    Path+' numeric presentation is bounded without truncating accepted input');
  end;
  if (Child.Name='LogFontSize0') or (Child.Name='LogFontSize1') then begin
   W:=MeasureGuiText('<System size>',Child.Font).cx+MeasureGuiText('Ag',Child.Font).cy;
   Check(Child.Width>=W+MeasureGuiText('M',Child.Font).cx,Path+' fits system size plus dropdown arrow');
  end;
  if Child.Name='TournamentStartingFEN' then begin
   W:=MeasureGuiText(TEdit(Child).Text,Child.Font).cx+MeasureGuiText('MM',Child.Font).cx;
   Check(Child.Width>=W,Path+' complete starting FEN plus margin');
   Choice:=TComboBox(Root.FindComponent('TournamentVariant'));
   if Choice<>nil then begin
    Check(Choice.Parent=TControl(Root.FindComponent('TournamentName')).Parent,Path+' game chooser shares tournament-name row');
    Check(TControl(Root.FindComponent('TournamentNameLabel')).Left>=Choice.Left+Choice.Width,
     Path+' game chooser precedes tournament name');
    Check(Choice.Parent.Top<Child.Parent.Top,Path+' name row precedes FEN and ballot row');
    Check(TControl(Root.FindComponent('TournamentBallotFile')).Parent=Child.Parent,Path+' FEN and ballot path share a row');
    W:=0;for J:=0 to Choice.Items.Count-1 do W:=Max(W,MeasureGuiText(Choice.Items[J],Choice.Font).cx);
    Inc(W,MeasureGuiText('Ag',Choice.Font).cy+MeasureGuiText('MM',Choice.Font).cx);
    Check(Choice.Width<=W+2,Path+' chooser width is measured to its values: '+IntToStr(Choice.Width)+' expected '+IntToStr(W));
    Check(Child.Parent.Parent.Width>=Root.ClientWidth-32,Path+' full-width settings rows');
   end else Check(Child.Parent.Width>=Root.ClientWidth-32,Path+' full-width settings rows');
  end;
  if (C is TRadioGroup) and (Child is TRadioButton) then begin
   Child.GetPreferredSize(W,H,True);
   Check(Child.Height>=H,Path+' native radio button height');
   for J:=0 to I-1 do if C.Controls[J].Visible and (C.Controls[J] is TRadioButton) then
    Check((Child.Top>=C.Controls[J].Top+C.Controls[J].Height) or
      (C.Controls[J].Top>=Child.Top+Child.Height) or
      (Child.Left>=C.Controls[J].Left+C.Controls[J].Width) or
      (C.Controls[J].Left>=Child.Left+Child.Width),Path+' radio buttons do not overlap');
  end;
  if Child is TWinControl then Inspect(TWinControl(Child),Root);
 end;
end;
procedure CheckClocks;
var F:TForm;Clock:TGameClockDisplay;First,Next:TBitmap;X,Y,LeftInk,RightChanges,LeftChanges:Integer;
begin
 F:=TForm.CreateNew(nil);
 try
  F.SetBounds(0,0,480,48);
  Clock:=TGameClockDisplay.Create(F);Clock.Parent:=F;Clock.Align:=alClient;
  Clock.Font.Name:='Inter';Clock.Font.Size:=10;
  Clock.Display('Human','00:04:59','00:00:09');F.Show;Pump;
  Check(Clock.Caption='Human: 00:04:59'+LineEnding+'Used: 00:00:09','Two-line game clock');
  First:=F.GetFormImage;
  try
   Clock.Display('Human','00:04:59','00:00:10');Pump;
   Next:=F.GetFormImage;
   try
    LeftInk:=0;LeftChanges:=0;RightChanges:=0;
    for Y:=0 to First.Height-1 do for X:=0 to First.Width-1 do begin
     if (X<First.Width div 2) and (First.Canvas.Pixels[X,Y]<>First.Canvas.Pixels[0,0]) then Inc(LeftInk);
     if First.Canvas.Pixels[X,Y]<>Next.Canvas.Pixels[X,Y] then
       if (X<First.Width div 2) or (Y<First.Height div 2) then Inc(LeftChanges) else Inc(RightChanges);
    end;
    Check((LeftInk>0) and (LeftChanges=0) and (RightChanges>0),'Clock name and remaining time stay fixed while used time changes');
   finally Next.Free;end;
  finally First.Free;end;
 finally F.Free;end;
end;
procedure Test(F:TForm);
var Size,I,Mode,Tab:Integer;Pages:TPageControl;Img:TBitmap;Png:TPortableNetworkGraphic;
begin
 try
  if F is TPreferencesForm then TPreferencesForm(F).StartEdit(DefaultGuiPreferences);
  LayoutWatch.Step('layout matrix '+F.ClassName);
  WriteLn('Testing ',F.ClassName);Flush(Output);
  F.Show;for I:=1 to 10 do begin Pump;Sleep(5);end;
  if (F is TGameSetupForm) or (F is TPositionSetupForm) or (F is TEngineEditForm) then begin
   Check((F.DefaultControl is TButton) and (F.DefaultControl.Caption='OK'),F.ClassName+' Enter accepts');
   Check((F.CancelControl is TButton) and (F.CancelControl.Caption='Cancel'),F.ClassName+' Escape cancels');
   if Assigned(F.DefaultControl) and Assigned(F.CancelControl) then begin
    Check(F.DefaultControl.Width=F.CancelControl.Width,F.ClassName+' equal commit button widths');
    Check((F.DefaultControl.Parent=F.CancelControl.Parent) and
      (F.DefaultControl.Left+F.DefaultControl.Width<F.CancelControl.Left),F.ClassName+' OK before Cancel');
    Check(F.CancelControl.Left+F.CancelControl.Width>=F.CancelControl.Parent.ClientWidth-12,F.ClassName+' right aligned');
   end;
  end;
  if F is TTournamentDialog then begin
   Inspect(F,F);
   with TSynEdit(F.FindComponent('TournamentEventLog')) do begin
     Check(Visible and (Height>0),'Tournament log visible by default');
     Check(Font.Size=UiFontPointSize(F.Font),'Tournament log uses native UI size');
     Tab:=Parent.Height;
     TSplitter(F.FindComponent('TournamentLogSplitter')).MoveSplitter(-20);Pump;
     Check(Parent.Height>Tab,'Divider enlarges log');
     Check(F.FindComponent('TournamentLogToggle')=nil,'Tournament log always shown');
     Check(TSplitter(F.FindComponent('TournamentLogSplitter')).ResizeControl=Parent,'Divider remains attached to log');
   end;
   Inspect(F,F);
   if ParamStr(2)='--images' then begin
    Img:=F.GetFormImage;Png:=TPortableNetworkGraphic.Create;
    try Png.Assign(Img);Png.SaveToFile('/tmp/tournament-layout-initial.png');finally Png.Free;Img.Free;end;
   end;
  end;
  if F is TMainForm then begin
   // Fresh application fonts: keep laptop acceptance separate from font/DPI stress.
   for I:=0 to 1 do begin
    TMainForm(F).SelectGameVariant(RegisteredGame(I));
    Pump;F.SetBounds(0,0,1000,650);Pump;
    WriteLn('U26 default ',RegisteredGame(I).Name,': system_font=',Screen.SystemFont.Name,' system_size=',Screen.SystemFont.Size,
     ' form_font=',F.Font.Name,' size=',F.Font.Size,
     ' height=',F.Height,' minimum=',F.Constraints.MinHeight);Flush(Output);
    Check(TSynEdit(F.FindComponent('GameLogMemo')).Font.Size=UiFontPointSize(F.Font),'Game log uses native UI size');
    Check(F.Height<=700,'U26 default-font main window fits laptop work-area height');
    Check(F.Width<=1366,'U26 default-font main window fits laptop work-area width');
    Inspect(F,F);
   end;
  end;
  if GetEnvironmentVariable('ZGUI_LAYOUT_TEST_FONT')<>'' then F.Font.Name:=GetEnvironmentVariable('ZGUI_LAYOUT_TEST_FONT');
  for Size:=0 to 2 do begin
   if Size=1 then F.Font.Size:=16 else F.Font.Size:=10;
   F.Width:=Max(F.Constraints.MinWidth,1000);F.Height:=Max(F.Constraints.MinHeight,800);
   for I:=1 to 10 do begin Pump;Sleep(5);end;
   if F is TTournamentDialog then
     Check(TSynEdit(F.FindComponent('TournamentEventLog')).Font.Size=F.Font.Size,'Tournament log follows changed font');
   if F is TMainForm then
     Check(TSynEdit(F.FindComponent('GameLogMemo')).Font.Size=F.Font.Size,'Game log follows changed font');
   for Mode:=0 to 3 do begin
    case Mode of
     0:begin F.Width:=F.Constraints.MinWidth;F.Height:=F.Constraints.MinHeight;end;
     1:begin F.Width:=Max(1000,F.Constraints.MinWidth);F.Height:=Max(800,F.Constraints.MinHeight);end;
     2:begin F.Width:=Max(1500,F.Constraints.MinWidth);F.Height:=Max(950,F.Constraints.MinHeight);end;
     3:F.WindowState:=wsMaximized;
    end;
    for I:=1 to 5 do begin Pump;Sleep(5);end;
    Inspect(F,F);
    if F is TPreferencesForm then
      for I:=0 to F.ComponentCount-1 do if F.Components[I] is TPageControl then begin
       Pages:=TPageControl(F.Components[I]);
       for Tab:=0 to Pages.PageCount-1 do begin
        Pages.ActivePageIndex:=Tab;Pump;Inspect(F,F);
       end;
      end;
    if Mode=3 then F.WindowState:=wsNormal;
   end;
   if (ParamStr(1)='--images') or (ParamStr(2)='--images') then begin
    // Let the native window finish restoring from maximized before capturing it.
    for I:=1 to 5 do begin Pump;Sleep(5);end;
    Img:=F.GetFormImage;Png:=TPortableNetworkGraphic.Create;
    try Png.Assign(Img);Png.SaveToFile('/tmp/layout-'+F.ClassName+'-'+IntToStr(Size)+'.png');finally Png.Free;Img.Free;end;
   end;
  end;
  if F is TTournamentDialog then begin
   TEdit(F.FindComponent('TournamentStartingFEN')).Text:=
     TEdit(F.FindComponent('TournamentStartingFEN')).Text+' 12345678901234567890';
   for I:=1 to 10 do begin Pump;Sleep(5);end;
   Inspect(F,F);
  end;
  F.AutoAdjustLayout(lapAutoAdjustForDPI,96,144,F.Width,Round(F.Width*1.5));
  for I:=1 to 10 do begin Pump;Sleep(5);end;Inspect(F,F);
  F.AutoAdjustLayout(lapAutoAdjustForDPI,144,96,F.Width,Round(F.Width/1.5));
  for I:=1 to 10 do begin Pump;Sleep(5);end;Inspect(F,F);
 finally F.Free;end;
end;
var Chess,Draughts:TGameVariant;I:Integer;
begin
 LayoutWatch:=TGuiLayoutTestWatch.Create;Errors:=TErrors.Create;Application.OnException:=@Errors.Report;
 RequireDerivedFormResource:=False;Application.Initialize;Application.CaptureExceptions:=False;
 Chess:=TChessVariant.Create;Draughts:=TDraughtsVariant.Create;
 RegisterGame(Chess,ChessGuiProfile);RegisterGame(Draughts,DraughtsGuiProfile);RegisterDefaultGameVariant(Chess);
 try
  CheckClocks;
  if ParamStr(1)='--main-only' then Test(TMainForm.Create(nil))
  else if ParamStr(1)='--tournament-only' then Test(TTournamentDialog.Create(nil,Chess)) else begin
  Test(TGameSetupForm.Create(nil,Chess));
  Test(TEngineEditForm.Create(nil,Draughts));
  Test(TEngineEditForm.Create(nil,Chess));
  Test(TPreferencesForm.Create(nil));
  Test(TEnginesDialog.Create(nil,Chess));
  Test(TTournamentDialog.Create(nil,Chess));
  Test(TTournamentDialog.Create(nil,Draughts));
  Test(TDatabaseForm.Create(nil,Chess));
  Test(TDatabaseForm.Create(nil,Draughts));
  Test(TPositionSetupForm.Create(nil,Chess));
  Test(TPositionSetupForm.Create(nil,Draughts));
  Test(TManualForm.Create(nil));Test(TPdnOpenDialog.Create(nil));
  Test(TScoreHistoryForm.Create(nil));
  Test(TGameSetupForm.Create(nil,Draughts));
  Test(TMainForm.Create(nil));
  end;
 finally RegisterDefaultGameVariant(nil);ClearRegisteredGames;Application.OnException:=nil;Errors.Free;LayoutWatch.Free;end;
 WriteLn('Layout checks: ',Checks,' checks, ',Failures,' failures');
 if Failures>0 then Halt(1);
end.
