program tournament_database_benchmark;
{$mode objfpc}{$H+}
// Measure the synchronous storage calls separately from LCL/grid work.
// One completion per commit, including a new event and a durable live append.
uses Classes,SysUtils,FPJSON,uTournamentDatabase,uAtomicFile;

function WrittenBytes:Int64;
{$IFDEF LINUX}
var H:THandle;Buf:array[0..1023] of Char;S:string;N:Integer;
begin
  H:=FileOpen('/proc/self/io',fmOpenRead);
  if H<0 then RaiseLastOSError;
  try N:=FileRead(H,Buf,SizeOf(Buf));finally FileClose(H);end;
  if N<0 then RaiseLastOSError;
  SetString(S,Buf,N);
  Delete(S,1,Pos('wchar: ',S)+6);
  Result:=StrToInt64(Copy(S,1,Pos(#10,S)-1));
end;
{$ELSE}
begin Result:=-1;end;
{$ENDIF}

procedure Run(N:Integer);
var
  Header:TJSONObject;
  Rows,Events:TJSONArray;
  Game,DB,Live:string;
  I:Integer;
  Start,T,MaxWait:QWord;
  Bytes:Int64;
  function Row(Index:Integer;const State,Score:string):TJSONObject;
  begin
    Result:=TJSONObject.Create(['_position',Index,'_state',State,'game',Index,
      'round',Index,'white','A','black','B','result',Score]);
  end;
begin
  DB:=GetTempFileName(GetTempDir,'zgt');
  Live:=GetTempFileName(GetTempDir,'pdn');
  Header:=TJSONObject.Create(['tournament_id','benchmark','tournament_name','Benchmark']);
  Rows:=TJSONArray.Create;Events:=TJSONArray.Create;
  try
    MaxWait:=0;Bytes:=WrittenBytes;Start:=GetTickCount64;
    for I:=1 to N do Rows.Add(Row(I,'pending','*'));
    CommitTournament(DB,'benchmark',Header,nil,Rows,Events,0,True);
    for I:=1 to N do begin
      T:=GetTickCount64;
      Rows.Clear;Events.Clear;
      Game:='[Round "'+IntToStr(I)+'"]'+LineEnding+'[Result "2-0"]'+LineEnding+
        LineEnding+'1. 32-28 {'+StringOfChar('x',20000)+'} 2-0'+LineEnding;
      Rows.Add(Row(I,'finished','2-0'));
      Rows.Objects[0].Add('record',TJSONObject.Create(['pdn',Game,'played_result','2-0']));
      Events.Add(TJSONObject.Create(['message','Finished game '+IntToStr(I),'severity','info']));
      CommitTournament(DB,'benchmark',Header,nil,Rows,Events,I-1,False);
      AppendTextFileDurably(Live,Game);
      T:=GetTickCount64-T;
      if T>MaxWait then MaxWait:=T;
    end;
    Write(N,' games: elapsed_ms=',GetTickCount64-Start,' max_result_ms=',MaxWait);
    if Bytes>=0 then Write(' bytes_written=',WrittenBytes-Bytes);
    WriteLn;
  finally
    Rows.Free;Events.Free;Header.Free;
    DeleteFile(DB);DeleteFile(Live);
  end;
end;
begin
  Run(200);Run(1000);Run(10000);
end.
