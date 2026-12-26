program game_preferences_check;
{$mode objfpc}{$H+}
uses {$IFDEF UNIX}cthreads,cwstring,{$ENDIF} Interfaces,Forms,Classes,SysUtils,
  Spin,uPlatformProcess,Controls,StdCtrls,Graphics,Dialogs,Menus,FPJSON,JSONParser,
  uPreferences,uPreferencesForm,uNotationStyles,uGuiDialogs,uMainForm,uGameBoardControl,
  uGameGuiProfile,uChessPosition,uDraughtsPosition,uGamePosition;
type
  TReceiver=class
    Count:Integer;
    procedure Accepted(Sender:TObject;const Edits:TGamePreferencesEdits);
  end;
procedure TReceiver.Accepted(Sender:TObject;const Edits:TGamePreferencesEdits);
begin Inc(Count,Length(Edits));SaveGamePreferences(Edits);end;
procedure Check(B:Boolean;const Msg:string);
begin if not B then raise Exception.Create(Msg);end;
function Menu(Main:TMainForm;const Caption:string):TMenuItem;
var I:Integer;
begin
  for I:=0 to Main.ComponentCount-1 do if Main.Components[I] is TMenuItem then
    if TMenuItem(Main.Components[I]).Caption=Caption then Exit(TMenuItem(Main.Components[I]));
  raise Exception.Create('Missing menu '+Caption);
end;
var D:TPreferencesForm;R:TReceiver;Edits:TGamePreferencesEdits;
  A,B,Legacy:TGuiPreferences;Lines:TStringList;Data:TJSONData;
  OKButton,CancelButton,ApplyButton:TButton;Selector:TComboBox;Bold:TCheckBox;Main:TMainForm;Popout:TGameBoardControl;I,J:Integer;Chess,Draughts:TGameVariant;
