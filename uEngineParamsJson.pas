unit uEngineParamsJson;

{$mode objfpc}{$H+}

interface

uses
  uEngineRegistry;

type
  TEngineParam = record
    Name: string;
    ParamType: string;
    Value: string;
    DefaultValue,MinValue,MaxValue,Choices: string;
  end;

  TEngineParamArray = array of TEngineParam;

procedure AddOrUpdateParam(var AParams: TEngineParamArray; const AName,
  AType, AValue: string; AKeepExistingValue: Boolean);
function EngineParamValue(const AParams: TEngineParamArray; const AName,
  ADefault: string): string;
function EngineHasFeatureFlag(const AParams:TEngineParamArray;const Flag:string):Boolean;
function EngineStartupTimeoutMs(const AParams: TEngineParamArray): Integer;
function EngineLaunchArgumentParamName(AKind: TExternalEngineKind): string;
function EngineParamsFileName(const AEngineFileName: string): string;
function EngineParamShouldSendToHub(const AName: string): Boolean;
function ExtractHubArgument(const ALine, AName: string): string;
function HubParamQuote(const AValue: string): string;
procedure ValidateHubParams(const AParams: TEngineParamArray);
procedure LoadEngineParamsFromJson(const AFileName, ASection: string;
  var AParams: TEngineParamArray);
procedure LoadEngineDefinitionParams(AEngine:TExternalEngineDefinition;const Section:string;var AParams:TEngineParamArray);
procedure SeedDefaultGuiParams(var AParams: TEngineParamArray;
  AEngine: TExternalEngineDefinition);
procedure SortEngineParams(var AParams: TEngineParamArray);
procedure SaveEngineParamsToJson(const AFileName, ASection: string;
  const AParams: TEngineParamArray);
procedure SaveEngineDefinitionParams(AEngine: TExternalEngineDefinition;
  const AParams: TEngineParamArray);

function PrivateOptionName(const Name:string):Boolean;
function GameOptionValues(const Params:TEngineParamArray; Kind:TExternalEngineKind):string;

implementation

uses uAtomicFile,uEngineFeatureFlags,
  Classes, FPJSON, JSONParser, SysUtils;

// Normalise common option-name spellings, e.g. API_Key and Licence Key.
function PrivateOptionName(const Name:string):Boolean;
var Key:string; C:Char;
begin
  if SameText(Copy(Name,1,4),'gui-') then Exit(True);
  Key:='';
  for C in LowerCase(Name) do if C in ['a'..'z','0'..'9'] then Key+=C;
  Result:=(Pos('password',Key)>0) or (Pos('passwd',Key)>0) or
    (Pos('passphrase',Key)>0) or (Pos('secret',Key)>0) or
    (Pos('token',Key)>0) or (Pos('credential',Key)>0) or
    (Pos('license',Key)>0) or (Pos('licence',Key)>0) or
    (Pos('apikey',Key)>0) or (Pos('privatekey',Key)>0) or
    (Pos('accesskey',Key)>0) or (Pos('authkey',Key)>0) or (Key='key') or (Key='pwd');
end;

function GameOptionValues(const Params:TEngineParamArray; Kind:TExternalEngineKind):string;
var Data:TJSONObject; I:Integer; P:TEngineParam;
begin
  Data:=TJSONObject.Create;
  try
    for I:=0 to High(Params) do begin
      P:=Params[I];
      if SameText(P.ParamType,'button') or PrivateOptionName(P.Name) then Continue;
      if (Kind=eekHub) and not EngineParamShouldSendToHub(P.Name) then Continue;
      if (Kind=eekUci) and SameText(P.ParamType,'check') then P.Value:=LowerCase(P.Value);
      Data.Add(P.Name,P.Value);
    end;
    Result:=Data.AsJSON;
  finally Data.Free;end;
end;

function EngineHasFeatureFlag(const AParams:TEngineParamArray;const Flag:string):Boolean;
begin Result:=HasEngineFeatureFlag(EngineParamValue(AParams,'gui-feature-flags','[]'),Flag);end;

function EngineStartupTimeoutMs(const AParams: TEngineParamArray): Integer;
begin
  Result := StrToIntDef(EngineParamValue(AParams, 'gui-startup-timeout-ms', '60000'), 60000);
  if Result = 0 then Result := 60000;
  if Result < 1000 then Result := 1000;
  if Result > 300000 then Result := 300000;
