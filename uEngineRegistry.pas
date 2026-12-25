unit uEngineRegistry;

{$mode objfpc}{$H+}

interface

uses
  Classes, FPJSON, SysUtils;

type
  TExternalEngineKind = (eekHub, eekDxp, eekUci);
  TExternalEngineKinds=set of TExternalEngineKind;
  TDxpEngineRole = (derListen, derConnect);

  TExternalEngineDefinition = class
  private
    FArguments: string;
    FEnvironmentJson:string;
    FReadOnlyDataJson:string;
    FExcludeDataJson:string;
    FRegistrationProblem:string;
    FDxpHost: string;
    FDxpId: string;
    FDxpPort: Word;
    FDxpRole: TDxpEngineRole;
    FExecutableName: string;
    FExePath: string;
    FHubId: string;
    FUciId: string;
    FUciOptionsJson:string;
    FIniContent: string;
    FIniFileName: string;
    FInitText: string;
    FKind: TExternalEngineKind;
    procedure SetEnvironmentJson(const Value:string);
    procedure SetReadOnlyDataJson(const Value:string);
    procedure SetExcludeDataJson(const Value:string);
    procedure SetExePath(const AValue: string);
    procedure SetKind(AValue: TExternalEngineKind);
  public
    constructor Create;
    procedure Assign(Source: TExternalEngineDefinition);
    function IdText: string;
    function KindText: string;
    procedure NormalizeIds;

    property RegistrationProblem:string read FRegistrationProblem;
    property ReadOnlyDataJson:string read FReadOnlyDataJson write SetReadOnlyDataJson;
    property ExcludeDataJson:string read FExcludeDataJson write SetExcludeDataJson;
    property EnvironmentJson:string read FEnvironmentJson write SetEnvironmentJson;
    property Arguments: string read FArguments write FArguments;
    property DxpHost: string read FDxpHost write FDxpHost;
    property DxpId: string read FDxpId write FDxpId;
    property DxpPort: Word read FDxpPort write FDxpPort;
    property DxpRole: TDxpEngineRole read FDxpRole write FDxpRole;
    property ExecutableName: string read FExecutableName write FExecutableName;
    property ExePath: string read FExePath write SetExePath;
    property UciId: string read FUciId write FUciId;
    property UciOptionsJson:string read FUciOptionsJson write FUciOptionsJson;
    property HubId: string read FHubId write FHubId;
    property IniContent: string read FIniContent write FIniContent;
    property IniFileName: string read FIniFileName write FIniFileName;
    property InitText: string read FInitText write FInitText;
    property Kind: TExternalEngineKind read FKind write SetKind;
  end;

  TExternalEngineList = class
  private
    FItems: TList;
    function GetCount: Integer;
    function GetItem(Index: Integer): TExternalEngineDefinition;
  public
    constructor Create;
    destructor Destroy; override;
    function Add(AEngine: TExternalEngineDefinition): Integer;
    procedure Delete(Index: Integer);
    procedure Clear;
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TExternalEngineDefinition read GetItem; default;
  end;

  // GUI-thread readers share a published list. Keep the interface while using
  // its definitions (including pointers stored in controls). Only edit a draft.
  IEngineRegistryView = interface
    function Engines: TExternalEngineList;
    function Draft: TExternalEngineList;
  end;

function CurrentEngineRegistry: IEngineRegistryView;
procedure SplitLaunchArguments(const AText: string; AArgs: TStrings);
function ExpandEnginePlaceholders(const AText: string;
  AEngine: TExternalEngineDefinition): string;
procedure WriteEngineIniFile(const AIniFileName, AIniContent: string;
  AEngine: TExternalEngineDefinition);
procedure AddEngineReservationKeys(AEngine: TExternalEngineDefinition;
  AKeys: TStrings);
function EnginesJsonFileName: string;
// Why AEngine cannot be launched on this computer ('' when its executable
// exists and its registration is valid): missing configuration/file, a shared
// installation conflict, or a path written for another operating system
// (engines.json copied between Linux and Windows).
function EngineExecutableProblem(AEngine: TExternalEngineDefinition): string;
function EngineIdentityKey(AEngine: TExternalEngineDefinition): string;
function TournamentRegistration(Engines:TExternalEngineList;const Key,OriginalId:string):TExternalEngineDefinition;
function FindEngineByIdentityKey(AEngines: TExternalEngineList; const Key: string): TExternalEngineDefinition;
function EngineRegistrationName(AEngine: TExternalEngineDefinition): string;
// Only for matching old tournament files without engine keys.
function LegacyTournamentEngineLabel(AEngine: TExternalEngineDefinition;
  ASlotIndex: Integer): string;
