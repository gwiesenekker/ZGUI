program engine_environment_gui_check;
{$mode objfpc}{$H+}{$codepage utf8}
uses {$IFDEF UNIX}cthreads,{$ENDIF} Interfaces,Forms,Classes,SysUtils,Controls,StdCtrls,Grids,
 ComCtrls,Dialogs,Types,uGuiDialogs,uEngineEnvironmentForm,uEngineEnvironment,uEngineEditForm,uEngineRegistry,
 uEngineReadOnlyData,uChessPosition,uDraughtsPosition,uGamePosition,uEngineParamsJson;
var Checks:Integer;
procedure Check(B:Boolean;const S:string);begin Inc(Checks);if not B then raise Exception.Create(S);end;
type TProbe=class
 Cancel,RawJson,ReadOnlyData,Excluded:Boolean;Calls,AcceptedCalls:Integer;
 procedure Edit(Data:PtrInt);
 procedure Accepted(Sender:TObject;Engine:TExternalEngineDefinition;var Allow:Boolean);
end;
procedure TProbe.Accepted(Sender:TObject;Engine:TExternalEngineDefinition;var Allow:Boolean);
begin Inc(AcceptedCalls);Check(Engine.EnvironmentJson=CanonicalEngineEnvironment('{"PRIVATE":"edited"}'),'Acceptance callback sees private environment');
 Check(Engine.ReadOnlyDataJson=CanonicalEngineReadOnlyData('["data","networks/eval.nnue"]'),'Acceptance callback sees read-only declaration');
 Check(Engine.ExcludeDataJson=CanonicalEngineExcludeData('["logs","args.txt"]'),'Acceptance callback sees exclusions');Allow:=False;end;
procedure TProbe.Edit(Data:PtrInt);
var F:TForm;G:TStringGrid;Pages:TPageControl;Memo:TMemo;I:Integer;B:TButton;
begin
 F:=nil;for I:=0 to Screen.FormCount-1 do
  if ((not ReadOnlyData) and (Screen.Forms[I].Caption='Engine environment')) or
     (Excluded and (Screen.Forms[I].Caption='Engine excluded data')) or
     (ReadOnlyData and (Screen.Forms[I].Caption='Engine read-only data')) then F:=Screen.Forms[I];
 Check(F<>nil,'Environment editor opened');Inc(Calls);
 G:=TStringGrid(F.FindComponent('EnvironmentVariables'));Pages:=TPageControl(F.FindComponent('EnvironmentPages'));
 Check((G<>nil) and (Pages<>nil),'Table and JSON editor exist');
 if (ReadOnlyData or Excluded) and (Data=1) then begin
  if RawJson then begin
   Pages.ActivePageIndex:=1;
   TMemo(F.FindComponent('EnvironmentJson')).Text:='["'+ExtractFileName(ParamStr(0))+'"]';
  end else G.Cells[0,1]:=ExtractFileName(ParamStr(0));
  GuiTestLastConfirmationText:='';GuiTestConfirmationResult:=mrOk;
  try
   for I:=0 to F.ComponentCount-1 do
   if (F.Components[I] is TButton) and (TButton(F.Components[I]).Caption='OK') then
    TButton(F.Components[I]).Click;
  finally GuiTestConfirmationResult:=0;end;
  Check((F.ModalResult=mrNone) and (Pos(ExtractFileName(ParamStr(0)),GuiTestLastConfirmationText)>0),
   'Saving the executable identifies the entry and keeps the editor open');
 end;
 if Excluded then begin
  Check(G.ColCount=1,'Excluded editor has one path column');
  if RawJson then begin Pages.ActivePageIndex:=1;TMemo(F.FindComponent('EnvironmentJson')).Text:='["logs","args.txt"]';end
  else if Data=1 then begin
   G.Cells[0,1]:='';
   GuiTestFileDialogResult:=1;
   try
    for I:=0 to F.ComponentCount-1 do if F.Components[I] is TButton then begin
     B:=TButton(F.Components[I]);
     if B.Caption='Add file...' then begin
      GuiTestFileName:=ExtractFilePath(ParamStr(0))+'args.txt';B.Click;
     end else if B.Caption='Add folder...' then begin
      GuiTestFileName:=ExtractFilePath(ParamStr(0))+'logs';B.Click;
     end;
    end;
   finally GuiTestFileDialogResult:=-1;GuiTestFileName:='';end;
   Check((G.RowCount=3) and (G.Cells[0,1]='args.txt') and (G.Cells[0,2]='logs'),
    'File and folder pickers add installation-relative entries');
  end else begin G.RowCount:=3;G.Cells[0,1]:='logs';G.Cells[0,2]:='args.txt';end;
 end else if ReadOnlyData then begin
  Check(G.ColCount=1,'Read-only editor has one path column');
  if RawJson then begin Pages.ActivePageIndex:=1;Memo:=TMemo(F.FindComponent('EnvironmentJson'));Memo.Text:='["data","networks/eval.nnue"]';end
  else begin G.RowCount:=3;G.Cells[0,1]:='data';G.Cells[0,2]:='networks/eval.nnue';end;
 end
 else if RawJson then begin Pages.ActivePageIndex:=1;Memo:=TMemo(F.FindComponent('EnvironmentJson'));Memo.Text:='{ "PRIVATE": "edited" }';end
 else begin G.Cells[0,1]:='PRIVATE';G.Cells[1,1]:='edited';end;
 for I:=0 to F.ComponentCount-1 do if F.Components[I] is TButton then begin
  B:=TButton(F.Components[I]);
  if (Cancel and (B.Caption='Cancel')) or (not Cancel and (B.Caption='OK')) then begin B.Click;Exit;end;
 end;
 raise Exception.Create('No dialog action');
