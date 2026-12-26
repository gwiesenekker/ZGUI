unit uEngineEnvironmentForm;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes,Forms,uGuiLayout,StdCtrls,Grids,ComCtrls;
type
 TEngineEnvironmentDialog=class(TGuiLayoutForm)
 private
  FPathList,FExclude:Boolean;
  FOtherList,FIniFile:string;
  FExecutable:string;
  FInfo:TLabel;
  FAddFile,FAddFolder:TButton;
  FGrid:TStringGrid;
  FJson:TMemo;
  FPages:TPageControl;
  procedure ConfigurePaths(Excluded:Boolean);
  procedure PickPath(Sender:TObject);
  function TableJson:string;
  procedure FillTable(const AValue:string);
  procedure PageChanging(Sender:TObject;var AllowChange:Boolean);
  procedure AddRow(Sender:TObject);
  procedure RemoveRow(Sender:TObject);
  procedure Accept(Sender:TObject);
 public
  Value:string;
  constructor Create(AOwner:TComponent);override;
 end;
function EditEngineEnvironment(Owner:TCustomForm;var Value:string):Boolean;
function EditEngineReadOnlyData(Owner:TCustomForm;const Executable:string;var Value:string):Boolean;
function EditEnginePaths(Owner:TCustomForm;const Executable,IniFile,OtherList:string;
 Excluded:Boolean;var Value:string):Boolean;
implementation
uses SysUtils,Controls,ExtCtrls,Dialogs,Math,fpjson,uEngineEnvironment,uEngineReadOnlyData,uGuiDialogs,uEngineParamsJson;
constructor TEngineEnvironmentDialog.Create(AOwner:TComponent);
var Info:TLabel;Buttons,Tools:TPanel;TableTab,JsonTab:TTabSheet;B,CancelButton,AddButton:TButton;H:Integer;
begin
 inherited CreateNew(AOwner);
 Caption:='Engine environment';Position:=poDesigned;BorderStyle:=bsSizeable;
 if AOwner is TCustomForm then Font.Assign(TCustomForm(AOwner).Font);
 H:=MeasureGuiText('Ag',Font).cy;
 ClientWidth:=Max(620,MeasureGuiText('GWD_LMR_POLICY_LOGIT_THRESHOLD',Font).cx*2+80);
 ClientHeight:=Max(360,H*20);
 Info:=TLabel.Create(Self);FInfo:=Info;Info.Parent:=Self;Info.Align:=alTop;Info.AutoSize:=True;
 Info.WordWrap:=True;Info.BorderSpacing.Around:=8;
 Info.Caption:='Inherit the current environment and override these variables for this engine only.'+LineEnding+
   'Values are strings. An empty value sets an empty variable; removing a row restores inheritance.';
 Buttons:=TGuiLayoutPanel.Create(Self);Buttons.Parent:=Self;Buttons.Align:=alBottom;Buttons.BevelOuter:=bvNone;
 B:=TButton.Create(Self);B.Parent:=Buttons;B.Caption:='Cancel';B.Cancel:=True;B.ModalResult:=mrCancel;CancelButton:=B;
 B:=TButton.Create(Self);B.Parent:=Buttons;B.Caption:='OK';B.Default:=True;B.OnClick:=@Accept;
 LayoutFlow(Buttons,[CancelButton,B]);Buttons.AutoSize:=True;
 FPages:=TPageControl.Create(Self);FPages.Name:='EnvironmentPages';FPages.Parent:=Self;FPages.Align:=alClient;
 TableTab:=TTabSheet.Create(Self);TableTab.PageControl:=FPages;TableTab.Caption:='Variables';
 JsonTab:=TTabSheet.Create(Self);JsonTab.PageControl:=FPages;JsonTab.Caption:='JSON';
 Tools:=TGuiLayoutPanel.Create(Self);Tools.Parent:=TableTab;Tools.Align:=alBottom;Tools.BevelOuter:=bvNone;
 B:=TButton.Create(Self);B.Parent:=Tools;B.Caption:='Add';B.OnClick:=@AddRow;AddButton:=B;
 B:=TButton.Create(Self);B.Parent:=Tools;B.Caption:='Remove';B.OnClick:=@RemoveRow;
 FAddFile:=TButton.Create(Self);FAddFile.Caption:='Add file...';FAddFile.OnClick:=@PickPath;FAddFile.Visible:=False;
 FAddFolder:=TButton.Create(Self);FAddFolder.Caption:='Add folder...';FAddFolder.OnClick:=@PickPath;FAddFolder.Visible:=False;
 LayoutFlow(Tools,[AddButton,FAddFile,FAddFolder,B]);Tools.AutoSize:=True;
 FGrid:=TStringGrid.Create(Self);FGrid.Name:='EnvironmentVariables';FGrid.Parent:=TableTab;FGrid.Align:=alClient;
 FGrid.FixedCols:=0;FGrid.ColCount:=2;FGrid.RowCount:=2;FGrid.FixedRows:=1;
 FGrid.Cells[0,0]:='Name';FGrid.Cells[1,0]:='Value';
 FGrid.Options:=FGrid.Options+[goEditing,goColSizing,goThumbTracking];
 FGrid.AutoFillColumns:=True;FGrid.ColWidths[0]:=MeasureGuiText('GWD_LMR_POLICY_LOGIT_THRESHOLD',Font).cx+20;
 FJson:=TMemo.Create(Self);FJson.Name:='EnvironmentJson';FJson.Parent:=JsonTab;FJson.Align:=alClient;
 FJson.ScrollBars:=ssAutoBoth;FJson.WordWrap:=False;
 FPages.OnChanging:=@PageChanging;
 EnableAutoLayout;
