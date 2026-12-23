unit uEnginesDialog;

{$mode objfpc}{$H+}

interface

uses
  uGamePosition, uGuiLayout, Classes, Controls, Dialogs, Forms, Grids, Menus, SysUtils,
  uEngineInstances, uEngineEditForm, uEngineRegistry, uGuiDialogs, uGameGuiProfile;

type
  TEnginesDialog = class(TGuiLayoutForm)
  private
    FVariant:TGameVariant;
    FAddForm: TEngineEditForm;
    FOnEngineBusyCheck:TEngineRegistrationCheck;
    FEditingIndex: Integer;
    FEngines: TExternalEngineList;
    FGrid: TStringGrid;
    FRegistryFileName: string;
    procedure SetTargetVariant(Value:TGameVariant);
    procedure InstanceBudgetClick(Sender:TObject);
    procedure ClearInstanceCacheClick(Sender:TObject);
    procedure AddEngineClick(Sender: TObject);
    procedure DeleteEngineClick(Sender: TObject);
    function DxpPortConflict(AEngine: TExternalEngineDefinition;
      out AOtherEngineName: string): Boolean;
    function ProtocolIdConflict(AEngine: TExternalEngineDefinition;
      out AOtherEngineName: string): Boolean;
    procedure EditEngineClick(Sender: TObject);
    procedure EngineAccepted(Sender: TObject; AEngine: TExternalEngineDefinition;
      var AAccepted: Boolean);
    procedure OpenEngineEditor(AIndex: Integer);
    function CheckRegistration(AEngine:TExternalEngineDefinition):string;
    procedure RefreshGrid;
    procedure MeasureColumns;
    procedure GridCellHint(Sender:TObject;ACol,ARow:Integer;var HintText:string);
  protected
    procedure FontChanged(Sender: TObject); override;
    procedure DoShow;override;
  public
    constructor Create(AOwner:TComponent;AVariant:TGameVariant); reintroduce;
    property Variant:TGameVariant read FVariant;
    property TargetVariant:TGameVariant read FVariant write SetTargetVariant;
    destructor Destroy; override;
    property OnEngineBusyCheck:TEngineRegistrationCheck read FOnEngineBusyCheck write FOnEngineBusyCheck;
    property Engines: TExternalEngineList read FEngines;
  end;

implementation
uses uPreferences;

constructor TEnginesDialog.Create(AOwner:TComponent;AVariant:TGameVariant);
var
  LItem: TMenuItem;
  LPopup: TPopupMenu;
  Col: Integer;
begin
  inherited Create(AOwner);
  if AVariant=nil then raise EGamePositionError.Create('Missing dialog game variant');
  FVariant:=AVariant;

  Caption := 'Engines';
  Position := poDesigned;
  Width := 820;
  Height := 420;
  Constraints.MinWidth := 560;
  Constraints.MinHeight := 300;

  FEngines := TExternalEngineList.Create;
  FEditingIndex := -1;
  FRegistryFileName := EnginesJsonFileName;

  FGrid := TStringGrid.Create(Self);
  FGrid.MouseWheelOption := mwGrid;
  FGrid.Options := FGrid.Options + [goThumbTracking];
  FGrid.Parent := Self;
  FGrid.Align := alClient;
  FGrid.FixedCols := 0;
  FGrid.FixedRows := 1;
  FGrid.ColCount := 4;
  FGrid.RowCount := 1;
  FGrid.Options := FGrid.Options + [goRowSelect] - [goEditing];
  FGrid.OnDblClick := @EditEngineClick;
  FGrid.Columns.Add.Title.Caption := 'Exe path';
  FGrid.Columns.Add.Title.Caption := 'Executable';
  FGrid.Columns.Add.Title.Caption := 'Hub / UCI id';
  FGrid.Columns.Add.Title.Caption := 'DXP id';
  if RegisteredGameCount>1 then FGrid.Columns.Add.Title.Caption:='Game';
  for Col:=1 to FGrid.ColCount-1 do FGrid.Columns[Col].SizePriority:=0;
  FGrid.Columns[0].SizePriority:=1;
  FGrid.AutoFillColumns:=True;
  FGrid.Options:=FGrid.Options+[goColSizing,goCellHints];
  FGrid.ShowHint:=True;
  FGrid.OnGetCellHint:=@GridCellHint;

  LPopup := TPopupMenu.Create(Self);
  LItem := TMenuItem.Create(Self);
  LItem.Caption := 'Add engine...';
  LItem.OnClick := @AddEngineClick;
  LPopup.Items.Add(LItem);
  LItem := TMenuItem.Create(Self);
  LItem.Caption := 'Delete engine';
  LItem.OnClick := @DeleteEngineClick;
  LPopup.Items.Add(LItem);
  LItem:=TMenuItem.Create(Self);
  LItem.Caption:='Engine instance copy budget...';
  LItem.OnClick:=@InstanceBudgetClick;
  LPopup.Items.Add(LItem);
  LItem:=TMenuItem.Create(Self);LItem.Caption:='Clear engine instance cache';
  LItem.OnClick:=@ClearInstanceCacheClick;LPopup.Items.Add(LItem);
  FGrid.PopupMenu := LPopup;
  LoadExternalEngines(FRegistryFileName, FEngines);
  RefreshGrid;
  EnableAutoLayout;
