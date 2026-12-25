unit uEngineReadOnlyData;
{$mode objfpc}{$H+}
interface
uses fpjson,SysUtils;
procedure CheckEngineReadOnlyEntry(const Executable,Entry:string);
// A declaration of read-only installation-relative data, not OS permissions.
function ParseEngineDataPaths(const Text:string;Excluded:Boolean=False):TJSONArray;
function CanonicalEngineExcludeData(const Text:string):string;
procedure ValidateEngineDataLists(const Executable,IniFile,ParamsFile,Shared,Excluded:string);
function CanonicalEngineReadOnlyData(const Text:string;const Executable:string=''):string;
implementation
uses Classes,jsonparser,uEngineInstallation;
procedure CheckEngineReadOnlyEntry(const Executable,Entry:string);
var Candidate,ResolvedExe,Directory:string;
begin
 if Executable='' then Exit;
 Candidate:=ExtractFilePath(ExpandFileName(Executable))+Entry;
 if InstallationPathKey(Candidate)<>InstallationPathKey(Executable) then begin
  if not DirectoryExists(Candidate) then Exit;
  Directory:=IncludeTrailingPathDelimiter(PhysicalPath(Candidate));
  ResolvedExe:=PhysicalPath(Executable);
  if AnsiCompareFileName(Copy(ResolvedExe,1,Length(Directory)),Directory)<>0 then Exit;
 end;
 raise EConvertError.CreateFmt('Remove "%s" from the read-only list. Each instance needs its own copy of the engine executable.',[Entry]);
end;
function ParseEngineDataPaths(const Text:string;Excluded:Boolean):TJSONArray;
var Data:TJSONData;Paths,Parts:TStringList;Input,Path,Previous,LabelText:string;I,J:Integer;
begin
 if Excluded then LabelText:='Excluded data' else LabelText:='Read-only data';
 Result:=nil;Data:=nil;Paths:=TStringList.Create;Parts:=TStringList.Create;
 try
  Paths.CaseSensitive:=False; // Portable declarations must also be safe on Windows.
  Input:=Trim(Text);if Input='' then Input:='[]';
  // Reject NUL escapes before JSON decoders that can discard them.
  I:=1;while I<=Length(Input) do begin
   if Input[I]='\' then begin
    if Copy(Input,I+1,5)='u0000' then raise EConvertError.Create(LabelText+' paths cannot contain NUL');
    Inc(I,2);
   end else Inc(I);
  end;
  try Data:=GetJSON(Input);except on E:Exception do raise EConvertError.Create('Invalid '+LabelText+' JSON: '+E.Message);end;
  if Data.JSONType<>jtArray then raise EConvertError.Create(LabelText+' must be a JSON list of relative files or folders');
  for I:=0 to Data.Count-1 do begin
   if Data.Items[I].JSONType<>jtString then raise EConvertError.Create(LabelText+' paths must be strings');
   Path:=StringReplace(Data.Items[I].AsString,'\','/',[rfReplaceAll]);
   if (Path='') or (Path<>Trim(Path)) or (Path[1]='/') then
    raise EConvertError.Create(LabelText+' paths must be relative to the engine directory');
   for J:=1 to Length(Path) do
    if (Ord(Path[J])<32) or (Path[J] in [':','*','?','"','<','>','|']) then
     raise EConvertError.Create(LabelText+' requires literal relative paths, without wildcards or control characters');
   if Path[Length(Path)]='/' then Delete(Path,Length(Path),1);
   Parts.StrictDelimiter:=True;Parts.Delimiter:='/';Parts.DelimitedText:=Path;
   for J:=0 to Parts.Count-1 do
    if (Parts[J]='') or (Parts[J]='.') or (Parts[J]='..') or
       (Parts[J][Length(Parts[J])] in [' ','.']) then
     raise EConvertError.Create(LabelText+' paths cannot contain empty, dot, parent or trailing-dot/space components');
   if Paths.IndexOf(Path)>=0 then raise EConvertError.Create('Duplicate '+LabelText+' path: '+Path);
   Paths.Add(Path);
  end;
  Paths.Sort;
  for I:=1 to Paths.Count-1 do begin
   Previous:=LowerCase(Paths[I-1])+'/';
   for J:=I to Paths.Count-1 do
    if Copy(LowerCase(Paths[J]),1,Length(Previous))=Previous then
     raise EConvertError.Create(LabelText+' paths overlap: '+Paths[I-1]+' and '+Paths[J]);
  end;
  Result:=TJSONArray.Create;
  for I:=0 to Paths.Count-1 do Result.Add(Paths[I]);
 finally Parts.Free;Paths.Free;Data.Free;end;
end;
function CanonicalEngineReadOnlyData(const Text:string;const Executable:string):string;
var Data:TJSONArray;I:Integer;
begin
 Data:=ParseEngineDataPaths(Text);
 try
  if Executable<>'' then
   for I:=0 to Data.Count-1 do CheckEngineReadOnlyEntry(Executable,Data.Items[I].AsString);
  Result:=Data.AsJSON;
 finally Data.Free;end;
end;
function CanonicalEngineExcludeData(const Text:string):string;
var Data:TJSONArray;
begin
 Data:=ParseEngineDataPaths(Text,True);
 try Result:=Data.AsJSON;finally Data.Free;end;
end;

procedure ValidateEngineDataLists(const Executable,IniFile,ParamsFile,Shared,Excluded:string);
var ReadPaths,SkipPaths:TJSONArray;I,J:Integer;Entry,Other,Root,Candidate:string;
 function Covers(const Parent,Child:string):Boolean;
 begin
  Result:=SameText(Parent,Child) or SameText(Copy(Child,1,Length(Parent)+1),Parent+'/');
 end;
 procedure Protect(const Name:string);
 var Full,Folder:string;
 begin
  if Name='' then Exit;
  Full:=Name;
  if (ExtractFileDrive(Full)='') and (Full[1]<>DirectorySeparator) then Full:=Root+Full;
  Folder:=IncludeTrailingPathDelimiter(PhysicalPath(Candidate));
  if (InstallationPathKey(Full)=InstallationPathKey(Candidate)) or
     (AnsiCompareFileName(Copy(PhysicalPath(Full),1,Length(Folder)),Folder)=0) then
   raise EConvertError.CreateFmt('Cannot exclude "%s". Each instance needs "%s".',[Entry,Name]);
 end;
begin
 CanonicalEngineReadOnlyData(Shared,Executable);
 if (Excluded='[]') or (Excluded='') then Exit;
 ReadPaths:=nil;SkipPaths:=ParseEngineDataPaths(Excluded,True);
 try
  ReadPaths:=ParseEngineDataPaths(Shared);
  Root:=ExtractFilePath(ExpandFileName(Executable));
  for I:=0 to SkipPaths.Count-1 do begin
   Entry:=SkipPaths.Items[I].AsString;
   for J:=0 to ReadPaths.Count-1 do begin
    Other:=ReadPaths.Items[J].AsString;
    if Covers(Entry,Other) or Covers(Other,Entry) then
     raise EConvertError.CreateFmt('Excluded path "%s" overlaps read-only path "%s".',[Entry,Other]);
   end;
   if Executable='' then Continue;
   Candidate:=Root+StringReplace(Entry,'/',DirectorySeparator,[rfReplaceAll]);
   Protect(ExpandFileName(Executable));
   if ParamsFile<>'' then Protect(ExpandFileName(ParamsFile));
   Protect(IniFile);
  end;
 finally ReadPaths.Free;SkipPaths.Free;end;
end;
end.
