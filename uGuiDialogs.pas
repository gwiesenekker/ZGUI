unit uGuiDialogs;

{$mode objfpc}{$H+}

interface

uses
  Classes, Forms, Types, Dialogs, Graphics, StdCtrls;

{$IFDEF GWDGUI_NONINTERACTIVE_TEST}
var GuiTestConfirmationResult: Integer = 0;
    GuiTestChoiceOnShow: TNotifyEvent = nil;
    GuiTestTextOnShow: TNotifyEvent = nil;
    GuiTestConfirmationOnShow: TNotifyEvent = nil;
    GuiTestLastConfirmationText: string = '';
    GuiTestFileDialogResult: Integer = -1;
    GuiTestFileName, GuiTestFileTitle, GuiTestFileFilter, GuiTestFileExtension: string;
{$ENDIF}

// Measures explicit lines with the supplied font. CRLF, CR and LF are accepted;
// a trailing newline contributes one empty line. No automatic wrapping is applied.
function MeasureGuiText(const AText:string; AFont:TFont):TSize;
procedure AttachLogMenu(Memo:TMemo; const SuggestedName:string);
function ExecuteGuiFileDialog(Dialog: TOpenDialog): Boolean;
function ShowGuiChoiceDialog(AOwner: TCustomForm; const ACaption,
  AText: string; AChoices: TStrings; const AAcceptCaption: string = 'OK'): Integer;
function ShowGuiConfirmationDialog(AOwner: TCustomForm; const ACaption,
  AText, AAcceptCaption, ARejectCaption: string; ARejectResult: Integer;
  ADefaultToCancel: Boolean = False): Integer;
function ShowGuiOkDialog(AOwner: TCustomForm; const ACaption,
  AText: string): Integer;
function ShowGuiTextDialog(AOwner: TCustomForm; const ACaption,
  AText: string): Integer;
procedure CenterFormInWorkArea(AForm: TCustomForm; const AWorkArea: TRect);
procedure CenterFormOnPrimaryMonitor(AForm: TCustomForm);
procedure CenterFormOnMonitorIndex(AForm: TCustomForm; AMonitorIndex: Integer);
procedure CenterFormOnLaptopPanel(AForm: TCustomForm;
  AFallbackMonitorIndex: Integer = 0);
procedure CenterFormOnMouseMonitor(AForm: TCustomForm);
procedure CenterFormOnOwner(AForm, AOwner: TCustomForm);
procedure ShowFormCenteredOnOwner(AForm, AOwner: TCustomForm);

implementation

uses
  Controls, ExtCtrls, Math, Process, Menus, Clipbrd, SysUtils, uPlatformProcess, uAtomicFile;

type
  TLogMenu=class(TPopupMenu)
  private
    FLog:TMemo;
    FSuggestedName:string;
    FCopyItem,FSelectItem,FSaveItem:TMenuItem;
    procedure UpdateItems(Sender:TObject);
    procedure CopySelection(Sender:TObject);
    procedure SelectLog(Sender:TObject);
    procedure SaveLog(Sender:TObject);
  end;

procedure AttachLogMenu(Memo:TMemo; const SuggestedName:string);
var Menu:TLogMenu;
begin
  Menu:=TLogMenu.Create(Memo);
  Menu.FLog:=Memo;
  Menu.FSuggestedName:=SuggestedName;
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

procedure TLogMenu.UpdateItems(Sender:TObject);
begin
  FCopyItem.Enabled:=FLog.SelLength>0;
  FSelectItem.Enabled:=FLog.GetTextLen>0;
  FSaveItem.Enabled:=FSelectItem.Enabled;
end;

procedure TLogMenu.CopySelection(Sender:TObject);
begin
  if FLog.SelLength>0 then Clipboard.AsText:=FLog.SelText;
end;

procedure TLogMenu.SelectLog(Sender:TObject);
begin
  FLog.SelectAll;
end;

procedure TLogMenu.SaveLog(Sender:TObject);
var Dialog:TSaveDialog;Snapshot:string;
begin
  Snapshot:=FLog.Text;
  Dialog:=TSaveDialog.Create(nil);
  try
    Dialog.Title:='Save log as';
    Dialog.FileName:=FSuggestedName;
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

