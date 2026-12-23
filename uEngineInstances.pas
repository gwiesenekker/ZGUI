unit uEngineInstances;
{$mode objfpc}{$H+}
interface
uses Classes,SysUtils,Contnrs,SyncObjs,fpjson,uEngineRegistry,uEngineLaunchLease;
const EngineInstanceCacheLimit:Int64=1024*1024*1024;
type
 IPreparedEngineInstances=interface
  ['{41C67510-9988-4451-9790-C60D735FAEDD}']
  procedure Prepare(Capacity:Integer;Worker:TThread);
  function Available(A,B,Judge:TExternalEngineDefinition):Boolean;
  function AcquirePlan(A,B,Judge:TExternalEngineDefinition):IEngineLaunchPlan;
  function Generations:string;
  procedure Progress(out Done,Total:Int64;out Detail:string);
 end;
 TEngineInstancePreparation=class
 private
  FData:IPreparedEngineInstances;
  FWorker:TThread;
  FCapacity:Integer;
 public
  constructor Create(Engines:TExternalEngineList;const Demands:array of Integer;const JudgeKey:string='';JudgeSharesPlayer:Boolean=False);
  destructor Destroy;override;
  procedure Grow(Capacity:Integer);
  procedure Cancel;
  function Ready:Boolean;
  function Error:string;
  function Status:TJSONObject;
  property Data:IPreparedEngineInstances read FData;
 end;
function EngineInstanceCacheDirectory:string;
function ClearIdleEngineInstanceCache:Integer;
implementation
uses uEngineReadOnlyData,uEngineParamsJson,SHA1
 {$IFDEF UNIX},BaseUnix,Unix{$ENDIF}{$IFDEF LINUX},Linux{$ENDIF}
 {$IFDEF MSWINDOWS},Windows{$ENDIF};
const MarkerText='ZGUI engine instance workspace v1';
type
 TInstanceTemplate=class
  Parent:TExternalEngineDefinition;
  Key,Source,Directory,Generation:string;
  ReadOnlyPaths:TStringList;
  Demand,Multiplicity:Integer;
  Params:TEngineParamArray;
  Bytes:Int64;
  constructor Create(Definition:TExternalEngineDefinition;Needed:Integer);
  destructor Destroy;override;
 end;
 TInstanceSlot=class
  Template:TInstanceTemplate;
  Definition:TExternalEngineDefinition;
  Busy:Boolean;
  destructor Destroy;override;
 end;
 TPreparedInstances=class(TInterfacedObject,IPreparedEngineInstances)
  Lock:TCriticalSection;
  Templates,Slots:TObjectList;
  Root,Detail:string;
  OwnsRoot:Boolean;
  DoneBytes,TotalBytes,Budget:Int64;
  Handle:THandle;
  constructor Create(Engines:TExternalEngineList;const Demands:array of Integer;const JudgeKey:string;JudgeSharesPlayer:Boolean);
  destructor Destroy;override;
  procedure Prepare(Capacity:Integer;Worker:TThread);
  function Available(A,B,Judge:TExternalEngineDefinition):Boolean;
  function AcquirePlan(A,B,Judge:TExternalEngineDefinition):IEngineLaunchPlan;
  function FindSlots(A,B,Judge:TExternalEngineDefinition;out Selected:array of TInstanceSlot):Boolean;
  function Generations:string;
  procedure Progress(out Done,Total:Int64;out Description:string);
 end;
 TInstancePlan=class(TInterfacedObject,IEngineLaunchPlan)
  Owner:IPreparedEngineInstances;
  Data:TPreparedInstances;
  Selected:array[0..2] of TInstanceSlot;
  destructor Destroy;override;
  function DefinitionFor(Role:Integer;Logical:TExternalEngineDefinition):TExternalEngineDefinition;
  procedure AddReservationKeys(Keys:TStrings);
 end;
 TPreparationWorker=class(TThread)
  Data:IPreparedEngineInstances;
  Capacity:Integer;
  Failure:string;
  procedure Execute;override;
 end;
var BudgetLock,CopyLock:TCriticalSection;ReservedBytes:Int64;
{$IFDEF UNIX}
function NativeRealPath(Name,Buffer:PChar):PChar;cdecl;external 'c' name 'realpath';
{$ENDIF}
{$IFDEF MSWINDOWS}
function NativeFinalPath(Handle:THandle;Buffer:PWideChar;Size,Flags:DWORD):DWORD;stdcall;
 external 'kernel32' name 'GetFinalPathNameByHandleW';
{$ENDIF}
function PhysicalPath(const Name:string):string;
var Full,Parent:string;
 {$IFDEF UNIX}Buffer:array[0..65535] of Char;{$ENDIF}
 {$IFDEF MSWINDOWS}Handle:THandle;Buffer:array[0..32767] of WideChar;N:DWORD;{$ENDIF}
