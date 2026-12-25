unit uPlatformProcess;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Process,
  {$IFDEF MSWINDOWS}
  Windows,
  {$ENDIF}
  {$IFDEF UNIX}
  BaseUnix,
  {$ENDIF}
  // After Windows: its TCriticalSection record must not hide the SyncObjs class.
  SyncObjs;

const
  DefaultDiagnosticKiB=16;
  InvalidBufferSizeText='Invalid diagnostic buffer size';
  MaxDiagnosticKiB=256;
function DiagnosticKiB:Integer;
procedure SetDiagnosticKiB(Value:Integer);

type
  TPlatformProcessDataEvent = procedure(Sender: TObject; const AText: string) of object;

  TPlatformProcess = class;

  {$IFDEF MSWINDOWS}
  TPlatformProcessReaderThread = class(TThread)
  private
    FChunk: string;
    FOwner: TPlatformProcess;
    FReadHandle: THandle;
    procedure DeliverChunk;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TPlatformProcess; AReadHandle: THandle);
  end;
  {$ENDIF}

  TPlatformProcess = class
  private
    FTailSize:Integer;
    FCapturing: Boolean;
    FStarted: QWord;
    FStdoutTail, FStderrTail, FExecutable, FCommands: string;
    FOnData: TPlatformProcessDataEvent;
    FSynchronizeData: Boolean;
    {$IFDEF MSWINDOWS}
    FInputWriteHandle: THandle;
    FOutputReadHandle, FErrorReadHandle: THandle;
    FProcessInfo: TProcessInformation;
    FReaderThread: TPlatformProcessReaderThread;
    FRunning: Boolean;
    procedure ClosePipeHandles(ACloseOutputHandle: Boolean);
    procedure CloseProcessInfoHandles;
    procedure StopReaderThread(AWaitForThread: Boolean);
    {$ELSE}
    FProcess: TProcess;
    {$IFDEF UNIX}procedure IsolateChild(Sender:TObject);{$ENDIF}
    {$ENDIF}
    function ProcessReport(const Stage,Failure:string;out Summary,Status:string;Startup:Boolean):string;
    procedure DrainPipes(Deliver: Boolean);
    procedure DeliverData(const AText: string);
  public
    LaunchStage: string;
    LaunchTimeoutMs: Integer;
    constructor Create;
    destructor Destroy; override;
    procedure BeginLaunch(const Exe: string; TimeoutMs: Integer);
    procedure EndLaunch;
    function CrashReport(out Status:string):string;
    function LaunchReport(const Failure: string; out Summary: string): string;
    function HasProcess: Boolean;
    function IsRunning: Boolean;
    function NeedsPolling: Boolean;
    procedure Start(const AFileName: string; ALaunchArgs: TStrings;
      const ACurrentDirectory: string; const AEnvironmentJson:string='');
    procedure WriteLine(const AText: string);
    procedure ReadAvailable;
    procedure RequestQuit(const AQuitCommand: string; AWaitMs: Integer);
    procedure Terminate(AWaitMs: Integer);
    procedure Close;
    property CapturingLaunch:Boolean read FCapturing;
    property OnData: TPlatformProcessDataEvent read FOnData write FOnData;
    property SynchronizeData: Boolean read FSynchronizeData write FSynchronizeData;
  end;

function CommandLineQuote(const AText: string): string;
procedure ExecuteAuxiliaryProcess(AProcess: TProcess);
function ReadAuxiliaryProcessOutput(AProcess: TProcess): string;

implementation

uses uEngineEnvironment;

{$IFDEF UNIX}
function SetProcessGroup(Pid,GroupId:cint):cint;cdecl;external 'c' name 'setpgid';
procedure TPlatformProcess.IsolateChild(Sender:TObject);
begin
  // Child after fork, before exec: use only async-signal-safe OS calls.
  if SetProcessGroup(0,0)<>0 then fpExit(127);
end;
{$ENDIF}
const LocalFdCloseOnExec = 1;
var LaunchLock: TCriticalSection;
    BufferKiB:LongInt=DefaultDiagnosticKiB;

function DiagnosticKiB:Integer;
begin Result:=InterlockedCompareExchange(BufferKiB,0,0);end;

procedure SetDiagnosticKiB(Value:Integer);
begin
  if (Value<1) or (Value>MaxDiagnosticKiB) then raise ERangeError.Create(InvalidBufferSizeText);
  InterlockedExchange(BufferKiB,Value);
end;

