unit uEngineLaunchLease;
{$mode objfpc}{$H+}
interface
uses Classes,SyncObjs,uEngineRegistry;
type
 IEngineLaunchPlan=interface
  ['{53C42DFD-D7C7-41A6-A01D-1463251AB8BC}']
  function DefinitionFor(Role:Integer;Logical:TExternalEngineDefinition):TExternalEngineDefinition;
  procedure AddReservationKeys(Keys:TStrings);
 end;
 // Stage 1: a frozen definition and an exclusive lease on its existing location.
 // Logical identity is never replaced with an execution path or resource key.
 TEngineLaunchLease=class
 private
  FDefinition:TExternalEngineDefinition;
  FLogicalKey,FActivity:string;
  FKeys:TStringList;
  FAcquired,FPublishReservation:Boolean;
 public
  constructor Create(Definition:TExternalEngineDefinition;PublishReservation:Boolean=False);
  destructor Destroy;override;
  function TryAcquire(const Activity:string;out BusyActivity:string):Boolean;
  procedure Acquire(const Activity:string='');
  procedure Release;
  property Definition:TExternalEngineDefinition read FDefinition;
  property LogicalKey:string read FLogicalKey;
  property Acquired:Boolean read FAcquired;
 end;
function ActiveLaunchActivity(const Key:string):string;
procedure AddActiveLaunchReservationKeys(Keys:TStrings);
implementation
uses SysUtils,uEngineInstallation;
var LeaseLock:TCriticalSection;Busy,PreparationKeys:TStringList;
constructor TEngineLaunchLease.Create(Definition:TExternalEngineDefinition;PublishReservation:Boolean);
var Directory:string;
begin
 inherited Create;FPublishReservation:=PublishReservation;
 if Definition=nil then raise EInvalidOperation.Create('No engine definition for launch');
 FDefinition:=TExternalEngineDefinition.Create;FDefinition.Assign(Definition);
 FLogicalKey:=EngineIdentityKey(Definition);
 FKeys:=TStringList.Create;FKeys.Sorted:=True;FKeys.Duplicates:=dupIgnore;
 AddEngineReservationKeys(Definition,FKeys);
 if Definition.ExePath<>'' then begin
  Directory:=ExtractFilePath(Definition.ExePath);if Directory='' then Directory:='.';
  FKeys.Add('launch-directory:'+InstallationPathKey(Directory));
  FKeys.Add('launch-executable:'+InstallationPathKey(Definition.ExePath));
 end;
end;
destructor TEngineLaunchLease.Destroy;
begin
 Release;FKeys.Free;FDefinition.Free;inherited;
end;
procedure TEngineLaunchLease.Acquire(const Activity:string);
var BusyActivity:string;
begin
 if not TryAcquire(Activity,BusyActivity) then
  raise EInvalidOperation.Create('Engine installation or endpoint is already in use: '+FDefinition.IdText+' ('+BusyActivity+')');
end;
function TEngineLaunchLease.TryAcquire(const Activity:string;out BusyActivity:string):Boolean;
var I,N:Integer;
begin
 LeaseLock.Acquire;
 try
  BusyActivity:='';
  if FAcquired then Exit(True);
  // Busy borrows the owner until Release. Copy its description under the
  // same lock so callers never need to access another thread's engine.
  for I:=0 to FKeys.Count-1 do begin
   N:=Busy.IndexOf(FKeys[I]);
   if N>=0 then begin
    BusyActivity:=TEngineLaunchLease(Busy.Objects[N]).FActivity;
    Exit(False);
   end;
  end;
  FActivity:=Activity;
  if FActivity='' then FActivity:='another engine session';
  for I:=0 to FKeys.Count-1 do Busy.AddObject(FKeys[I],Self);
  if FPublishReservation then for I:=0 to FKeys.Count-1 do
   if Copy(FKeys[I],1,7)<>'launch-' then PreparationKeys.Add(FKeys[I]);
  FAcquired:=True;Result:=True;
 finally LeaseLock.Release;end;
end;
procedure TEngineLaunchLease.Release;
var I,N:Integer;
begin
 LeaseLock.Acquire;
 try
  if not FAcquired then Exit;
  for I:=0 to FKeys.Count-1 do begin N:=Busy.IndexOf(FKeys[I]);if N>=0 then Busy.Delete(N);end;
  if FPublishReservation then for I:=0 to FKeys.Count-1 do begin
   N:=PreparationKeys.IndexOf(FKeys[I]);if N>=0 then PreparationKeys.Delete(N);end;
  FAcquired:=False;
 finally LeaseLock.Release;end;
end;
function ActiveLaunchActivity(const Key:string):string;
var I:Integer;
begin
 Result:='';
 LeaseLock.Acquire;
 try
  I:=Busy.IndexOf(Key);
  if I>=0 then Result:=TEngineLaunchLease(Busy.Objects[I]).FActivity;
 finally LeaseLock.Release;end;
end;
procedure AddActiveLaunchReservationKeys(Keys:TStrings);
var I:Integer;
begin
 LeaseLock.Acquire;
 try for I:=0 to PreparationKeys.Count-1 do
  if Keys.IndexOf(PreparationKeys[I])<0 then Keys.Add(PreparationKeys[I]);
 finally LeaseLock.Release;end;
end;
initialization
 LeaseLock:=TCriticalSection.Create;Busy:=TStringList.Create;PreparationKeys:=TStringList.Create;
 Busy.Sorted:=True;Busy.Duplicates:=dupIgnore;
finalization
 PreparationKeys.Free;Busy.Free;LeaseLock.Free;
end.
