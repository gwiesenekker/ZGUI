unit uLogHighlighter;
{$mode objfpc}{$H+}
interface
uses Classes, Graphics, SynEditHighlighter;

type
  TLogHighlighter=class(TSynCustomHighlighter)
  private
    FLine:string;
    FStart,FNext,FKind,FTagEnd:Integer;
    FStyles:array[0..2] of TSynHighlighterAttributes;
  protected
    function GetDefaultAttribute(Index:Integer):TSynHighlighterAttributes;override;
  public
    constructor Create(AOwner:TComponent);override;
    procedure SetLine(const NewValue:string;LineNumber:Integer);override;
    procedure Next;override;
    function GetEol:Boolean;override;
    function GetToken:string;override;
    procedure GetTokenEx(out TokenStart:PChar;out TokenLength:Integer);override;
    function GetTokenAttribute:TSynHighlighterAttributes;override;
    function GetTokenKind:Integer;override;
    function GetTokenPos:Integer;override;
  end;

implementation

constructor TLogHighlighter.Create(AOwner:TComponent);
const Names:array[0..2] of string=('Message','Timestamp','Tag');
var I:Integer;
begin
  inherited Create(AOwner);
  for I:=0 to 2 do begin
    FStyles[I]:=TSynHighlighterAttributes.Create(Names[I],'log'+Names[I]);
    AddAttribute(FStyles[I]);
  end;
  FStyles[1].Style:=[fsBold];
  FStyles[2].Style:=[fsItalic];
end;

function TLogHighlighter.GetDefaultAttribute(Index:Integer):TSynHighlighterAttributes;
begin Result:=FStyles[0];end;

procedure TLogHighlighter.SetLine(const NewValue:string;LineNumber:Integer);
begin
  inherited;
  FLine:=NewValue;
  FTagEnd:=0;
  // The leading timestamp has 23 ASCII bytes. Ignore tags in the payload.
  if (Length(FLine)>26) and (FLine[5]='-') and (Copy(FLine,24,2)=' [') then
    FTagEnd:=Pos(']',FLine)-1;
  FNext:=0;
  Next;
end;

procedure TLogHighlighter.Next;
begin
  FStart:=FNext;
  FKind:=0;
  if GetEol then Exit;
  if FStart=Length(FLine) then begin Inc(FNext);Exit;end; // terminal NUL
  FNext:=Length(FLine);
  if FTagEnd<=25 then Exit;
  case FStart of
    0:begin FNext:=23;FKind:=1;end;
    23:FNext:=25;
    25:begin FNext:=FTagEnd;FKind:=2;end;
  end;
end;

function TLogHighlighter.GetEol:Boolean;
begin Result:=FStart>Length(FLine);end;
function TLogHighlighter.GetToken:string;
begin Result:=Copy(FLine,FStart+1,FNext-FStart);end;
procedure TLogHighlighter.GetTokenEx(out TokenStart:PChar;out TokenLength:Integer);
begin TokenStart:=PChar(FLine)+FStart;TokenLength:=FNext-FStart;end;
function TLogHighlighter.GetTokenAttribute:TSynHighlighterAttributes;
begin Result:=FStyles[FKind];end;
function TLogHighlighter.GetTokenKind:Integer;
begin Result:=FKind;end;
function TLogHighlighter.GetTokenPos:Integer;
begin Result:=FStart;end;
end.