procedure ExecuteAuxiliaryProcess(AProcess: TProcess);
{$IFDEF UNIX}
  procedure ProtectPipe(Stream: THandleStream);
  begin
    if (Stream <> nil) and
      (fpFcntl(Stream.Handle, F_SETFD, fpFcntl(Stream.Handle, F_GETFD) or LocalFdCloseOnExec) < 0) then
      RaiseLastOSError;
  end;
{$ENDIF}
begin
  // Waiting here would hold up engine launches for the child's whole lifetime.
  if poWaitOnExit in AProcess.Options then
    raise EInvalidOperation.Create('Wait for auxiliary processes after launch');
  LaunchLock.Acquire;
  try
    AProcess.Execute;
    {$IFDEF UNIX}
    if poUsePipes in AProcess.Options then
    begin
      ProtectPipe(AProcess.Input); ProtectPipe(AProcess.Output);
      ProtectPipe(AProcess.Stderr);
    end;
    {$ENDIF}
  finally LaunchLock.Release; end;
end;

function ReadAuxiliaryProcessOutput(AProcess: TProcess): string;
var Buffer: array[0..4095] of Byte; Count: LongInt; Output: TStringStream;
begin
  Output := TStringStream.Create('');
  try
    // A pipe's Size is only the bytes currently available. LoadFromStream can
    // therefore stop at the first chunk; drain while running and once after exit.
    repeat
      Count := AProcess.Output.NumBytesAvailable;
      if Count > SizeOf(Buffer) then Count := SizeOf(Buffer);
      if Count > 0 then
      begin
        Count := AProcess.Output.Read(Buffer, Count);
        if Count > 0 then Output.WriteBuffer(Buffer, Count);
      end
      else if not AProcess.Running then
      begin
        if AProcess.Output.NumBytesAvailable = 0 then Break;
      end
      else Sleep(1);
    until False;
    AProcess.WaitOnExit;
    Result := Output.DataString;
  finally Output.Free; end;
end;

