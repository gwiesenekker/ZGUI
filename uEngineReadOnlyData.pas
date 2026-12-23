unit uEngineReadOnlyData;
{$mode objfpc}{$H+}
interface
uses fpjson,SysUtils;
procedure CheckEngineReadOnlyEntry(const Executable,Entry:string);
// A declaration of read-only installation-relative data, not OS permissions.
function ParseEngineReadOnlyData(const Text:string):TJSONArray;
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
function ParseEngineReadOnlyData(const Text:string):TJSONArray;
var Data:TJSONData;Paths,Parts:TStringList;Input,Path,Previous:string;I,J:Integer;
begin
 Result:=nil;Data:=nil;Paths:=TStringList.Create;Parts:=TStringList.Create;
 try
  Paths.CaseSensitive:=False; // Portable declarations must also be safe on Windows.
  Input:=Trim(Text);if Input='' then Input:='[]';
  // Reject NUL escapes before JSON decoders that can discard them.
  I:=1;while I<=Length(Input) do begin
   if Input[I]='\' then begin
    if Copy(Input,I+1,5)='u0000' then raise EConvertError.Create('Read-only data paths cannot contain NUL');
    Inc(I,2);
   end else Inc(I);
  end;
  try Data:=GetJSON(Input);except on E:Exception do raise EConvertError.Create('Invalid read-only data JSON: '+E.Message);end;
  if Data.JSONType<>jtArray then raise EConvertError.Create('Read-only data must be a JSON list of relative files or folders');
  for I:=0 to Data.Count-1 do begin
   if Data.Items[I].JSONType<>jtString then raise EConvertError.Create('Read-only data paths must be strings');
   Path:=StringReplace(Data.Items[I].AsString,'\','/',[rfReplaceAll]);
   if (Path='') or (Path<>Trim(Path)) or (Path[1]='/') then
    raise EConvertError.Create('Read-only data paths must be relative to the engine directory');
   for J:=1 to Length(Path) do
    if (Ord(Path[J])<32) or (Path[J] in [':','*','?','"','<','>','|']) then
     raise EConvertError.Create('Read-only data requires literal relative paths, without wildcards or control characters');
   if Path[Length(Path)]='/' then Delete(Path,Length(Path),1);
   Parts.StrictDelimiter:=True;Parts.Delimiter:='/';Parts.DelimitedText:=Path;
   for J:=0 to Parts.Count-1 do
    if (Parts[J]='') or (Parts[J]='.') or (Parts[J]='..') or
       (Parts[J][Length(Parts[J])] in [' ','.']) then
     raise EConvertError.Create('Read-only data paths cannot contain empty, dot, parent or trailing-dot/space components');
   if Paths.IndexOf(Path)>=0 then raise EConvertError.Create('Duplicate read-only data path: '+Path);
   Paths.Add(Path);
  end;
  Paths.Sort;
  for I:=1 to Paths.Count-1 do begin
   Previous:=LowerCase(Paths[I-1])+'/';
   for J:=I to Paths.Count-1 do
    if Copy(LowerCase(Paths[J]),1,Length(Previous))=Previous then
     raise EConvertError.Create('Read-only data paths overlap: '+Paths[I-1]+' and '+Paths[J]);
  end;
  Result:=TJSONArray.Create;
  for I:=0 to Paths.Count-1 do Result.Add(Paths[I]);
 finally Parts.Free;Paths.Free;Data.Free;end;
end;
function CanonicalEngineReadOnlyData(const Text:string;const Executable:string):string;
var Data:TJSONArray;I:Integer;
begin
 Data:=ParseEngineReadOnlyData(Text);
 try
  if Executable<>'' then
   for I:=0 to Data.Count-1 do CheckEngineReadOnlyEntry(Executable,Data.Items[I].AsString);
  Result:=Data.AsJSON;
 finally Data.Free;end;
end;
end.
