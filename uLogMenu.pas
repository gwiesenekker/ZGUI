unit uLogMenu;
{$mode objfpc}{$H+}
interface
uses Classes,Controls,SynEdit,SynEditMiscClasses,Menus,uPreferences;
type TLogNameProvider=function:string of object;
  TFilteredLog=class(TSynEdit)
  private
    FFilters:array[TLogColor] of TMenuItem;
    FLevels:array of TLogColor;
    FPalette:TLogColors;
    FUseUiSize:Boolean;
    procedure MarkLine(Sender:TObject;Line:Integer;var Special:Boolean;AMarkup:TSynSelectedColor);
  public
    procedure Configure(const SuggestedName:string;NameProvider:TLogNameProvider;
      First,Last:TLogColor;OnFilter:TNotifyEvent);
    procedure ApplyAppearance(const Prefs:TGuiPreferences;Kind:TLogKind);
    procedure SyncUiSize;
    procedure ResetLines;
    procedure AppendEvent(Role:TLogColor;const TextLine:string);
    procedure AppendGameLine(const TextLine:string);
    procedure FollowTail;
  end;

procedure AttachLogMenu(Memo:TWinControl; const SuggestedName:string;
  NameProvider:TLogNameProvider=nil);
implementation
uses uLogHighlighter, Graphics, Math, uNotationStyles, StdCtrls, Forms, Dialogs, Clipbrd, SysUtils,
  uGuiDialogs, uAtomicFile;

type
  TLogMenu=class(TPopupMenu)
  private
    FLog:TWinControl;
    FSuggestedName:string;
    FNameProvider:TLogNameProvider;
    FCopyItem,FSelectItem,FSaveItem:TMenuItem;
    function LogText:string;
    function Selection:string;
    procedure UpdateItems(Sender:TObject);
    procedure CopySelection(Sender:TObject);
    procedure SelectLog(Sender:TObject);
    procedure SaveLog(Sender:TObject);
  end;

procedure AttachLogMenu(Memo:TWinControl; const SuggestedName:string; NameProvider:TLogNameProvider);
var Menu:TLogMenu;
begin
  if not ((Memo is TMemo) or (Memo is TSynEdit)) then
    raise EArgumentException.Create('Unsupported log control');
  Menu:=TLogMenu.Create(Memo);
  Menu.FLog:=Memo;
  Menu.FSuggestedName:=SuggestedName;
  Menu.FNameProvider:=NameProvider;
  Menu.FCopyItem:=NewItem('Copy',0,False,False,@Menu.CopySelection,0,'');
  Menu.FSelectItem:=NewItem('Select All',0,False,False,@Menu.SelectLog,0,'');
  Menu.FSaveItem:=NewItem('Save As...',0,False,False,@Menu.SaveLog,0,'');
  Menu.Items.Add(Menu.FCopyItem);
  Menu.Items.Add(Menu.FSelectItem);
  Menu.Items.Add(NewLine);
  Menu.Items.Add(Menu.FSaveItem);
  Menu.OnPopup:=@Menu.UpdateItems;
  Memo.PopupMenu:=Menu;
end;

procedure TFilteredLog.Configure(const SuggestedName:string;NameProvider:TLogNameProvider;
  First,Last:TLogColor;OnFilter:TNotifyEvent);
const Labels:array[TLogColor] of string=('Orchestrator','Runner','Engine','INFO','WARNING','ERROR');
var Role:TLogColor;
begin
  ResetLines;
  Align:=alClient;ReadOnly:=True;ScrollBars:=ssAutoBoth;
  Gutter.Visible:=False;RightGutter.Visible:=False;RightEdge:=0;WantTabs:=False;
  Color:=clWhite;ParentFont:=False;Font.Name:=DefaultNotationFontName;
  Font.Quality:=fqDefault;Font.Color:=clBlack;
  Highlighter:=TLogHighlighter.Create(Self);
  OnSpecialLineMarkup:=@MarkLine;
  AttachLogMenu(Self,SuggestedName,NameProvider);
  PopupMenu.Items.Add(NewLine);
  for Role:=First to Last do begin
    FFilters[Role]:=NewItem(Labels[Role],0,True,True,OnFilter,0,'');
    FFilters[Role].AutoCheck:=True;
    PopupMenu.Items.Add(FFilters[Role]);
  end;
end;