end;
procedure TEngineEnvironmentDialog.ConfigurePaths(Excluded:Boolean);
begin
 FPathList:=True;FExclude:=Excluded;
 if Excluded then begin
  Caption:='Engine excluded data';
  FInfo.Caption:='Skip these files when creating private engine instances. Existing folders are recreated empty.'+LineEnding+
   'Enter relative paths such as logs or args.txt. Keep required files and read-only data out of this list.';
  FAddFile.Visible:=True;FAddFolder.Visible:=True;
 end else begin
 Caption:='Engine read-only data';
 FInfo.Caption:='Declare files or folders that this engine never modifies, relative to its installed directory.'+LineEnding+
  'Linux and Windows try symbolic links, then private copies. Exclude the executable and configuration files.'+LineEnding+
  'Use literal paths such as data or networks/eval.nnue. This declaration does not set file permissions.';
 end;
 FGrid.ColCount:=1;FGrid.Cells[0,0]:='Relative file or folder';
 FPages.Pages[0].Caption:='Files and folders';
end;
procedure TEngineEnvironmentDialog.PickPath(Sender:TObject);
var Picker:TOpenDialog;Relative:string;
begin
 if FExecutable='' then begin ShowGuiOkDialog(Self,Caption,'Choose the engine executable first.');Exit;end;
 if Sender=FAddFolder then Picker:=TSelectDirectoryDialog.Create(Self)
 else Picker:=TOpenDialog.Create(Self);
 try
  Picker.InitialDir:=ExtractFilePath(ExpandFileName(FExecutable));
  if Sender=FAddFolder then Picker.Title:='Select a folder to recreate empty'
  else Picker.Title:='Select a file to exclude';
  if not ExecuteGuiFileDialog(Picker) then Exit;
  Relative:=ExtractRelativePath(ExpandFileName(FExecutable),Picker.FileName);
  try
   with TJSONArray.Create([Relative]) do
   try
    ValidateEngineDataLists(FExecutable,FIniFile,EngineParamsFileName(FExecutable),FOtherList,AsJSON);
   finally Free;end;
  except on E:Exception do begin ShowGuiOkDialog(Self,Caption,E.Message);Exit;end;end;
  FGrid.EditorMode:=False;
  if FGrid.Cells[0,FGrid.RowCount-1]<>'' then AddRow(nil);
  FGrid.Cells[0,FGrid.RowCount-1]:=Relative;
 finally Picker.Free;end;
end;
function TEngineEnvironmentDialog.TableJson:string;
var Items:TJSONArray;Obj:TJSONObject;I:Integer;VarName:string;
begin
 FGrid.EditorMode:=False;
 if FPathList then begin
  Items:=TJSONArray.Create;
  try
   for I:=1 to FGrid.RowCount-1 do if FGrid.Cells[0,I]<>'' then Items.Add(FGrid.Cells[0,I]);
   if FExclude then Result:=CanonicalEngineExcludeData(Items.AsJSON)
   else Result:=CanonicalEngineReadOnlyData(Items.AsJSON);
  finally Items.Free;end;
  Exit;
 end;
 Obj:=TJSONObject.Create;
 try
  for I:=1 to FGrid.RowCount-1 do begin
   VarName:=FGrid.Cells[0,I];
   if (VarName='') and (FGrid.Cells[1,I]='') then Continue;
   Obj.Add(VarName,FGrid.Cells[1,I]);
  end;
  Result:=CanonicalEngineEnvironment(Obj.AsJSON);
 finally Obj.Free;end;
