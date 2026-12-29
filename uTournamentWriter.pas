unit uTournamentWriter;
{$mode objfpc}{$H+}
interface

uses Classes, SysUtils, SyncObjs, FPJSON;

type
  // The producer hands over independent JSON objects and rendered notation.
  // The worker never reads a form, a live game, or the engine registry.
  TTournamentWrite = class
    Path, Identity, Publication, Text: string;
    Header, Ballot: TJSONObject;
    Games, Events: TJSONArray;
    FirstEvent: Integer;
    ReplaceAll, Append, Replace: Boolean;
    Error: string;
    Stamp: LongInt;
    ElapsedMs: QWord;
    {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
    BeforeAppend: TNotifyEvent;
    {$ENDIF}
    destructor Destroy; override;
    procedure Execute;
  end;

  // One transaction in flight. Subsequent changes stay in the producer's
  // dirty row set and ordered event list until it collects the completion.
  TTournamentWriter = class(TThread)
  private
    FReady, FDone: TSimpleEvent;
    FJob: TTournamentWrite;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Submit(Job: TTournamentWrite);
    function Collect(Wait: Boolean): TTournamentWrite;
    function Pending: Boolean;
  end;

implementation
uses uTournamentDatabase, uAtomicFile;

destructor TTournamentWrite.Destroy;
begin
  Header.Free;
  Ballot.Free;
  Games.Free;
  Events.Free;
  inherited Destroy;
end;

procedure TTournamentWrite.Execute;
var Start: QWord;
begin
  Start:=GetTickCount64;
  try
    CommitTournament(Path,Identity,Header,Ballot,Games,Events,FirstEvent,ReplaceAll);
    if Text<>'' then begin
      {$IFDEF GWDGUI_NONINTERACTIVE_TEST}
      if Append and Assigned(BeforeAppend) then BeforeAppend(Self);
      {$ENDIF}
      if Append then AppendTextFileDurably(Publication,Text)
      else WriteTextFileAtomically(Publication,Text,Replace);
      Stamp:=FileAge(Publication);
    end;
  except
    on E:Exception do Error:=E.Message;
  end;
  ElapsedMs:=GetTickCount64-Start;
end;

constructor TTournamentWriter.Create;
var Problem:string;
begin
  // Initialize the shared dynamic SQLite binding on the creating thread.
  if not TournamentDatabaseAvailable(Problem) then raise EInOutError.Create(Problem);
  inherited Create(True);
  FReady:=TSimpleEvent.Create;
  FDone:=TSimpleEvent.Create;
  Start;
end;

destructor TTournamentWriter.Destroy;
begin
  if FReady<>nil then begin
    // Even on exceptional teardown, never discard an accepted write.
    if Pending then FDone.WaitFor(INFINITE);
    Terminate;
    FReady.SetEvent;
    WaitFor;
  end;
  FJob.Free;
  FReady.Free;
  FDone.Free;
  inherited Destroy;
end;

procedure TTournamentWriter.Execute;
begin
  while True do begin
    FReady.WaitFor(INFINITE);
    FReady.ResetEvent;
    if Terminated then Exit;
    FJob.Execute;
    FDone.SetEvent;
  end;
end;

procedure TTournamentWriter.Submit(Job:TTournamentWrite);
begin
  if Pending then raise EInvalidOperation.Create('Tournament write still pending');
  FJob:=Job;
  FReady.SetEvent;
end;

function TTournamentWriter.Pending:Boolean;
begin
  Result:=FJob<>nil;
end;

function TTournamentWriter.Collect(Wait:Boolean):TTournamentWrite;
var Timeout:Cardinal;
begin
  Result:=nil;
  if not Pending then Exit;
  if Wait then Timeout:=INFINITE else Timeout:=0;
  if FDone.WaitFor(Timeout)<>wrSignaled then Exit;
  FDone.ResetEvent;
  Result:=FJob;
  FJob:=nil;
end;

end.