begin
 Full:=ExpandFileName(Name);
 if not FileExists(Full) and not DirectoryExists(Full) then begin
  Parent:=ExtractFileDir(Full);
  if (Parent='') or (Parent=Full) then raise EInOutError.Create('Cannot resolve engine/cache path: '+Name);
  Exit(IncludeTrailingPathDelimiter(PhysicalPath(Parent))+ExtractFileName(Full));
 end;
 {$IFDEF UNIX}
 if NativeRealPath(PChar(Full),@Buffer[0])=nil then raise EInOutError.Create('Cannot resolve engine/cache path: '+Name);
 Result:=StrPas(@Buffer[0]);
 {$ELSE}
 Handle:=CreateFileW(PWideChar(UTF8Decode(Full)),0,FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
  nil,OPEN_EXISTING,FILE_FLAG_BACKUP_SEMANTICS,0);
 if Handle=INVALID_HANDLE_VALUE then raise EInOutError.Create('Cannot resolve engine/cache path: '+Name);
 try N:=NativeFinalPath(Handle,@Buffer[0],Length(Buffer),0);
  if (N=0) or (N>=Length(Buffer)) then raise EInOutError.Create('Cannot resolve engine/cache path: '+Name);
  Result:=UTF8Encode(UnicodeString(PWideChar(@Buffer[0])));
  if Copy(Result,1,8)='\\?\UNC\' then Result:='\\'+Copy(Result,9,MaxInt)
  else if Copy(Result,1,4)='\\?\' then Delete(Result,1,4);
 finally FileClose(Handle);end;
 {$ENDIF}
end;
function SamePath(const A,B:string):Boolean;
begin
 {$IFDEF MSWINDOWS}Result:=SameText(PhysicalPath(A),PhysicalPath(B));{$ELSE}
 Result:=PhysicalPath(A)=PhysicalPath(B);{$ENDIF}
end;
function Inside(const Path,Directory:string):Boolean;forward;

function EngineInstanceCacheDirectory:string;
begin
 Result:=GetEnvironmentVariable('ZGUI_ENGINE_INSTANCE_CACHE');
 if Result<>'' then Exit(ExpandFileName(Result));
 {$IFDEF MSWINDOWS}Result:=GetEnvironmentVariable('LOCALAPPDATA');{$ELSE}
 Result:=GetEnvironmentVariable('XDG_CACHE_HOME');
 if Result='' then Result:=IncludeTrailingPathDelimiter(GetEnvironmentVariable('HOME'))+'.cache';{$ENDIF}
 if Result='' then Result:=GetTempDir;
 Result:=IncludeTrailingPathDelimiter(Result)+'ZGUI'+DirectorySeparator+'engine-instances';
end;
function IsLink(const Name:string):Boolean;
{$IFDEF UNIX}var Info:Stat;{$ENDIF}
{$IFDEF MSWINDOWS}var Attr:DWORD;{$ENDIF}
begin
 {$IFDEF UNIX}Result:=(fpLStat(PChar(Name),Info)=0) and FPS_ISLNK(Info.st_mode);{$ELSE}
 Attr:=GetFileAttributesW(PWideChar(UTF8Decode(Name)));
 Result:=(Attr<>INVALID_FILE_ATTRIBUTES) and ((Attr and FILE_ATTRIBUTE_REPARSE_POINT)<>0);{$ENDIF}
end;
procedure RemoveTree(const Name:string);
var Entry:TSearchRec;
begin
 if IsLink(Name) then begin if not DeleteFile(Name) then RemoveDir(Name);Exit;end;
 if not DirectoryExists(Name) then begin DeleteFile(Name);Exit;end;
 if FindFirst(IncludeTrailingPathDelimiter(Name)+'*',faAnyFile,Entry)=0 then
 try repeat if (Entry.Name<>'.') and (Entry.Name<>'..') then
  RemoveTree(IncludeTrailingPathDelimiter(Name)+Entry.Name);
 until FindNext(Entry)<>0;finally FindClose(Entry);end;
 RemoveDir(Name);