function CommandLineQuote(const AText: string): string;
var I, Slashes: Integer;
begin
  Result := '"';
  Slashes := 0;
  for I := 1 to Length(AText) do
    if AText[I] = '\' then Inc(Slashes)
    else
    begin
      if AText[I] = '"' then
        Result += StringOfChar('\', 2 * Slashes + 1) + '"'
      else Result += StringOfChar('\', Slashes) + AText[I];
      Slashes := 0;
    end;
  Result += StringOfChar('\', 2 * Slashes) + '"';
end;

{$IFDEF MSWINDOWS}
constructor TPlatformProcessReaderThread.Create(AOwner: TPlatformProcess;
  AReadHandle: THandle);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FOwner := AOwner;
  FReadHandle := AReadHandle;
  Start;
end;

procedure TPlatformProcessReaderThread.DeliverChunk;
begin
  if (FOwner <> nil) and (FChunk <> '') then
    FOwner.DeliverData(FChunk);
end;

procedure TPlatformProcessReaderThread.Execute;
var
  Buffer: array[0..4095] of Byte;
  BytesRead: DWORD;
begin
  while (not Terminated) and (FReadHandle <> 0) do
  begin
    BytesRead := 0;
    if (not ReadFile(FReadHandle, Buffer[0], SizeOf(Buffer), BytesRead, nil)) or
      (BytesRead = 0) then
      Break;
    SetString(FChunk, PChar(@Buffer[0]), BytesRead);
    if (FOwner <> nil) and FOwner.SynchronizeData then
      Synchronize(@DeliverChunk)
    else
      DeliverChunk;
  end;
end;
{$ENDIF}

constructor TPlatformProcess.Create;
begin
  inherited Create;
  FSynchronizeData := True;
  {$IFDEF MSWINDOWS}
  FInputWriteHandle := 0;
  FOutputReadHandle := 0;
  FillChar(FProcessInfo, SizeOf(FProcessInfo), 0);
  FReaderThread := nil;
  FRunning := False;
  {$ELSE}
  FProcess := nil;
  {$ENDIF}
end;

destructor TPlatformProcess.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TPlatformProcess.HasProcess: Boolean;
begin
  {$IFDEF MSWINDOWS}
  Result := FProcessInfo.hProcess <> 0;
  {$ELSE}
  Result := FProcess <> nil;
  {$ENDIF}
end;

function TPlatformProcess.IsRunning: Boolean;
begin
  {$IFDEF MSWINDOWS}
  Result := FRunning and (FProcessInfo.hProcess <> 0) and
    (WaitForSingleObject(FProcessInfo.hProcess, 0) = WAIT_TIMEOUT);
  if not Result then
    FRunning := False;
  {$ELSE}
  Result := (FProcess <> nil) and FProcess.Running;
  {$ENDIF}
end;

function TPlatformProcess.NeedsPolling: Boolean;
begin
  Result := True;
end;

procedure TPlatformProcess.Start(const AFileName: string; ALaunchArgs: TStrings;
  const ACurrentDirectory: string; const AEnvironmentJson:string);
var Environment,InheritedEnv:TStringList;
{$IFDEF MSWINDOWS}
  ErrorRead, ErrorWrite: THandle;
  Child2ParentRead: THandle;
  Child2ParentWrite: THandle;
  CommandLine: string;
  I: Integer;
  Parent2ChildRead: THandle;
  Parent2ChildWrite: THandle;
  Security: TSecurityAttributes;
  StartupInfo: TStartupInfoW;
  WideCommandLine,WideDirectory,EnvironmentBlock:UnicodeString;
  EnvironmentPointer:PWideChar;
  Flags:DWORD;
{$ELSE}
  I: Integer;
{$ENDIF}
begin
  FTailSize:=DiagnosticKiB*1024;
  FStdoutTail:='';FStderrTail:='';
  LaunchStage:='starting process';
  Environment:=nil;InheritedEnv:=nil;
  LaunchLock.Acquire;
  try
  // Construct a private snapshot; never change the GUI process environment.
  if CanonicalEngineEnvironment(AEnvironmentJson)<>'{}' then begin
    InheritedEnv:=InheritedEngineEnvironment;
    Environment:=MergeEngineEnvironment(AEnvironmentJson,InheritedEnv);
  end;
  Close;
  {$IFDEF MSWINDOWS}
  ErrorRead:=0; ErrorWrite:=0;
  Parent2ChildRead := 0;
  Parent2ChildWrite := 0;
  Child2ParentRead := 0;
  Child2ParentWrite := 0;

  try
  FillChar(Security, SizeOf(Security), 0);
  Security.nLength := SizeOf(Security);
  Security.bInheritHandle := True;
  if not CreatePipe(Parent2ChildRead, Parent2ChildWrite, @Security, 0) then
    RaiseLastOSError;
  if not SetHandleInformation(Parent2ChildWrite, HANDLE_FLAG_INHERIT, 0) then
    RaiseLastOSError;
  if not CreatePipe(Child2ParentRead, Child2ParentWrite, @Security, 0) then
    RaiseLastOSError;
  if not SetHandleInformation(Child2ParentRead, HANDLE_FLAG_INHERIT, 0) then
    RaiseLastOSError;

  FillChar(FProcessInfo, SizeOf(FProcessInfo), 0);
  FillChar(StartupInfo, SizeOf(StartupInfo), 0);
  StartupInfo.cb := SizeOf(StartupInfo);
  if not CreatePipe(ErrorRead, ErrorWrite, @Security, 0) then RaiseLastOSError;
  if not SetHandleInformation(ErrorRead, HANDLE_FLAG_INHERIT, 0) then RaiseLastOSError;
  StartupInfo.hStdError := ErrorWrite;
  StartupInfo.hStdInput := Parent2ChildRead;
  StartupInfo.hStdOutput := Child2ParentWrite;
  StartupInfo.dwFlags := STARTF_USESTDHANDLES;

  CommandLine := CommandLineQuote(AFileName);
  for I := 0 to ALaunchArgs.Count - 1 do
    CommandLine += ' ' + CommandLineQuote(ALaunchArgs[I]);

    WideCommandLine:=UTF8Decode(CommandLine);WideDirectory:=UTF8Decode(ACurrentDirectory);
    EnvironmentPointer:=nil;Flags:=CREATE_NO_WINDOW;
    if Environment<>nil then begin
      EnvironmentBlock:='';
      for I:=0 to Environment.Count-1 do EnvironmentBlock+=UTF8Decode(Environment[I])+#0;
      EnvironmentBlock+=#0;EnvironmentPointer:=PWideChar(EnvironmentBlock);
      Flags:=Flags or CREATE_UNICODE_ENVIRONMENT;
    end;
    if not CreateProcessW(nil, PWideChar(WideCommandLine), nil, nil, True,
      Flags, EnvironmentPointer, PWideChar(WideDirectory), StartupInfo,
      FProcessInfo) then
      RaiseLastOSError;
    CloseHandle(Parent2ChildRead);
    Parent2ChildRead := 0;
    CloseHandle(Child2ParentWrite);
    Child2ParentWrite := 0;
    FInputWriteHandle := Parent2ChildWrite;
    FOutputReadHandle := Child2ParentRead;
    FErrorReadHandle:=ErrorRead; ErrorRead:=0;
    FRunning := True;
    Parent2ChildWrite := 0;
    Child2ParentRead := 0;
  finally
    if ErrorRead<>0 then CloseHandle(ErrorRead);
    if ErrorWrite<>0 then CloseHandle(ErrorWrite);
    if Parent2ChildWrite <> 0 then CloseHandle(Parent2ChildWrite);
    if Child2ParentRead <> 0 then CloseHandle(Child2ParentRead);
    if Parent2ChildRead <> 0 then
      CloseHandle(Parent2ChildRead);
    if Child2ParentWrite <> 0 then
      CloseHandle(Child2ParentWrite);
  end;
  {$ELSE}
  FProcess := TProcess.Create(nil);
  FProcess.Executable := AFileName;
  for I := 0 to ALaunchArgs.Count - 1 do
    FProcess.Parameters.Add(ALaunchArgs[I]);
  FProcess.CurrentDirectory := ACurrentDirectory;
  if Environment<>nil then FProcess.Environment.Assign(Environment);
  FProcess.Options := [poUsePipes];
  {$IFDEF UNIX}FProcess.OnForkEvent:=@IsolateChild;{$ENDIF}
  FProcess.ShowWindow := swoHIDE;
  FProcess.Execute;
  {$IFDEF UNIX}
  // Serialize launches until all parent descriptors are close-on-exec. Other
  // engines must never inherit pipes belonging to an already running child.
  if (fpFcntl(FProcess.Input.Handle, F_SETFD, fpFcntl(FProcess.Input.Handle, F_GETFD) or LocalFdCloseOnExec) < 0) or
    (fpFcntl(FProcess.Stderr.Handle, F_SETFD, fpFcntl(FProcess.Stderr.Handle, F_GETFD) or LocalFdCloseOnExec) < 0) or
    (fpFcntl(FProcess.Output.Handle, F_SETFD, fpFcntl(FProcess.Output.Handle, F_GETFD) or LocalFdCloseOnExec) < 0) then
    RaiseLastOSError;
  {$ENDIF}
  {$ENDIF}
  finally Environment.Free;InheritedEnv.Free;LaunchLock.Release; end;
end;

procedure TPlatformProcess.WriteLine(const AText: string);
var
  CommandText: string;
  {$IFDEF MSWINDOWS}
  BytesWritten: DWORD;
  {$ENDIF}
begin
  if not IsRunning then
    Exit;
  // Record handshake commands only. Options and environment may contain secrets.
  if FCapturing and ((AText='hub') or (AText='init') or (AText='uci') or (AText='isready')) then
    FCommands+='> '+AText+LineEnding;
  CommandText := AText + LineEnding;
  if CommandText = '' then
    Exit;
  {$IFDEF MSWINDOWS}
  if (FInputWriteHandle <> 0) and
    (not WriteFile(FInputWriteHandle, CommandText[1], Length(CommandText),
      BytesWritten, nil)) then
    RaiseLastOSError;
  {$ELSE}
  FProcess.Input.WriteBuffer(CommandText[1], Length(CommandText));
  {$ENDIF}
end;

procedure TPlatformProcess.BeginLaunch(const Exe: string; TimeoutMs: Integer);
begin
  FTailSize:=DiagnosticKiB*1024;
  FStarted:=GetTickCount64;
  FExecutable:=Exe; FCommands:='';
  LaunchStage:='preparing launch';
  LaunchTimeoutMs:=TimeoutMs;
  FStdoutTail:=''; FStderrTail:='';
  FCapturing:=True;
end;

procedure TPlatformProcess.EndLaunch;
begin
  // A read containing ready may already include output from a subsequent exit.
  FCapturing:=False;
end;

procedure TPlatformProcess.ReadAvailable;
begin
  DrainPipes(True);
end;

procedure TPlatformProcess.DrainPipes(Deliver: Boolean);
var I: Integer; GotOutput,GotError:Boolean;
  function ReadChunk(IsError: Boolean; var Tail: string):Boolean;
  var Buffer:array[0..4095] of Char; Chunk:string;
    {$IFDEF MSWINDOWS}Handle:THandle;Available,N:DWORD;
    {$ELSE}N:LongInt;{$ENDIF}
  begin
    Result:=False;
    {$IFDEF MSWINDOWS}
    if IsError then Handle:=FErrorReadHandle else Handle:=FOutputReadHandle;
    if Handle=0 then Exit;
    if not PeekNamedPipe(Handle,nil,0,nil,@Available,nil) or (Available=0) then Exit;
    if not ReadFile(Handle,Buffer[0],SizeOf(Buffer),N,nil) then Exit;
    {$ELSE}
    if FProcess=nil then Exit;
    if IsError then begin
      if (FProcess.Stderr=nil) or (FProcess.Stderr.NumBytesAvailable=0) then Exit;
      N:=FProcess.Stderr.Read(Buffer,SizeOf(Buffer));
    end else begin
      if (FProcess.Output=nil) or (FProcess.Output.NumBytesAvailable=0) then Exit;
      N:=FProcess.Output.Read(Buffer,SizeOf(Buffer));
    end;
    {$ENDIF}
    if N<=0 then Exit;
    Result:=True;
    SetString(Chunk,PChar(@Buffer[0]),N);
    Tail+=Chunk;
    if Length(Tail)>FTailSize then Delete(Tail,1,Length(Tail)-FTailSize);
    if Deliver and not IsError then DeliverData(Chunk);
  end;
begin
  // Alternate streams and bound the work so noisy peers cannot starve the deadline.
  for I:=1 to 256 do begin
    GotError:=ReadChunk(True,FStderrTail);
    GotOutput:=ReadChunk(False,FStdoutTail);
    if not (GotOutput or GotError) then Break;
  end;
end;

function TPlatformProcess.LaunchReport(const Failure: string; out Summary: string): string;
var Status:string;
begin
  Result:=ProcessReport(LaunchStage,Failure,Summary,Status,True);
  EndLaunch;
end;

function TPlatformProcess.CrashReport(out Status:string):string;
var Summary:string;
begin
  Result:=ProcessReport('play','unexpected process exit',Summary,Status,False);
end;

function TPlatformProcess.ProcessReport(const Stage,Failure:string;out Summary,Status:string;Startup:Boolean):string;
var Pid,Dir,StartupInfo:string; Elapsed:QWord;
  {$IFDEF MSWINDOWS}Code:DWORD;{$ELSE}Code:Integer;{$ENDIF}
  function Clean(const S:string):string;
  begin
    // A byte-limited tail may start inside a UTF-8 character.
    Result:=UTF8Encode(UTF8Decode(StringReplace(S,#0,'?', [rfReplaceAll])));
  end;
begin
  Elapsed:=GetTickCount64-FStarted;
  Dir:=ExcludeTrailingPathDelimiter(ExtractFilePath(FExecutable));
  Pid:='unavailable'; Status:='not started';
  Summary:=Stage+': '+Failure;
  if SameText(Failure,'timeout') then
    Summary:=Stage+' timed out after '+IntToStr(LaunchTimeoutMs)+' ms';
  if HasProcess then begin
    {$IFDEF MSWINDOWS}
    if FProcessInfo.hProcess<>0 then Pid:=IntToStr(FProcessInfo.dwProcessId);
    {$ELSE}
    if FProcess.ProcessID>0 then Pid:=IntToStr(FProcess.ProcessID);
    {$ENDIF}
    if Pid<>'unavailable' then begin
      if IsRunning then Status:='running before cleanup'
      else begin
        Status:='exit status unavailable';
        {$IFDEF MSWINDOWS}
        if GetExitCodeProcess(FProcessInfo.hProcess,Code) then
          Status:='exit code '+UIntToStr(Code)+' (0x'+IntToHex(Code,8)+')';
        {$ELSE}
        Code:=FProcess.ExitStatus;
        if Code>=0 then begin
          if WIFEXITED(Code) then Status:='exit code '+IntToStr(WEXITSTATUS(Code))
          else if WIFSIGNALED(Code) then begin
            Status:='signal '+IntToStr(WTERMSIG(Code));
            case WTERMSIG(Code) of
              SIGSEGV:Status+=' (SIGSEGV)';
              SIGABRT:Status+=' (SIGABRT)';
              SIGKILL:Status+=' (SIGKILL)';
              SIGTERM:Status+=' (SIGTERM)';
            end;
          end;
        end;
        {$ENDIF}
        Summary:='exited during '+Stage+' ('+Status+')';
      end;
      // Preserve the last partial line, without re-entering the protocol parser.
      try DrainPipes(False); except on E:Exception do Status+=' (pipe error: '+E.Message+')'; end;
    end;
  end;
  StartupInfo:='';
  if Startup then StartupInfo:='Startup timeout: '+IntToStr(LaunchTimeoutMs)+' ms'+LineEnding+FCommands;
  Result:='Instance directory: '+ExtractFileName(Dir)+LineEnding+
    'Executable: '+FExecutable+LineEnding+'Working directory: '+Dir+LineEnding+
    'PID: '+Pid+LineEnding+'Stage: '+Stage+LineEnding+
    'Elapsed: '+UIntToStr(Elapsed)+' ms'+LineEnding+
    StartupInfo+
    'Process: '+Status+LineEnding+'Failure: '+Failure+LineEnding+
    'Standard error (last '+IntToStr(FTailSize div 1024)+' KiB):'+LineEnding+Clean(FStderrTail)+LineEnding+
    'Standard output (last '+IntToStr(FTailSize div 1024)+' KiB):'+LineEnding+Clean(FStdoutTail);
end;

procedure TPlatformProcess.RequestQuit(const AQuitCommand: string; AWaitMs: Integer);
begin
  if not IsRunning then
    Exit;
  if AQuitCommand <> '' then
    WriteLine(AQuitCommand);
  {$IFDEF MSWINDOWS}
  if FProcessInfo.hProcess <> 0 then
    WaitForSingleObject(FProcessInfo.hProcess, AWaitMs);
  {$ELSE}
  if FProcess <> nil then
    FProcess.WaitOnExit(AWaitMs);
  {$ENDIF}
end;

procedure TPlatformProcess.Terminate(AWaitMs: Integer);
begin
  if not IsRunning then
    Exit;
  {$IFDEF MSWINDOWS}
  if FProcessInfo.hProcess <> 0 then
  begin
    TerminateProcess(FProcessInfo.hProcess, 0);
    WaitForSingleObject(FProcessInfo.hProcess, AWaitMs);
  end;
  {$ELSE}
  if FProcess <> nil then
  begin
    FProcess.Terminate(0);
    FProcess.WaitOnExit(AWaitMs);
    if FProcess.Running then
    begin
      fpKill(FProcess.ProcessID, SIGKILL);
      FProcess.WaitOnExit(AWaitMs);
    end;
  end;
  {$ENDIF}
end;

procedure TPlatformProcess.Close;
begin
  {$IFDEF MSWINDOWS}
  ClosePipeHandles(True);
  StopReaderThread(True);
  CloseProcessInfoHandles;
  FRunning := False;
  {$ELSE}
  FreeAndNil(FProcess);
  {$ENDIF}
end;

procedure TPlatformProcess.DeliverData(const AText: string);
begin
  if Assigned(FOnData) then
    FOnData(Self, AText);
end;

{$IFDEF MSWINDOWS}
procedure TPlatformProcess.ClosePipeHandles(ACloseOutputHandle: Boolean);
begin
  if FInputWriteHandle <> 0 then
  begin
    CloseHandle(FInputWriteHandle);
    FInputWriteHandle := 0;
  end;
  if ACloseOutputHandle and (FErrorReadHandle<>0) then begin
    CloseHandle(FErrorReadHandle); FErrorReadHandle:=0;
  end;
  if ACloseOutputHandle and (FOutputReadHandle <> 0) then
  begin
    CloseHandle(FOutputReadHandle);
    FOutputReadHandle := 0;
  end;
end;

procedure TPlatformProcess.StopReaderThread(AWaitForThread: Boolean);
begin
  if FReaderThread <> nil then
  begin
    FReaderThread.Terminate;
    if AWaitForThread then
    begin
      FReaderThread.WaitFor;
      FreeAndNil(FReaderThread);
    end;
  end;
end;

procedure TPlatformProcess.CloseProcessInfoHandles;
begin
  if FProcessInfo.hThread <> 0 then
  begin
    CloseHandle(FProcessInfo.hThread);
    FProcessInfo.hThread := 0;
  end;
  if FProcessInfo.hProcess <> 0 then
  begin
    CloseHandle(FProcessInfo.hProcess);
    FProcessInfo.hProcess := 0;
  end;
end;
{$ENDIF}

initialization
  LaunchLock := TCriticalSection.Create;
finalization
  LaunchLock.Free;
end.
