program engine_launch_lease_check;
{$mode objfpc}{$H+}
uses {$IFDEF UNIX}cthreads,BaseUnix,{$ENDIF}Classes,SysUtils,uEngineRegistry,uEngineLaunchLease,
 uChessUciEngine,uDraughtsHubEngine,uDraughtsDxpEngine,uEngineBase,uEngineInstallationFixture,uEngineParamsJson;
var Checks:Integer;
procedure Check(Value:Boolean;const Text:string);
begin Inc(Checks);if not Value then raise Exception.Create(Text);end;
procedure Refused(Lease:TEngineLaunchLease;const Text:string);
var Raised:Boolean;
begin Raised:=False;try Lease.Acquire;except on E:EInvalidOperation do Raised:=True;end;Check(Raised,Text);end;
var A,B:TExternalEngineDefinition;L1,L2,L3:TEngineLaunchLease;Key,Line,PathA,PathB:string;
 U1,U2:TUciEngine;H:THubEngine;E:TGameEngine;Text:TStringList;Kind:TExternalEngineKind;Raised:Boolean;ParamFile:string;Params:TEngineParamArray;
begin
 if ParamStr(1)='--timeout' then begin
  ReadLn(Line);WriteLn('wait');Flush(Output);
  while not EOF(Input) do begin
   ReadLn(Line);
   if Line='init' then begin WriteLn(StdErr,'not ready');Flush(StdErr);end;
   if Line='quit' then Halt(55);
  end;Halt;
 end;
 if ParamStr(1)='--fail' then begin
  WriteLn(StdErr,'discarded beginning');Write(StdErr,StringOfChar('x',98000));WriteLn(StdErr,'ready');
  Write(StdErr,'startup failed');Flush(StdErr);
  Write(Output,'partial stdout');Flush(Output);Halt(37);
 end;
 {$IFDEF UNIX}
 if ParamStr(1)='--signal' then begin fpKill(fpGetPid,SIGKILL);Halt;end;
 {$ENDIF}
 if ParamStr(1)='--peer' then begin
  while not EOF(Input) do begin
   ReadLn(Line);
   if Line='uci' then WriteLn('uciok') else if Line='isready' then WriteLn('readyok')
   else if Line='hub' then WriteLn('wait') else if Line='init' then WriteLn('ready')
   else if Line='quit' then Break;
   Flush(Output);
  end;Halt(0);
 end;
 A:=TExternalEngineDefinition.Create;B:=TExternalEngineDefinition.Create;
 L1:=nil;L2:=nil;L3:=nil;U1:=nil;U2:=nil;H:=nil;
 try
  PathA:=InstallEngineFixture(ParamStr(0),'lease-one');PathB:=InstallEngineFixture(ParamStr(0),'lease-two');
  A.Kind:=eekUci;A.UciId:='Logical A';A.ExePath:=PathA;A.InitText:='';A.Arguments:='--peer';
  Key:=EngineIdentityKey(A);L1:=TEngineLaunchLease.Create(A);L2:=TEngineLaunchLease.Create(A);
  Check((L1.LogicalKey=Key) and (L1.Definition.ExePath=PathA),'Parent identity and launch location retained');
  A.UciId:='Changed registration';Check(L1.Definition.UciId='Logical A','Launch definition is a frozen copy');
  L1.Acquire;L1.Acquire;Refused(L2,'Second use of source refused');
  L1.Release;L1.Release;L2.Acquire;Check(L2.Acquired,'Stopped source reusable');
  B.Assign(A);B.ExePath:=PathB;L3:=TEngineLaunchLease.Create(B);L3.Acquire;
  Check(L3.Acquired,'Independent installation can run concurrently');FreeAndNil(L3);
  FreeAndNil(L2);L1.Acquire;Check(L1.Acquired,'Destruction releases held lease');FreeAndNil(L1);
  B.Assign(A);B.Kind:=eekHub;B.HubId:='Other protocol';L1:=TEngineLaunchLease.Create(A);L2:=TEngineLaunchLease.Create(B);
  L1.Acquire;Refused(L2,'Different protocol/settings cannot bypass installation lease');FreeAndNil(L1);FreeAndNil(L2);
  // Endpoint contention must not leave the second installation partially held.
  A.Kind:=eekDxp;B.Assign(A);B.ExePath:=PathB;A.DxpRole:=derListen;B.DxpRole:=derListen;
  L1:=TEngineLaunchLease.Create(A);L2:=TEngineLaunchLease.Create(B);L1.Acquire;
  Refused(L2,'DXP endpoint exclusive across installations');
  B.Kind:=eekUci;L3:=TEngineLaunchLease.Create(B);L3.Acquire;
  Check(L3.Acquired,'Failed acquisition holds no partial installation reservation');
  FreeAndNil(L3);FreeAndNil(L2);FreeAndNil(L1);
  A.Kind:=eekUci;A.UciId:='Logical A';U1:=TUciEngine.Create(A);U2:=TUciEngine.Create(A);
  Check(U1.LaunchAndInit,'First UCI source launches');
  Check(not U2.LaunchAndInit,'Real adapter refuses overlapping source use');FreeAndNil(U2);
  U1.Stop;U2:=TUciEngine.Create(A);
  Check(U2.LaunchAndInit,'Stop releases source before first adapter leaves history');
  FreeAndNil(U1);FreeAndNil(U2);
  A.Kind:=eekHub;A.HubId:='Hub A';H:=THubEngine.Create(A);
  Check(H.LaunchAndInit,'Hub source launches');H.Stop;
  L1:=TEngineLaunchLease.Create(A);L1.Acquire;
  Check(L1.Acquired,'Hub stop releases after process retirement');FreeAndNil(L1);FreeAndNil(H);
  A.Arguments:='--fail';A.DxpHost:='127.0.0.1';A.DxpRole:=derConnect;A.DxpPort:=1;
  for Kind:=Low(Kind) to High(Kind) do begin
    A.Kind:=Kind;
    case Kind of
      eekUci:E:=TUciEngine.Create(A);eekHub:E:=THubEngine.Create(A);eekDxp:E:=TDxpEngine.Create(A);
    end;
    try
      Check(not E.LaunchAndInit,'Unexpected startup success');
      Check(Pos('exit code 37',E.LastError)>0,A.KindText+' missing exit status: '+E.LastError);
      Line:=E.LaunchDiagnostics;
      Check((Pos('startup failed',Line)>0) and (Pos('discarded beginning',Line)=0) and
        (Pos('partial stdout',Line)>0) and (Pos('PID: unavailable',Line)=0) and
        (Pos(PathA,Line)>0) and (Length(Line)<18000),'Bounded independent streams and process details');
    finally E.Free;end;
  end;
  {$IFDEF UNIX}
  A.Kind:=eekHub;A.Arguments:='--signal';H:=THubEngine.Create(A);
  Check(not H.LaunchAndInit and (Pos('SIGKILL',H.LastError)>0),'Signal status survives cleanup');
  FreeAndNil(H);
  {$ENDIF}
  A.Kind:=eekHub;A.Arguments:='--timeout';
  ParamFile:=EngineParamsFileName(PathA);
  AddOrUpdateParam(Params,'gui-startup-timeout-ms','string','1000',False);
  SaveEngineParamsToJson(ParamFile,'hub',Params);
  H:=THubEngine.Create(A);
  Check(not H.LaunchAndInit,'Missing ready fails initialization');
  Check((Pos('timed out after 1000 ms',H.LastError)>0) and
    (Pos('running before cleanup',H.LaunchDiagnostics)>0) and
    (Pos('not ready',H.LaunchDiagnostics)>0) and (Pos('exit code 55',H.LaunchDiagnostics)=0),
    'Timeout diagnosis precedes quit: '+H.LastError);
  FreeAndNil(H);
  // Definition/parameter exceptions must unwind partially constructed adapters.
  ParamFile:=EngineParamsFileName(PathA);Text:=TStringList.Create;
  try Text.Text:='{ invalid';Text.SaveToFile(ParamFile);finally Text.Free;end;
  try
   for Kind:=Low(Kind) to High(Kind) do begin
    A.Kind:=Kind;Raised:=False;E:=nil;
    try
     case Kind of
      eekUci:E:=TUciEngine.Create(A);eekHub:E:=THubEngine.Create(A);eekDxp:E:=TDxpEngine.Create(A);
     end;
    except on Failure:Exception do begin
     Check(not (Failure is EAccessViolation),'Constructor failure safely retires partial adapter');Raised:=True;
    end;end;
    E.Free;Check(Raised,'Malformed parameters refused for '+A.KindText);
    L1:=TEngineLaunchLease.Create(A);L1.Acquire;
    Check(L1.Acquired,'Constructor failure leaves no lease held');FreeAndNil(L1);
   end;
  finally DeleteFile(ParamFile);end;
  WriteLn('Engine launch lease checks passed (',Checks,' checks)');
 finally H.Free;U2.Free;U1.Free;L3.Free;L2.Free;L1.Free;B.Free;A.Free;end;
end.