end;
function WorkspaceLock(const Name:string;CreateNew:Boolean):THandle;
begin
 {$IFDEF UNIX}
 Result:=fpOpen(PChar(Name),O_RDWR {$IFDEF LINUX}or O_CLOEXEC{$ENDIF}
  {$IFDEF LINUX}or O_NOFOLLOW{$ENDIF} or (Ord(CreateNew)*O_CREAT),&600);
 if Result=THandle(-1) then Exit;
 if fpFlock(Result,LOCK_EX or LOCK_NB)<>0 then begin FileClose(Result);Result:=THandle(-1);end;
 {$ELSE}
 if CreateNew then Result:=CreateFileW(PWideChar(UTF8Decode(Name)),GENERIC_READ or GENERIC_WRITE,
  0,nil,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,0)
 else Result:=CreateFileW(PWideChar(UTF8Decode(Name)),GENERIC_READ or GENERIC_WRITE,
  0,nil,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0);
 {$ENDIF}
end;
function ClearIdleEngineInstanceCache:Integer;
var Entry:TSearchRec;Root,Name,Marker:string;Handle:THandle;Text:TStringList;
begin
 Result:=0;Root:=EngineInstanceCacheDirectory;
 if not DirectoryExists(Root) or IsLink(Root) then Exit;
 if FindFirst(IncludeTrailingPathDelimiter(Root)+'run-*',faDirectory,Entry)<>0 then Exit;
 try repeat
  Name:=IncludeTrailingPathDelimiter(Root)+Entry.Name;
  if IsLink(Name) or not DirectoryExists(Name) then Continue;
  Marker:=Name+DirectorySeparator+'owner';if IsLink(Marker) or not FileExists(Marker) then Continue;
  Handle:=WorkspaceLock(Marker,False);if Handle=THandle(-1) then Continue;
  try
   Text:=TStringList.Create;
   try Text.LoadFromFile(Marker);if Trim(Text.Text)<>MarkerText then Continue;
   finally Text.Free;end;
  finally FileClose(Handle);end;
  RemoveTree(Name);if not DirectoryExists(Name) then Inc(Result);
 until FindNext(Entry)<>0;finally FindClose(Entry);end;
end;
constructor TInstanceTemplate.Create(Definition:TExternalEngineDefinition;Needed:Integer);
var Data:TJSONArray;I:Integer;
begin
 inherited Create;Parent:=TExternalEngineDefinition.Create;Parent.Assign(Definition);
 Key:=EngineIdentityKey(Definition);
 if Definition.ExePath<>'' then Source:=ExcludeTrailingPathDelimiter(PhysicalPath(ExtractFilePath(ExpandFileName(Definition.ExePath))));
 Demand:=Needed;ReadOnlyPaths:=TStringList.Create;
 Data:=ParseEngineReadOnlyData(Definition.ReadOnlyDataJson);
 try for I:=0 to Data.Count-1 do ReadOnlyPaths.Add(Data.Items[I].AsString);finally Data.Free;end;
end;
destructor TInstanceTemplate.Destroy;
begin Parent.Free;ReadOnlyPaths.Free;inherited;end;
destructor TInstanceSlot.Destroy;
begin Definition.Free;inherited;end;
function TemplateOrder(A,B:Pointer):Integer;
begin Result:=CompareStr(TInstanceTemplate(A).Key,TInstanceTemplate(B).Key);end;
constructor TPreparedInstances.Create(Engines:TExternalEngineList;const Demands:array of Integer;const JudgeKey:string;JudgeSharesPlayer:Boolean);
var I:Integer;ID:TGUID;
begin
 inherited Create;Handle:=THandle(-1);Lock:=TCriticalSection.Create;
 Templates:=TObjectList.Create(True);Slots:=TObjectList.Create(True);
 for I:=0 to Engines.Count-1 do begin
  Templates.Add(TInstanceTemplate.Create(Engines[I],Demands[I]));
  TInstanceTemplate(Templates.Last).Multiplicity:=1;
  if JudgeSharesPlayer and (EngineIdentityKey(Engines[I])=JudgeKey) then TInstanceTemplate(Templates.Last).Multiplicity:=2;
 end;
 for I:=0 to Templates.Count-1 do
  if (TInstanceTemplate(Templates[I]).Parent.Kind<>eekDxp) and
    (Inside(EngineInstanceCacheDirectory,TInstanceTemplate(Templates[I]).Source) or
     (PhysicalPath(EngineInstanceCacheDirectory)=TInstanceTemplate(Templates[I]).Source)) then
   raise EConvertError.Create('The instance cache must be outside engine installations');
 Templates.Sort(@TemplateOrder);
 if not ForceDirectories(EngineInstanceCacheDirectory) then raise EInOutError.Create('Cannot create engine instance cache');
 CreateGUID(ID);Root:=IncludeTrailingPathDelimiter(EngineInstanceCacheDirectory)+'run-'+GUIDToString(ID);
 if not CreateDir(Root) then raise EInOutError.Create('Cannot create private engine workspace');
 OwnsRoot:=True;
 {$IFDEF UNIX}fpChmod(PChar(Root),&700);{$ENDIF}
 Handle:=WorkspaceLock(Root+DirectorySeparator+'owner',True);
 if Handle=THandle(-1) then raise EInOutError.Create('Cannot lock private engine workspace');
 FileWrite(Handle,MarkerText[1],Length(MarkerText));