function MeasureGuiText(const AText:string; AFont:TFont):TSize;
var Bitmap:TBitmap;Text,Line:string;I,Start,LineHeight:Integer;Extent:TSize;
  procedure AddLine(const Value:string);
  begin
    Extent:=Bitmap.Canvas.TextExtent(Value);
    if Extent.cx>Result.cx then Result.cx:=Extent.cx;
    Inc(Result.cy,Max(LineHeight,Extent.cy));
  end;
begin
  Result.cx:=0;Result.cy:=0;
  if AText='' then Exit;
  Bitmap:=TBitmap.Create;
  try
    if AFont<>nil then Bitmap.Canvas.Font.Assign(AFont);
    LineHeight:=Bitmap.Canvas.TextHeight('Ag');
    Text:=StringReplace(AText,#13#10,#10,[rfReplaceAll]);
    Text:=StringReplace(Text,#13,#10,[rfReplaceAll]);
    Start:=1;
    for I:=1 to Length(Text) do if Text[I]=#10 then begin
      Line:=Copy(Text,Start,I-Start);AddLine(Line);Start:=I+1;
    end;
    AddLine(Copy(Text,Start,MaxInt));
  finally Bitmap.Free;end;
end;

function ExecuteGuiFileDialog(Dialog: TOpenDialog): Boolean;
begin
  {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
  GuiTestFileTitle:=Dialog.Title; GuiTestFileFilter:=Dialog.Filter; GuiTestFileExtension:=Dialog.DefaultExt;
  if GuiTestFileDialogResult<0 then raise EInvalidOperation.Create('Unexpected file dialog: '+Dialog.Title);
  Result:=GuiTestFileDialogResult=1;
  if Result then Dialog.FileName:=GuiTestFileName;
  {$ELSE}
  Result:=Dialog.Execute;
  {$ENDIF}
end;

const
  DialogWidth = 400;
  DialogMargin = 20;
  DialogButtonTopMargin = 18;
  DialogButtonHeight = 28;
  DialogBottomMargin = 18;
  DialogMinTextHeight = 44;
  DialogMaxTextHeight = 220;

procedure ClampFormToWorkArea(AForm: TCustomForm; const AWorkArea: TRect);
begin
  if AForm = nil then
    Exit;

  if AForm.Left < AWorkArea.Left then
    AForm.Left := AWorkArea.Left;
  if AForm.Top < AWorkArea.Top then
    AForm.Top := AWorkArea.Top;
  if AForm.Left + AForm.Width > AWorkArea.Right then
    AForm.Left := AWorkArea.Right - AForm.Width;
  if AForm.Top + AForm.Height > AWorkArea.Bottom then
    AForm.Top := AWorkArea.Bottom - AForm.Height;
  if AForm.Left < AWorkArea.Left then
    AForm.Left := AWorkArea.Left;
  if AForm.Top < AWorkArea.Top then
    AForm.Top := AWorkArea.Top;
end;

procedure CenterFormInWorkArea(AForm: TCustomForm; const AWorkArea: TRect);
begin
  if AForm = nil then
    Exit;

  AForm.Position := poDesigned;
  AForm.Left := AWorkArea.Left + ((AWorkArea.Width - AForm.Width) div 2);
  AForm.Top := AWorkArea.Top + ((AWorkArea.Height - AForm.Height) div 2);
  ClampFormToWorkArea(AForm, AWorkArea);
end;

procedure CenterFormOnPrimaryMonitor(AForm: TCustomForm);
begin
  CenterFormInWorkArea(AForm, Screen.PrimaryMonitor.WorkareaRect);
end;

procedure CenterFormOnMonitorIndex(AForm: TCustomForm; AMonitorIndex: Integer);
begin
  if (AMonitorIndex >= 0) and (AMonitorIndex < Screen.MonitorCount) then
    CenterFormInWorkArea(AForm, Screen.Monitors[AMonitorIndex].WorkareaRect)
  else
    CenterFormOnPrimaryMonitor(AForm);
end;

function XRandrLineIsLaptopPanel(const ALine: string): Boolean;
var
  LLine: string;
begin
  LLine := LowerCase(Trim(ALine));
  Result := (Pos(' connected', LLine) > 0) and
    ((Pos('edp', LLine) = 1) or (Pos('lvds', LLine) = 1) or
    (Pos('dsi', LLine) = 1));
end;

function TryParseXRandrGeometryToken(const AToken: string; out ARect: TRect): Boolean;
var
  H: Integer;
  I: Integer;
  Sign2: Integer;
  W: Integer;
  X: Integer;
  XSep: Integer;
  Y: Integer;

  function ParseSignedInt(const S: string; out AValue: Integer): Boolean;
  var
    Code: Integer;
  begin
    Val(S, AValue, Code);
    Result := Code = 0;
  end;

begin
  Result := False;
  XSep := Pos('x', AToken);
  if XSep <= 1 then
    Exit;

  Sign2 := 0;
  for I := XSep + 1 to Length(AToken) do
    if (AToken[I] = '+') or (AToken[I] = '-') then
    begin
      Sign2 := I;
      Break;
    end;
  if Sign2 <= XSep + 1 then
    Exit;

  I := Sign2 + 1;
  while (I <= Length(AToken)) and not ((AToken[I] = '+') or
    (AToken[I] = '-')) do
    Inc(I);
  if I > Length(AToken) then
    Exit;

  if not ParseSignedInt(Copy(AToken, 1, XSep - 1), W) then
    Exit;
  if not ParseSignedInt(Copy(AToken, XSep + 1, Sign2 - XSep - 1), H) then
    Exit;
  if not ParseSignedInt(Copy(AToken, Sign2, I - Sign2), X) then
    Exit;
  if not ParseSignedInt(Copy(AToken, I, Length(AToken) - I + 1), Y) then
    Exit;
  if (W <= 0) or (H <= 0) then
    Exit;

  ARect := Rect(X, Y, X + W, Y + H);
  Result := True;
end;

function TryParseXRandrGeometryLine(const ALine: string; out ARect: TRect): Boolean;
var
  I: Integer;
  Parts: TStringList;
begin
  Result := False;
  Parts := TStringList.Create;
  try
    ExtractStrings([' ', #9], [], PChar(ALine), Parts);
    for I := 0 to Parts.Count - 1 do
      if TryParseXRandrGeometryToken(Parts[I], ARect) then
        Exit(True);
  finally
    Parts.Free;
  end;
end;

function TryGetLaptopPanelRectFromXRandr(out ARect: TRect): Boolean;
{$IFNDEF WINDOWS}
var
  I: Integer;
  Lines: TStringList;
  Proc: TProcess;
{$ENDIF}
begin
  Result := False;
{$IFDEF WINDOWS}
  ARect := Rect(0, 0, 0, 0);
  Exit;
{$ELSE}
  Lines := TStringList.Create;
  Proc := TProcess.Create(nil);
  try
    Proc.Executable := 'xrandr';
    Proc.Parameters.Add('--query');
    Proc.Options := [poUsePipes];
    try
      ExecuteAuxiliaryProcess(Proc);
      Lines.Text := ReadAuxiliaryProcessOutput(Proc);
      if Proc.ExitStatus <> 0 then Exit;
    except
      Exit;
    end;

    for I := 0 to Lines.Count - 1 do
      if XRandrLineIsLaptopPanel(Lines[I]) and
        TryParseXRandrGeometryLine(Lines[I], ARect) then
        Exit(True);
  finally
    Proc.Free;
    Lines.Free;
  end;
{$ENDIF}
end;

procedure CenterFormOnLaptopPanel(AForm: TCustomForm;
  AFallbackMonitorIndex: Integer);
var
  LRect: TRect;
begin
  if TryGetLaptopPanelRectFromXRandr(LRect) then
    CenterFormInWorkArea(AForm, LRect)
  else
    CenterFormOnMonitorIndex(AForm, AFallbackMonitorIndex);
end;

procedure CenterFormOnMouseMonitor(AForm: TCustomForm);
begin
  CenterFormInWorkArea(AForm,
    Screen.MonitorFromPoint(Mouse.CursorPos).WorkareaRect);
end;

procedure CenterFormOnOwner(AForm, AOwner: TCustomForm);
begin
  if AForm = nil then
    Exit;

  if AOwner = nil then
  begin
    CenterFormOnPrimaryMonitor(AForm);
    Exit;
  end;

  AForm.Position := poDesigned;
  AForm.Left := AOwner.Left + ((AOwner.Width - AForm.Width) div 2);
  AForm.Top := AOwner.Top + ((AOwner.Height - AForm.Height) div 2);
end;

procedure ShowFormCenteredOnOwner(AForm, AOwner: TCustomForm);
begin
  if AForm = nil then
    Exit;
  CenterFormOnOwner(AForm, AOwner);
  AForm.Show;
  AForm.BringToFront;
end;

function WrappedTextHeight(ADialog: TForm; const AText: string;
  AWidth: Integer): Integer;
var
  ApproxCharsPerLine: Integer;
  I: Integer;
  LineCount: Integer;
  LinePart: string;
  Lines: TStringList;
begin
  Result := DialogMinTextHeight;
  if AWidth <= 0 then
    Exit;

  ApproxCharsPerLine := Max(1, AWidth div Max(1,
    ADialog.Canvas.TextWidth('n')));
  Lines := TStringList.Create;
  try
    Lines.Text := StringReplace(AText, LineEnding, #10, [rfReplaceAll]);
    LineCount := 0;
    for I := 0 to Lines.Count - 1 do
    begin
      LinePart := Lines[I];
      if LinePart = '' then
        Inc(LineCount)
      else
        Inc(LineCount, Max(1, Ceil(Length(LinePart) / ApproxCharsPerLine)));
    end;
    Result := LineCount * (ADialog.Canvas.TextHeight('Wg') + 3);
    Result := Max(DialogMinTextHeight, Min(DialogMaxTextHeight, Result));
  finally
    Lines.Free;
  end;
end;

function ShowGuiChoiceDialog(AOwner: TCustomForm; const ACaption,
  AText: string; AChoices: TStrings; const AAcceptCaption: string): Integer;
var Dialog: TForm; Prompt: TLabel; Choices: TListBox; Button: TButton;
begin
  Result := -1;
  if (AChoices = nil) or (AChoices.Count = 0) then Exit;
  Dialog := TForm.Create(AOwner);
  try
    Dialog.BorderStyle := bsDialog; Dialog.Caption := ACaption;
    Dialog.ClientWidth := 460; Dialog.ClientHeight := 290;
    Prompt := TLabel.Create(Dialog); Prompt.Parent := Dialog;
    Prompt.SetBounds(20, 16, 420, 40); Prompt.AutoSize := False;
    Prompt.WordWrap := True; Prompt.Caption := AText;
    Choices := TListBox.Create(Dialog); Choices.Parent := Dialog;
    Choices.Name := 'Choices'; Choices.SetBounds(20, 60, 420, 170);
    Choices.Items.Assign(AChoices); Choices.ItemIndex := 0;
    Dialog.ActiveControl := Choices;
    Button := TButton.Create(Dialog); Button.Parent := Dialog;
    Button.Name := 'ChooseButton'; Button.Caption := AAcceptCaption;
    Button.SetBounds(252, 248, 90, 28); Button.ModalResult := mrOK;
    Button.Default := True; Dialog.DefaultControl := Button;
    Button := TButton.Create(Dialog); Button.Parent := Dialog;
    Button.Name := 'CancelButton'; Button.Caption := 'Cancel';
    Button.SetBounds(350, 248, 90, 28); Button.ModalResult := mrCancel;
    Button.Cancel := True; Dialog.CancelControl := Button;
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
    if not Assigned(GuiTestChoiceOnShow) then
      raise EInvalidOperation.Create('Unexpected choice dialog: ' + ACaption);
    Dialog.OnShow := GuiTestChoiceOnShow;
    {$ENDIF}
    CenterFormOnOwner(Dialog, AOwner);
    if Dialog.ShowModal = mrOK then Result := Choices.ItemIndex;
  finally Dialog.Free; end;
end;

function ShowGuiConfirmationDialog(AOwner: TCustomForm; const ACaption,
  AText, AAcceptCaption, ARejectCaption: string; ARejectResult: Integer;
  ADefaultToCancel: Boolean): Integer;
var
  AcceptLeft: Integer;
  Button: TButton;
  ButtonTop: Integer;
  CancelLeft: Integer;
  Dialog: TForm;
  RejectLeft: Integer;
  TextHeight: Integer;
  TextWidth: Integer;
  PromptLabel: TLabel;
begin
  {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
  GuiTestLastConfirmationText := AText;
  if not Assigned(GuiTestConfirmationOnShow) then
  begin
    if GuiTestConfirmationResult <> 0 then Exit(GuiTestConfirmationResult);
    raise EInvalidOperation.Create('Unexpected dialog (' + ACaption + '): ' + AText);
  end;
  {$ENDIF}
  Dialog := TForm.Create(AOwner);
  try
    Dialog.BorderStyle := bsDialog;
    Dialog.Caption := ACaption;
    Dialog.ClientWidth := DialogWidth;
    Dialog.Color := clBtnFace;
    Dialog.ModalResult := mrCancel;
    TextWidth := Dialog.ClientWidth - (2 * DialogMargin);
    TextHeight := WrappedTextHeight(Dialog, AText, TextWidth);
    ButtonTop := DialogMargin + TextHeight + DialogButtonTopMargin;
    Dialog.ClientHeight := ButtonTop + DialogButtonHeight + DialogBottomMargin;

    PromptLabel := TLabel.Create(Dialog);
    PromptLabel.Parent := Dialog;
    PromptLabel.AutoSize := False;
    PromptLabel.SetBounds(DialogMargin, DialogMargin, TextWidth, TextHeight);
    PromptLabel.WordWrap := True;
    PromptLabel.Caption := AText;

    CancelLeft := Dialog.ClientWidth - DialogMargin - 80;
    RejectLeft := CancelLeft - 94;
    AcceptLeft := RejectLeft - 86;
    if ARejectCaption = '' then
      AcceptLeft := RejectLeft;

    Button := TButton.Create(Dialog);
    Button.Parent := Dialog;
    Button.Caption := AAcceptCaption;
    Button.ModalResult := mrYes;
    Button.SetBounds(AcceptLeft, ButtonTop, 80, DialogButtonHeight);
    Dialog.DefaultControl := Button;

    if ARejectCaption <> '' then
    begin
      Button := TButton.Create(Dialog);
      Button.Parent := Dialog;
      Button.Caption := ARejectCaption;
      Button.ModalResult := ARejectResult;
      Button.SetBounds(RejectLeft, ButtonTop, 88, DialogButtonHeight);
    end;

    Button := TButton.Create(Dialog);
    Button.Parent := Dialog;
    Button.Caption := 'Cancel';
    Button.ModalResult := mrCancel;
    Button.SetBounds(CancelLeft, ButtonTop, 80, DialogButtonHeight);
    Dialog.CancelControl := Button;
    if ADefaultToCancel then
    begin
      Dialog.DefaultControl := Button;
      Dialog.ActiveControl := Button;
    end;
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
    if Assigned(GuiTestConfirmationOnShow) then
      Dialog.OnShow := GuiTestConfirmationOnShow;
    {$ENDIF}

    CenterFormOnOwner(Dialog, AOwner);
    Result := Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

function ShowGuiOkDialog(AOwner: TCustomForm; const ACaption,
  AText: string): Integer;
begin
  Result := ShowGuiConfirmationDialog(AOwner, ACaption, AText, 'OK', '',
    mrCancel);
end;

function ShowGuiTextDialog(AOwner: TCustomForm; const ACaption,
  AText: string): Integer;
var
  Button: TButton;
  ButtonPanel: TPanel;
  Dialog: TForm;
  Memo: TMemo;
begin
  {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
  if not Assigned(GuiTestTextOnShow) then
    raise EInvalidOperation.Create('Unexpected dialog (' + ACaption + '): ' + AText);
  {$ENDIF}
  Dialog := TForm.Create(AOwner);
  try
    Dialog.Caption := ACaption;
    Dialog.Position := poDesigned;
    Dialog.Color := clBtnFace;
    Dialog.BorderStyle := bsSizeable;
    Dialog.Width := 760;
    Dialog.Height := 520;
    Dialog.Constraints.MinWidth := 420;
    Dialog.Constraints.MinHeight := 260;

    ButtonPanel := TPanel.Create(Dialog);
    ButtonPanel.Parent := Dialog;
    ButtonPanel.Align := alBottom;
    ButtonPanel.Height := 52;
    ButtonPanel.BevelOuter := bvNone;

    Button := TButton.Create(Dialog);
    Button.Parent := ButtonPanel;
    Button.Caption := 'OK';
    Button.ModalResult := mrOk;
    Button.SetBounds(ButtonPanel.ClientWidth - DialogMargin - 80, 12, 80,
      DialogButtonHeight);
    Button.Anchors := [akTop, akRight];
    Dialog.DefaultControl := Button;
    Dialog.CancelControl := Button;

    Memo := TMemo.Create(Dialog);
    Memo.Parent := Dialog;
    Memo.Align := alClient;
    Memo.BorderSpacing.Around := DialogMargin;
    Memo.ReadOnly := True;
    Memo.ScrollBars := ssBoth;
    Memo.WordWrap := False;
    Memo.Lines.Text := AText;
    Memo.SelStart := 0;
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
    Dialog.OnShow:=GuiTestTextOnShow;
    {$ENDIF}

    CenterFormOnOwner(Dialog, AOwner);
    Result := Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

end.