function EngineSelectionName(Engine: TExternalEngineDefinition; Engines: TExternalEngineList): string;
function EngineNameConflict(Engine:TExternalEngineDefinition; Engines:TExternalEngineList; IgnoreIndex:Integer):string;
function EngineRegistrationConflict(AEngine:TExternalEngineDefinition;AEngines:TExternalEngineList;IgnoreIndex:Integer=-1):string;
procedure RefreshEngineRegistrationProblems(AEngines:TExternalEngineList);
procedure LoadExternalEngines(const AFileName: string; AEngines: TExternalEngineList);
procedure SaveExternalEngines(const AFileName: string; AEngines: TExternalEngineList);

implementation

uses uAtomicFile,uEngineInstallation,uEngineEnvironment,uEngineReadOnlyData,
  JSONParser, SHA1;

procedure TExternalEngineDefinition.SetEnvironmentJson(const Value:string);
begin FEnvironmentJson:=CanonicalEngineEnvironment(Value);end;

procedure TExternalEngineDefinition.SetReadOnlyDataJson(const Value:string);
begin FReadOnlyDataJson:=CanonicalEngineReadOnlyData(Value);end;
procedure TExternalEngineDefinition.SetExcludeDataJson(const Value:string);
begin FExcludeDataJson:=CanonicalEngineExcludeData(Value);end;

constructor TExternalEngineDefinition.Create;
begin
  inherited Create;
  FEnvironmentJson:='{}';
  FReadOnlyDataJson:='[]';
  FExcludeDataJson:='[]';
  FKind := eekHub;
  FDxpHost := '127.0.0.1';
  FDxpPort := 27531;
  FDxpRole := derListen;
  FInitText := 'init';
end;

procedure TExternalEngineDefinition.Assign(Source: TExternalEngineDefinition);
begin
  if Source = nil then
    Exit;
  FArguments := Source.Arguments;
  FEnvironmentJson:=Source.EnvironmentJson;
  FReadOnlyDataJson:=Source.ReadOnlyDataJson;
  FExcludeDataJson:=Source.ExcludeDataJson;
  FRegistrationProblem:=Source.RegistrationProblem;
  FDxpHost := Source.DxpHost;
  FDxpId := Source.DxpId;
  FDxpPort := Source.DxpPort;
  FDxpRole := Source.DxpRole;
  FExecutableName := Source.ExecutableName;
  FExePath := Source.ExePath;
  FHubId := Source.HubId;
  FUciId := Source.UciId;
  FUciOptionsJson:=Source.UciOptionsJson;
  FIniContent := Source.IniContent;
  FIniFileName := Source.IniFileName;
  FInitText := Source.InitText;
  FKind := Source.Kind;
end;

function TExternalEngineDefinition.IdText: string;
begin
  if FKind=eekUci then Exit(FUciId);
  if FKind = eekHub then
    Result := FHubId
  else
    Result := FDxpId;
end;

function TExternalEngineDefinition.KindText: string;
begin
  if FKind=eekUci then Exit('UCI');
  if FKind = eekHub then
    Result := 'hub'
  else
    Result := 'DXP';
end;

procedure TExternalEngineDefinition.NormalizeIds;
begin
  if FKind=eekUci then begin FHubId:=''; FDxpId:=''; Exit; end;
  FUciId:='';
  if FKind = eekHub then
    FDxpId := ''
  else
    FHubId := '';
end;

procedure TExternalEngineDefinition.SetExePath(const AValue: string);
begin
  FExePath := AValue;
  if FExecutableName = '' then
    FExecutableName := ExtractFileName(FExePath);
end;

procedure TExternalEngineDefinition.SetKind(AValue: TExternalEngineKind);
begin
  if (AValue=eekUci) and (FKind<>eekUci) and (FInitText='init') then FInitText:='';
  FKind := AValue;
  NormalizeIds;
end;

constructor TExternalEngineList.Create;
begin
  inherited Create;
  FItems := TList.Create;
end;

destructor TExternalEngineList.Destroy;
begin
  Clear;
  FItems.Free;
  inherited Destroy;
