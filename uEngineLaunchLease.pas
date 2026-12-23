unit uEngineLaunchLease;
{$mode objfpc}{$H+}
interface
uses Classes,SyncObjs,uEngineRegistry;
type
 // Stage 1: a frozen definition and an exclusive lease on its existing location.
 // Logical identity is never replaced with an execution path or resource key.
 TEngineLaunchLease=class
 private
  FDefinition:TExternalEngineDefinition;
  FLogicalKey:string;
  FKeys:TStringList;
  FAcquired:Boolean;
 public
  constructor Create(Definition:TExternalEngineDefinition);
  destructor Destroy;override;
  procedure Acquire;
  procedure Release;
  property Definition:TExternalEngineDefinition read FDefinition;
  property LogicalKey:string read FLogicalKey;
  property Acquired:Boolean read FAcquired;
 end;
implementation
uses SysUtils,uEngineInstallation;
var LeaseLock:TCriticalSection;Busy:TStringList;
constructor TEngineLaunchLease.Create(Definition:TExternalEngineDefinition);
var Directory:string;
begin
 inherited Create;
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
procedure TEngineLaunchLease.Acquire;
var I:Integer;
begin
 LeaseLock.Acquire;
 try
  if FAcquired then Exit;
  // Check all resources before taking any: no partial acquisition or waiting.
  for I:=0 to FKeys.Count-1 do if Busy.IndexOf(FKeys[I])>=0 then
   raise EInvalidOperation.Create('Engine installation or endpoint is already in use: '+FDefinition.IdText);
  for I:=0 to FKeys.Count-1 do Busy.Add(FKeys[I]);
  FAcquired:=True;
 finally LeaseLock.Release;end;
end;
procedure TEngineLaunchLease.Release;
var I,N:Integer;
begin
 LeaseLock.Acquire;
 try
  if not FAcquired then Exit;
  for I:=0 to FKeys.Count-1 do begin N:=Busy.IndexOf(FKeys[I]);if N>=0 then Busy.Delete(N);end;
  FAcquired:=False;
 finally LeaseLock.Release;end;
end;
initialization
 LeaseLock:=TCriticalSection.Create;Busy:=TStringList.Create;
 Busy.Sorted:=True;Busy.Duplicates:=dupIgnore;
finalization
 Busy.Free;LeaseLock.Free;
end.
