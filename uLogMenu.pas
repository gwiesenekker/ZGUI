unit uLogMenu;
{$mode objfpc}{$H+}
interface
uses Controls;
type TLogNameProvider=function:string of object;
procedure AttachLogMenu(Memo:TWinControl; const SuggestedName:string;
  NameProvider:TLogNameProvider=nil);
implementation
uses Classes, StdCtrls, SynEdit, Forms, Dialogs, Menus, Clipbrd, SysUtils,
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
