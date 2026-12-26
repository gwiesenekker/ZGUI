unit uPreferencesForm;

{$mode objfpc}{$H+}

interface

uses
  Spin, uGuiLayout, Classes, ComCtrls, Controls, Dialogs, ExtCtrls, Forms, Graphics, StdCtrls,
  uPreferences, uNotationStyles;

const ScoreColorBase = 9 + Ord(High(TNotationStyle));
      LogColorBase=ScoreColorBase+Ord(High(TScoreHistoryColor))+1;
      LogColorCaption:array[TLogColor] of string=('Orchestrator','Runner','Engine','Info','Warning','Error');
type
  TPreferencesAcceptedEvent = procedure(Sender: TObject;
    const APreferences: TGuiPreferences) of object;

  TGamePreferencesAcceptedEvent = procedure(Sender:TObject;
    const Edits:TGamePreferencesEdits) of object;

  TPreferencesForm = class(TGuiLayoutForm)
  private
    FBufferEdit:TSpinEdit;
    FOriginalBuffer:Integer;
    FGameSelector:TComboBox;
    FDefaultsButton,FApplyButton:TButton;
    FLoading,FButtonClose:Boolean;
    FOriginalSingle:TGuiPreferences;
    FGameDrafts,FOriginals:TGamePreferencesEdits;
    FSelectedGame:Integer;
    FOnGamesAccepted:TGamePreferencesAcceptedEvent;
    FColorDialog: TColorDialog;
    FFontDialog: TFontDialog;
    FNotationFontLabel: TLabel;
    FNotationSize:TComboBox;
    FLogSizes:array[TLogKind] of TComboBox;
    FLogFontLabels:array[TLogKind] of TLabel;
    FEvaluationMaxEdit: TEdit;
    FEvaluationScaleGroup: TRadioGroup;
    FOnAccepted: TPreferencesAcceptedEvent;
    FPreferences: TGuiPreferences;
    FSwatches: array[0..LogColorBase+Ord(High(TLogColor))] of TPanel;
    FNotationBold, FNotationItalic: array[TNotationStyle] of TCheckBox;
    FNotationSamples: array[TNotationStyle] of TLabel;
    procedure EditChanged(Sender:TObject);
    procedure LoadControls(const Values:TGuiPreferences);
    function CaptureDraft(ReportError:Boolean=True):Boolean;
    function ReadFontSize(Choice:TComboBox;var Size:Integer;ReportError:Boolean):Boolean;
    procedure UpdateLogFont(K:TLogKind);
    procedure GameChanged(Sender:TObject);
    procedure CloseQueryHandler(Sender:TObject;var CanClose:Boolean);
    function HasUnsavedChanges:Boolean;
    procedure ChooseLogFontClick(Sender:TObject);
    procedure ChooseNotationFontClick(Sender: TObject);
    procedure UpdateNotationFontLabel;
    procedure AddNotationRow(AParent: TWinControl; AStyle: TNotationStyle; ATop: Integer);
    procedure NotationChanged(Sender: TObject);
    procedure UpdateNotationSamples;
    procedure AddColorRow(AParent: TWinControl; const ACaption: string;
      AIndex: Integer; ATop: Integer);
    procedure ApplyClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure ChooseColorClick(Sender: TObject);
    function ColorByIndex(AIndex: Integer): TColor;
    procedure DefaultsClick(Sender: TObject);
    procedure SetColorByIndex(AIndex: Integer; AColor: TColor);
    procedure UpdateSwatches;
  protected
    procedure MeasureLayout;override;
    function SelectColor(var AColor:TColor):Boolean; virtual;
    function SelectNotationFont(AFont: TFont): Boolean; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    procedure StartEdit(const APreferences: TGuiPreferences);
    procedure StartGameEdits(const Edits:TGamePreferencesEdits;const ActiveGameId:string);
    function BufferKiB:Integer;
    property OnGamesAccepted:TGamePreferencesAcceptedEvent read FOnGamesAccepted write FOnGamesAccepted;
    property OnAccepted: TPreferencesAcceptedEvent read FOnAccepted
      write FOnAccepted;
  end;

implementation

uses
  SysUtils, Math, uGuiDialogs,uPlatformProcess;

const
  SystemSize='<System size>';
  PointSizes:array[0..15] of Integer=(8,9,10,11,12,13,14,15,16,18,20,22,24,28,32,36);

type
  TColorSwatchPanel=class(TPanel)
  protected
    procedure CalculatePreferredSize(var PreferredWidth,PreferredHeight:Integer;
      WithThemeSpace:Boolean); override;
  end;

procedure TColorSwatchPanel.CalculatePreferredSize(var PreferredWidth,PreferredHeight:Integer;
  WithThemeSpace:Boolean);
begin
  // A blank colour sample has content even though it has no caption/children.
  PreferredWidth:=MeasureGuiText('MMM',Font).cx+8;
  PreferredHeight:=MeasureGuiText('Ag',Font).cy+8;