end;
destructor TPreparedInstances.Destroy;
begin
 Slots.Free;Templates.Free;
 if Handle<>THandle(-1) then FileClose(Handle);
 if OwnsRoot then RemoveTree(Root);
 BudgetLock.Acquire;try Dec(ReservedBytes,Budget);finally BudgetLock.Release;end;
 Lock.Free;inherited;
end;
type TThreadAccess=class(TThread);
procedure CheckCancel(Worker:TThread);
begin if TThreadAccess(Worker).Terminated then raise EAbort.Create('Instance preparation cancelled');end;
function SharedItem(Template:TInstanceTemplate;const Relative:string):Boolean;
var I:Integer;
begin
 Result:=False;
 {$IFDEF UNIX}
 for I:=0 to Template.ReadOnlyPaths.Count-1 do if Relative=Template.ReadOnlyPaths[I] then Exit(True);
 {$ENDIF}
end;
procedure ReadOnlyManifest(const Source,Relative:string;Worker:TThread;Manifest:TStrings);
var Entry:TSearchRec;
begin
 CheckCancel(Worker);
 if IsLink(Source) then begin Manifest.Add(Relative+':link');Exit;end;
 if not DirectoryExists(Source) then begin
  if FindFirst(Source,faAnyFile,Entry)=0 then
   try Manifest.Add(Relative+':'+IntToStr(Entry.Size)+':'+IntToStr(Entry.Time));finally FindClose(Entry);end;
  Exit;
 end;
 if FindFirst(IncludeTrailingPathDelimiter(Source)+'*',faAnyFile,Entry)=0 then
 try repeat if (Entry.Name<>'.') and (Entry.Name<>'..') then
  ReadOnlyManifest(IncludeTrailingPathDelimiter(Source)+Entry.Name,Relative+'/'+Entry.Name,Worker,Manifest);
 until FindNext(Entry)<>0;finally FindClose(Entry);end;
end;
procedure Walk(Template:TInstanceTemplate;const Source,Dest,Relative:string;Worker:TThread;
 Data:TPreparedInstances;CopyFiles:Boolean;var Bytes:Int64;Manifest:TStrings);
var Entry:TSearchRec;FromName,ToName,Rel:string;Input,Output:TFileStream;
 Buffer:array[0..65535] of Byte;N:LongInt;
 {$IFDEF UNIX}Info:Stat;{$ENDIF}