end;
procedure TEngineEnvironmentDialog.FillTable(const AValue:string);
var Items:TJSONArray;Obj:TJSONObject;I:Integer;
begin
 if FPathList then begin
  Items:=ParseEngineDataPaths(AValue,FExclude);
  try
   FGrid.RowCount:=Max(2,Items.Count+1);FGrid.Rows[1].Clear;
   for I:=0 to Items.Count-1 do FGrid.Cells[0,I+1]:=Items.Items[I].AsString;
   FJson.Text:=Items.FormatJSON;
  finally Items.Free;end;
  Exit;
 end;
 Obj:=ParseEngineEnvironment(AValue);
 try
  FGrid.RowCount:=Max(2,Obj.Count+1);FGrid.Rows[1].Clear;
  for I:=0 to Obj.Count-1 do begin FGrid.Cells[0,I+1]:=Obj.Names[I];FGrid.Cells[1,I+1]:=Obj.Items[I].AsString;end;
  FJson.Text:=Obj.FormatJSON;
 finally Obj.Free;end;
end;
procedure TEngineEnvironmentDialog.PageChanging(Sender:TObject;var AllowChange:Boolean);
begin
 try
  if FPages.ActivePageIndex=0 then begin FillTable(TableJson);end
  else FillTable(FJson.Text);
 except on E:Exception do begin AllowChange:=False;ShowGuiOkDialog(Self,Caption,E.Message);end;end;
end;
procedure TEngineEnvironmentDialog.AddRow(Sender:TObject);
begin FGrid.RowCount:=FGrid.RowCount+1;FGrid.Row:=FGrid.RowCount-1;FGrid.SetFocus;end;
procedure TEngineEnvironmentDialog.RemoveRow(Sender:TObject);
var I:Integer;
begin
 for I:=FGrid.Row to FGrid.RowCount-2 do FGrid.Rows[I].Assign(FGrid.Rows[I+1]);
 if FGrid.RowCount>2 then FGrid.RowCount:=FGrid.RowCount-1 else FGrid.Rows[1].Clear;
end;
procedure TEngineEnvironmentDialog.Accept(Sender:TObject);
begin
 try
  if FPathList then begin
   if FPages.ActivePageIndex=0 then Value:=TableJson else Value:=FJson.Text;
   if FExclude then begin
    Value:=CanonicalEngineExcludeData(Value);
    ValidateEngineDataLists(FExecutable,FIniFile,EngineParamsFileName(FExecutable),FOtherList,Value);
   end else begin
    Value:=CanonicalEngineReadOnlyData(Value);
    ValidateEngineDataLists(FExecutable,FIniFile,EngineParamsFileName(FExecutable),Value,FOtherList);
   end;
  end else if FPages.ActivePageIndex=0 then Value:=TableJson
  else Value:=CanonicalEngineEnvironment(FJson.Text);
  ModalResult:=mrOk;
 except on E:Exception do ShowGuiOkDialog(Self,Caption,E.Message);end;
end;
function EditEngineEnvironment(Owner:TCustomForm;var Value:string):Boolean;
var Form:TEngineEnvironmentDialog;
begin
 Form:=TEngineEnvironmentDialog.Create(Owner);
 try
  Form.FillTable(Value);CenterFormOnOwner(Form,Owner);Result:=Form.ShowModal=mrOk;
  if Result then Value:=Form.Value;
 finally Form.Free;end;
end;
function EditEngineReadOnlyData(Owner:TCustomForm;const Executable:string;var Value:string):Boolean;
begin Result:=EditEnginePaths(Owner,Executable,'','[]',False,Value);end;
function EditEnginePaths(Owner:TCustomForm;const Executable,IniFile,OtherList:string;
 Excluded:Boolean;var Value:string):Boolean;
var Form:TEngineEnvironmentDialog;
begin
 Form:=TEngineEnvironmentDialog.Create(Owner);
 try
  Form.FExecutable:=Executable;Form.FOtherList:=OtherList;Form.FIniFile:=IniFile;
  Form.ConfigurePaths(Excluded);Form.FillTable(Value);CenterFormOnOwner(Form,Owner);
  Result:=Form.ShowModal=mrOk;if Result then Value:=Form.Value;
 finally Form.Free;end;
end;
end.
