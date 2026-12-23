unit uEngineInstallation;
{$mode objfpc}{$H+}
interface
function InstallationPathKey(const Path:string):string;
function PhysicalPath(const Name:string):string;
implementation
uses SysUtils{$IFDEF UNIX},BaseUnix{$ENDIF}{$IFDEF MSWINDOWS},Windows{$ENDIF};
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
function InstallationPathKey(const Path:string):string;
var Full:string;
 {$IFDEF UNIX}Info:Stat;{$ENDIF}
 {$IFDEF MSWINDOWS}Handle:THandle;Info:TByHandleFileInformation;{$ENDIF}
begin
 if Path='' then Exit('');
 // Ask the OS about the original path before lexical normalization: collapsing
 // symlink/.. first could change which file the engine actually executes.
 Full:=Path;
 {$IFDEF UNIX}
 if fpStat(PChar(Full),Info)=0 then
  Exit('file-id:'+IntToStr(Info.st_dev)+':'+IntToStr(Info.st_ino));
 {$ENDIF}
 {$IFDEF MSWINDOWS}
 Handle:=CreateFileW(PWideChar(UTF8Decode(Full)),0,
  FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,nil,OPEN_EXISTING,
  FILE_FLAG_BACKUP_SEMANTICS,0);
 if Handle<>INVALID_HANDLE_VALUE then
  try if GetFileInformationByHandle(Handle,Info) then
   Exit('file-id:'+IntToStr(Info.dwVolumeSerialNumber)+':'+IntToStr(Info.nFileIndexHigh)+':'+IntToStr(Info.nFileIndexLow));
  finally CloseHandle(Handle);end;
 {$ENDIF}
 Full:=ExpandFileName(Path);
 if Length(Full)>Length(ExtractFileDrive(Full))+1 then Full:=ExcludeTrailingPathDelimiter(Full);
 {$IFDEF MSWINDOWS}Full:=LowerCase(Full);{$ENDIF}
 Result:='path:'+Full;
end;
end.