end;

function ParamIndexByName(const AParams: TEngineParamArray;
  const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(AParams) do
    if SameText(AParams[I].Name, AName) then
      Exit(I);
  Result := -1;
end;

function NormalizeSectionName(const ASection: string): string;
begin
  if SameText(ASection,'uci') then Exit('uci');
  if SameText(ASection, 'dxp') then
    Result := 'dxp'
  else
    Result := 'hub';
end;

function ParamsArrayToJson(const AParams: TEngineParamArray): TJSONArray;
var
  I: Integer;
  Item: TJSONObject;
begin
  Result := TJSONArray.Create;
  for I := 0 to High(AParams) do
  begin
    Item := TJSONObject.Create;
    Item.Add('name', AParams[I].Name);
    Item.Add('type', AParams[I].ParamType);
    Item.Add('value', AParams[I].Value);
    if AParams[I].DefaultValue<>'' then Item.Add('default',AParams[I].DefaultValue);
    if AParams[I].MinValue<>'' then Item.Add('min',AParams[I].MinValue);
    if AParams[I].MaxValue<>'' then Item.Add('max',AParams[I].MaxValue);
    if AParams[I].Choices<>'' then Item.Add('choices',AParams[I].Choices);
    Result.Add(Item);
  end;
end;

function CloneJsonArray(AArray: TJSONArray): TJSONArray;
var
  Data: TJSONData;
begin
  if AArray = nil then
    Exit(TJSONArray.Create);

  Data := GetJSON(AArray.AsJSON);
  if Data.JSONType = jtArray then
    Result := TJSONArray(Data)
  else
  begin
    Data.Free;
    Result := TJSONArray.Create;
  end;
end;

function JsonObjectArray(AObject: TJSONObject; const AName: string): TJSONArray;
var
  Data: TJSONData;
begin
  Result := nil;
  if AObject = nil then
    Exit;
  Data := AObject.Find(AName);
  if (Data <> nil) and (Data.JSONType = jtArray) then
    Result := TJSONArray(Data);
end;

procedure JsonToParamsArray(AArray: TJSONArray; var AParams: TEngineParamArray);
var
  I: Integer;
  Item: TJSONObject;
begin
  SetLength(AParams, 0);
  if AArray = nil then
    Exit;

  SetLength(AParams, AArray.Count);
  for I := 0 to AArray.Count - 1 do
    if AArray.Items[I].JSONType = jtObject then
    begin
      Item := TJSONObject(AArray.Items[I]);
      AParams[I].Name := Item.Get('name', '');
      AParams[I].ParamType := Item.Get('type', '');
      AParams[I].Value := Item.Get('value', '');
      AParams[I].DefaultValue:=Item.Get('default',''); AParams[I].MinValue:=Item.Get('min','');
      AParams[I].MaxValue:=Item.Get('max',''); AParams[I].Choices:=Item.Get('choices','');
    end;
end;

procedure AddOrUpdateParam(var AParams: TEngineParamArray; const AName,
  AType, AValue: string; AKeepExistingValue: Boolean);
var
  ExistingParam: Boolean;
  Index: Integer;
begin
  if AName = '' then
    Exit;

  Index := ParamIndexByName(AParams, AName);
  ExistingParam := Index >= 0;
  if Index < 0 then
  begin
    SetLength(AParams, Length(AParams) + 1);
    Index := High(AParams);
    AParams[Index].Name := AName;
  end;

  if AType <> '' then
    AParams[Index].ParamType := AType;
  if (not AKeepExistingValue) or (not ExistingParam) then
    AParams[Index].Value := AValue;
end;

function EngineParamValue(const AParams: TEngineParamArray; const AName,
  ADefault: string): string;
var
  Index: Integer;
begin
  Index := ParamIndexByName(AParams, AName);
  if Index >= 0 then
    Result := AParams[Index].Value
  else
    Result := ADefault;
end;

function EngineLaunchArgumentParamName(AKind: TExternalEngineKind): string;
begin
  if AKind=eekUci then Exit('gui-uci-launch-arguments');
  if AKind = eekDxp then
    Result := 'gui-dxp-launch-arguments'
  else
    Result := 'gui-hub-launch-argument';
end;

function EngineParamsFileName(const AEngineFileName: string): string;
begin
  if AEngineFileName = '' then
    Result := ''
  else
    Result := ChangeFileExt(AEngineFileName, '.params.json');
end;

function EngineParamShouldSendToHub(const AName: string): Boolean;
begin
  Result := (AName <> '') and (Copy(LowerCase(AName), 1, 4) <> 'gui-');
end;

function HubParamQuote(const AValue: string): string;
var I: Integer; NeedsQuotes: Boolean;
begin
  NeedsQuotes := AValue = '';
  for I := 1 to Length(AValue) do
  begin
    if AValue[I] in ['"', #10, #13] then
      raise EConvertError.Create('Hub values cannot contain double quotes or line breaks');
    if AValue[I] in [' ', #9, '='] then NeedsQuotes := True;
  end;
  // protocol.txt defines delimiters, not C-style escapes. Backslashes are literal.
  if NeedsQuotes then Result := '"' + AValue + '"' else Result := AValue;
end;

procedure ValidateHubParams(const AParams: TEngineParamArray);
var I: Integer;
begin
  for I := 0 to High(AParams) do
    if EngineParamShouldSendToHub(AParams[I].Name) then
      try
        HubParamQuote(AParams[I].Name);
        HubParamQuote(AParams[I].Value);
      except
        on E: EConvertError do
          raise EConvertError.Create('Invalid Hub parameter "' + AParams[I].Name + '": ' + E.Message);
      end;
end;

function ExtractHubArgument(const ALine, AName: string): string;
var
  I, Start: Integer;
  Name, Value: string;
begin
  Result := '';
  I := 1;
  while I <= Length(ALine) do
  begin
    while (I <= Length(ALine)) and (ALine[I] <= ' ') do Inc(I);
    Start := I;
    while (I <= Length(ALine)) and (ALine[I] > ' ') and (ALine[I] <> '=') do Inc(I);
    Name := Copy(ALine, Start, I - Start);
    if (I > Length(ALine)) or (ALine[I] <> '=') then Continue;
    Inc(I);
    Value := '';
    if (I <= Length(ALine)) and (ALine[I] = '"') then
    begin
      Inc(I);
      while I <= Length(ALine) do
      begin
        if ALine[I] = '"' then begin Inc(I); Break; end;
        Value += ALine[I];
        Inc(I);
      end;
    end
    else
    begin
      Start := I;
      while (I <= Length(ALine)) and (ALine[I] > ' ') do Inc(I);
      Value := Copy(ALine, Start, I - Start);
    end;
    if SameText(Name, AName) then Exit(Value);
  end;
end;

procedure LoadEngineParamsFromJson(const AFileName, ASection: string;
  var AParams: TEngineParamArray);
var
  Data: TJSONData;
  Lines: TStringList;
  Section: string;
begin
  SetLength(AParams, 0);
  if (AFileName = '') or (not FileExists(AFileName)) then
    Exit;

  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName);
    Data := GetJSON(Lines.Text);
  finally
    Lines.Free;
  end;
  try
    if Data.JSONType = jtObject then
    begin
      Section := NormalizeSectionName(ASection);
      JsonToParamsArray(JsonObjectArray(TJSONObject(Data), Section), AParams);
    end;
  finally
    Data.Free;
  end;
end;

procedure RemoveUciRegistrationFields(var Params:TEngineParamArray);
var I,N:Integer;
begin
  N:=0;
  for I:=0 to High(Params) do
    if not (SameText(Params[I].Name,'gui-readonly-data') or SameText(Params[I].Name,'gui-exclude-data') or SameText(Params[I].Name,'gui-environment') or SameText(Params[I].Name,'gui-engine-type') or SameText(Params[I].Name,'gui-uci-id') or
      SameText(Params[I].Name,'gui-uci-init') or SameText(Params[I].Name,'gui-uci-launch-arguments') or
      SameText(Params[I].Name,'gui-ini-file') or SameText(Params[I].Name,'gui-ini-content')) then begin
      Params[N]:=Params[I];Inc(N);
    end;
  SetLength(Params,N);
end;

procedure LoadEngineDefinitionParams(AEngine:TExternalEngineDefinition;const Section:string;var AParams:TEngineParamArray);
var Data:TJSONData;
begin
  AParams:=nil;if AEngine=nil then Exit;
  if (AEngine.Kind=eekUci) and (AEngine.UciOptionsJson<>'') then begin
    Data:=GetJSON(AEngine.UciOptionsJson);
    try
      if Data.JSONType<>jtArray then raise EConvertError.Create('Invalid registration UCI options');
      JsonToParamsArray(TJSONArray(Data),AParams);
      // Registration metadata is authoritative, not a stale copy in options.
      RemoveUciRegistrationFields(AParams);
      SeedDefaultGuiParams(AParams,AEngine);
    finally Data.Free;end;
  end else LoadEngineParamsFromJson(EngineParamsFileName(AEngine.ExePath),Section,AParams);
  AddOrUpdateParam(AParams,'gui-environment','string',AEngine.EnvironmentJson,False);
  AddOrUpdateParam(AParams,'gui-readonly-data','string',AEngine.ReadOnlyDataJson,False);
  AddOrUpdateParam(AParams,'gui-exclude-data','string',AEngine.ExcludeDataJson,False);
end;

procedure SeedDefaultGuiParams(var AParams: TEngineParamArray;
  AEngine: TExternalEngineDefinition);
var
  ProtocolText: string;
  RoleText: string;
begin
  if AEngine<>nil then AddOrUpdateParam(AParams,'gui-environment','string',AEngine.EnvironmentJson,True)
  else AddOrUpdateParam(AParams,'gui-environment','string','{}',True);
  if AEngine<>nil then AddOrUpdateParam(AParams,'gui-readonly-data','string',AEngine.ReadOnlyDataJson,True)
  else AddOrUpdateParam(AParams,'gui-readonly-data','string','[]',True);
  if AEngine<>nil then AddOrUpdateParam(AParams,'gui-exclude-data','string',AEngine.ExcludeDataJson,True)
  else AddOrUpdateParam(AParams,'gui-exclude-data','string','[]',True);
  AddOrUpdateParam(AParams,'gui-feature-flags','string','[]',True);
  AddOrUpdateParam(AParams, 'gui-startup-timeout-ms', 'string', '60000', True);
  if (AEngine<>nil) and (AEngine.Kind=eekUci) then begin
    AddOrUpdateParam(AParams,'gui-engine-type','string','uci',False);
    AddOrUpdateParam(AParams,'gui-uci-id','string',AEngine.UciId,False);
    AddOrUpdateParam(AParams,'gui-uci-launch-arguments','string',AEngine.Arguments,True);
    AddOrUpdateParam(AParams,'gui-uci-init','string',AEngine.InitText,False);
    AddOrUpdateParam(AParams,'gui-ini-file','string',AEngine.IniFileName,True);
    AddOrUpdateParam(AParams,'gui-ini-content','string',AEngine.IniContent,True);
    Exit;
  end;
  if (AEngine <> nil) and (AEngine.Kind = eekDxp) then
    ProtocolText := 'dxp'
  else
    ProtocolText := 'hub';

  if (AEngine <> nil) and (AEngine.DxpRole = derConnect) then
    RoleText := 'connect'
  else
    RoleText := 'listen';

  AddOrUpdateParam(AParams, 'gui-engine-type', 'string', ProtocolText, False);
  if AEngine <> nil then
  begin
    if AEngine.Kind = eekHub then
    begin
      AddOrUpdateParam(AParams, 'gui-hub-id', 'string', AEngine.HubId, False);
      AddOrUpdateParam(AParams, 'gui-hub-launch-argument', 'string',
        AEngine.Arguments, True);
      AddOrUpdateParam(AParams, 'gui-dxp-id', 'string', '', True);
      AddOrUpdateParam(AParams, 'gui-dxp-ip', 'string', AEngine.DxpHost, True);
      AddOrUpdateParam(AParams, 'gui-dxp-socket', 'int',
        IntToStr(AEngine.DxpPort), True);
      AddOrUpdateParam(AParams, 'gui-dxp-launch-arguments', 'string', '', True);
    end
    else
    begin
      AddOrUpdateParam(AParams, 'gui-hub-id', 'string', '', True);
      AddOrUpdateParam(AParams, 'gui-hub-launch-argument', 'string', '', True);
      AddOrUpdateParam(AParams, 'gui-dxp-id', 'string', AEngine.DxpId, False);
      AddOrUpdateParam(AParams, 'gui-dxp-ip', 'string', AEngine.DxpHost, False);
      AddOrUpdateParam(AParams, 'gui-dxp-socket', 'int',
        IntToStr(AEngine.DxpPort), False);
      AddOrUpdateParam(AParams, 'gui-dxp-launch-arguments', 'string',
        AEngine.Arguments, True);
    end;
    AddOrUpdateParam(AParams, 'gui-dxp-supports-fischer', 'bool',
      'false', True);
  end
  else
  begin
    AddOrUpdateParam(AParams, 'gui-hub-id', 'string', '', False);
    AddOrUpdateParam(AParams, 'gui-hub-launch-argument', 'string', '', False);
    AddOrUpdateParam(AParams, 'gui-dxp-id', 'string', '', False);
    AddOrUpdateParam(AParams, 'gui-dxp-ip', 'string', '127.0.0.1', False);
    AddOrUpdateParam(AParams, 'gui-dxp-socket', 'int', '27531', False);
    AddOrUpdateParam(AParams, 'gui-dxp-supports-fischer', 'bool',
      'false', True);
    AddOrUpdateParam(AParams, 'gui-dxp-launch-arguments', 'string', '', False);
  end;
  AddOrUpdateParam(AParams, 'gui-dxp-peer-ip', 'string', '', True);
  AddOrUpdateParam(AParams, 'gui-dxp-role', 'string', RoleText,
    (AEngine <> nil) and (AEngine.Kind <> eekDxp));
  AddOrUpdateParam(AParams, 'gui-ini-file', 'string', '', True);
  AddOrUpdateParam(AParams, 'gui-send-starting-position', 'bool', 'true', True);
  AddOrUpdateParam(AParams, 'gui-engine-supports-mcts', 'bool', 'false', True);
  AddOrUpdateParam(AParams, 'gui-score-perspective', 'string',
    'side-to-move', True);
  AddOrUpdateParam(AParams, 'gui-evaluation-bar-depth-min', 'int', '4', True);
  AddOrUpdateParam(AParams, 'gui-evaluation-bar-score-max', 'int', '1000', True);
end;

function IsGuiParamName(const AName: string): Boolean;
begin
  Result := Copy(LowerCase(AName), 1, 4) = 'gui-';
end;

function CompareEngineParams(const ALeft, ARight: TEngineParam): Integer;
var
  LeftGui: Boolean;
  RightGui: Boolean;
begin
  LeftGui := IsGuiParamName(ALeft.Name);
  RightGui := IsGuiParamName(ARight.Name);
  if LeftGui and (not RightGui) then
    Exit(-1);
  if RightGui and (not LeftGui) then
    Exit(1);
  Result := CompareText(ALeft.Name, ARight.Name);
end;

procedure SortEngineParams(var AParams: TEngineParamArray);
var
  I: Integer;
  J: Integer;
  Temp: TEngineParam;
begin
  for I := 0 to High(AParams) - 1 do
    for J := I + 1 to High(AParams) do
      if CompareEngineParams(AParams[I], AParams[J]) > 0 then
      begin
        Temp := AParams[I];
        AParams[I] := AParams[J];
        AParams[J] := Temp;
      end;
end;

procedure SaveEngineParamsToJson(const AFileName, ASection: string;
  const AParams: TEngineParamArray);
var
  Data: TJSONObject;
  ExistingArray: TJSONArray;
  ExistingData: TJSONData;
  JsonText: string;
  Lines: TStringList;
  Section: string;
begin
  if AFileName = '' then
    Exit;

  Section := NormalizeSectionName(ASection);
  if Section = 'hub' then ValidateHubParams(AParams);
  Data := TJSONObject.Create;
  try
    if FileExists(AFileName) then
    begin
      Lines := TStringList.Create;
      try
        Lines.LoadFromFile(AFileName);
        ExistingData := GetJSON(Lines.Text);
      finally
        Lines.Free;
      end;
      try
        if ExistingData.JSONType = jtObject then
        begin
          ExistingArray := JsonObjectArray(TJSONObject(ExistingData), 'hub');
          if ExistingArray <> nil then
            Data.Add('hub', CloneJsonArray(ExistingArray));
          ExistingArray := JsonObjectArray(TJSONObject(ExistingData), 'uci');
          if ExistingArray<>nil then Data.Add('uci',CloneJsonArray(ExistingArray));
          ExistingArray := JsonObjectArray(TJSONObject(ExistingData), 'dxp');
          if ExistingArray <> nil then
            Data.Add('dxp', CloneJsonArray(ExistingArray));
        end;
      finally
        ExistingData.Free;
      end;
    end;

    if Data.Find(Section) <> nil then
      Data.Delete(Section);
    Data.Add(Section, ParamsArrayToJson(AParams));
    if Data.Find('active') <> nil then
      Data.Delete('active');
    Data.Add('active', Section);

    JsonText := Data.FormatJSON([], 2) + LineEnding;
    Lines := TStringList.Create;
    try
      Lines.Text := JsonText;
      WriteTextFileAtomically(AFileName,Lines.Text);
    finally
      Lines.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure SaveEngineDefinitionParams(AEngine: TExternalEngineDefinition;
  const AParams: TEngineParamArray);
var
  Params: TEngineParamArray;
  Section: string;
  I,N:Integer;
  Json:TJSONArray;
begin
  if AEngine = nil then
    Exit;

  AEngine.EnvironmentJson:=EngineParamValue(AParams,'gui-environment',AEngine.EnvironmentJson);
  AEngine.ReadOnlyDataJson:=EngineParamValue(AParams,'gui-readonly-data',AEngine.ReadOnlyDataJson);
  AEngine.ExcludeDataJson:=EngineParamValue(AParams,'gui-exclude-data',AEngine.ExcludeDataJson);
  // Retire the old Hub startup-script setting while preserving other keys.
  SetLength(Params,Length(AParams));N:=0;
  for I:=0 to High(AParams) do if not SameText(AParams[I].Name,'gui-hub-init') then begin
    Params[N]:=AParams[I];Inc(N);
  end;
  SetLength(Params,N);
  SeedDefaultGuiParams(Params, AEngine);
  N:=0;for I:=0 to High(Params) do if not (SameText(Params[I].Name,'gui-environment') or SameText(Params[I].Name,'gui-readonly-data') or SameText(Params[I].Name,'gui-exclude-data')) then begin
    Params[N]:=Params[I];Inc(N);end;SetLength(Params,N);
  SortEngineParams(Params);
  if AEngine.Kind=eekUci then begin
    // Keep identity, arguments and INI fields in the registry's existing fields.
    RemoveUciRegistrationFields(Params);Json:=ParamsArrayToJson(Params);
    try AEngine.UciOptionsJson:=Json.AsJSON;finally Json.Free;end;
    Exit;
  end
  else if AEngine.Kind = eekDxp then
  begin
    Section := 'dxp';
    AddOrUpdateParam(Params, 'gui-engine-type', 'string', 'dxp', False);
    AddOrUpdateParam(Params, 'gui-dxp-id', 'string', AEngine.DxpId, False);
    AddOrUpdateParam(Params, 'gui-dxp-ip', 'string', AEngine.DxpHost, False);
    AddOrUpdateParam(Params, 'gui-dxp-socket', 'int',
      IntToStr(AEngine.DxpPort), False);
    if AEngine.DxpRole = derConnect then
      AddOrUpdateParam(Params, 'gui-dxp-role', 'string', 'connect', False)
    else
      AddOrUpdateParam(Params, 'gui-dxp-role', 'string', 'listen', False);
    AddOrUpdateParam(Params, 'gui-dxp-launch-arguments', 'string',
      AEngine.Arguments, True);
  end
  else
  begin
    Section := 'hub';
    AddOrUpdateParam(Params, 'gui-engine-type', 'string', 'hub', False);
    AddOrUpdateParam(Params, 'gui-hub-id', 'string', AEngine.HubId, False);
    AddOrUpdateParam(Params, 'gui-hub-launch-argument', 'string',
      AEngine.Arguments, True);
  end;

  SaveEngineParamsToJson(EngineParamsFileName(AEngine.ExePath), Section, Params);
end;

end.