end;

destructor TEnginesDialog.Destroy;
begin
  FreeAndNil(FAddForm);
  FEngines.Free;
  inherited Destroy;
end;

procedure TEnginesDialog.SetTargetVariant(Value:TGameVariant);
begin
  if Value=nil then raise EGamePositionError.Create('Missing engine editor game');
  FVariant:=Value;
end;

procedure TEnginesDialog.DoShow;
begin
  LoadExternalEngines(FRegistryFileName,FEngines);RefreshGrid;
  inherited DoShow;
end;

procedure TEnginesDialog.InstanceBudgetClick(Sender:TObject);
var Value:string;Amount:Integer;
begin
 Value:=IntToStr(LoadInstanceBudgetMiB);
 while InputQuery('Engine instance copy budget','Total MiB across all tournaments (default 1024)',Value) do
 begin
  try
   if not TryStrToInt(Trim(Value),Amount) or (Amount<1) then
    raise EConvertError.Create('Enter a positive whole number of MiB.');
   SaveInstanceBudgetMiB(Amount);
   Exit;
  except on E:Exception do ShowGuiOkDialog(Self,'Engine instance copy budget',E.Message);end;
 end;
end;

procedure TEnginesDialog.ClearInstanceCacheClick(Sender:TObject);
var Count:Integer;
begin
 try
  Count:=ClearIdleEngineInstanceCache;
  ShowGuiOkDialog(Self,'Engine instance cache',IntToStr(Count)+' idle workspace(s) removed.'+LineEnding+
   'Active instances are kept. Cache: '+EngineInstanceCacheDirectory);
 except on E:Exception do ShowGuiOkDialog(Self,'Engine instance cache',E.Message);end;
end;

procedure TEnginesDialog.AddEngineClick(Sender: TObject);
begin
  FEditingIndex := -1;
  if (FAddForm<>nil) and (FAddForm.Variant<>FVariant) then FreeAndNil(FAddForm);
  if FAddForm = nil then
  begin
    FAddForm := TEngineEditForm.Create(Self,FVariant);
    FAddForm.OnAccepted := @EngineAccepted;
    FAddForm.OnRegistrationCheck:=@CheckRegistration;
  end;
  FAddForm.LoadEngine(nil);
  ShowFormCenteredOnOwner(FAddForm, Self);
end;

procedure TEnginesDialog.DeleteEngineClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := FGrid.Row - 1;
  if (Index < 0) or (Index >= FEngines.Count) then
    Exit;
  FEngines.Delete(Index);
  SaveExternalEngines(FRegistryFileName, FEngines);
  RefreshGrid;
end;

procedure TEnginesDialog.EditEngineClick(Sender: TObject);
begin
  OpenEngineEditor(FGrid.Row - 1);
end;

