unit uTournamentEvents;
{$mode objfpc}{$H+}
interface
uses FPJSON;

type
  TLogSeverity=(lsNormal,lsWarning,lsError);
  TLogEvent=record
    Timestamp,MessageText:string;
    Severity:TLogSeverity;
  end;
  TLogEvents=array of TLogEvent;

function LogLine(const Entry:TLogEvent):string;
function TournamentEventsJson(const Entries:TLogEvents;First:Integer=0):TJSONArray;
function ReadTournamentEvents(Data:TJSONData):TLogEvents;

implementation
uses SysUtils;

const
  SeverityNames:array[TLogSeverity] of string=('info','warning','error');
  Prefix:array[TLogSeverity] of string=('','Warning: ','Error: ');

function LogLine(const Entry:TLogEvent):string;
begin
  Result:=Entry.Timestamp+' '+Prefix[Entry.Severity]+Entry.MessageText;
end;

function TournamentEventsJson(const Entries:TLogEvents;First:Integer=0):TJSONArray;
var Entry:TLogEvent;Item:TJSONObject;I:Integer;
begin
  Result:=TJSONArray.Create;
  try
    for I:=First to High(Entries) do begin
      Entry:=Entries[I];
      Item:=TJSONObject.Create;
      Result.Add(Item);
      Item.Add('timestamp',Entry.Timestamp);
      Item.Add('severity',SeverityNames[Entry.Severity]);
      Item.Add('message',Entry.MessageText);
    end;
  except Result.Free;raise;end;
end;

function ReadTournamentEvents(Data:TJSONData):TLogEvents;
var I:Integer;Item:TJSONObject;Level:string;
  procedure InvalidEntry;
  begin
    raise EConvertError.CreateFmt('Invalid tournament event_log entry %d',[I+1]);
  end;
  function Field(const Name:string):string;
  var Value:TJSONData;
  begin
    Value:=Item.Find(Name);
    if (Value=nil) or (Value.JSONType<>jtString) then InvalidEntry;
    Result:=Value.AsString;
    if (Pos(#10,Result)>0) or (Pos(#13,Result)>0) or (Pos(#0,Result)>0) then InvalidEntry;
  end;
begin
  Result:=nil;
  if Data=nil then Exit; // Older tournament files.
  if Data.JSONType<>jtArray then raise EConvertError.Create('Invalid tournament event_log');
  SetLength(Result,Data.Count);
  for I:=0 to Data.Count-1 do begin
    if Data.Items[I].JSONType<>jtObject then InvalidEntry;
    Item:=TJSONObject(Data.Items[I]);
    Result[I].Timestamp:=Field('timestamp');
    if Result[I].Timestamp='' then InvalidEntry;
    Result[I].MessageText:=Field('message');
    Level:=Field('severity');
    if Level=SeverityNames[lsNormal] then Result[I].Severity:=lsNormal
    else if Level=SeverityNames[lsWarning] then Result[I].Severity:=lsWarning
    else if Level=SeverityNames[lsError] then Result[I].Severity:=lsError
    else InvalidEntry;
  end;
end;
end.