begin
 CheckCancel(Worker);
 {$IFDEF UNIX}if fpAccess(PChar(Source),R_OK or X_OK)<>0 then raise EInOutError.Create('Cannot read engine directory: '+Source);{$ENDIF}
 if CopyFiles and not ForceDirectories(Dest) then raise EInOutError.Create('Cannot create '+Dest);
 if FindFirst(IncludeTrailingPathDelimiter(Source)+'*',faAnyFile,Entry)<>0 then Exit;
 try repeat
  CheckCancel(Worker);if (Entry.Name='.') or (Entry.Name='..') then Continue;
  Rel:=Entry.Name;if Relative<>'' then Rel:=Relative+'/'+Rel;
  FromName:=IncludeTrailingPathDelimiter(Source)+Entry.Name;ToName:=IncludeTrailingPathDelimiter(Dest)+Entry.Name;
  if SharedItem(Template,Rel) then begin
   if IsLink(Template.Source+DirectorySeparator+Rel) then raise EConvertError.Create('Read-only source entries must not be links: '+Rel);
   if Manifest<>nil then begin Manifest.Add(Rel+':shared');ReadOnlyManifest(Template.Source+DirectorySeparator+Rel,Rel,Worker,Manifest);end;
   {$IFDEF UNIX}if CopyFiles and (fpSymlink(PChar(Template.Source+DirectorySeparator+Rel),PChar(ToName))<>0) then
    raise EInOutError.Create('Cannot link declared read-only data '+Rel);{$ENDIF}
   Continue;
  end;
  if IsLink(FromName) then raise EConvertError.Create('Undeclared links are not supported in engine instances: '+Rel);
  if (Entry.Attr and faDirectory)<>0 then Walk(Template,FromName,ToName,Rel,Worker,Data,CopyFiles,Bytes,Manifest)
  else begin
   {$IFDEF UNIX}
   if (fpLStat(PChar(FromName),Info)<>0) or not FPS_ISREG(Info.st_mode) then raise EConvertError.Create('Unsupported engine data file: '+Rel);
   {$ENDIF}
   if (Entry.Size<0) or (Entry.Size>EngineInstanceCacheLimit-Bytes) then
    raise EInOutError.Create('Engine instances exceed the 1 GiB copy limit; reduce concurrency or declare guaranteed read-only data');
   Inc(Bytes,Entry.Size);
   if Manifest<>nil then Manifest.Add(Rel+':'+IntToStr(Entry.Size)+':'+IntToStr(Entry.Time));
   if not CopyFiles then Continue;
   Input:=TFileStream.Create(FromName,fmOpenRead or fmShareDenyWrite);
   try Output:=TFileStream.Create(ToName,fmCreate);
    try repeat CheckCancel(Worker);N:=Input.Read(Buffer,SizeOf(Buffer));if N=0 then Break;
     if Output.Position+N>Entry.Size then raise EInOutError.Create('Engine source changed during snapshot: '+FromName);
     Output.WriteBuffer(Buffer,N);
     Data.Lock.Acquire;try Inc(Data.DoneBytes,N);finally Data.Lock.Release;end;
    until False;
     if Output.Size<>Entry.Size then raise EInOutError.Create('Engine source changed during snapshot: '+FromName);
    finally Output.Free;end;
   finally Input.Free;end;
   {$IFDEF UNIX}if fpChmod(PChar(ToName),Info.st_mode and &777)<>0 then raise EInOutError.Create('Cannot preserve engine file permissions');{$ENDIF}
  end;
 until FindNext(Entry)<>0;finally FindClose(Entry);end;
end;
function Inside(const Path,Directory:string):Boolean;
var A,B:string;
begin
 A:=PhysicalPath(Path);B:=IncludeTrailingPathDelimiter(PhysicalPath(Directory));
 {$IFDEF MSWINDOWS}A:=LowerCase(A);B:=LowerCase(B);{$ENDIF}
 Result:=Copy(A,1,Length(B))=B;
end;
procedure BindSettings(Template:TInstanceTemplate;Slot:TInstanceSlot;const Directory:string);
var Params:TEngineParamArray;Ini,Relative:string;
begin
 Slot.Definition:=TExternalEngineDefinition.Create;Slot.Definition.Assign(Template.Parent);
 Slot.Definition.ExePath:=IncludeTrailingPathDelimiter(Directory)+ExtractFileName(PhysicalPath(Template.Parent.ExePath));
 Params:=Copy(Template.Params);
 Ini:=EngineParamValue(Params,'gui-ini-file',Template.Parent.IniFileName);
 if Ini<>'' then begin
  if (ExtractFileDrive(Ini)='') and (Ini[1]<>DirectorySeparator) then Ini:=IncludeTrailingPathDelimiter(Template.Source)+Ini;
  if not Inside(Ini,Template.Source) then raise EConvertError.Create('INI/config file is outside the engine directory; cannot isolate it: '+Ini);
  Relative:=Copy(PhysicalPath(Ini),Length(IncludeTrailingPathDelimiter(Template.Source))+1,MaxInt);
  Slot.Definition.IniFileName:=IncludeTrailingPathDelimiter(Directory)+Relative;
  AddOrUpdateParam(Params,'gui-ini-file','string',Slot.Definition.IniFileName,False);
 end;
 SaveEngineDefinitionParams(Slot.Definition,Params);