end;

function ScoreColorCaption(C:TScoreHistoryColor):string;
const Names:array[TScoreHistoryColor] of string=(
 'Engine: zero or positive','Engine: negative','Annotator: zero or positive',
 'Annotator: negative','Engine: no score','Annotator: no score',
 'Neither score available','Selected move');
begin Result:=Names[C];end;

function TPreferencesForm.SelectColor(var AColor:TColor):Boolean;
begin
  FColorDialog.Color:=AColor;Result:=FColorDialog.Execute;
  if Result then AColor:=FColorDialog.Color;
end;

constructor TPreferencesForm.Create(AOwner: TComponent);
var
  LOkButton: TButton;
  LButtonPanel: TPanel;
  LCancelButton: TButton;
  LDefaultsButton: TButton;
  LGroup: TGroupBox;
  LPageControl: TPageControl;
  LTab: TTabSheet;
  LFontButton: TButton;
  SizeLabel:TLabel;
  LDescription:TLabel;LMaxLabel:TLabel;FontRow:TPanel;
  S: TNotationStyle;
  C: TScoreHistoryColor;Role:TLogColor;Kind:TLogKind;
  function NewSizeChoice(Host:TWinControl;const ControlName:string):TComboBox;
  var Pt:Integer;
  begin
    SizeLabel:=TLabel.Create(Self);SizeLabel.Parent:=Host;SizeLabel.Caption:='Size';
    Result:=TComboBox.Create(Self);
    Result.Parent:=Host;
    Result.Name:=ControlName;
    Result.Style:=csDropDown;
    Result.Items.Add(SystemSize);
    for Pt in PointSizes do Result.Items.Add(IntToStr(Pt)+' pt');
    Result.ItemIndex:=0;
    Result.OnChange:=@EditChanged;
    Result.OnSelect:=@EditChanged;
    SizeLabel.FocusControl:=Result;
  end;
