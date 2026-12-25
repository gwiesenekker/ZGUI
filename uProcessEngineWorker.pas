unit uProcessEngineWorker;
{$mode objfpc}{$H+}
{ Extracted from the existing Hub worker. Protocols retain their own commands,
  parser and completion policy; this helper owns the shared process lifecycle. }
interface
uses Classes, SysUtils, SyncObjs, uPlatformProcess, uThreadMessageQueue,
  uEngineRegistry, uEngineParamsJson;
type
  TWaitOutcome=(woNone,woStopping,woMissing,woExited,woTimeout);
const
  WaitFailureText:array[TWaitOutcome] of string=('','stopping','process missing','process exited','timeout');
type
  TProcessEngineCommand=class(TThreadMessage)
  private
    FCompleted: TSimpleEvent;
  public
    BoolResult: Boolean;
    StringResult,ErrorMessage: string;
    AutoFree, IsSearch: Boolean;
    constructor Create(const AKind: string); reintroduce;
    destructor Destroy; override;
    procedure SignalCompleted;
    property Completed: TSimpleEvent read FCompleted;
  end;
  TWorkerExecute=procedure(Command: TObject) of object;
  TWorkerLog=procedure(const Text: string) of object;
  TWorkerStopping=function: Boolean of object;
  TWorkerIdle=procedure of object;
  TProcessEngineWorker=class
  private
    FQueue: TThreadMessageQueue;
    FThread: TThread;
    FThreadId: TThreadID;
    FThreadIdValid: Boolean;
    FProtocol: string;
    FExecute: TWorkerExecute;
    FLog: TWorkerLog;
    FIsStopping: TWorkerStopping;
    FIdle: TWorkerIdle;
    FBuffer: string;
    FDroppingOutputLine: Boolean;
    FLineLock: TCriticalSection;
    FReceivedLines: TStringList;
    FProcess: TPlatformProcess;
    FWaitOutcome:TWaitOutcome;
    function GetLastWaitFailure:string;
    procedure Log(const Text: string);
    procedure DispatchCommand(Command:TProcessEngineCommand);
  public
    constructor Create(AExecute: TWorkerExecute; ALog: TWorkerLog; AStopping: TWorkerStopping; const AProtocol: string;
      AIdle: TWorkerIdle=nil);
    destructor Destroy; override;
    function IsWorkerThread: Boolean;
    function IsClosed: Boolean;
    function Post(Command: TProcessEngineCommand): Boolean;
    function QueueBoolCommand(ACommand: TProcessEngineCommand): Boolean;
    function QueueStringCommand(ACommand: TProcessEngineCommand): string;
    procedure QueueProcedureCommand(ACommand: TProcessEngineCommand);
    procedure FrameData(const AText: string; ALines: TStrings);
    procedure AddReceivedLine(const Line: string);
    function TakeReceivedLine(const APrefix: string; out ALine: string): Boolean;
    function WaitForLine(const APrefix: string; ATimeoutMs: Integer; out ALine: string; LogTimeout:Boolean=True): Boolean;
    procedure SendLine(const Line: string);
    procedure PrepareLaunch(Definition: TExternalEngineDefinition; const Params: TEngineParamArray; Args: TStrings);
    procedure StopProcess;
    property Process: TPlatformProcess read FProcess;
    property WaitOutcome:TWaitOutcome read FWaitOutcome;
    property LastWaitFailure:string read GetLastWaitFailure;
  end;
function SearchTimeoutMessage(const Expected:string;TimeoutMs:Integer):string;
function NextWorkerNoticeMs(ElapsedMs:QWord):QWord;
implementation
uses uProcessOutputLines;
const WorkerWaitPollMs=1000;
type
  TProcessWorkerThread=class(TThread)
    Owner: TProcessEngineWorker;
    procedure Execute; override;
  end;
constructor TProcessEngineCommand.Create(const AKind: string);
begin inherited Create(AKind); FCompleted:=TSimpleEvent.Create; end;
destructor TProcessEngineCommand.Destroy;
begin FCompleted.Free; inherited; end;
procedure TProcessEngineCommand.SignalCompleted;
begin FCompleted.SetEvent; end;
procedure TProcessWorkerThread.Execute;
var Obj: TObject; C: TProcessEngineCommand; Release: Boolean;
begin
  Owner.FThreadId:=System.GetCurrentThreadId; Owner.FThreadIdValid:=True;
  try
    while not Terminated do begin
      if Assigned(Owner.FIdle) then begin
        if not Owner.FQueue.WaitPop(Obj,25) then begin
          if Owner.FQueue.IsClosed then Break;
          // The protocol callback handles its own session faults. Keep the
          // queue alive even if an idle callback unexpectedly raises.
          try Owner.FIdle; except on E:Exception do Owner.Log('idle service error; '+E.Message); end;
          Continue;
        end;
      end else if not Owner.FQueue.WaitPop(Obj) then Break;
      if not (Obj is TProcessEngineCommand) then Continue;
      C:=TProcessEngineCommand(Obj); Release:=C.AutoFree;
      try Owner.FExecute(C); except on E:Exception do C.ErrorMessage:=E.Message; end;
      C.SignalCompleted;
      if Release then C.Free;
    end;
  finally Owner.FThreadIdValid:=False; end;
