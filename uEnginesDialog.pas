unit uEnginesDialog;

{$mode objfpc}{$H+}

interface

uses
  uGamePosition, uGuiLayout, Classes, Controls, Dialogs, ExtCtrls, Forms, Graphics, Grids, Menus, SysUtils,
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
    FDeleteItem: TMenuItem;
    FBusyTimer: TTimer;
    FRegistry: IEngineRegistryView;
    FBusyReasons: array of string;
    function BusyReason(Row: Integer): string;
    procedure RefreshBusyRows(Sender: TObject);
    procedure PrepareEngineCell(Sender:TObject; Col,Row:Integer; State:TGridDrawState);
    procedure PrepareEngineMenu(Sender: TObject);
    procedure BindRegistry;
    procedure SaveDraft(Draft: TExternalEngineList);
    procedure SetTargetVariant(Value:TGameVariant);
    procedure InstanceBudgetClick(Sender:TObject);
    procedure ClearInstanceCacheClick(Sender:TObject);
    procedure AddEngineClick(Sender: TObject);
    procedure DeleteEngineClick(Sender: TObject);
    function DxpPortConflict(AEngine: TExternalEngineDefinition;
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
    procedure DoHide;override;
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

  FEditingIndex := -1;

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
  FGrid.OnPrepareCanvas:=@PrepareEngineCell;
  FBusyTimer:=TTimer.Create(Self);
  FBusyTimer.Enabled:=False;
  FBusyTimer.Interval:=750;
  FBusyTimer.OnTimer:=@RefreshBusyRows;

  LPopup := TPopupMenu.Create(Self);
  LItem := TMenuItem.Create(Self);
  LItem.Caption := 'Add engine...';
  LItem.OnClick := @AddEngineClick;
  LPopup.Items.Add(LItem);
  LItem := TMenuItem.Create(Self);
  LPopup.OnPopup:=@PrepareEngineMenu;
  FDeleteItem:=LItem;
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
  BindRegistry;
  EnableAutoLayout;
end;

destructor TEnginesDialog.Destroy;
begin
  FreeAndNil(FAddForm);
  inherited Destroy;
end;

procedure TEnginesDialog.SetTargetVariant(Value:TGameVariant);
begin
  if Value=nil then raise EGamePositionError.Create('Missing engine editor game');
  FVariant:=Value;
end;

procedure TEnginesDialog.BindRegistry;
begin
  FRegistry := CurrentEngineRegistry;
  FEngines := FRegistry.Engines;
  RefreshGrid;
end;

procedure TEnginesDialog.SaveDraft(Draft: TExternalEngineList);
begin
  if FRegistry <> CurrentEngineRegistry then
    raise EConvertError.Create('Engine registrations changed. Reopen Engines before saving.');
  SaveExternalEngines(EnginesJsonFileName, Draft);
  FEditingIndex := -1;
  BindRegistry;
end;

procedure TEnginesDialog.DoShow;
begin
  if (FAddForm = nil) or not FAddForm.Visible then BindRegistry;
  FBusyTimer.Enabled:=Assigned(FOnEngineBusyCheck);
  inherited DoShow;
end;

procedure TEnginesDialog.DoHide;
begin
  FBusyTimer.Enabled:=False;
  inherited DoHide;
end;

function TEnginesDialog.BusyReason(Row: Integer): string;
begin
  Result:='';
  if Assigned(FOnEngineBusyCheck) and (Row>0) and (Row<=FEngines.Count) then
    Result:=FOnEngineBusyCheck(FEngines[Row-1]);
end;

procedure TEnginesDialog.RefreshBusyRows(Sender:TObject);
var Row:Integer; Reason:string;
begin
  SetLength(FBusyReasons,FEngines.Count+1);
  for Row:=1 to FEngines.Count do begin
    Reason:=BusyReason(Row);
    if Reason=FBusyReasons[Row] then Continue;
    FBusyReasons[Row]:=Reason;
    FGrid.InvalidateRow(Row);
  end;
end;

procedure TEnginesDialog.PrepareEngineCell(Sender:TObject; Col,Row:Integer; State:TGridDrawState);
begin
  if (Row>0) and (Row<Length(FBusyReasons)) and (FBusyReasons[Row]<>'') then begin
    FGrid.Canvas.Brush.Color:=clBtnFace;
    FGrid.Canvas.Font.Color:=clGrayText;
  end;
end;

procedure TEnginesDialog.PrepareEngineMenu(Sender:TObject);
begin
  FDeleteItem.Enabled:=(FGrid.Row>0) and (FGrid.Row<=FEngines.Count) and
    (BusyReason(FGrid.Row)='') and ((FAddForm=nil) or not FAddForm.Visible);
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
  Draft: TExternalEngineList;
  Problem: string;
begin
  Index := FGrid.Row - 1;
  if (Index < 0) or (Index >= FEngines.Count) then
    Exit;
  if (FAddForm <> nil) and FAddForm.Visible then begin
    ShowGuiOkDialog(Self, 'Engines', 'Close the engine editor before deleting a registration.');
    Exit;
  end;
  if Assigned(FOnEngineBusyCheck) then begin
    Problem := FOnEngineBusyCheck(FEngines[Index]);
    if Problem <> '' then begin ShowGuiOkDialog(Self, 'Engines', Problem); Exit; end;
  end;
  Draft := FRegistry.Draft;
  try
    Draft.Delete(Index);
    try SaveDraft(Draft);
    except on E:Exception do ShowGuiOkDialog(Self,'Engines',E.Message);end;
  finally Draft.Free; end;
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

function TEnginesDialog.CheckRegistration(AEngine:TExternalEngineDefinition):string;
begin
 if FRegistry<>CurrentEngineRegistry then
   Exit('Engine registrations changed. Close the editor and reopen Engines before saving.');
 Result:=EngineRegistrationConflict(AEngine,FEngines,FEditingIndex);
 if (Result='') and Assigned(FOnEngineBusyCheck) and (FEditingIndex>=0) and (FEditingIndex<FEngines.Count) then
  Result:=FOnEngineBusyCheck(FEngines[FEditingIndex]);
end;

procedure TEnginesDialog.EngineAccepted(Sender: TObject;
  AEngine: TExternalEngineDefinition; var AAccepted: Boolean);
var
  Copy: TExternalEngineDefinition;
  Draft: TExternalEngineList;
  OtherEngineName: string;
begin
  AAccepted := False;
  if AEngine = nil then
    Exit;
  OtherEngineName:=CheckRegistration(AEngine);
  if OtherEngineName<>'' then begin ShowGuiOkDialog(Self,'Engines',OtherEngineName);Exit;end;
  OtherEngineName := EngineNameConflict(AEngine, FEngines, FEditingIndex);
  if OtherEngineName <> '' then
  begin
    ShowGuiOkDialog(Self, 'Engines', OtherEngineName);
    Exit;
  end;
  if DxpPortConflict(AEngine, OtherEngineName) then
  begin
    ShowGuiOkDialog(Self, 'Engines',
      'DXP port ' + IntToStr(AEngine.DxpPort) +
      ' is already used by ' + OtherEngineName + '.');
    Exit;
  end;
  Draft := FRegistry.Draft;
  try
    if (FEditingIndex >= 0) and (FEditingIndex < Draft.Count) then
      Copy := Draft[FEditingIndex]
    else begin
      Copy := TExternalEngineDefinition.Create;
      Draft.Add(Copy);
    end;
    Copy.Assign(AEngine);
    try SaveDraft(Draft);
    except on E:Exception do begin ShowGuiOkDialog(Self,'Engines',E.Message);Exit;end;end;
  finally Draft.Free; end;
  AAccepted := True;
end;

procedure TEnginesDialog.OpenEngineEditor(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= FEngines.Count) then
    Exit;

  if BusyReason(AIndex+1)<>'' then Exit;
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
  if (ARow>0) and (ARow<Length(FBusyReasons)) and (FBusyReasons[ARow]<>'') then
    HintText:=FBusyReasons[ARow]+LineEnding+HintText;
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
  RefreshBusyRows(Self);
  MeasureColumns;
end;

end.