begin
  inherited Create(AOwner);
  Caption := 'Preferences';
  FSelectedGame:=-1;
  OnCloseQuery:=@CloseQueryHandler;
  Position := poDesigned;
  BorderStyle := bsSizeable;
  Width := 520;
  Height := 647;
  Constraints.MinWidth := 520;
  Constraints.MinHeight := 587;

  FColorDialog := TColorDialog.Create(Self);
  FFontDialog := TFontDialog.Create(Self);
  FFontDialog.Options := [fdNoStyleSel];

  FGameSelector:=TComboBox.Create(Self);
  FGameSelector.Parent:=Self;FGameSelector.Align:=alTop;
  FGameSelector.Style:=csDropDownList;FGameSelector.Name:='PreferencesGameSelector';
  FGameSelector.BorderSpacing.Around:=8;
  FGameSelector.OnChange:=@GameChanged;FGameSelector.Visible:=False;
  FGameSelector.Constraints.MinHeight:=MeasureGuiText('Chess Draughts',Font).cy+12;
  Constraints.MinWidth:=Max(Constraints.MinWidth,MeasureGuiText('Draughts defaults',Font).cx+360);

  LPageControl := TPageControl.Create(Self);
  LPageControl.Parent := Self;
  LPageControl.Align := alClient;
  LPageControl.BorderSpacing.Around := 8;

  LTab := TTabSheet.Create(Self);
  LTab.PageControl := LPageControl;
  LTab.Caption := 'Appearance';

  LGroup := TGroupBox.Create(Self);
  LGroup.Parent := LTab;
  LGroup.Align := alTop;
  LGroup.Height := 184;
  LGroup.BorderSpacing.Around := 8;
  LGroup.Caption := 'Board colours';
  AddColorRow(LGroup, 'Main board light', 0, 30);
  AddColorRow(LGroup, 'Main board dark', 1, 66);
  AddColorRow(LGroup, 'Analysis board light', 2, 102);
  AddColorRow(LGroup, 'Analysis board dark', 3, 138);

  LGroup := TGroupBox.Create(Self);
  LGroup.Parent := LTab;
  LGroup.Align := alTop;
  LGroup.Height := 184;
  LGroup.BorderSpacing.Left := 8;
  LGroup.BorderSpacing.Right := 8;
  LGroup.BorderSpacing.Bottom := 8;
  LGroup.Caption := 'Highlights';
  AddColorRow(LGroup, 'Target square', 4, 30);
  AddColorRow(LGroup, 'Last move', 5, 66);
  AddColorRow(LGroup, 'PV move', 6, 102);
  AddColorRow(LGroup, 'Hint move', 7, 138);

  LTab := TTabSheet.Create(Self);
  LTab.PageControl := LPageControl;
  LTab.Caption := 'Evaluation';LTab.Name:='EvaluationTab';

  LGroup := TGroupBox.Create(Self);
  LGroup.Parent := LTab;
  LGroup.Align := alTop;
  LGroup.Height := 144;
  LGroup.BorderSpacing.Around := 8;
  LGroup.Caption := 'Evaluation bar / score history';

  FEvaluationMaxEdit := TGuiNumberEdit.Create(Self);
  TGuiNumberEdit(FEvaluationMaxEdit).WidthSample:='999.99';
  FEvaluationMaxEdit.Parent := LGroup;
  FEvaluationMaxEdit.OnChange:=@EditChanged;
  FEvaluationMaxEdit.SetBounds(250, 28, 80, 24);

  LMaxLabel:=TLabel.Create(Self);LMaxLabel.Caption:='Max score';
  LayoutRow(LGroup,[LMaxLabel,FEvaluationMaxEdit],1);

  FEvaluationScaleGroup := TRadioGroup.Create(Self);
  FEvaluationScaleGroup.Parent := LGroup;
  FEvaluationScaleGroup.SetBounds(12, 60, 318, 58);
  FEvaluationScaleGroup.Caption := 'Scale';
  FEvaluationScaleGroup.Columns := 2;
  FEvaluationScaleGroup.Items.Add('Linear');
  FEvaluationScaleGroup.Items.Add('Logarithmic');
  FEvaluationScaleGroup.OnSelectionChanged:=@EditChanged;
  FEvaluationScaleGroup.Align:=alTop;FEvaluationScaleGroup.AutoSize:=True;
  LGroup.AutoSize:=True;

  LTab := TTabSheet.Create(Self);
  LTab.PageControl := LPageControl; LTab.Caption := 'Notation'; LTab.Name := 'NotationTab';
  LDescription:=TLabel.Create(Self);LDescription.Parent:=LTab;
  LDescription.Caption:='One font applies to all notation. Monospaced fonts work best. Set colours and bold/italic styles below.';
  LDescription.WordWrap:=True;LDescription.Align:=alTop;LDescription.AutoSize:=True;
  LDescription.BorderSpacing.Around:=8;
  LGroup := TGroupBox.Create(Self); LGroup.Parent := LTab;
  LGroup.SetBounds(8, 110, 464, 40+46*(Ord(High(TNotationStyle))+1)); LGroup.Caption := 'Moves window';
  FNotationFontLabel := TLabel.Create(Self); FNotationFontLabel.Parent := LTab;
  FNotationFontLabel.SetBounds(12, 62, 320, 30); FNotationFontLabel.Name := 'NotationFontSummary';
  FNotationFontLabel.AutoSize := False; FNotationFontLabel.WordWrap := True;
  LFontButton := TButton.Create(Self); LFontButton.Parent := LTab;
  LFontButton.SetBounds(352, 58, 110, 30); LFontButton.Caption := 'Font...';
  LFontButton.Name := 'NotationFontChoose'; LFontButton.OnClick := @ChooseNotationFontClick;
  FNotationSize:=NewSizeChoice(LTab,'NotationFontSize');
  FontRow:=LayoutRow(LTab,[FNotationFontLabel,LFontButton,SizeLabel,FNotationSize],0);FontRow.Top:=60;
  LGroup.Align:=alTop;LGroup.AutoSize:=True;LGroup.Top:=110;
  for S := Low(S) to High(S) do AddNotationRow(LGroup, S, 30+Ord(S)*46);

  LTab:=TTabSheet.Create(Self);LTab.PageControl:=LPageControl;
  LTab.Caption:='Score history';LTab.Name:='ScoreHistoryTab';
  for C:=Low(C) to High(C) do begin
    if Ord(C) mod 4=0 then begin
      LGroup:=TGroupBox.Create(Self);LGroup.Parent:=LTab;LGroup.Align:=alTop;
      LGroup.Height:=184;LGroup.BorderSpacing.Around:=8;
      if C=Low(C) then LGroup.Caption:='Scores' else LGroup.Caption:='Missing scores and selection';
    end;
    AddColorRow(LGroup,ScoreColorCaption(C),ScoreColorBase+Ord(C),30+36*(Ord(C) mod 4));
  end;

  LTab:=TTabSheet.Create(Self);LTab.PageControl:=LPageControl;
  LTab.Caption:='Logs';LTab.Name:='LogColorsTab';
  for Role:=Low(Role) to High(Role) do begin
    if Role in [lcOrchestrator,lcInfo] then begin
      LGroup:=TGroupBox.Create(Self);LGroup.Parent:=LTab;LGroup.Align:=alTop;
      LGroup.Top:=Ord(Role)*100;LGroup.BorderSpacing.Around:=8;
      if Role=lcOrchestrator then begin LGroup.Caption:='Game log';Kind:=lkGame;end
      else begin LGroup.Caption:='Tournament log';Kind:=lkTournament;end;
      FLogFontLabels[Kind]:=TLabel.Create(Self);
      FLogFontLabels[Kind].Parent:=LGroup;
      FLogFontLabels[Kind].AutoSize:=False;
      FLogFontLabels[Kind].SetBounds(12,10,250,30);
      FLogFontLabels[Kind].WordWrap:=True;
      LFontButton:=TButton.Create(Self);LFontButton.Parent:=LGroup;
      LFontButton.Name:='LogFontChoose'+IntToStr(Ord(Kind));
      LFontButton.Caption:='Font...';LFontButton.Tag:=Ord(Kind);
      LFontButton.OnClick:=@ChooseLogFontClick;
      FLogSizes[Kind]:=NewSizeChoice(LGroup,'LogFontSize'+IntToStr(Ord(Kind)));
      FontRow:=LayoutRow(LGroup,[FLogFontLabels[Kind],LFontButton,SizeLabel,FLogSizes[Kind]],0);
      FontRow.Top:=10;
    end;
    AddColorRow(LGroup,LogColorCaption[Role],LogColorBase+Ord(Role),50+36*(Ord(Role) mod 3));
  end;

  LTab:=TTabSheet.Create(Self);
  LTab.PageControl:=LPageControl;
  LTab.Caption:='Engines';
  LGroup:=TGroupBox.Create(Self);
  LGroup.Parent:=LTab;
  LGroup.Caption:='Diagnostics for chess and draughts';
  LGroup.Align:=alTop;
  LGroup.BorderSpacing.Around:=8;
  LGroup.AutoSize:=True;
  LDescription:=TLabel.Create(Self);
  LDescription.Parent:=LGroup;
  LDescription.Caption:='Buffer per output stream (KiB)';
  LDescription.BorderSpacing.Around:=8;
  LDescription.Align:=alTop;
  FBufferEdit:=TSpinEdit.Create(Self);
  FBufferEdit.Name:='EngineDiagnosticKiB';
  FBufferEdit.Parent:=LGroup;
  FBufferEdit.MinValue:=1;
  FBufferEdit.MaxValue:=MaxDiagnosticKiB;
  FOriginalBuffer:=DiagnosticKiB;
  FBufferEdit.Value:=FOriginalBuffer;
  FBufferEdit.OnChange:=@EditChanged;
  FBufferEdit.BorderSpacing.Around:=8;
  FBufferEdit.Align:=alTop;
  FBufferEdit.Top:=50;
  LDescription:=TLabel.Create(Self);
  LDescription.Parent:=LGroup;
  LDescription.Top:=100;
  LDescription.Align:=alTop;
  LDescription.BorderSpacing.Around:=8;
  LDescription.Caption:=Format('Range 1 to %d KiB. Default %d KiB.',[MaxDiagnosticKiB,DefaultDiagnosticKiB])+
    LineEnding+'Applies to new engine launches.';

  LDefaultsButton:=TButton.Create(Self);
  LDefaultsButton.Caption:='Defaults';LDefaultsButton.Name:='PreferencesDefaults';
  LDefaultsButton.OnClick:=@DefaultsClick;
  FDefaultsButton:=LDefaultsButton;

  LOkButton:=TButton.Create(Self);
  LOkButton.Caption:='OK';LOkButton.Name:='PreferencesOK';
  LOkButton.Default:=True;
  LOkButton.OnClick:=@ApplyClick;

  LCancelButton:=TButton.Create(Self);
  LCancelButton.Caption:='Cancel';LCancelButton.Name:='PreferencesCancel';
  LCancelButton.Cancel:=True;
  LCancelButton.OnClick:=@CancelClick;

  FApplyButton:=TButton.Create(Self);
  FApplyButton.Caption:='&Apply';FApplyButton.Name:='PreferencesApply';
  FApplyButton.Enabled:=False;
  FApplyButton.OnClick:=@ApplyClick;

  LButtonPanel:=LayoutRow(Self,[LDefaultsButton,TLabel.Create(Self),
    LOkButton,LCancelButton,FApplyButton],1);
  LButtonPanel.Align:=alBottom;
  LButtonPanel.ParentBackground:=False;
  LButtonPanel.Color:=clForm;
  LButtonPanel.BorderSpacing.Around:=8;
  ScrollLayoutPages(Self,LPageControl);
  EnableAutoLayout;
