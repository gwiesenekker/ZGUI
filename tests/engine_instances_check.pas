program engine_instances_check;
{$mode objfpc}{$H+}
uses {$IFDEF UNIX}cthreads,BaseUnix,{$ENDIF}Classes,SysUtils,fpjson,uEngineInstances,
 uEngineInstallation,uEngineLaunchLease,uEngineRegistry,uEngineParamsJson,uEngineInstallationFixture,
 uChessUciEngine,uDraughtsHubEngine;
const DefaultBudgetBytes=Int64(DefaultInstanceBudgetMiB)*1048576;
var Checks:Integer;SavedPrivate,SourceBook:string;
procedure Check(B:Boolean;const S:string);begin Inc(Checks);if not B then raise Exception.Create(S);end;
procedure Wait(Preparation:TEngineInstancePreparation);
var Tick:QWord;
begin Tick:=GetTickCount64;while not Preparation.Ready and (GetTickCount64-Tick<5000) do Sleep(5);
 Check(Preparation.Ready,'Background preparation finishes');Check(Preparation.Error='','Preparation succeeds: '+Preparation.Error);end;
procedure Run;
var List,Other:TExternalEngineList;OtherDef:TExternalEngineDefinition;OtherPrep:TEngineInstancePreparation;A,B:TExternalEngineDefinition;Prep:TEngineInstancePreparation;
 Snapshot:IPreparedEngineInstances;One,Two,Three:IEngineLaunchPlan;Status:TJSONObject;U1,U2:TUciEngine;H1,H2:THubEngine;
 Text:TStringList;Line,SourceA,SourceB,DirectoryA,DirectoryB,DataPath,PrivateA,PrivateB,OriginalKey,Generations,BigFile,AliasDir,RuntimeIni:string;
 Stream:TFileStream;Failed:Boolean;Lease,OtherLease:TEngineLaunchLease;Tick:QWord;ByteValue:Byte;
 procedure WaitForBlocker(const Expected:string);
 var Started:QWord;Detail:string;
 begin
  Started:=GetTickCount64;
  repeat
   Sleep(10);Status:=Prep.Status;
   try Detail:=Status.Get('detail','');finally Status.Free;end;
  until (Pos(Expected,Detail)>0) or Prep.Ready or (GetTickCount64-Started>5000);
  Check(Pos(Expected,Detail)>0,'Expected '+Expected+', got '+Detail+' '+Prep.Error);
  Check(Prep.Data.Progress.WaitingForEngine,'Busy engine sets warning state');
 end;