end;
procedure TPreparedInstances.Prepare(Capacity:Integer;Worker:TThread);
var I,J,Existing,Needed,K:Integer;Template:TInstanceTemplate;Slot:TInstanceSlot;
 Leases:array of TEngineLaunchLease;Manifest:TStringList;Bytes,Estimate:Int64;
 Directory,Full,Ini,Config:string;Acquired,CopyLocked:Boolean;
 procedure Status(const Text:string);
 begin Lock.Acquire;try Detail:=Text;finally Lock.Release;end;end;
 procedure Reserve(Amount:Int64);
 begin
  BudgetLock.Acquire;
  try
   if (Amount<0) or (Amount>EngineInstanceCacheLimit-ReservedBytes) then
    raise EInOutError.Create('Engine instances exceed the 1 GiB cache/copy limit ('+IntToStr(Amount)+' additional bytes). Reduce concurrent games or declare guaranteed read-only data in gui-readonly-data.');
   Inc(ReservedBytes,Amount);Inc(Budget,Amount);
  finally BudgetLock.Release;end;
 end;
begin
 CopyLocked:=False;
 try
 ClearIdleEngineInstanceCache;
 SetLength(Leases,Templates.Count);
 try
  for I:=0 to Templates.Count-1 do begin
   Template:=TInstanceTemplate(Templates[I]);
   if Template.Parent.Kind=eekDxp then Continue;
   if Inside(EngineInstanceCacheDirectory,Template.Source) then raise EConvertError.Create('The instance cache must be outside engine installations');
   if Template.Directory='' then Leases[I]:=TEngineLaunchLease.Create(Template.Parent,True);
  end;
  // Capture sources together, without holding one while waiting for another.
  repeat
   CheckCancel(Worker);Acquired:=True;
   try for I:=0 to High(Leases) do if Leases[I]<>nil then Leases[I].Acquire;
   except on E:EInvalidOperation do begin
    Acquired:=False;for J:=0 to High(Leases) do if Leases[J]<>nil then Leases[J].Release;
    Status('Waiting for original engines to be idle for their snapshots');Sleep(20);
   end;end;
  until Acquired;
  // One filesystem preparation at a time; a busy source never holds this lock.
  while not CopyLock.TryEnter do begin
   CheckCancel(Worker);Status('Waiting for copy capacity');Sleep(20);
  end;
  CopyLocked:=True;
  Estimate:=0;
  for I:=0 to Templates.Count-1 do begin
   CheckCancel(Worker);Template:=TInstanceTemplate(Templates[I]);
   if Template.Parent.Kind=eekDxp then begin
    if Template.Generation='' then begin
     LoadEngineDefinitionParams(Template.Parent,'dxp',Template.Params);Config:=Template.Key;
     for J:=0 to High(Template.Params) do Config+=#0+Template.Params[J].Name+'='+Template.Params[J].Value;
     Template.Generation:=SHA1Print(SHA1String(Config));Template.Directory:='exclusive-source';
     Slot:=TInstanceSlot.Create;Slot.Template:=Template;
     Slot.Definition:=TExternalEngineDefinition.Create;Slot.Definition.Assign(Template.Parent);
     Lock.Acquire;try Slots.Add(Slot);finally Lock.Release;end;
    end;
    Continue;
   end;
   if Template.Directory='' then begin
    LoadEngineDefinitionParams(Template.Parent,LowerCase(Template.Parent.KindText),Template.Params);
    Ini:=EngineParamValue(Template.Params,'gui-ini-file',Template.Parent.IniFileName);
    if Ini<>'' then begin
     if (ExtractFileDrive(Ini)='') and (Ini[1]<>DirectorySeparator) then Ini:=IncludeTrailingPathDelimiter(Template.Source)+Ini;
     if not Inside(Ini,Template.Source) then raise EConvertError.Create('INI/config file is outside the engine directory; cannot isolate it: '+Ini);
    end;
    for J:=0 to Template.ReadOnlyPaths.Count-1 do begin
     Full:=IncludeTrailingPathDelimiter(Template.Source)+Template.ReadOnlyPaths[J];
     if not FileExists(Full) and not DirectoryExists(Full) then raise EConvertError.Create('Read-only data does not exist: '+Full);
     if Inside(Template.Parent.ExePath,Full) or SamePath(Template.Parent.ExePath,Full) then raise EConvertError.Create('Engine executable cannot be shared as read-only data');
     if (Ini<>'') and (SamePath(Ini,Full) or Inside(Ini,Full)) then raise EConvertError.Create('Writable INI/config cannot be declared read-only');
     if SamePath(EngineParamsFileName(Template.Parent.ExePath),Full) then raise EConvertError.Create('Engine parameter sidecar cannot be shared');
    end;
    Manifest:=TStringList.Create;Manifest.CaseSensitive:=True;
    try
     Bytes:=0;Walk(Template,Template.Source,'','',Worker,Self,False,Bytes,Manifest);
     Template.Bytes:=Bytes;Inc(Estimate,Bytes);Manifest.Sort;
     Config:=Template.Key+#0+Template.Parent.ReadOnlyDataJson+#0+Template.Parent.UciOptionsJson+#0+Manifest.Text;
     for J:=0 to High(Template.Params) do Config+=#0+Template.Params[J].Name+'='+Template.Params[J].Value;
     Template.Generation:=SHA1Print(SHA1String(Config));
    finally Manifest.Free;end;
   end;
   Existing:=0;
   Lock.Acquire;try for J:=0 to Slots.Count-1 do if TInstanceSlot(Slots[J]).Template=Template then Inc(Existing);finally Lock.Release;end;
   Needed:=Template.Demand;
   if Int64(Capacity)*Template.Multiplicity<Needed then Needed:=Capacity*Template.Multiplicity;
   if Needed>Existing then Inc(Estimate,(Needed-Existing)*Template.Bytes);
  end;
  // Size the entire batch before creating any template or executable copy.
  Reserve(Estimate);Lock.Acquire;try TotalBytes:=DoneBytes+Estimate;finally Lock.Release;end;
  for I:=0 to Templates.Count-1 do begin
   Template:=TInstanceTemplate(Templates[I]);if Template.Directory<>'' then Continue;
   Directory:=Root+DirectorySeparator+'template-'+IntToStr(I);
   Status('Snapshotting '+Template.Parent.IdText);Bytes:=0;
   Walk(Template,Template.Source,Directory,'',Worker,Self,True,Bytes,nil);Template.Directory:=Directory;
  end;
 finally for I:=0 to High(Leases) do Leases[I].Free;end;
 for I:=0 to Templates.Count-1 do begin
  Template:=TInstanceTemplate(Templates[I]);if Template.Parent.Kind=eekDxp then Continue;Existing:=0;
  Lock.Acquire;try for J:=0 to Slots.Count-1 do if TInstanceSlot(Slots[J]).Template=Template then Inc(Existing);finally Lock.Release;end;
  Needed:=Template.Demand;
   if Int64(Capacity)*Template.Multiplicity<Needed then Needed:=Capacity*Template.Multiplicity;
  for K:=Existing to Needed-1 do begin
   CheckCancel(Worker);Status('Preparing '+Template.Parent.IdText+' instance '+IntToStr(K+1)+'/'+IntToStr(Needed));
   Directory:=Root+DirectorySeparator+'engine-'+IntToStr(I)+'-'+IntToStr(K);
   Bytes:=0;Walk(Template,Template.Directory,Directory,'',Worker,Self,True,Bytes,nil);
   Slot:=TInstanceSlot.Create;
   try Slot.Template:=Template;BindSettings(Template,Slot,Directory);
    Lock.Acquire;try Slots.Add(Slot);finally Lock.Release;end;
   except Slot.Free;raise;end;
  end;
 end;
 Status('Ready');
 finally if CopyLocked then CopyLock.Release;end;