end;

function TExternalEngineList.Add(AEngine: TExternalEngineDefinition): Integer;
begin
  Result := FItems.Add(AEngine);
end;

procedure TExternalEngineList.Delete(Index: Integer);
begin
  TObject(FItems[Index]).Free;
  FItems.Delete(Index);
end;

procedure TExternalEngineList.Clear;
var
  I: Integer;
begin
  for I := FItems.Count - 1 downto 0 do
    TObject(FItems[I]).Free;
  FItems.Clear;
end;

function TExternalEngineList.GetCount: Integer;
begin
  Result := FItems.Count;
end;

function TExternalEngineList.GetItem(Index: Integer): TExternalEngineDefinition;
begin
  Result := TExternalEngineDefinition(FItems[Index]);
end;

procedure SplitLaunchArguments(const AText: string; AArgs: TStrings);
var
  Current: string;
  I: Integer;
  InQuotes: Boolean;
  QuoteChar: Char;
begin
  if AArgs = nil then
    Exit;

  AArgs.Clear;
  Current := '';
  InQuotes := False;
  QuoteChar := #0;
  I := 1;
  while I <= Length(AText) do
  begin
    if InQuotes then
    begin
      if AText[I] = QuoteChar then
      begin
        InQuotes := False;
        QuoteChar := #0;
      end
      else if (AText[I] = '\') and (I < Length(AText)) then
      begin
        Inc(I);
        Current += AText[I];
      end
      else
        Current += AText[I];
    end
    else if AText[I] in ['"', ''''] then
    begin
      InQuotes := True;
      QuoteChar := AText[I];
    end
    else if AText[I] in [' ', #9, #10, #13] then
    begin
      if Current <> '' then
      begin
        AArgs.Add(Current);
        Current := '';
      end;
    end
    else
      Current += AText[I];
    Inc(I);
  end;

  if Current <> '' then
    AArgs.Add(Current);
end;

function ExpandEnginePlaceholders(const AText: string;
  AEngine: TExternalEngineDefinition): string;
begin
  Result := AText;
  if AEngine = nil then
    Exit;
  Result := StringReplace(Result, '{ip}', AEngine.DxpHost,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{host}', AEngine.DxpHost,
    [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{port}', IntToStr(AEngine.DxpPort),
    [rfReplaceAll, rfIgnoreCase]);
end;

procedure WriteEngineIniFile(const AIniFileName, AIniContent: string;
  AEngine: TExternalEngineDefinition);
var
  Lines: TStringList;
begin
  if Trim(AIniFileName) = '' then
    Exit;
  Lines := TStringList.Create;
  try
    Lines.Text := ExpandEnginePlaceholders(AIniContent, AEngine);
    Lines.SaveToFile(AIniFileName);
  finally
    Lines.Free;
  end;
end;

procedure InstallationKeys(Engine:TExternalEngineDefinition;out DirectoryKey,ExecutableKey:string);
begin
 DirectoryKey:='';ExecutableKey:='';if (Engine=nil) or (Trim(Engine.ExePath)='') then Exit;
 ExecutableKey:=InstallationPathKey(Engine.ExePath);
 DirectoryKey:=ExtractFilePath(Engine.ExePath);if DirectoryKey='' then DirectoryKey:='.';
 DirectoryKey:=InstallationPathKey(DirectoryKey);
end;
function ConflictText(Engine,Other:TExternalEngineDefinition;SameDirectory:Boolean):string;
begin
 if SameDirectory then Result:='Engine directory is already registered by '
 else Result:='Engine executable is already registered by ';
 Result+=Other.IdText+' ('+Other.ExePath+'): '+ExtractFilePath(ExpandFileName(Engine.ExePath))+
  '. Keep one registration per installed directory and executable; use separate installed copies for comparisons.';
end;
function EngineSelectionName(Engine: TExternalEngineDefinition; Engines: TExternalEngineList): string;
var
  I, Slot: Integer;
  function Taken(const Name: string): Boolean;
  var J: Integer;
  begin
    for J := 0 to Engines.Count - 1 do
      if (Engines[J] <> Engine) and SameText(Name, EngineRegistrationName(Engines[J])) then Exit(True);
    Result := False;
  end;
begin
  Result := EngineRegistrationName(Engine);
  // Keep old registrations distinct even if a literal name already ends in #N.
  if not Taken(Result) then Exit;
  Slot := 0;
  for I := 0 to Engines.Count - 1 do
    if Engines[I] = Engine then begin Slot := I + 1; Break; end;
  Result := Result + ' #' + IntToStr(Slot);
  while Taken(Result) do Result := Result + '#';
end;

function EngineNameConflict(Engine:TExternalEngineDefinition; Engines:TExternalEngineList; IgnoreIndex:Integer):string;
var I: Integer;
    Name: string;
begin
  Result := '';
  Name := EngineRegistrationName(Engine);
  for I := 0 to Engines.Count - 1 do
    if (I <> IgnoreIndex) and SameText(Name, EngineRegistrationName(Engines[I])) then
      Exit('Engine name "' + Name + '" is already used by ' +
        UpperCase(Engines[I].KindText) + ' engine ' + Engines[I].ExePath +
        '. Choose a unique name across Hub, DXP and UCI.');
end;

function EngineRegistrationConflict(AEngine:TExternalEngineDefinition;AEngines:TExternalEngineList;IgnoreIndex:Integer):string;
var I:Integer;DirectoryKey,ExecutableKey,OtherDirectory,OtherExecutable:string;
begin
 Result:='';if (AEngine=nil) or (AEngines=nil) then Exit;
 InstallationKeys(AEngine,DirectoryKey,ExecutableKey);if DirectoryKey='' then Exit;
 for I:=0 to AEngines.Count-1 do begin
  if (I=IgnoreIndex) or (AEngines[I]=AEngine) then Continue;
  InstallationKeys(AEngines[I],OtherDirectory,OtherExecutable);
  if DirectoryKey=OtherDirectory then Exit(ConflictText(AEngine,AEngines[I],True));
  if (ExecutableKey<>'') and (ExecutableKey=OtherExecutable) then Exit(ConflictText(AEngine,AEngines[I],False));
 end;
end;
procedure RefreshEngineRegistrationProblems(AEngines:TExternalEngineList);
var DirectoryKeys,ExecutableKeys:array of string;I,J:Integer;
begin
 if AEngines=nil then Exit;
 SetLength(DirectoryKeys,AEngines.Count);SetLength(ExecutableKeys,AEngines.Count);
 for I:=0 to AEngines.Count-1 do begin
  AEngines[I].FRegistrationProblem:='';
  InstallationKeys(AEngines[I],DirectoryKeys[I],ExecutableKeys[I]);
 end;
 for I:=0 to AEngines.Count-1 do if DirectoryKeys[I]<>'' then
  for J:=0 to AEngines.Count-1 do if I<>J then begin
   if DirectoryKeys[I]=DirectoryKeys[J] then begin
    AEngines[I].FRegistrationProblem:=ConflictText(AEngines[I],AEngines[J],True);Break;end;
   if ExecutableKeys[I]=ExecutableKeys[J] then begin
    AEngines[I].FRegistrationProblem:=ConflictText(AEngines[I],AEngines[J],False);Break;end;
  end;
end;

function EngineExecutableProblem(AEngine: TExternalEngineDefinition): string;
var
  LPath: string;
  LForeign: Boolean;
begin
  Result := '';
  if AEngine = nil then
    Exit;
  LPath := Trim(AEngine.ExePath);
  if LPath = '' then
    Exit('no executable is configured for ' + EngineRegistrationName(AEngine));
  if FileExists(LPath) then begin
    Result:=AEngine.RegistrationProblem;Exit;
  end;
  {$IFDEF MSWINDOWS}
  LForeign := LPath[1] = '/';
  {$ELSE}
  LForeign := ((Length(LPath) >= 3) and (UpCase(LPath[1]) in ['A'..'Z']) and
    (LPath[2] = ':') and (LPath[3] in ['\', '/'])) or (Copy(LPath, 1, 2) = '\\');
  {$ENDIF}
  Result := 'the executable of ' + EngineRegistrationName(AEngine) +
    ' was not found: ' + LPath;
  if LForeign then
    Result := Result + LineEnding + LineEnding +
      'This path was written on another operating system. The engine list ' +
      '(engines.json beside the GWDGUI executable) was probably copied from ' +
      'there; register the engine for this computer with Engines....'
  else
    Result := Result + LineEnding + LineEnding +
      'Check the engine''s path with Engines....';
end;

function EnginesJsonFileName: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    'engines.json';
end;

function LegacyEngineIdentityKey(AEngine: TExternalEngineDefinition): string;
begin
  if AEngine = nil then Exit('');
  Result := LowerCase(AEngine.KindText) + '|' +
    LowerCase(ExpandFileName(AEngine.ExePath)) + '|' + LowerCase(AEngine.IdText);
end;

function IdentityWithId(AEngine:TExternalEngineDefinition;const Id:string):string;
var Path, Configuration: string;
begin
  if AEngine = nil then Exit('');
  Path := ExpandFileName(AEngine.ExePath);
  {$IFDEF MSWINDOWS}Path := LowerCase(Path);{$ENDIF}
  Configuration := Path + #0 + Id + #0 + AEngine.Arguments + #0 +
    AEngine.InitText + #0 + AEngine.IniFileName + #0 + AEngine.IniContent + #0 +
    LowerCase(AEngine.DxpHost) + #0 + IntToStr(AEngine.DxpPort) + #0 + IntToStr(Ord(AEngine.DxpRole));
  if AEngine.EnvironmentJson<>'{}' then Configuration+=#0+'environment:'+AEngine.EnvironmentJson;
  Result := LowerCase(AEngine.KindText)+'|'+LowerCase(Path)+'|'+LowerCase(Id)+
    '|cfg2:' + SHA1Print(SHA1String(Configuration));
end;

function EngineIdentityKey(AEngine:TExternalEngineDefinition):string;
begin
  if AEngine=nil then Exit('');
  Result:=IdentityWithId(AEngine,AEngine.IdText);
end;

function TournamentRegistration(Engines:TExternalEngineList;const Key,OriginalId:string):TExternalEngineDefinition;
var I,P:Integer; LabelId:string;
begin
  Result:=FindEngineByIdentityKey(Engines,Key);
  if (Result<>nil) or (Engines=nil) or (Pos('|cfg2:',Key)=0) then Exit;
  // A legacy tournament may only have a display label with a slot suffix.
  // Never accept the label itself as proof. Rebuild and compare the entire key.
  LabelId:=OriginalId;
  repeat
    for I:=0 to Engines.Count-1 do
      if IdentityWithId(Engines[I],LabelId)=Key then begin
        if Result<>nil then Exit(nil);
        Result:=Engines[I];
      end;
    if Result<>nil then Exit;
    P:=Pos(' #',LabelId);
    if P=0 then P:=Pos(' (Engine ',LabelId);
    if P=0 then Break;
    SetLength(LabelId,P-1);
  until False;
end;

function FindEngineByIdentityKey(AEngines: TExternalEngineList;
  const Key: string): TExternalEngineDefinition;
var I: Integer;
begin
  Result := nil;
  if (AEngines = nil) or (Key = '') then Exit;
  for I := 0 to AEngines.Count - 1 do
    if EngineIdentityKey(AEngines[I]) = Key then Exit(AEngines[I]);
  // A pre-configuration key can be upgraded only when it identifies one definition.
  for I := 0 to AEngines.Count - 1 do
    if LegacyEngineIdentityKey(AEngines[I]) = Key then
    begin
      if Result <> nil then Exit(nil);
      Result := AEngines[I];
    end;
end;

procedure AddEngineReservationKeys(AEngine: TExternalEngineDefinition;
  AKeys: TStrings);
var
  HostText: string;
begin
  if (AEngine = nil) or (AKeys = nil) then
    Exit;

  AKeys.Add(EngineIdentityKey(AEngine));
  if AEngine.Kind <> eekDxp then
    Exit;

  if AEngine.DxpRole = derListen then
    AKeys.Add('dxp-listen-port|' + IntToStr(AEngine.DxpPort))
  else
  begin
    HostText := LowerCase(Trim(AEngine.DxpHost));
    if HostText = '' then
      HostText := '127.0.0.1';
    AKeys.Add('dxp-connect|' + HostText + '|' + IntToStr(AEngine.DxpPort));
  end;
end;

function EngineRegistrationName(AEngine: TExternalEngineDefinition): string;
begin
  if AEngine = nil then Exit('');
  Result := Trim(AEngine.IdText);
  if Result = '' then Result := ChangeFileExt(AEngine.ExecutableName, '');
  if Result = '' then Result := ChangeFileExt(ExtractFileName(AEngine.ExePath), '');
  if Result = '' then Result := 'Engine';
end;

function LegacyTournamentEngineLabel(AEngine: TExternalEngineDefinition;
  ASlotIndex: Integer): string;
begin
  if AEngine = nil then Exit('');
  Result := EngineRegistrationName(AEngine) + ' (Engine ' + IntToStr(ASlotIndex) + ' ' +
    AEngine.KindText + ' engine)';
end;

function EngineFromJson(AObject: TJSONObject): TExternalEngineDefinition;
var
  KindText: string;
  RoleText: string;
begin
  Result := TExternalEngineDefinition.Create;
  if AObject = nil then
    Exit;

  Result.ExecutableName := AObject.Get('executable', '');
  if AObject.Get('path', '') <> '' then
    Result.ExePath := IncludeTrailingPathDelimiter(AObject.Get('path', '')) +
      Result.ExecutableName
  else
    Result.ExePath := AObject.Get('exe_path', '');
  if Result.ExecutableName = '' then
    Result.ExecutableName := ExtractFileName(Result.ExePath);

  if AObject.Find('uci_options')<>nil then begin
    if AObject.Find('uci_options').JSONType<>jtArray then begin
      Result.Free;raise EConvertError.Create('Invalid registration UCI options');
    end;
    Result.UciOptionsJson:=AObject.Find('uci_options').AsJSON;
  end;
  if AObject.Find('environment')<>nil then
    try Result.EnvironmentJson:=AObject.Find('environment').AsJSON;
    except Result.Free;raise;end;
  if AObject.Find('readonly_data')<>nil then
    try Result.ReadOnlyDataJson:=AObject.Find('readonly_data').AsJSON;
    except Result.Free;raise;end;
  if AObject.Find('exclude_data')<>nil then
    try Result.ExcludeDataJson:=AObject.Find('exclude_data').AsJSON;
    except Result.Free;raise;end;
  Result.HubId := AObject.Get('hub_id', '');
  Result.DxpId := AObject.Get('dxp_id', '');
  Result.Arguments := AObject.Get('arguments', '');
  Result.IniFileName := AObject.Get('ini_file_name', '');
  Result.IniContent := AObject.Get('ini_content', '');
  Result.InitText := AObject.Get('init', Result.InitText);
  Result.DxpHost := AObject.Get('dxp_host', Result.DxpHost);
  Result.DxpPort := AObject.Get('dxp_port', Result.DxpPort);

  KindText := LowerCase(AObject.Get('kind', AObject.Get('protocol', '')));
  if KindText='uci' then begin Result.Kind:=eekUci; Result.UciId:=AObject.Get('uci_id',''); end
  else if (KindText = 'dxp') or ((Result.DxpId <> '') and (Result.HubId = '')) then
    Result.Kind := eekDxp
  else
    Result.Kind := eekHub;

  RoleText := LowerCase(AObject.Get('dxp_role', 'listen'));
  if RoleText = 'connect' then
    Result.DxpRole := derConnect
  else
    Result.DxpRole := derListen;
  Result.NormalizeIds;
end;

function EngineToJson(AEngine: TExternalEngineDefinition): TJSONObject;
begin
  Result := TJSONObject.Create;
  if AEngine = nil then
    Exit;

  Result.Add('executable', AEngine.ExecutableName);
  Result.Add('path', ExtractFilePath(AEngine.ExePath));
  Result.Add('hub_id', AEngine.HubId);
  Result.Add('dxp_id', AEngine.DxpId);
  if AEngine.Kind=eekUci then begin
    Result.Add('uci_id',AEngine.UciId);
    if AEngine.UciOptionsJson<>'' then Result.Add('uci_options',GetJSON(AEngine.UciOptionsJson));
  end;
  if AEngine.EnvironmentJson<>'{}' then Result.Add('environment',GetJSON(AEngine.EnvironmentJson));
  if AEngine.ReadOnlyDataJson<>'[]' then Result.Add('readonly_data',GetJSON(AEngine.ReadOnlyDataJson));
  if AEngine.ExcludeDataJson<>'[]' then Result.Add('exclude_data',GetJSON(AEngine.ExcludeDataJson));
  Result.Add('kind', LowerCase(AEngine.KindText));
  Result.Add('arguments', AEngine.Arguments);
  if AEngine.IniFileName <> '' then Result.Add('ini_file_name', AEngine.IniFileName);
  if AEngine.IniContent <> '' then Result.Add('ini_content', AEngine.IniContent);
  Result.Add('init', AEngine.InitText);
  Result.Add('dxp_host', AEngine.DxpHost);
  Result.Add('dxp_port', AEngine.DxpPort);
  if AEngine.DxpRole = derConnect then
    Result.Add('dxp_role', 'connect')
  else
    Result.Add('dxp_role', 'listen');
end;

type
  TEngineRegistryView = class(TInterfacedObject, IEngineRegistryView)
  private
    FList: TExternalEngineList;
  public
    constructor Create(const Contents: string);
    destructor Destroy; override;
    function Engines: TExternalEngineList;
    function Draft: TExternalEngineList;
  end;

var
  PublishedRegistry: IEngineRegistryView;
  PublishedContents: string;

function RegistryContents(const FileName: string): string;
var Lines: TStringList;
begin
  if (FileName = '') or not FileExists(FileName) then Exit('[]');
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(FileName);
    Result := Lines.Text;
  finally Lines.Free; end;
end;

procedure ParseRegistrations(const Contents: string; Dest: TExternalEngineList);
var Data: TJSONData; I: Integer;
begin
  Data := GetJSON(Contents);
  try
    if Data.JSONType <> jtArray then
      raise EConvertError.Create('Expected an array of engine registrations');
    for I := 0 to Data.Count - 1 do
      if Data.Items[I].JSONType = jtObject then
        Dest.Add(EngineFromJson(TJSONObject(Data.Items[I])));
    RefreshEngineRegistrationProblems(Dest);
  finally Data.Free; end;
end;

procedure LoadExternalEngines(const AFileName: string; AEngines: TExternalEngineList);
begin
  if AEngines = nil then Exit;
  AEngines.Clear;
  ParseRegistrations(RegistryContents(AFileName), AEngines);
end;

constructor TEngineRegistryView.Create(const Contents: string);
begin
  inherited Create;
  FList := TExternalEngineList.Create;
  ParseRegistrations(Contents, FList);
end;

destructor TEngineRegistryView.Destroy;
begin
  FList.Free;
  inherited Destroy;
end;

function TEngineRegistryView.Engines: TExternalEngineList;
begin
  Result := FList;
end;

function TEngineRegistryView.Draft: TExternalEngineList;
var I: Integer; E: TExternalEngineDefinition;
begin
  Result := TExternalEngineList.Create;
  try
    for I := 0 to FList.Count - 1 do begin
      E := TExternalEngineDefinition.Create;
      Result.Add(E);
      E.Assign(FList[I]);
    end;
  except Result.Free; raise; end;
end;

function CurrentEngineRegistry: IEngineRegistryView;
var Contents: string;
begin
  // Also notice another ZGUI process replacing engines.json, including
  // same-size edits within one timestamp tick. Never poll from a game timer.
  Contents := RegistryContents(EnginesJsonFileName);
  if (PublishedRegistry = nil) or (PublishedContents <> Contents) then begin
    PublishedRegistry := TEngineRegistryView.Create(Contents);
    PublishedContents := Contents;
  end;
  Result := PublishedRegistry;
end;

procedure SaveExternalEngines(const AFileName: string; AEngines: TExternalEngineList);
var
  Data: TJSONArray;
  I: Integer;
  Lines: TStringList;
  Contents: string;
  Pending: IEngineRegistryView;
begin
  if (AFileName = '') or (AEngines = nil) then
    Exit;

  Data := TJSONArray.Create;
  try
    for I := 0 to AEngines.Count - 1 do
      Data.Add(EngineToJson(AEngines[I]));
    Lines := TStringList.Create;
    try
      Lines.Text := Data.FormatJSON([], 2) + LineEnding;
      Contents := Lines.Text;
      // Prepare a complete, independent view first. Neither a rejected draft
      // nor a failed disk write can change the registrations seen by readers.
      if (AFileName = EnginesJsonFileName) and (Contents <> PublishedContents) then
        Pending := TEngineRegistryView.Create(Contents);
      WriteTextFileAtomically(AFileName,Contents);
      if Pending <> nil then begin
        PublishedRegistry := Pending;
        PublishedContents := Contents;
      end;
    finally
      Lines.Free;
    end;
  finally
    Data.Free;
  end;
end;

end.