end;

procedure TPreferencesForm.MeasureLayout;
var K:TLogKind;
  procedure MeasureSizeChoice(Choice:TComboBox);
  var W:Integer;
  begin
    if Choice=nil then Exit;
    // Allow room for the native dropdown arrow and the editable field's insets.
    W:=MeasureGuiText(SystemSize+'MM',Choice.Font).cx+MeasureGuiText('Ag',Choice.Font).cy;
    Choice.Constraints.MaxWidth:=0;
    Choice.Constraints.MinWidth:=W;
    Choice.Constraints.MaxWidth:=W;
  end;
begin
  inherited MeasureLayout;
  MeasureSizeChoice(FNotationSize);
  for K:=Low(K) to High(K) do MeasureSizeChoice(FLogSizes[K]);
end;

function TPreferencesForm.SelectNotationFont(AFont: TFont): Boolean;
begin
  FFontDialog.Font.Assign(AFont);
  Result := FFontDialog.Execute;
  if Result then AFont.Assign(FFontDialog.Font);
end;
procedure ShowFontSize(Choice:TComboBox;Size:Integer);
var Value:string;Index:Integer;
begin
  if Size=0 then Value:=SystemSize else Value:=IntToStr(Size)+' pt';
  Index:=Choice.Items.IndexOf(Value);
  Choice.ItemIndex:=Index;
  if Index<0 then Choice.Text:=Value;