end;
function TPreparedInstances.FindSlots(A,B,Judge:TExternalEngineDefinition;out Selected:array of TInstanceSlot):Boolean;
var I,J,K:Integer;Parents:array[0..2] of TExternalEngineDefinition;Candidate:TInstanceSlot;Used:Boolean;
begin
 Parents[0]:=A;Parents[1]:=B;Parents[2]:=Judge;Result:=False;
 for I:=0 to 2 do begin
  Selected[I]:=nil;if Parents[I]=nil then Continue;
  for J:=0 to Slots.Count-1 do begin
   Candidate:=TInstanceSlot(Slots[J]);if Candidate.Busy or (Candidate.Template.Key<>EngineIdentityKey(Parents[I])) then Continue;
   Used:=False;for K:=0 to I-1 do if Selected[K]=Candidate then Used:=True;
   if not Used then begin Selected[I]:=Candidate;Break;end;
  end;
  if Selected[I]=nil then Exit;
 end;
 Result:=True;
end;
function TPreparedInstances.Available(A,B,Judge:TExternalEngineDefinition):Boolean;
var Selected:array[0..2] of TInstanceSlot;
begin Lock.Acquire;try Result:=FindSlots(A,B,Judge,Selected);finally Lock.Release;end;end;
function TPreparedInstances.AcquirePlan(A,B,Judge:TExternalEngineDefinition):IEngineLaunchPlan;
var Plan:TInstancePlan;I:Integer;
begin
 Plan:=TInstancePlan.Create;
 try
  Lock.Acquire;
  try
   if not FindSlots(A,B,Judge,Plan.Selected) then raise EInvalidOperation.Create('No free prepared engine instance');
   for I:=0 to 2 do if Plan.Selected[I]<>nil then Plan.Selected[I].Busy:=True;
   Plan.Data:=Self;Plan.Owner:=Self;
  finally Lock.Release;end;
  Result:=Plan;
 except Plan.Free;raise;end;