function TEnginesDialog.DxpPortConflict(AEngine: TExternalEngineDefinition;
  out AOtherEngineName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  AOtherEngineName := '';
  if (AEngine = nil) or (AEngine.Kind <> eekDxp) then
    Exit;

  for I := 0 to FEngines.Count - 1 do
  begin
    if I = FEditingIndex then
      Continue;
    if FEngines[I].Kind <> eekDxp then
      Continue;
    if FEngines[I].DxpPort <> AEngine.DxpPort then
      Continue;

    AOtherEngineName := Trim(FEngines[I].IdText);
    if AOtherEngineName = '' then
      AOtherEngineName := FEngines[I].ExecutableName;
    if AOtherEngineName = '' then
      AOtherEngineName := FEngines[I].ExePath;
    Exit(True);
  end;
end;

function TEnginesDialog.ProtocolIdConflict(AEngine: TExternalEngineDefinition;
  out AOtherEngineName: string): Boolean;
var
  I: Integer;
  IdText: string;
begin
  Result := False;
  AOtherEngineName := '';
  if AEngine = nil then
    Exit;

  IdText := Trim(AEngine.IdText);
  if IdText = '' then
    Exit;

  for I := 0 to FEngines.Count - 1 do
  begin
    if I = FEditingIndex then
      Continue;
    if FEngines[I].Kind <> AEngine.Kind then
      Continue;
    if not SameText(Trim(FEngines[I].IdText), IdText) then
      Continue;

    AOtherEngineName := FEngines[I].ExecutableName;
    if AOtherEngineName = '' then
      AOtherEngineName := FEngines[I].ExePath;
    Exit(True);
  end;
end;

function TEnginesDialog.CheckRegistration(AEngine:TExternalEngineDefinition):string;
begin
 Result:=EngineRegistrationConflict(AEngine,FEngines,FEditingIndex);
 if (Result='') and Assigned(FOnEngineBusyCheck) and (FEditingIndex>=0) and (FEditingIndex<FEngines.Count) then
  Result:=FOnEngineBusyCheck(FEngines[FEditingIndex]);
end;

procedure TEnginesDialog.EngineAccepted(Sender: TObject;
  AEngine: TExternalEngineDefinition; var AAccepted: Boolean);
var
  Copy: TExternalEngineDefinition;
  OtherEngineName: string;
begin
  AAccepted := False;
  if AEngine = nil then
    Exit;
  OtherEngineName:=CheckRegistration(AEngine);
  if OtherEngineName<>'' then begin ShowGuiOkDialog(Self,'Engines',OtherEngineName);Exit;end;
  if ProtocolIdConflict(AEngine, OtherEngineName) then
  begin
    ShowGuiOkDialog(Self, 'Engines',
      UpperCase(AEngine.KindText) + ' ID "' + AEngine.IdText +
      '" is already used by ' + OtherEngineName + '.');
    Exit;
  end;
  if DxpPortConflict(AEngine, OtherEngineName) then
  begin
    ShowGuiOkDialog(Self, 'Engines',
      'DXP port ' + IntToStr(AEngine.DxpPort) +
      ' is already used by ' + OtherEngineName + '.');
    Exit;
  end;
  if (FEditingIndex >= 0) and (FEditingIndex < FEngines.Count) then
    FEngines[FEditingIndex].Assign(AEngine)
  else
  begin
    Copy := TExternalEngineDefinition.Create;
    Copy.Assign(AEngine);
    FEngines.Add(Copy);
  end;
  FEditingIndex := -1;
  SaveExternalEngines(FRegistryFileName, FEngines);
  RefreshGrid;
  AAccepted := True;
end;

procedure TEnginesDialog.OpenEngineEditor(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= FEngines.Count) then
    Exit;

  FEditingIndex := AIndex;
  if FAddForm = nil then
  begin
    FAddForm := TEngineEditForm.Create(Self,FVariant);
    FAddForm.OnAccepted := @EngineAccepted;
    FAddForm.OnRegistrationCheck:=@CheckRegistration;
  end;
  FAddForm.LoadEngine(FEngines[AIndex]);
  ShowFormCenteredOnOwner(FAddForm, Self);
end;

procedure TEnginesDialog.FontChanged(Sender: TObject);
begin
  inherited FontChanged(Sender);
  MeasureColumns;
end;

procedure TEnginesDialog.GridCellHint(Sender:TObject;ACol,ARow:Integer;
  var HintText:string);
begin
  HintText:='';
  if (ARow>=FGrid.FixedRows) and (ARow<FGrid.RowCount) and
     (ACol>=0) and (ACol<FGrid.ColCount) then
    if (ACol=1) and (ARow<=FEngines.Count) and (FEngines[ARow-1].RegistrationProblem<>'') then HintText:=FEngines[ARow-1].RegistrationProblem
    else HintText:=FGrid.Cells[ACol,ARow];
end;

procedure TEnginesDialog.MeasureColumns;
var Col,Margin: Integer;
begin
  if (FGrid=nil) or (csDestroying in ComponentState) then Exit;
  Margin:=MeasureGuiText('MM',FGrid.Font).cx;
  for Col:=1 to FGrid.ColCount-1 do begin
    // Native sizing includes column titles, their own fonts and cell padding.
    FGrid.AutoSizeColumn(Col);
    FGrid.ColWidths[Col]:=FGrid.ColWidths[Col]+Margin;
  end;
end;

procedure TEnginesDialog.RefreshGrid;
var
  Engine: TExternalEngineDefinition;
  I: Integer;
begin
  RefreshEngineRegistrationProblems(FEngines);
  FGrid.RowCount := FEngines.Count + 1;
  for I := 0 to FEngines.Count - 1 do
  begin
    Engine := FEngines[I];
    FGrid.Cells[0, I + 1] := Engine.ExePath;
    if Engine.RegistrationProblem<>'' then
      FGrid.Cells[1,I+1]:=Engine.ExecutableName+' (registration conflict)'
    else if EngineExecutableProblem(Engine) = '' then
      FGrid.Cells[1, I + 1] := Engine.ExecutableName
    else
      FGrid.Cells[1, I + 1] := Engine.ExecutableName + ' (not found)';
    if Engine.Kind=eekUci then FGrid.Cells[2, I + 1] := Engine.UciId
    else FGrid.Cells[2, I + 1] := Engine.HubId;
    FGrid.Cells[3, I + 1] := Engine.DxpId;
    if FGrid.ColCount>4 then FGrid.Cells[4,I+1]:=GameForEngineKind(Engine.Kind).Name;
  end;
  MeasureColumns;
end;

end.
