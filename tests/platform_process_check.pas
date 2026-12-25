program platform_process_check;
{$mode objfpc}{$H+}
uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF}
  Classes, SysUtils, Process, uPlatformProcess, uDraughtsPosition, uGamePosition;
type
  TOutputProbe = class
    Text: string;
    procedure Data(Sender: TObject; const Chunk: string);
  end;
procedure TOutputProbe.Data(Sender: TObject; const Chunk: string);
begin Text += Chunk; end;
procedure Check(Value: Boolean; const MessageText: string);
begin if not Value then raise Exception.Create(MessageText); end;
var First, Second: TPlatformProcess; Args: TStringList; Probe: TOutputProbe;
  Tick: QWord; Auxiliary: TProcess; Lines: TStringList;
  {$IFDEF LINUX}I: Integer; Target, InputPipe, OutputPipe, ErrorPipe,Report,Summary: string;{$ENDIF}
begin
  RegisterDefaultGameVariant(DraughtsVariant);
  {$IFDEF UNIX}
  if ParamStr(1)='--group-probe' then begin WriteLn(fpGetPid, ' ',fpGetPGrp);Halt(0);end;
  {$ENDIF}
  if ParamStr(1) = '--chunked-output' then
  begin
    Write('first chunk'); Flush(Output); Sleep(30);
    Write(StringOfChar('x', 70000)); Flush(Output); Sleep(30);
    WriteLn; WriteLn('eDP-1 connected primary 1920x1080+0+0'); Flush(Output); Halt(0);
  end;
  Auxiliary := TProcess.Create(nil); Lines := TStringList.Create;
  try
    Auxiliary.Executable := ExpandFileName(ParamStr(0));
    Auxiliary.Parameters.Add('--chunked-output'); Auxiliary.Options := [poUsePipes];
    ExecuteAuxiliaryProcess(Auxiliary);
    Lines.Text := ReadAuxiliaryProcessOutput(Auxiliary);
    Check(Lines.Text = 'first chunk' + StringOfChar('x', 70000) + LineEnding +
      'eDP-1 connected primary 1920x1080+0+0' + LineEnding,
      'auxiliary output includes delayed chunks, output larger than the pipe, and final panel line');
    Check(Auxiliary.ExitStatus = 0, 'output drain waits for actual process exit');
  finally Lines.Free; Auxiliary.Free; end;
  {$IFDEF LINUX}
  if ParamStr(1) = '--fd-probe' then
  begin
    InputPipe := fpReadLink('/proc/self/fd/0');
    OutputPipe := fpReadLink('/proc/self/fd/1');
    ErrorPipe := fpReadLink('/proc/self/fd/2');
    for I := 3 to 255 do
    begin
      Target := fpReadLink('/proc/self/fd/' + IntToStr(I));
      if (Pos('pipe:', Target) = 1) and (Target <> InputPipe) and (Target <> OutputPipe) and (Target <> ErrorPipe) then
      begin WriteLn('LEAKED ', I, ' ', Target); Halt(1); end;
    end;
    WriteLn('CLEAN'); Halt(0);
  end;
  {$ENDIF}
  Check(CommandLineQuote('C:\path\') = '"C:\path\\"', 'Windows trailing slash quoting');
  Check(CommandLineQuote('a"b') = '"a\"b"', 'Windows embedded quote quoting');
  {$IFDEF LINUX}
  First := TPlatformProcess.Create; Second := TPlatformProcess.Create;
  Args := TStringList.Create; Probe := TOutputProbe.Create; Auxiliary := nil;
  try
    First.SynchronizeData := False; Second.SynchronizeData := False;
    Second.BeginLaunch(ParamStr(0)+'.missing',1000);
    Report:='';
    try Second.Start(ParamStr(0)+'.missing',Args,GetTempDir);
    except on E:Exception do Report:=Second.LaunchReport(E.Message,Summary);end;
    Check((Pos('not started',Report)>0) and (Pos('starting process',Summary)>0),
      'Failed spawn has no fabricated exit code: '+Report);
    Second.Close;
    Args.Add('--group-probe');Second.OnData:=@Probe.Data;
    Second.Start(ExpandFileName(ParamStr(0)),Args,GetTempDir);
    Tick:=GetTickCount64;
    repeat Second.ReadAvailable;Sleep(5);until (Pos(' ',Probe.Text)>0) or (GetTickCount64-Tick>3000);
    Lines:=TStringList.Create;
    try
      ExtractStrings([' ',#10,#13],[],PChar(Probe.Text),Lines);
      Check((Lines.Count=2) and (Lines[0]=Lines[1]) and (StrToIntDef(Lines[1],0)<>fpGetPGrp),
        'Engine owns a separate process group before exec');
    finally Lines.Free;end;
    Second.Close;Probe.Text:='';Args.Clear;
    SetDiagnosticKiB(1);
    Args.Add('-c');Args.Add('ulimit -c 0; printf "%2048s" x >&2; printf FATAL >&2; kill -SEGV $$');
    Second.BeginLaunch('/bin/sh',1000);
    Second.Start('/bin/sh',Args,GetTempDir);
    Second.EndLaunch;
    SetDiagnosticKiB(16);
    Tick:=GetTickCount64;
    while Second.IsRunning and (GetTickCount64-Tick<3000) do Sleep(5);
    Report:=Second.CrashReport(Summary);
    Check((Summary='signal 11 (SIGSEGV)') and (Pos('last 1 KiB',Report)>0) and
      (Pos('FATAL',Report)>0) and (Length(Report)<1800),'Crash tail uses limit at launch: '+Summary);
    Second.Close;Args.Clear;
    First.Start('/bin/cat', Args, GetTempDir);
    Auxiliary := TProcess.Create(nil); Lines := TStringList.Create;
    try
      Auxiliary.Executable := ExpandFileName(ParamStr(0));
      Auxiliary.Parameters.Add('--fd-probe'); Auxiliary.Options := [poUsePipes];
      ExecuteAuxiliaryProcess(Auxiliary);
      Lines.LoadFromStream(Auxiliary.Output); Auxiliary.WaitOnExit;
      Check(Pos('CLEAN', Lines.Text) > 0, 'auxiliary process must not inherit engine pipes');
    finally Lines.Free; FreeAndNil(Auxiliary); end;
    Auxiliary := TProcess.Create(nil);
    Auxiliary.Executable := '/bin/cat'; Auxiliary.Options := [poUsePipes];
    ExecuteAuxiliaryProcess(Auxiliary);
    Args.Add('--fd-probe'); Second.OnData := @Probe.Data;
    Second.Start(ExpandFileName(ParamStr(0)), Args, GetTempDir);
    Tick := GetTickCount64;
    repeat
      Second.ReadAvailable;
      if Pos('CLEAN', Probe.Text) > 0 then Break;
      Sleep(5);
    until GetTickCount64 - Tick > 3000;
    Check(Pos('CLEAN', Probe.Text) > 0,
      'second engine must not inherit first engine pipes: ' + Probe.Text);
  finally
    if Auxiliary <> nil then
    begin Auxiliary.Terminate(0); Auxiliary.WaitOnExit; Auxiliary.Free; end;
    Second.Free; First.Free; Probe.Free; Args.Free;
  end;
  {$ENDIF}
  WriteLn('OK');
end.