end;

procedure TPreferencesForm.UpdateLogFont(K:TLogKind);
begin
  FLogFontLabels[K].Caption:=FPreferences.LogFonts[K].Name;
  ShowFontSize(FLogSizes[K],FPreferences.LogFonts[K].Size);
end;

function TPreferencesForm.ReadFontSize(Choice:TComboBox;var Size:Integer;ReportError:Boolean):Boolean;
var Value:string;Pt,I:Integer;Tab:TTabSheet;
begin
  Value:=Trim(Choice.Text);
  if SameText(Value,SystemSize) then Pt:=0
  else begin
    if (Length(Value)>=2) and SameText(Copy(Value,Length(Value)-1,2),'pt') then
      Value:=Trim(Copy(Value,1,Length(Value)-2));
    for I:=1 to Length(Value) do
      if not (Value[I] in ['0'..'9']) then begin Value:='';Break;end;
    if not TryStrToInt(Value,Pt) or (Pt<=0) then begin
      if ReportError then begin
        if Choice=FNotationSize then Tab:=TTabSheet(FindComponent('NotationTab'))
        else Tab:=TTabSheet(FindComponent('LogColorsTab'));
        Tab.PageControl.ActivePage:=Tab;
        ShowGuiOkDialog(Self,'Font size','Choose '+SystemSize+' or enter a positive whole number of points.');
        if Choice.CanFocus then Choice.SetFocus;
      end;
      Exit(False);
    end;
  end;
  Size:=Pt;
  Result:=True;
end;

procedure TPreferencesForm.ChooseLogFontClick(Sender:TObject);
var K:TLogKind;Selected:TFont;
begin
  K:=TLogKind(TButton(Sender).Tag);
  if not ReadFontSize(FLogSizes[K],FPreferences.LogFonts[K].Size,True) then Exit;
  Selected:=TFont.Create;
  try
    Selected.Name:=FPreferences.LogFonts[K].Name;
    if FPreferences.LogFonts[K].Size=0 then Selected.Size:=UiFontPointSize(Font)
    else Selected.Size:=FPreferences.LogFonts[K].Size;
    if SelectNotationFont(Selected) and (Trim(Selected.Name)<>'') and (Selected.Size>0) then begin
      FPreferences.LogFonts[K].Name:=Selected.Name;
      FPreferences.LogFonts[K].Size:=Selected.Size;
      UpdateLogFont(K);EditChanged(Sender);
    end;
  finally Selected.Free;end;
end;

procedure TPreferencesForm.ChooseNotationFontClick(Sender: TObject);
var Selected: TFont;
begin
  if not ReadFontSize(FNotationSize,FPreferences.NotationFontSize,True) then Exit;
  Selected := TFont.Create;
  try
    Selected.Name:=FPreferences.NotationFontName;
    if FPreferences.NotationFontSize=0 then Selected.Size:=UiFontPointSize(Font)
    else Selected.Size:=FPreferences.NotationFontSize;
    if SelectNotationFont(Selected) and (Trim(Selected.Name) <> '') and (Selected.Size > 0) then
    begin
      FPreferences.NotationFontName := Selected.Name; FPreferences.NotationFontSize := Selected.Size;
      UpdateNotationFontLabel;EditChanged(Sender);
    end;
  finally Selected.Free; end;
end;
procedure TPreferencesForm.UpdateNotationFontLabel;
begin
  FNotationFontLabel.Caption:=FPreferences.NotationFontName;
  ShowFontSize(FNotationSize,FPreferences.NotationFontSize);
end;