begin
  RequireDerivedFormResource:=False;Application.Initialize;Application.CaptureExceptions:=False;
  Chess:=TChessVariant.Create;Draughts:=TDraughtsVariant.Create;
  RegisterGame(Chess,ChessGuiProfile);RegisterGame(Draughts,DraughtsGuiProfile);RegisterDefaultGameVariant(Chess);
  Lines:=TStringList.Create;D:=nil;R:=nil;Main:=nil;
  try
    Lines.Text:='{"notation_font_name":"Courier New","notation_font_size":13,"main_board_light":"#123456","custom":17,"last_game":"chess"}';
    Lines.SaveToFile(PreferencesJsonFileName);
    Check(LoadInstanceBudgetMiB=1024,'Default instance budget for legacy preferences');
    SaveInstanceBudgetMiB(1536);
    LoadGuiPreferences(Legacy);
    A:=Legacy;A.NotationFontSize:=19;A.MainBoardLightColor:=clRed;
    A.ScoreHistoryColors[shcSelectedPly]:=clGreen;A.EvaluationMaxScore:=7;
    A.LogColors[lcOrchestrator]:=clPurple;A.LogColors[lcWarning]:=clOlive;
    SaveGuiPreferences(A,'chess');LoadGuiPreferences(B,'draughts');
    Check(LoadInstanceBudgetMiB=1536,'Game preferences preserve the shared copy budget');
    Check(SameGuiPreferences(B,Legacy),'Root-only fallback remains unchanged for draughts');
    LoadGuiPreferences(B,'chess');Check(SameGuiPreferences(A,B),'All appearance fields round trip');
    Lines.LoadFromFile(PreferencesJsonFileName);Data:=GetJSON(Lines.Text);
    try
      Check(TJSONObject(Data).Get('custom',0)=17,'Unknown root key retained');
      Check(TJSONObject(Data).Get('notation_font_size',0)=13,'Legacy font retained');
      Check(TJSONObject(Data).Get('last_game','')='chess','Last game retained');
    finally Data.Free;end;
    SetLength(Edits,2);Edits[0].GameId:='chess';Edits[0].Preferences:=A;
    Edits[1].GameId:='draughts';Edits[1].Preferences:=Legacy;
    R:=TReceiver.Create;D:=TPreferencesForm.Create(nil);D.OnGamesAccepted:=@R.Accepted;
    D.StartGameEdits(Edits,'chess');D.Show;Application.ProcessMessages;
    OKButton:=TButton(D.FindComponent('PreferencesOK'));
    CancelButton:=TButton(D.FindComponent('PreferencesCancel'));
    ApplyButton:=TButton(D.FindComponent('PreferencesApply'));
    Check(OKButton.Default and CancelButton.Cancel and not ApplyButton.Enabled,'Default, escape and clean state');
    Check((OKButton.Left<CancelButton.Left) and (CancelButton.Left<ApplyButton.Left),'OK, Cancel, Apply order');
    Selector:=TComboBox(D.FindComponent('PreferencesGameSelector'));
    Check(TComboBox(D.FindComponent('NotationFontSize')).Text='19 pt','Custom notation size displayed');
    TComboBox(D.FindComponent('NotationFontSize')).ItemIndex:=0;
    TComboBox(D.FindComponent('LogFontSize0')).Text:='17 pt';
    Bold:=TCheckBox(D.FindComponent('NotationBold0'));Bold.Checked:=not Bold.Checked;
    Selector.ItemIndex:=1;Selector.OnChange(Selector);
    Bold.Checked:=not Bold.Checked;
    Check(TComboBox(D.FindComponent('NotationFontSize')).Text='13 pt','Draughts keeps its saved size');
    TComboBox(D.FindComponent('LogFontSize1')).Text:='19';
    Selector.ItemIndex:=0;Selector.OnChange(Selector);
    Check(Bold.Checked<>A.NotationStyles[TNotationStyle(0)].Bold,'Chess draft survives section changes');
    TButton(D.FindComponent('PreferencesApply')).Click;
    Check(R.Count=2,'One Apply accepts both changed sections');
    Check(D.Visible and not ApplyButton.Enabled,'Apply stays open and resets dirty state');
    Bold.Checked:=not Bold.Checked;
    Check(ApplyButton.Enabled,'Edit enables Apply');
    Bold.Checked:=not Bold.Checked;
    Check(not ApplyButton.Enabled,'Undo disables Apply');
    LoadGuiPreferences(A,'chess');LoadGuiPreferences(B,'draughts');
    Check((A.NotationFontSize=0) and (B.NotationFontSize=13),'System size is independent per game');
    Check((A.LogFonts[lkGame].Size=17) and (A.LogFonts[lkTournament].Size=0) and
      (B.LogFonts[lkGame].Size=0) and (B.LogFonts[lkTournament].Size=19),'Independent sizes survive game switches and save');
    Check(A.NotationStyles[TNotationStyle(0)].Bold<>Edits[0].Preferences.NotationStyles[TNotationStyle(0)].Bold,'Chess draft saved');
    Check(B.NotationStyles[TNotationStyle(0)].Bold<>Edits[1].Preferences.NotationStyles[TNotationStyle(0)].Bold,'Draughts draft saved');
    Bold.Checked:=not Bold.Checked;Selector.ItemIndex:=1;Selector.OnChange(Selector);
    TButton(D.FindComponent('PreferencesDefaults')).Click;
    GuiTestConfirmationResult:=mrCancel;D.Close;
    Check(D.Visible,'Close Cancel retains draft window');
    Selector.ItemIndex:=0;Selector.OnChange(Selector);
    Check(Bold.Checked<>A.NotationStyles[TNotationStyle(0)].Bold,'Close Cancel retains other draft');
    CancelButton.Click;Check(not D.Visible,'Cancel discards edits without a second prompt');
    LoadGuiPreferences(Legacy,'chess');Check(SameGuiPreferences(A,Legacy),'Discard does not save');
    FreeAndNil(D);
    // Exact U22: open in chess, switch main window to draughts, then Save.
    Main:=TMainForm.Create(nil);Main.Show;Application.ProcessMessages;
    Main.SelectGameVariant(Chess);Menu(Main,'&Preferences...').Click;
    for I:=0 to Main.ComponentCount-1 do
      if Main.Components[I] is TPreferencesForm then D:=TPreferencesForm(Main.Components[I]);
    Check(D<>nil,'Main window owns preferences editor');
    Check(D.BufferKiB=16,'Default diagnostics capacity');
    TSpinEdit(D.FindComponent('EngineDiagnosticKiB')).Value:=32;
    TButton(D.FindComponent('PreferencesApply')).Click;
    Check((DiagnosticKiB=32) and (LoadDiagnosticKiB=32),'Buffer alone can be saved');
    TSpinEdit(D.FindComponent('EngineDiagnosticKiB')).Value:=1;
    GuiTestConfirmationResult:=mrYes;D.Close;
    Menu(Main,'&Preferences...').Click;
    Check(D.BufferKiB=32,'Discard restores shared diagnostic limit');
    Bold:=TCheckBox(D.FindComponent('NotationBold0'));Bold.Checked:=not Bold.Checked;
    Main.SelectGameVariant(Draughts);
    TButton(D.FindComponent('PreferencesApply')).Click;
    LoadGuiPreferences(Legacy,'draughts');Check(SameGuiPreferences(B,Legacy),'U22 leaves draughts preferences unchanged');
    LoadGuiPreferences(Legacy,'chess');Check(Legacy.NotationStyles[TNotationStyle(0)].Bold<>A.NotationStyles[TNotationStyle(0)].Bold,'U22 saves explicit chess layer');
    // A visible chess popout must retain its old theme while chess is inactive.
    Main.SelectGameVariant(Chess);Menu(Main,'Pop out mini-board').Click;
    Popout:=nil;
    for I:=0 to Main.ComponentCount-1 do if Main.Components[I] is TForm then
      if TForm(Main.Components[I]).Caption='Mini-board' then
        for J:=0 to TForm(Main.Components[I]).ComponentCount-1 do
          if TForm(Main.Components[I]).Components[J] is TGameBoardControl then
            Popout:=TGameBoardControl(TForm(Main.Components[I]).Components[J]);
    Check(Popout<>nil,'Chess popout created');
    Check(Popout.BoardLightColor=clRed,'Chess popout starts with chess colour');
    TButton(D.FindComponent('PreferencesDefaults')).Click;
    Main.SelectGameVariant(Draughts);
    Check(TButton(D.FindComponent('PreferencesApply')).Enabled,'Defaults enables Apply');
    TButton(D.FindComponent('PreferencesOK')).Click;
    Check(not D.Visible,'OK saves and closes');
    Check(Popout.BoardLightColor=clRed,'Inactive chess popout is not repainted on Save');
    Check(TGameBoardControl(Main.FindComponent('MainBoard')).BoardLightColor=B.MainBoardLightColor,
      'Saving chess defaults preserves active draughts board');
    Main.SelectGameVariant(Chess);
    Check(Popout.BoardLightColor=DefaultGuiPreferences.MainBoardLightColor,
      'Chess popout adopts saved defaults on activation');
    D:=nil;FreeAndNil(Main);
    WriteLn('PASS: separate game preferences, migration, drafts, close and U22');
  finally D.Free;Main.Free;R.Free;Lines.Free;RegisterDefaultGameVariant(nil);ClearRegisteredGames;end;
end.
