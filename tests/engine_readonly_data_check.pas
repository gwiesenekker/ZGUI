program engine_readonly_data_check;
{$mode objfpc}{$H+}
uses Classes,SysUtils,{$IFDEF UNIX}BaseUnix,{$ENDIF}uEngineReadOnlyData,uEngineRegistry,uEngineParamsJson,
 uEngineConfiguration,uEngineInstallationFixture;
var Checks:Integer;
procedure Check(Value:Boolean;const Text:string);
begin Inc(Checks);if not Value then raise Exception.Create(Text);end;
procedure Invalid(const Text:string);
var Raised:Boolean;
begin Raised:=False;try CanonicalEngineReadOnlyData(Text);except on E:EConvertError do Raised:=True;end;
 Check(Raised,'Reject unsafe list '+Text);
 Raised:=False;try CanonicalEngineExcludeData(Text);except on E:EConvertError do Raised:=True;end;
 Check(Raised,'Reject unsafe exclusion '+Text);end;
procedure InvalidExclusion(const Exe,Shared,Excluded:string);
var Raised:Boolean;
begin
 Raised:=False;
 try ValidateEngineDataLists(Exe,'cfg/engine.ini',EngineParamsFileName(Exe),Shared,Excluded);
 except on E:EConvertError do Raised:=True;end;
 Check(Raised,'Reject conflicting exclusion '+Excluded);
end;
{$IFDEF UNIX}
procedure CheckContainingFolder(const Root:string);
var Exe,Folder,Alias:string;Raised:Boolean;
begin
 Folder:=Root+'/bin';Exe:=Root+'/engine-link';Alias:=Folder+'/nested-engine';
 Check(CreateDir(Folder),'Create executable folder');
 try
  // Put the physical executable inside bin, reached through the registered alias.
  with TFileStream.Create(Alias,fmCreate) do Free;
  Check(fpSymlink(PChar(Alias),PChar(Exe))=0,'Register executable alias');
  Raised:=False;
  try CanonicalEngineReadOnlyData('["bin/"]',Exe);
  except on E:EConvertError do Raised:=Pos('bin',E.Message)>0;end;
  Check(Raised,'Reject folder containing the resolved executable');
  InvalidExclusion(Exe,'[]','["bin"]');
  CanonicalEngineReadOnlyData('["binary-data"]',Exe);
 finally DeleteFile(Exe);DeleteFile(Alias);RemoveDir(Folder);end;
end;
{$ENDIF}
var Kind:TExternalEngineKind;Def,CopyDef:TExternalEngineDefinition;List,Reload:TExternalEngineList;
 Params:TEngineParamArray;Registry,Expected,Key:string;
begin
 Invalid('{}');Invalid('[1]');Invalid('[null]');Invalid('[""]');Invalid('["/data"]');
 Invalid('["C:/data"]');Invalid('["../data"]');Invalid('["data/../book"]');Invalid('["./data"]');
 Invalid('["data//book"]');Invalid('["*.nnue"]');Invalid('["data","DATA/"]');
 Invalid('["data/book","data"]');Invalid('["data."]');Invalid('["data/ "]');
 Invalid('["data\u0000"]');Invalid('["data\n"]');Invalid('["\\\\server\\data"]');
 Check(CanonicalEngineReadOnlyData('')='[]','No implicit data sharing');
 Expected:=CanonicalEngineReadOnlyData('["data","networks/eval.nnue"]');
 Check(CanonicalEngineReadOnlyData('["networks\\eval.nnue","data/"]')=Expected,'Canonical portable sorted paths');
 Def:=TExternalEngineDefinition.Create;CopyDef:=nil;
 List:=TExternalEngineList.Create;Reload:=TExternalEngineList.Create;Registry:=GetTempFileName(GetTempDir,'readonly');
 try
  Def.ExePath:=InstallEngineFixture(ParamStr(0),'readonly');Def.InitText:='';
  {$IFDEF UNIX}CheckContainingFolder(ExtractFileDir(Def.ExePath));{$ENDIF}
  InvalidExclusion(Def.ExePath,'[]','["'+ExtractFileName(Def.ExePath)+'"]');
  InvalidExclusion(Def.ExePath,'[]','["'+ExtractFileName(EngineParamsFileName(Def.ExePath))+'"]');
  InvalidExclusion(Def.ExePath,'[]','["cfg"]');
  InvalidExclusion(Def.ExePath,'[]','["cfg/engine.ini"]');
  InvalidExclusion(Def.ExePath,'["book"]','["BOOK"]');
  InvalidExclusion(Def.ExePath,'["data/book"]','["data"]');
  InvalidExclusion(Def.ExePath,'["data"]','["data/book"]');
  for Kind:=Low(Kind) to High(Kind) do begin
   Def.Kind:=Kind;Def.ReadOnlyDataJson:='[]';Def.ExcludeDataJson:='[]';Params:=nil;
   SeedDefaultGuiParams(Params,Def);
   Check(EngineParamValue(Params,'gui-readonly-data','missing')='[]','Every protocol defaults to empty declaration');
   Check(EngineParamValue(Params,'gui-exclude-data','missing')='[]','No default exclusions');
   Key:=EngineIdentityKey(Def);
   AddOrUpdateParam(Params,'gui-exclude-data','string','["logs/","args.txt"]',False);
   AddOrUpdateParam(Params,'gui-readonly-data','string',Expected,False);
   ValidateEngineConfiguration(Def,Params);SaveEngineDefinitionParams(Def,Params);
   Check(Def.ExcludeDataJson=CanonicalEngineExcludeData('["args.txt","logs"]'),'Canonical exclusions');
   Check(Def.ReadOnlyDataJson=Expected,'Save uses canonical registration metadata');
   Check(EngineIdentityKey(Def)=Key,'Sharing declaration does not replace logical identity');
   CopyDef:=TExternalEngineDefinition.Create;CopyDef.Assign(Def);Check(CopyDef.ReadOnlyDataJson=Expected,'Definition clone preserves declaration');FreeAndNil(CopyDef);
   Params:=nil;LoadEngineDefinitionParams(Def,LowerCase(Def.KindText),Params);
   Check(EngineParamValue(Params,'gui-readonly-data','missing')=Expected,'Parameter loader uses registration metadata');
   Check(EngineParamValue(Params,'gui-exclude-data','')=Def.ExcludeDataJson,'Reload exclusions');
   Check(not EngineParamShouldSendToHub('gui-exclude-data'),'Never forward exclusions');
   Check(not EngineParamShouldSendToHub('gui-readonly-data'),'GUI declaration never sent to Hub');
   CopyDef:=TExternalEngineDefinition.Create;CopyDef.Assign(Def);List.Add(CopyDef);CopyDef:=nil;
   SaveExternalEngines(Registry,List);LoadExternalEngines(Registry,Reload);
   Check((Reload.Count=1) and (Reload[0].ReadOnlyDataJson=Expected),'Registry round trip');
   Check(Reload[0].ExcludeDataJson=Def.ExcludeDataJson,'Exclusions survive clone and registry round trip');
   Reload.Clear;List.Clear;
  end;
  WriteLn('Engine read-only data checks passed (',Checks,' checks)');
 finally CopyDef.Free;Def.Free;List.Free;Reload.Free;DeleteFile(Registry);end;
end.