procedure TPreferencesForm.AddNotationRow(AParent: TWinControl; AStyle: TNotationStyle; ATop: Integer);
var Button: TButton; Index: Integer;
begin
  Index := 8+Ord(AStyle);
  FNotationSamples[AStyle] := TLabel.Create(Self);
  with FNotationSamples[AStyle] do
  begin Parent := AParent; SetBounds(12, ATop+4, 150, 24); Caption := NotationStyleNames[AStyle]; Name := 'NotationSample'+IntToStr(Ord(AStyle)); end;
  FSwatches[Index] := TColorSwatchPanel.Create(Self);
  with FSwatches[Index] do
  begin Parent := AParent; SetBounds(168, ATop, 30, 24); BevelOuter := bvLowered; Caption:='';ParentBackground:=False;ParentColor:=False; end;
  Button := TButton.Create(Self);
  Button.Parent := AParent; Button.SetBounds(206, ATop, 76, 26);
  Button.Caption := 'Colour...'; Button.Tag := Index; Button.OnClick := @ChooseColorClick;
  FNotationBold[AStyle] := TCheckBox.Create(Self);
  with FNotationBold[AStyle] do
  begin
    Parent := AParent; SetBounds(296, ATop, 68, 26); Caption := 'Bold';
    Name := 'NotationBold'+IntToStr(Ord(AStyle)); OnChange := @NotationChanged;
  end;
  FNotationItalic[AStyle] := TCheckBox.Create(Self);
  with FNotationItalic[AStyle] do
  begin
    Parent := AParent; SetBounds(372, ATop, 72, 26); Caption := 'Italic';
    Name := 'NotationItalic'+IntToStr(Ord(AStyle)); OnChange := @NotationChanged;
  end;
  with LayoutRow(AParent,[FNotationSamples[AStyle],FSwatches[Index],Button,
    FNotationBold[AStyle],FNotationItalic[AStyle]],0) do Top:=ATop;
  if AParent is TGroupBox then TGroupBox(AParent).AutoSize:=True;
end;
procedure TPreferencesForm.NotationChanged(Sender: TObject);
begin UpdateNotationSamples;EditChanged(Sender);end;
procedure TPreferencesForm.UpdateNotationSamples;
var S: TNotationStyle; Style: TFontStyles;
begin
  for S := Low(S) to High(S) do
    if (FNotationSamples[S] <> nil) and (FNotationBold[S] <> nil) and (FNotationItalic[S] <> nil) then
    begin
      Style := [];
      if FNotationBold[S].Checked then Include(Style, fsBold);
      if FNotationItalic[S].Checked then Include(Style, fsItalic);
      FNotationSamples[S].Font.Style := Style;
      FNotationSamples[S].Font.Color := FPreferences.NotationStyles[S].Color;
    end;
end;

procedure TPreferencesForm.AddColorRow(AParent: TWinControl;
  const ACaption: string; AIndex: Integer; ATop: Integer);
var
  LButton: TButton;
  LLabel: TLabel;
begin
  LLabel := TLabel.Create(Self);
  LLabel.Parent := AParent;
  LLabel.SetBounds(12, ATop + 4, 220, 22);
  LLabel.Caption := ACaption;

  FSwatches[AIndex] := TColorSwatchPanel.Create(Self);
  FSwatches[AIndex].Parent := AParent;
  FSwatches[AIndex].SetBounds(250, ATop, 34, 24);
  FSwatches[AIndex].BevelOuter := bvLowered;
  FSwatches[AIndex].Caption:='';
  FSwatches[AIndex].ParentBackground:=False;FSwatches[AIndex].ParentColor:=False;

  LButton := TButton.Create(Self);
  LButton.Parent := AParent;
  LButton.SetBounds(294, ATop, 110, 24);
  LButton.Caption := 'Choose...';
  if AIndex>=LogColorBase then begin
    LButton.Name:='LogColorChoose'+IntToStr(AIndex-LogColorBase);
    FSwatches[AIndex].Name:='LogColorSwatch'+IntToStr(AIndex-LogColorBase);
    FSwatches[AIndex].Caption:='';
  end else if AIndex>=ScoreColorBase then begin
    LButton.Name:='ScoreColorChoose'+IntToStr(AIndex-ScoreColorBase);
    FSwatches[AIndex].Name:='ScoreColorSwatch'+IntToStr(AIndex-ScoreColorBase);
    FSwatches[AIndex].Caption:='';
  end;
  LButton.Tag := AIndex;
  LButton.OnClick := @ChooseColorClick;
  with LayoutRow(AParent,[LLabel,FSwatches[AIndex],LButton],0) do Top:=ATop;
  if AParent is TGroupBox then TGroupBox(AParent).AutoSize:=True;
end;

function TPreferencesForm.ColorByIndex(AIndex: Integer): TColor;
begin
  case AIndex of
    0: Result := FPreferences.MainBoardLightColor;
    1: Result := FPreferences.MainBoardDarkColor;
    2: Result := FPreferences.AnalysisBoardLightColor;
    3: Result := FPreferences.AnalysisBoardDarkColor;
    4: Result := FPreferences.TargetSquareColor;
    5: Result := FPreferences.LastMoveColor;
    6: Result := FPreferences.PvMoveColor;
    7: Result := FPreferences.HintMoveColor;
    8..8+Ord(High(TNotationStyle)): Result := FPreferences.NotationStyles[TNotationStyle(AIndex-8)].Color;
    ScoreColorBase..ScoreColorBase+Ord(High(TScoreHistoryColor)):
      Result:=FPreferences.ScoreHistoryColors[TScoreHistoryColor(AIndex-ScoreColorBase)];
    LogColorBase..LogColorBase+Ord(High(TLogColor)):
      Result:=FPreferences.LogColors[TLogColor(AIndex-LogColorBase)];
  else
    Result := clBlack;
  end;