end;
function TPreparedInstances.Generations:string;
var Obj:TJSONObject;I:Integer;
begin
 Obj:=TJSONObject.Create;
 try for I:=0 to Templates.Count-1 do with TInstanceTemplate(Templates[I]) do Obj.Add(Key,Generation);
  Result:=Obj.AsJSON;
 finally Obj.Free;end;
end;
procedure TPreparedInstances.Progress(out Done,Total:Int64;out Description:string);
begin Lock.Acquire;try Done:=DoneBytes;Total:=TotalBytes;Description:=Detail;finally Lock.Release;end;end;
destructor TInstancePlan.Destroy;
var I:Integer;
begin
 if Data<>nil then begin
  Data.Lock.Acquire;
  try for I:=0 to 2 do if Selected[I]<>nil then Selected[I].Busy:=False;
  finally Data.Lock.Release;end;
 end;
 Owner:=nil;inherited;
end;
function TInstancePlan.DefinitionFor(Role:Integer;Logical:TExternalEngineDefinition):TExternalEngineDefinition;
begin
 if Logical=nil then Exit(nil);
 if (Role<0) or (Role>2) or (Selected[Role]=nil) or
  (Selected[Role].Template.Key<>EngineIdentityKey(Logical)) then raise EInvalidOperation.Create('Runtime engine binding does not match logical participant');
 Result:=Selected[Role].Definition;
end;
procedure TInstancePlan.AddReservationKeys(Keys:TStrings);
var I:Integer;
begin for I:=0 to 2 do if Selected[I]<>nil then AddEngineReservationKeys(Selected[I].Definition,Keys);end;
procedure TPreparationWorker.Execute;
begin try Data.Prepare(Capacity,Self);except on E:Exception do Failure:=E.Message;end;end;
constructor TEngineInstancePreparation.Create(Engines:TExternalEngineList;const Demands:array of Integer;const JudgeKey:string;JudgeSharesPlayer:Boolean);
begin inherited Create;FData:=TPreparedInstances.Create(Engines,Demands,JudgeKey,JudgeSharesPlayer);end;
destructor TEngineInstancePreparation.Destroy;
begin Cancel;if FWorker<>nil then begin FWorker.WaitFor;FWorker.Free;end;FData:=nil;inherited;end;
procedure TEngineInstancePreparation.Cancel;
begin if FWorker<>nil then FWorker.Terminate;end;
procedure TEngineInstancePreparation.Grow(Capacity:Integer);
var Worker:TPreparationWorker;
begin
 if Capacity<=FCapacity then Exit;
 if (FWorker<>nil) and not FWorker.Finished then Exit;
 FreeAndNil(FWorker);Worker:=TPreparationWorker.Create(True);Worker.Data:=FData;Worker.Capacity:=Capacity;
 FCapacity:=Capacity;FWorker:=Worker;Worker.Start;
end;
function TEngineInstancePreparation.Ready:Boolean;
begin Result:=(FWorker<>nil) and FWorker.Finished;end;
function TEngineInstancePreparation.Error:string;
begin Result:='';if Ready then Result:=TPreparationWorker(FWorker).Failure;end;
function TEngineInstancePreparation.Status:TJSONObject;
var Done,Total:Int64;Detail:string;
begin
 FData.Progress(Done,Total,Detail);Result:=TJSONObject.Create;
 Result.Add('capacity',FCapacity);Result.Add('ready',Ready);Result.Add('done_bytes',Done);
 Result.Add('total_bytes',Total);Result.Add('detail',Detail);Result.Add('error',Error);
end;
initialization
 BudgetLock:=TCriticalSection.Create;CopyLock:=TCriticalSection.Create;
finalization
 CopyLock.Free;BudgetLock.Free;
end.