end;
constructor TProcessEngineWorker.Create(AExecute: TWorkerExecute; ALog: TWorkerLog; AStopping: TWorkerStopping; const AProtocol: string;
  AIdle: TWorkerIdle);
var Thread: TProcessWorkerThread;
begin
  inherited Create; FExecute:=AExecute; FLog:=ALog; FIsStopping:=AStopping; FProtocol:=AProtocol; FIdle:=AIdle;
  FProcess:=TPlatformProcess.Create; FProcess.SynchronizeData:=False;
  FReceivedLines:=TStringList.Create; FLineLock:=TCriticalSection.Create;
  FQueue:=TThreadMessageQueue.Create(False);
  Thread:=TProcessWorkerThread.Create(True); Thread.FreeOnTerminate:=False; Thread.Owner:=Self;
  FThread:=Thread; Thread.Start;
end;
destructor TProcessEngineWorker.Destroy;
begin
  if FQueue<>nil then FQueue.Close;
  if FThread<>nil then begin FThread.Terminate; FThread.WaitFor; end;
  FThread.Free; FQueue.Free; FProcess.Free; FLineLock.Free; FReceivedLines.Free; inherited;
end;
procedure TProcessEngineWorker.Log(const Text: string);
begin if Assigned(FLog) then FLog(Text); end;
function TProcessEngineWorker.IsWorkerThread: Boolean;
begin Result:=FThreadIdValid and (System.GetCurrentThreadId=FThreadId); end;
function TProcessEngineWorker.IsClosed: Boolean;
begin Result:=FQueue.IsClosed; end;
function TProcessEngineWorker.Post(Command: TProcessEngineCommand): Boolean;
begin Result:=FQueue.TryPost(Command); end;
procedure TProcessEngineWorker.FrameData(const AText: string; ALines: TStrings);
begin
  FLineLock.Acquire;
  try FrameProcessOutput(FBuffer,FDroppingOutputLine,AText,ALines);
  finally FLineLock.Release;end;
end;
procedure TProcessEngineWorker.AddReceivedLine(const Line: string);
begin
  FLineLock.Acquire;
  try FReceivedLines.Add(Line); if FReceivedLines.Count>1024 then FReceivedLines.Delete(0);
  finally FLineLock.Release; end;
end;
function TProcessEngineWorker.GetLastWaitFailure:string;
begin Result:=WaitFailureText[FWaitOutcome];end;
procedure TProcessEngineWorker.SendLine(const Line: string);
begin Log('send; message='+Line); FProcess.WriteLine(Line); end;
procedure TProcessEngineWorker.PrepareLaunch(Definition: TExternalEngineDefinition; const Params: TEngineParamArray; Args: TStrings);
var Arguments: string;
begin
  Arguments:=EngineParamValue(Params,EngineLaunchArgumentParamName(Definition.Kind),Definition.Arguments);
  SplitLaunchArguments(ExpandEnginePlaceholders(Arguments,Definition),Args);
  Definition.IniFileName:=EngineParamValue(Params,'gui-ini-file',Definition.IniFileName);
  Definition.IniContent:=EngineParamValue(Params,'gui-ini-content',Definition.IniContent);
  WriteEngineIniFile(Definition.IniFileName,Definition.IniContent,Definition);
  if Trim(Definition.IniFileName)<>'' then Log('wrote expanded INI/config file; file='+Definition.IniFileName);
end;
procedure TProcessEngineWorker.StopProcess;
begin
  if FProcess.IsRunning then begin
    try SendLine('stop'); except on E:Exception do Log('stop command failed; message='+E.Message); end;
    if FProcess.IsRunning then begin Log('request graceful quit'); FProcess.RequestQuit('quit',1000); end;
    if FProcess.IsRunning then begin Log('terminate process after quit timeout'); FProcess.Terminate(1000); end;
  end;
  FProcess.Close;