end;
var P:TProbe;Value,Original:string;Def:TExternalEngineDefinition;Editor:TEngineEditForm;
 Variant:TGameVariant;Kind:TExternalEngineKind;Grid:TStringGrid;I,Row:Integer;R:TRect;B:TButton;
begin
 RequireDerivedFormResource:=False;Application.Initialize;Application.CaptureExceptions:=False;
 P:=TProbe.Create;Def:=TExternalEngineDefinition.Create;Editor:=nil;Variant:=nil;
 try
  Value:='{ "PRIVATE": "original" }';Original:=Value;P.Cancel:=True;
  Application.QueueAsyncCall(@P.Edit,0);Check(not EditEngineEnvironment(nil,Value) and (Value=Original),'Cancel preserves exact JSON');
  P.Cancel:=False;Application.QueueAsyncCall(@P.Edit,0);Check(EditEngineEnvironment(nil,Value),'Table accepted');
  Check(Value=CanonicalEngineEnvironment('{"PRIVATE":"edited"}'),'Table returns canonical JSON');
  P.RawJson:=True;Application.QueueAsyncCall(@P.Edit,0);Check(EditEngineEnvironment(nil,Value),'Multiline JSON accepted');
  P.ReadOnlyData:=True;P.RawJson:=False;Value:='[]';P.Cancel:=True;
  Application.QueueAsyncCall(@P.Edit,0);Check(not EditEngineReadOnlyData(nil,ParamStr(0),Value) and (Value='[]'),'Cancel preserves declaration');
  P.Cancel:=False;Application.QueueAsyncCall(@P.Edit,1);Check(EditEngineReadOnlyData(nil,ParamStr(0),Value),'Path table accepted');
  Check(Value=CanonicalEngineReadOnlyData('["data","networks/eval.nnue"]'),'Path table returns canonical JSON');
  P.RawJson:=True;Application.QueueAsyncCall(@P.Edit,1);Check(EditEngineReadOnlyData(nil,ParamStr(0),Value),'Path JSON accepted');
  P.ReadOnlyData:=False;P.Excluded:=True;
  Value:='[]';
  for I:=0 to 1 do begin
   P.RawJson:=I=1;
   Application.QueueAsyncCall(@P.Edit,1);
   Check(EditEnginePaths(nil,ParamStr(0),'','[]',True,Value),'Exclusion editor accepts valid paths after rejecting executable');
   Check(Value=CanonicalEngineExcludeData('["logs","args.txt"]'),'Exclusions canonicalized');
  end;
  P.Excluded:=False;
  for Kind:=Low(Kind) to High(Kind) do begin
   if Kind=eekUci then Variant:=TChessVariant.Create else Variant:=TDraughtsVariant.Create;
   Def.Kind:=Kind;Def.EnvironmentJson:='{ "PRIVATE": "original" }';
   Editor:=TEngineEditForm.Create(nil,Variant);
   try
    Editor.LoadEngine(Def);Editor.Font.Size:=16;Editor.Show;Application.ProcessMessages;Grid:=nil;
    for I:=0 to Editor.ComponentCount-1 do if Editor.Components[I] is TStringGrid then Grid:=TStringGrid(Editor.Components[I]);
    Check(Grid<>nil,'Parameter grid found');Row:=0;
    for I:=1 to Grid.RowCount-1 do if Grid.Cells[0,I]='gui-environment' then Row:=I;
    Check((Row>0) and (Grid.Cells[2,Row]=Def.EnvironmentJson),'Registration environment loaded for '+Def.KindText);
    Grid.Row:=Row;Grid.TopRow:=Row;Application.ProcessMessages;R:=Grid.CellRect(2,Row);
    Application.QueueAsyncCall(@P.Edit,0);Grid.OnMouseUp(Grid,mbLeft,[],R.Left+2,R.Top+2);
    Check(Grid.Cells[2,Row]=CanonicalEngineEnvironment('{"PRIVATE":"edited"}'),'Single click edits environment');
    Row:=0;for I:=1 to Grid.RowCount-1 do if Grid.Cells[0,I]='gui-readonly-data' then Row:=I;
    Check((Row>0) and (Grid.Cells[2,Row]='[]'),'Empty read-only default for '+Def.KindText);
    Grid.Row:=Row;Grid.TopRow:=Row;Application.ProcessMessages;R:=Grid.CellRect(2,Row);
    P.ReadOnlyData:=True;Application.QueueAsyncCall(@P.Edit,0);Grid.OnMouseUp(Grid,mbLeft,[],R.Left+2,R.Top+2);
    Check(Grid.Cells[2,Row]=CanonicalEngineReadOnlyData('["data","networks/eval.nnue"]'),'Single click edits read-only declaration');P.ReadOnlyData:=False;
    Row:=0;for I:=1 to Grid.RowCount-1 do if Grid.Cells[0,I]='gui-exclude-data' then Row:=I;
    Check((Row>0) and (Grid.Cells[2,Row]='[]'),'Empty exclusion default for '+Def.KindText);
    Grid.Row:=Row;Grid.TopRow:=Row;Application.ProcessMessages;R:=Grid.CellRect(2,Row);
    P.Excluded:=True;Application.QueueAsyncCall(@P.Edit,0);Grid.OnMouseUp(Grid,mbLeft,[],R.Left+2,R.Top+2);
    Check(Grid.Cells[2,Row]=CanonicalEngineExcludeData('["logs","args.txt"]'),'Click edits exclusions');P.Excluded:=False;
    Editor.OnAccepted:=@P.Accepted;
    for I:=0 to Editor.ComponentCount-1 do if Editor.Components[I] is TButton then begin
     B:=TButton(Editor.Components[I]);if B.Caption='Launched correctly' then begin B.Click;Break;end;
    end;
    Editor.LoadEngine(nil);Row:=0;for I:=1 to Grid.RowCount-1 do if Grid.Cells[0,I]='gui-environment' then Row:=I;
    Check((Row>0) and (Grid.Cells[2,Row]='{}'),'New registration does not inherit prior editor overrides');
    Row:=0;for I:=1 to Grid.RowCount-1 do if Grid.Cells[0,I]='gui-readonly-data' then Row:=I;
    Check((Row>0) and (Grid.Cells[2,Row]='[]'),'New registration does not inherit read-only declaration');
    Row:=0;for I:=1 to Grid.RowCount-1 do if Grid.Cells[0,I]='gui-exclude-data' then Row:=I;
    Check((Row>0) and (Grid.Cells[2,Row]='[]'),'New registration starts without exclusions');
   finally Editor.Free;Editor:=nil;Variant.Free;Variant:=nil;end;
  end;
  Check(P.AcceptedCalls=3,'Each protocol acceptance callback ran');
  Check(P.Calls=17,'All modal edits completed');
  WriteLn('Engine environment GUI checks passed (',Checks,' checks)');
 finally Editor.Free;Variant.Free;Def.Free;P.Free;end;
end.