end;

procedure TPreferencesForm.SetColorByIndex(AIndex: Integer; AColor: TColor);
begin
  case AIndex of
    0: FPreferences.MainBoardLightColor := AColor;
    1: FPreferences.MainBoardDarkColor := AColor;
    2: FPreferences.AnalysisBoardLightColor := AColor;
    3: FPreferences.AnalysisBoardDarkColor := AColor;
    4: FPreferences.TargetSquareColor := AColor;
    5: FPreferences.LastMoveColor := AColor;
    6: FPreferences.PvMoveColor := AColor;
    7: FPreferences.HintMoveColor := AColor;
    8..8+Ord(High(TNotationStyle)): FPreferences.NotationStyles[TNotationStyle(AIndex-8)].Color := AColor;
    ScoreColorBase..ScoreColorBase+Ord(High(TScoreHistoryColor)):
      FPreferences.ScoreHistoryColors[TScoreHistoryColor(AIndex-ScoreColorBase)]:=AColor;
    LogColorBase..LogColorBase+Ord(High(TLogColor)):
      FPreferences.LogColors[TLogColor(AIndex-LogColorBase)]:=AColor;
  end;
end;

procedure TPreferencesForm.UpdateSwatches;
var
  I: Integer;
begin
  for I := Low(FSwatches) to High(FSwatches) do
    if FSwatches[I] <> nil then
      FSwatches[I].Color := ColorByIndex(I);
  UpdateNotationSamples;
end;

procedure TPreferencesForm.StartEdit(const APreferences: TGuiPreferences);
begin
  if Length(FGameDrafts)=0 then FOriginalSingle:=APreferences;
  LoadControls(APreferences);
end;

procedure TPreferencesForm.EditChanged(Sender:TObject);
begin
  if FLoading or (FApplyButton=nil) or (csDestroying in ComponentState) then Exit;
  FApplyButton.Enabled:=HasUnsavedChanges;
end;

procedure TPreferencesForm.LoadControls(const Values:TGuiPreferences);
var S:TNotationStyle;K:TLogKind;
begin
  FLoading:=True;
  try
    FPreferences:=Values;
    for K:=Low(K) to High(K) do UpdateLogFont(K);
    UpdateNotationFontLabel;
    for S := Low(S) to High(S) do
    begin
      FNotationBold[S].Checked := FPreferences.NotationStyles[S].Bold;
      FNotationItalic[S].Checked := FPreferences.NotationStyles[S].Italic;
    end;
    if FEvaluationMaxEdit <> nil then
      FEvaluationMaxEdit.Text := FloatToStr(FPreferences.EvaluationMaxScore);
    if FEvaluationScaleGroup <> nil then
    begin
      if FPreferences.EvaluationScale = ssLinear then
        FEvaluationScaleGroup.ItemIndex := 0
      else
        FEvaluationScaleGroup.ItemIndex := 1;
    end;
    UpdateSwatches;
  finally FLoading:=False;end;
  EditChanged(nil);
end;

procedure TPreferencesForm.ChooseColorClick(Sender: TObject);
var
  Index: Integer;
  Chosen:TColor;
begin
  if not (Sender is TButton) then
    Exit;
  Index := TButton(Sender).Tag;
  Chosen:=ColorByIndex(Index);
  if SelectColor(Chosen) then
  begin
    SetColorByIndex(Index, Chosen);
    UpdateSwatches;EditChanged(Sender);
  end;
end;

procedure TPreferencesForm.DefaultsClick(Sender: TObject);
begin
  LoadControls(DefaultGuiPreferences);
end;

function TPreferencesForm.CaptureDraft(ReportError:Boolean):Boolean;
var
  K:TLogKind;
  MaxScore: Double;Tab:TTabSheet;
  S: TNotationStyle;
begin
  if not ReadFontSize(FNotationSize,FPreferences.NotationFontSize,ReportError) then Exit(False);
  for K:=Low(K) to High(K) do
    if not ReadFontSize(FLogSizes[K],FPreferences.LogFonts[K].Size,ReportError) then Exit(False);
  Result:=True;
  for S := Low(S) to High(S) do
  begin
    FPreferences.NotationStyles[S].Bold := FNotationBold[S].Checked;
    FPreferences.NotationStyles[S].Italic := FNotationItalic[S].Checked;
  end;
  if not TryStrToFloat(Trim(FEvaluationMaxEdit.Text),MaxScore) or
    IsNan(MaxScore) or IsInfinite(MaxScore) or (MaxScore<=0) then begin
    if ReportError then begin
      Tab:=TTabSheet(FindComponent('EvaluationTab'));Tab.PageControl.ActivePage:=Tab;
      ShowGuiOkDialog(Self,'Evaluation','Enter a positive number for Max score.');
      if FEvaluationMaxEdit.CanFocus then FEvaluationMaxEdit.SetFocus;
    end;
    Exit(False);
  end;
  FPreferences.EvaluationMaxScore:=MaxScore;
  if FEvaluationScaleGroup <> nil then
  begin
    if FEvaluationScaleGroup.ItemIndex = 0 then
      FPreferences.EvaluationScale := ssLinear
    else
      FPreferences.EvaluationScale := ssLogarithmic;
  end;
  if FSelectedGame>=0 then FGameDrafts[FSelectedGame].Preferences:=FPreferences;