begin
 if ParamStr(1)='--peer' then begin
  Text:=TStringList.Create;Text.Text:='private';Text.SaveToFile('canary');Text.Free;
  while not EOF(Input) do begin
   ReadLn(Line);if Line='uci' then WriteLn('uciok') else if Line='isready' then WriteLn('readyok')
   else if Line='hub' then WriteLn('wait') else if Line='init' then WriteLn('ready') else if Line='quit' then Break;
   Flush(Output);
  end;Halt(0);
 end;
 Check(GetEnvironmentVariable('ZGUI_ENGINE_INSTANCE_CACHE')<>'','Tests use a private cache');
 List:=TExternalEngineList.Create;Other:=nil;OtherPrep:=nil;Prep:=nil;U1:=nil;U2:=nil;H1:=nil;H2:=nil;Lease:=nil;OtherLease:=nil;
 Text:=TStringList.Create;
 try
  SourceA:=InstallEngineFixture(ParamStr(0),'instances-a');SourceB:=InstallEngineFixture(ParamStr(0),'instances-b');
  DirectoryA:=ExtractFilePath(SourceA);DirectoryB:=ExtractFilePath(SourceB);
  DataPath:=DirectoryA+'data';ForceDirectories(DataPath);Text.Text:='immutable';Text.SaveToFile(DataPath+'/book');
  Text.SaveToFile(DataPath+'/data');
  ForceDirectories(DirectoryA+'networks');
  Text.SaveToFile(DirectoryA+'networks/eval file.nnue');
  {$IF defined(UNIX) and not defined(ZGUI_TEST_COPY_DATA)}
  Stream:=TFileStream.Create(DataPath+'/large-readonly',fmCreate);ByteValue:=0;
  try Stream.Position:=DefaultBudgetBytes*2;Stream.WriteBuffer(ByteValue,1);finally Stream.Free;end;
  {$ENDIF}
  A:=TExternalEngineDefinition.Create;A.Kind:=eekUci;A.UciId:='Candidate';A.ExePath:=SourceA;A.Arguments:='--peer';A.InitText:='';A.ReadOnlyDataJson:='["data","networks/eval file.nnue"]';
  B:=TExternalEngineDefinition.Create;B.Kind:=eekHub;B.HubId:='Baseline';B.ExePath:=SourceB;B.Arguments:='--peer';
  List.Add(A);List.Add(B);OriginalKey:=EngineIdentityKey(A);
  A.ExcludeDataJson:='["logs","args.txt","not-created.txt"]';
  B.ExcludeDataJson:='["logs"]';
  ForceDirectories(DirectoryA+'logs/nested');ForceDirectories(DirectoryB+'logs');
  Text.SaveToFile(DirectoryA+'args.txt');Text.SaveToFile(DirectoryB+'logs/old');
  Stream:=TFileStream.Create(DirectoryA+'logs/nested/large',fmCreate);
  try Stream.Size:=DefaultBudgetBytes+1;finally Stream.Free;end;
  {$IFDEF ZGUI_TEST_COPY_DATA}
  BigFile:=DataPath+'/over-budget';
  Stream:=TFileStream.Create(BigFile,fmCreate);
  try Stream.Size:=600000;finally Stream.Free;end;
  SetInstanceBudgetMiB(1);
  try
   Prep:=TEngineInstancePreparation.Create(List,[2,2]);Prep.Grow(2);
   Tick:=GetTickCount64;while not Prep.Ready and (GetTickCount64-Tick<5000) do Sleep(5);
   Check(Prep.Ready and (Pos('MiB of additional space',Prep.Error)>0),'Fallback copies count against the budget');
   Check((Pos('Candidate: 2 instances at ',Prep.Error)>0) and (Pos('MiB each + ',Prep.Error)>0)
    and (Pos('MiB template = ',Prep.Error)>0),'Fallback data is charged to instances separately from the template');
   Status:=Prep.Status;
   try Check(Status.Get('done_bytes',Int64(-1))=0,'Fallback rejected before copying');
   finally Status.Free;end;
  finally
   FreeAndNil(Prep);SetInstanceBudgetMiB(DefaultInstanceBudgetMiB);DeleteFile(BigFile);
  end;
  {$ENDIF}
  Prep:=TEngineInstancePreparation.Create(List,[8,4],OriginalKey,True);Prep.Grow(2);Wait(Prep);Snapshot:=Prep.Data;
  Status:=Prep.Status;
  try
   {$IFDEF UNIX}
   Check(Status.Get('total_bytes',Int64(0))<1048576,'Large linked data is not duplicated');
   {$ENDIF}
   Check(Status.Get('total_bytes',Int64(-1))=Status.Get('done_bytes',Int64(0)),'Progress includes exactly the copied bytes');
  finally Status.Free;end;
  Generations:=Snapshot.Generations;Check(Generations<>'{}','Configuration generations available');
  Check(ClearIdleEngineInstanceCache=0,'Live workspace cannot be cleaned');
  BigFile:=IncludeTrailingPathDelimiter(EngineInstanceCacheDirectory)+'run-orphan-test';
  Check(CreateDir(BigFile),'Create abandoned workspace fixture');
  Text.Text:='ZGUI engine instance workspace v1';
  Text.SkipLastLineBreak:=True;
  Text.SaveToFile(BigFile+'/owner');
  Text.SkipLastLineBreak:=False;
  Check((ClearIdleEngineInstanceCache=1) and not DirectoryExists(BigFile),
   'Read marker through the lock and remove only the abandoned workspace');
  One:=Snapshot.AcquirePlan(A,B,A);Two:=Snapshot.AcquirePlan(A,B,A);
  Check(not Snapshot.Available(A,B,A),'All roles reserve capacity together');
  Failed:=False;try Three:=Snapshot.AcquirePlan(A,B,A);except on E:EInvalidOperation do Failed:=True;end;
  Check(Failed,'Extra plan refused without partial reservations');
  PrivateA:=One.DefinitionFor(0,A).ExePath;PrivateB:=Two.DefinitionFor(0,A).ExePath;
  Check((PrivateA<>SourceA) and (PrivateB<>SourceA) and (PrivateA<>PrivateB),'Every concurrent player gets a different private directory');
  Check(DirectoryExists(ExtractFilePath(PrivateA)+'logs') and
   not DirectoryExists(ExtractFilePath(PrivateA)+'logs/nested'),'Excluded UCI folder recreated empty');
  Check(not FileExists(ExtractFilePath(PrivateA)+'args.txt'),'Excluded file omitted');
  Check(DirectoryExists(ExtractFilePath(One.DefinitionFor(1,B).ExePath)+'logs') and
   not FileExists(ExtractFilePath(One.DefinitionFor(1,B).ExePath)+'logs/old'),'Hub log folder recreated empty');
  Text.SaveToFile(ExtractFilePath(PrivateA)+'logs/fresh');
  Check(not FileExists(ExtractFilePath(PrivateB)+'logs/fresh') and
   not FileExists(DirectoryA+'logs/fresh'),'Excluded folders are private and writable');
  Check(One.DefinitionFor(2,A).ExePath<>PrivateA,'Same-parent adjudicator has a dedicated instance');
  Check((EngineIdentityKey(A)=OriginalKey) and (List.Count=2),'Registrations and parent identity unchanged');
  Failed:=False;try One.DefinitionFor(0,B);except on E:EInvalidOperation do Failed:=True;end;Check(Failed,'Wrong logical binding rejected');
  Text.LoadFromFile(ExtractFilePath(PrivateA)+'data/book');Check(Trim(Text.Text)='immutable','Private engine reads declared shared data');
  Check(FileExists(ExtractFilePath(PrivateA)+'data/data'),'Nested folder content retained');
  BigFile:=ExtractFilePath(PrivateA)+'networks/eval file.nnue';
  Text.LoadFromFile(BigFile);Check(Trim(Text.Text)='immutable','Individual declared file readable');
  {$IFDEF ZGUI_TEST_COPY_DATA}
  Check(InstallationPathKey(BigFile)<>InstallationPathKey(DirectoryA+'networks/eval file.nnue'),'Private file fallback');
  Check(InstallationPathKey(ExtractFilePath(PrivateA)+'data/book')<>InstallationPathKey(DataPath+'/book'),'Private folder fallback');
  Text.Text:='changed';Text.SaveToFile(BigFile);
  Text.LoadFromFile(DirectoryA+'networks/eval file.nnue');Check(Trim(Text.Text)='immutable','Fallback writes leave original intact');
  {$ELSE}
  {$IFDEF UNIX}
  Check(fpReadLink(ExtractFilePath(PrivateA)+'data')=ExcludeTrailingPathDelimiter(DataPath),'Folder linked');
  Check(fpReadLink(BigFile)=DirectoryA+'networks/eval file.nnue','Nested file linked');
  {$ELSE}
  WriteLn('Windows file linked: ',InstallationPathKey(BigFile)=InstallationPathKey(DirectoryA+'networks/eval file.nnue'));
  WriteLn('Windows folder linked: ',InstallationPathKey(ExtractFilePath(PrivateA)+'data/book')=InstallationPathKey(DataPath+'/book'));
  {$ENDIF}
  {$ENDIF}
  U1:=TUciEngine.Create(One.DefinitionFor(0,A));U2:=TUciEngine.Create(Two.DefinitionFor(0,A));
  H1:=THubEngine.Create(One.DefinitionFor(1,B));H2:=THubEngine.Create(Two.DefinitionFor(1,B));
  Check(U1.LaunchAndInit and U2.LaunchAndInit and H1.LaunchAndInit and H2.LaunchAndInit,'Four actual processes launch together');
  Check(FileExists(ExtractFilePath(PrivateA)+'canary') and FileExists(ExtractFilePath(PrivateB)+'canary'),'Copies write independent canaries');
  Check(not FileExists(DirectoryA+'canary') and not FileExists(DirectoryB+'canary'),'Original engine directories untouched');
  FreeAndNil(U1);FreeAndNil(U2);FreeAndNil(H1);FreeAndNil(H2);
  One:=nil;Check(Snapshot.Available(A,B,A),'Finished game releases capacity while history remains');
  Three:=Snapshot.AcquirePlan(A,B,A);Three:=nil;
  // Live growth leaves existing plans valid and prepares only additional capacity.
  Prep.Grow(3);Wait(Prep);Check(Snapshot.Generations=Generations,'Growth reuses the same immutable templates');
  Line:=Snapshot.TakeCopyReport;
  Check((Pos('Candidate: 4 instances at ',Line)>0) and (Pos('MiB template',Line)>0),
   'Delayed reader gets first batch with template: '+Line);
  Line:=Snapshot.TakeCopyReport;
  Check((Pos('Candidate: 2 new instances at ',Line)>0) and (Pos('MiB template',Line)=0),
   'Growth reports only new instances: '+Line);
  Check(Snapshot.TakeCopyReport='','No duplicate reports');
  One:=Snapshot.AcquirePlan(A,B,A);Three:=Snapshot.AcquirePlan(A,B,A);
  Check(FileExists(ExtractFilePath(Three.DefinitionFor(0,A).ExePath)+'networks/eval file.nnue'),'New capacity includes declared data');
  Check(Two.DefinitionFor(0,A).ExePath=PrivateB,'Existing game binding survives growth');
  One:=nil;Two:=nil;Three:=nil;Snapshot:=nil;FreeAndNil(Prep);
  Text.Text:='changed excluded data';Text.SaveToFile(DirectoryA+'logs/new');Text.SaveToFile(DirectoryA+'args.txt');
  Prep:=TEngineInstancePreparation.Create(List,[8,4],OriginalKey,True);Prep.Grow(2);Wait(Prep);
  Check(Prep.Data.Generations=Generations,'Excluded contents do not change generation');
  FreeAndNil(Prep);
  A.ExcludeDataJson:='["logs","args.txt"]';
  Prep:=TEngineInstancePreparation.Create(List,[8,4],OriginalKey,True);Prep.Grow(2);Wait(Prep);
  Check(Prep.Data.Generations<>Generations,'Changing the exclusion policy changes generation');
  FreeAndNil(Prep);
  SavedPrivate:=PrivateA;SourceBook:=DataPath+'/book';
  {$IFDEF UNIX}
  // Resolve directory aliases before rebasing a selected INI into the copy.
  AliasDir:=ExcludeTrailingPathDelimiter(DirectoryB)+'-alias';DeleteFile(AliasDir);
  Check(fpSymlink(PChar(ExcludeTrailingPathDelimiter(DirectoryB)),PChar(AliasDir))=0,'Create aliased installation fixture');
  B.ExePath:=AliasDir+'/'+ExtractFileName(SourceB);B.IniFileName:=AliasDir+'/probe.ini';B.IniContent:='rebased';
  Text.Text:='original';Text.SaveToFile(DirectoryB+'probe.ini');
  Prep:=TEngineInstancePreparation.Create(List,[2,2]);Prep.Grow(2);Wait(Prep);Snapshot:=Prep.Data;
  One:=Snapshot.AcquirePlan(A,B,nil);RuntimeIni:=One.DefinitionFor(1,B).IniFileName;
  Check(ExtractFileName(RuntimeIni)='probe.ini','INI path survives a directory alias');
  H1:=THubEngine.Create(One.DefinitionFor(1,B));Check(H1.LaunchAndInit,'Aliased installation launches from private copy');FreeAndNil(H1);
  Text.LoadFromFile(RuntimeIni);Check(Trim(Text.Text)='rebased','Expanded configuration written in private directory');
  Text.LoadFromFile(DirectoryB+'probe.ini');Check(Trim(Text.Text)='original','Original selected INI is never overwritten');
  One:=nil;Snapshot:=nil;FreeAndNil(Prep);B.ExePath:=SourceB;B.IniFileName:='';B.IniContent:='';DeleteFile(AliasDir);
  {$ENDIF}
  // Oversized sparse fixtures must fail before copying any file.
  BigFile:=DirectoryB+'huge';Stream:=TFileStream.Create(BigFile,fmCreate);ByteValue:=0;
  try Stream.Position:=DefaultBudgetBytes+1;Stream.WriteBuffer(ByteValue,1);finally Stream.Free;end;
  Prep:=TEngineInstancePreparation.Create(List,[2,2]);Prep.Grow(2);
  Tick:=GetTickCount64;while not Prep.Ready and (GetTickCount64-Tick<5000) do Sleep(5);
  Check(Prep.Ready and (Pos('1024 MiB',Prep.Error)>0) and (Pos('MiB of additional space',Prep.Error)>0),'Copy-size preflight rejects oversized batch');
  Check(Prep.Data.TakeCopyReport='','Budget rejection has no success report');
  Check((Pos('0 MiB already reserved',Prep.Error)>0) and (Pos(' bytes',Prep.Error)=0),
    'Amounts use MiB in budget errors');
  Check((Pos('Candidate: 2 instances at ',Prep.Error)>0) and (Pos('Baseline: 2 instances at ',Prep.Error)>0)
    and (Pos('MiB each + ',Prep.Error)>0) and (Pos('MiB template = ',Prep.Error)>0)
    and (Pos('MiB total',Prep.Error)>0),'Budget diagnostic breaks down both contributors: '+Prep.Error);
  Check((Pos('EGTBs',Prep.Error)>0) and (Pos('gui-readonly-data',Prep.Error)>0),
    'Copy budget error suggests sharing read-only tablebases');
  Status:=Prep.Status;try Check(Status.Get('done_bytes',Int64(-1))=0,'No bytes copied before size rejection');finally Status.Free;end;
  FreeAndNil(Prep);DeleteFile(BigFile);
  // The first instance and template fit. Only one more instance is charged on growth.
  {$IFDEF UNIX}
  Stream:=TFileStream.Create(BigFile,fmCreate);
  try Stream.Size:=400*1024;finally Stream.Free;end;
  SetInstanceBudgetMiB(1);
  try
   Prep:=TEngineInstancePreparation.Create(List,[1,2]);Prep.Grow(1);Wait(Prep);
   Prep.Grow(2);Tick:=GetTickCount64;
   while not Prep.Ready and (GetTickCount64-Tick<5000) do Sleep(5);
   Check(Prep.Ready and (Pos('Baseline: 1 new instance at ',Prep.Error)>0) and
    (Pos('MiB template',Prep.Error)=0) and (Pos('Candidate:',Prep.Error)=0),
    'Growth omits existing instances and templates: '+Prep.Error);
  finally FreeAndNil(Prep);SetInstanceBudgetMiB(DefaultInstanceBudgetMiB);DeleteFile(BigFile);end;
  {$ENDIF}
  // The blocker can change as different installations become available.
  Lease:=TEngineLaunchLease.Create(A);Lease.Acquire('Annotator');
  Prep:=TEngineInstancePreparation.Create(List,[2,2]);Prep.Grow(2);
  WaitForBlocker('Candidate (Annotator)');
  OtherLease:=TEngineLaunchLease.Create(B);Tick:=GetTickCount64;
  repeat
   if OtherLease.TryAcquire('Playing black in Trial, game 3',Line) then Break;
   Sleep(5);
  until GetTickCount64-Tick>5000;
  Check(OtherLease.Acquired,'Waiting on one installation releases the other');
  FreeAndNil(Lease);
  WaitForBlocker('Baseline (Playing black in Trial, game 3)');
  FreeAndNil(OtherLease);Wait(Prep);
  Check(not Prep.Data.Progress.WaitingForEngine,'Successful preparation clears warning state');
  FreeAndNil(Prep);
  // Cancelling preparation waiting on a source lease must be prompt and leak-free.
  Lease:=TEngineLaunchLease.Create(A);Lease.Acquire;
  Prep:=TEngineInstancePreparation.Create(List,[2,2]);Prep.Grow(2);Sleep(40);
  Other:=TExternalEngineList.Create;OtherDef:=TExternalEngineDefinition.Create;OtherDef.Assign(B);Other.Add(OtherDef);
  OtherPrep:=TEngineInstancePreparation.Create(Other,[2]);OtherPrep.Grow(2);Wait(OtherPrep);
  Check(OtherPrep.Error='','Busy source in one owner does not block unrelated preparation');
  FreeAndNil(OtherPrep);FreeAndNil(Other);Tick:=GetTickCount64;
  FreeAndNil(Prep);Check(GetTickCount64-Tick<1500,'Stop cancels preparation while source is busy');FreeAndNil(Lease);
  {$IFDEF UNIX}
  Check(fpSymlink(PChar(DataPath),PChar(DirectoryB+'undeclared-link'))=0,'Create undeclared-link fixture');
  Prep:=TEngineInstancePreparation.Create(List,[2,2]);Prep.Grow(2);
  Tick:=GetTickCount64;while not Prep.Ready and (GetTickCount64-Tick<5000) do Sleep(5);
  Check(Prep.Ready and (Pos('Undeclared links',Prep.Error)>0),'Unsupported links fail safely before admission');
  FreeAndNil(Prep);DeleteFile(DirectoryB+'undeclared-link');
  {$ENDIF}
  B.Kind:=eekDxp;Prep:=TEngineInstancePreparation.Create(List,[2,2]);Prep.Grow(2);Wait(Prep);Snapshot:=Prep.Data;
  One:=Snapshot.AcquirePlan(A,B,nil);
  Check(One.DefinitionFor(1,B).ExePath=SourceB,'Existing DXP registration retains its exclusive original location');
  Check(not Snapshot.Available(A,B,nil),'DXP source is never multiplied even with spare UCI capacity');
  One:=nil;Snapshot:=nil;FreeAndNil(Prep);B.Kind:=eekHub;

 finally Snapshot:=nil;One:=nil;Two:=nil;Three:=nil;H2.Free;H1.Free;U2.Free;U1.Free;Prep.Free;OtherPrep.Free;Other.Free;Lease.Free;OtherLease.Free;DeleteFile(DataPath+'/large-readonly');List.Free;Text.Free;end;
end;
begin
 Run;
 Check(FileExists(SourceBook) and not FileExists(SavedPrivate),'Cleanup removes private files but preserves shared source data');
 WriteLn('Engine instance checks passed (',Checks,' checks)');
end.