end;
function SearchTimeoutMessage(const Expected:string;TimeoutMs:Integer):string;
begin
  Result:='Search timeout; expected='+Expected+'; timeout_ms='+IntToStr(TimeoutMs);
end;

// Absolute elapsed thresholds, independent of the protocol and its deadlines.
function NextWorkerNoticeMs(ElapsedMs:QWord):QWord;
begin
  if ElapsedMs<10000 then Exit(10000);
  if ElapsedMs<60000 then Exit(60000);
  if ElapsedMs<300000 then Exit(300000);
  Result:=ElapsedMs*2;
end;

procedure TProcessEngineWorker.DispatchCommand(Command:TProcessEngineCommand);
var StartTick,ElapsedMs,NextNotice:QWord; WaitResult:TWaitResult; Notice:string;
begin
  if IsWorkerThread then begin FExecute(Command);Exit;end;
  if not Post(Command) then raise EInvalidOperation.Create(FProtocol+' worker queue is closed');
  StartTick:=GetTickCount64;
  NextNotice:=NextWorkerNoticeMs(0);
  repeat
    WaitResult:=Command.Completed.WaitFor(WorkerWaitPollMs);
    if WaitResult=wrSignaled then Break;
    if WaitResult=wrError then raise ESyncObjectException.Create(FProtocol+' worker command wait failed');
    ElapsedMs:=GetTickCount64-StartTick;
    if ElapsedMs<NextNotice then Continue;
    if Command.IsSearch then Notice:='engine still searching'
    else Notice:='worker command still waiting; command='+Command.Kind;
    Log(Notice+'; elapsed_ms='+IntToStr(ElapsedMs)+'; queue_count='+IntToStr(FQueue.Count));
    NextNotice:=NextWorkerNoticeMs(ElapsedMs);
  until False;
  if Command.ErrorMessage<>'' then raise EInvalidOperation.Create(Command.ErrorMessage);
end;

function TProcessEngineWorker.QueueBoolCommand(ACommand:TProcessEngineCommand):Boolean;
begin
  try DispatchCommand(ACommand);Result:=ACommand.BoolResult;
  finally ACommand.Free;end;
end;

procedure TProcessEngineWorker.QueueProcedureCommand(ACommand:TProcessEngineCommand);
begin
  try DispatchCommand(ACommand);
  finally ACommand.Free;end;
end;

function TProcessEngineWorker.QueueStringCommand(ACommand:TProcessEngineCommand):string;
begin
  try DispatchCommand(ACommand);Result:=ACommand.StringResult;
  finally ACommand.Free;end;
end;

function TProcessEngineWorker.TakeReceivedLine(const APrefix: string; out ALine: string
  ): Boolean;
var
  I: Integer;
begin
  Result := False;
  ALine := '';
  FLineLock.Acquire;
  try
    for I := 0 to FReceivedLines.Count - 1 do
      if (APrefix = '') or (CompareText(Copy(FReceivedLines[I], 1,
        Length(APrefix)), APrefix) = 0) then
      begin
        ALine := FReceivedLines[I];
        FReceivedLines.Delete(I);
        Exit(True);
      end;
  finally
    FLineLock.Release;
  end;
end;

function TProcessEngineWorker.WaitForLine(const APrefix: string; ATimeoutMs: Integer;
  out ALine: string; LogTimeout:Boolean): Boolean;
var
  StartTick: QWord;
begin
  Result := False;
  ALine := '';
  FWaitOutcome:=woNone;
  StartTick := GetTickCount64;
  repeat
    if Assigned(FIsStopping) and FIsStopping() then
    begin
      FWaitOutcome:=woStopping;
      Exit(False);
    end;
    if FProcess.NeedsPolling then
      FProcess.ReadAvailable;
    if TakeReceivedLine(APrefix, ALine) then
      Exit(True);
    if not FProcess.HasProcess then
    begin
      FWaitOutcome:=woMissing;
      Log('wait aborted; process missing; expected=' + APrefix);
      Exit(False);
    end;
    if not FProcess.IsRunning then
    begin
      FWaitOutcome:=woExited;
      Log('wait aborted; process exited; expected=' + APrefix);
      Exit(False);
    end;
    Sleep(25);
  until (ATimeoutMs>=0) and (GetTickCount64 - StartTick >= QWord(ATimeoutMs));
  FWaitOutcome:=woTimeout;
  if LogTimeout then Log('wait timeout; expected=' + APrefix + '; timeout_ms=' +
    IntToStr(ATimeoutMs));
end;

end.