end;

function TPreferencesForm.BufferKiB:Integer;
begin Result:=FBufferEdit.Value;end;

procedure TPreferencesForm.ApplyClick(Sender:TObject);
var Edits:TGamePreferencesEdits;I,N:Integer;
begin
  if not CaptureDraft then Exit;
  if Length(FGameDrafts)=0 then begin
    if Assigned(FOnAccepted) then FOnAccepted(Self,FPreferences);
    FOriginalSingle:=FPreferences;
  end else begin
    Edits:=nil;
    for I:=0 to High(FGameDrafts) do
      if not SameGuiPreferences(FGameDrafts[I].Preferences,FOriginals[I].Preferences) then begin
        N:=Length(Edits);SetLength(Edits,N+1);Edits[N]:=FGameDrafts[I];
      end;
    if ((Length(Edits)>0) or (BufferKiB<>FOriginalBuffer)) and Assigned(FOnGamesAccepted) then
      FOnGamesAccepted(Self,Edits);
    FOriginals:=Copy(FGameDrafts,0,Length(FGameDrafts));
  end;
  FOriginalBuffer:=BufferKiB;
  FApplyButton.Enabled:=False;
  if Sender<>FApplyButton then CancelClick(Sender);
end;

procedure TPreferencesForm.StartGameEdits(const Edits:TGamePreferencesEdits;const ActiveGameId:string);
var I:Integer;
begin
  FOriginalBuffer:=DiagnosticKiB;FBufferEdit.Value:=FOriginalBuffer;
  FGameDrafts:=Copy(Edits,0,Length(Edits));FOriginals:=Copy(Edits,0,Length(Edits));
  FSelectedGame:=-1;FGameSelector.Items.Clear;
  for I:=0 to High(Edits) do begin
    if Edits[I].GameId='chess' then FGameSelector.Items.Add('Chess')
    else if Edits[I].GameId='draughts' then FGameSelector.Items.Add('Draughts')
    else FGameSelector.Items.Add(Edits[I].GameId);
    if Edits[I].GameId=ActiveGameId then FGameSelector.ItemIndex:=I;
  end;
  FGameSelector.Visible:=Length(Edits)>0;
  if FGameSelector.ItemIndex<0 then FGameSelector.ItemIndex:=0;
  GameChanged(FGameSelector);
end;

procedure TPreferencesForm.GameChanged(Sender:TObject);
begin
  if (FSelectedGame>=0) and not CaptureDraft then begin
    FGameSelector.ItemIndex:=FSelectedGame;
    Exit;
  end;
  FSelectedGame:=FGameSelector.ItemIndex;
  if (FSelectedGame<0) or (FSelectedGame>High(FGameDrafts)) then Exit;
  StartEdit(FGameDrafts[FSelectedGame].Preferences);
  FDefaultsButton.Caption:=FGameSelector.Text+' defaults';
  FDefaultsButton.Width:=MeasureGuiText(FDefaultsButton.Caption,FDefaultsButton.Font).cx+24;
end;

function TPreferencesForm.HasUnsavedChanges:Boolean;
var I:Integer;
begin
  if not CaptureDraft(False) then Exit(True);
  Result:=BufferKiB<>FOriginalBuffer;
  if Length(FGameDrafts)=0 then Exit(Result or not SameGuiPreferences(FOriginalSingle,FPreferences));
  for I:=0 to High(FGameDrafts) do
    if not SameGuiPreferences(FGameDrafts[I].Preferences,FOriginals[I].Preferences) then Exit(True);
end;

procedure TPreferencesForm.CloseQueryHandler(Sender:TObject;var CanClose:Boolean);
begin
  CanClose:=FButtonClose or not HasUnsavedChanges;
  if not CanClose then CanClose:=ShowGuiConfirmationDialog(Self,'Preferences',
    'Discard unsaved preferences for all games?','Discard','',mrCancel,True)=mrYes;
  if CanClose then begin
    FGameDrafts:=nil;FOriginals:=nil;FSelectedGame:=-1;
  end;
end;

procedure TPreferencesForm.CancelClick(Sender: TObject);
begin
  FButtonClose:=True;
  try Close;finally FButtonClose:=False;end;
end;

end.