procedure TFilteredLog.MarkLine(Sender:TObject;Line:Integer;var Special:Boolean;AMarkup:TSynSelectedColor);
begin
  if (Line<1) or (Line>Length(FLevels)) then Exit;
  Special:=True;
  AMarkup.Background:=clNone;
  AMarkup.Foreground:=FPalette[FLevels[Line-1]];
end;

procedure TFilteredLog.ApplyAppearance(const Prefs:TGuiPreferences;Kind:TLogKind);
begin
  FPalette:=Prefs.LogColors;
  Font.Name:=Prefs.LogFonts[Kind].Name;
  FUseUiSize:=Prefs.LogFonts[Kind].Size=0;
  if FUseUiSize then SyncUiSize else Font.Size:=Prefs.LogFonts[Kind].Size;
  Invalidate;
end;

procedure TFilteredLog.SyncUiSize;
begin
  if FUseUiSize and (Owner is TCustomForm) then
    Font.Size:=UiFontPointSize(TCustomForm(Owner).Font);
end;

procedure TFilteredLog.ResetLines;
begin
  FLevels:=nil;
  Clear;
end;

procedure TFilteredLog.AppendEvent(Role:TLogColor;const TextLine:string);
var N:Integer;
begin
  if not FFilters[Role].Checked then Exit;
  N:=Length(FLevels);
  SetLength(FLevels,N+1);FLevels[N]:=Role;
  if N=0 then Lines[0]:=TextLine else Lines.Add(TextLine);
end;

procedure TFilteredLog.AppendGameLine(const TextLine:string);
var P:Integer;TagText:string;
begin
  // Only inspect the source tag, never tags in an engine's output.
  P:=Pos('[',TextLine);
  TagText:=Copy(TextLine,P,Pos(']',TextLine)-P+1);
  if TagText='[orchestrator]' then AppendEvent(lcOrchestrator,TextLine)
  else if (TagText='[runner]') or (TagText='[gui]') or (TagText='') then AppendEvent(lcRunner,TextLine)
  else if TagText='[engine]' then AppendEvent(lcEngine,TextLine)
  else AppendEvent(lcEngine,Copy(TextLine,1,P-1)+'[engine] '+Copy(TextLine,P,MaxInt));
end;

procedure TFilteredLog.FollowTail;
begin
  ClearUndo;
  if not SelAvail then TopLine:=Max(1,Lines.Count-LinesInWindow+1);
end;

function TLogMenu.LogText:string;
begin
  if FLog is TMemo then Result:=TMemo(FLog).Text
  else Result:=TSynEdit(FLog).Text;
end;

function TLogMenu.Selection:string;
begin
  if FLog is TMemo then Result:=TMemo(FLog).SelText
  else Result:=TSynEdit(FLog).SelText;
end;

procedure TLogMenu.UpdateItems(Sender:TObject);
begin
  FCopyItem.Enabled:=Selection<>'';
  FSelectItem.Enabled:=LogText<>'';
  FSaveItem.Enabled:=FSelectItem.Enabled;
end;

procedure TLogMenu.CopySelection(Sender:TObject);
begin
  if Selection<>'' then Clipboard.AsText:=Selection;
end;

procedure TLogMenu.SelectLog(Sender:TObject);
begin
  if FLog is TMemo then TMemo(FLog).SelectAll else TSynEdit(FLog).SelectAll;
end;

procedure TLogMenu.SaveLog(Sender:TObject);
var Dialog:TSaveDialog;Snapshot:string;
begin
  Snapshot:=LogText;
  Dialog:=TSaveDialog.Create(nil);
  try
    Dialog.Title:='Save log as';
    if Assigned(FNameProvider) then Dialog.FileName:=FNameProvider()
    else Dialog.FileName:=FSuggestedName;
    Dialog.DefaultExt:='txt';
    Dialog.Filter:='Text files (*.txt)|*.txt|All files (*.*)|*.*';
    Dialog.Options:=Dialog.Options+[ofPathMustExist,ofOverwritePrompt,ofEnableSizing];
    if not ExecuteGuiFileDialog(Dialog) then Exit;
    try
      WriteTextFileAtomically(Dialog.FileName,Snapshot);
    except on E:Exception do
      ShowGuiOkDialog(GetParentForm(FLog),Dialog.Title,'Could not save log: '+E.Message);
    end;
  finally Dialog.Free;end;
end;

end.
