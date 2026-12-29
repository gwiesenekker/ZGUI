unit uTournamentGameRecord;
{$mode objfpc}{$H+}
interface
uses FPJSON,uGameTreePdn,uGameInterruption,uTournamentTypes;
type
  TPlayEvent=(peNone,peLaunchFailed,peRetryPending,peRecovered,peRetryFailed,
    peRefereeStop,pePlayError);
  TLaunchRetry = (lrNone,lrScheduled,lrSucceeded,lrFailed);
  TRecordedOptions = record
    Values:string; // JSON string values, absent in legacy records.
    Signature:string; // Comparable with legacy option hashes, cached for SPRT.
  end;
  TTournamentGameRecord = class
  private
    FState:TTournamentGameState;
    FPlayedReason,FStatusDetail:string;
    FInterruption:TGameInterruption;
    FAttempt: Integer;
    FCrashed,FStoppedByReferee:Boolean;
    FLaunchRetry:TLaunchRetry;
    FWhiteEngineKey, FBlackEngineKey: string;
    FPdn: string;
    FCaptureError, FLaunchDiagnostics: string;
    FPlayedResult: string;
    FStartDate: string;
    FStartingFEN: string;
    FManualResult: string;
    FHistory: TJSONArray;
    procedure LoadState(Game,Data:TJSONObject);
    function CurrentJson: TJSONObject;
  public
    WhiteOptions,BlackOptions:TRecordedOptions;
    LaunchOrder:Int64;
    WhiteOriginalId,BlackOriginalId:string;
    PlayEvent:TPlayEvent; // Current play session only.
    constructor Create;
    destructor Destroy; override;
    procedure SetState(Value:TTournamentGameState;const Detail:string='');
    function DatabaseState:string;
    function CanSchedule:Boolean;
    property State:TTournamentGameState read FState;
    property PlayedReason:string read FPlayedReason;
    property StatusDetail:string read FStatusDetail;
    procedure LoadFromJson(AGame: TJSONObject);
    function ToJson: TJSONObject;
    procedure RecordCaptureFailure(const AResult, AError: string);
    procedure RecordPlayedGame(const APdn, AResult: string);
    procedure OverrideResult(const AResult: string);
    procedure Reschedule;
    function HasRecord: Boolean;
    function EffectiveResult: string;
    function RenderPdn(const ATournamentId, AEvent, ARound, AGameNo,
      AWhite, ABlack, AFen: string): string;
    function RenderGame(AFormat:TGameFileFormat;const ATournamentId,AEvent,ARound,AGameNo,
      AWhite,ABlack,AFen:string):string;
    property StartDate:string read FStartDate write FStartDate;
    property StartingFEN:string read FStartingFEN write FStartingFEN;
    property WhiteEngineKey: string read FWhiteEngineKey write FWhiteEngineKey;
    property BlackEngineKey: string read FBlackEngineKey write FBlackEngineKey;
    property LaunchDiagnostics:string read FLaunchDiagnostics write FLaunchDiagnostics;
    property CaptureError: string read FCaptureError;
    procedure RecordInterruption(const Value:TGameInterruption);
    function Diagnostics:string;
    property Interruption:TGameInterruption read FInterruption;
    property Crashed:Boolean read FCrashed;
    property StoppedByReferee:Boolean read FStoppedByReferee;
    property LaunchRetry:TLaunchRetry read FLaunchRetry write FLaunchRetry;
    property Attempt: Integer read FAttempt;
    property ManualResult: string read FManualResult;
    property PlayedResult: string read FPlayedResult;
  end;
function RecordOptions(const Values:string):TRecordedOptions;
function ChangedOptions(const Previous,Current:TRecordedOptions):string;
implementation
uses uEngineParamsJson,SHA1,JSONParser,Classes, SysUtils, StrUtils, uDraughtsPdn, uPdnText, uTournamentStorage, uChessTournamentNotation;

procedure TTournamentGameRecord.SetState(Value:TTournamentGameState;const Detail:string);
begin
  FState:=Value;
  FStatusDetail:='';
  case Value of
    tgsFinished,tgsInterrupted:FPlayedReason:=Detail;
    tgsPending,tgsRunning:FPlayedReason:='';
    else FStatusDetail:=Detail;
  end;
end;

function TTournamentGameRecord.CanSchedule:Boolean;
begin
  Result:=(FState in [tgsPending,tgsPreparing,tgsWaiting,tgsClosed]) and
    (EffectiveResult='*');
end;

function TTournamentGameRecord.DatabaseState:string;
begin
  if FState=tgsBye then Exit('bye');
  if FManualResult<>'' then Exit('referee');
  case FState of
    tgsRunning,tgsStopping:Result:='running';
    tgsPreparing,tgsWaiting:Result:='pending';
    tgsClosed,tgsInstanceFailure:Result:='interrupted';
    else Result:=TournamentStateNames[FState];
  end;
end;

// Only legacy files mix the referee decision and the original reason.
function LegacyPlayedReason(const Text:string):string;
const Prefixes:array[0..2] of string=('Referee declared ','Referee set result to ','Operator set result to ');
var P:Integer;Prefix:string;
begin
  Result:=Trim(Text);
  if SameText(Result,'Manual result') then Exit('');
  for Prefix in Prefixes do begin
    if Pos(Prefix,Result)=1 then Exit('');
    P:=Pos('. '+Prefix,Result);
    if P>0 then Exit(Copy(Result,1,P-1));
  end;
end;

procedure TTournamentGameRecord.LoadState(Game,Data:TJSONObject);
var Stored,Name,Reason:string;Value:TTournamentGameState;
begin
  Stored:=Game.Get('_state','');
  Name:='';
  if Data<>nil then Name:=Data.Get('row_state','');
  if (Stored='running') or (Name='running') or (Name='stopping') then begin
    SetState(tgsInterrupted,'Interrupted before a result was saved');
    Exit;
  end;
  if Name<>'' then begin
    Value:=ParseTournamentGameState(Name);
    if Value in [tgsPreparing,tgsWaiting] then SetState(tgsPending)
    else if Value=tgsInstanceFailure then SetState(Value,Data.Get('status_detail',''))
    else SetState(Value,Data.Get('played_reason',''));
    Exit;
  end;
  Reason:=LegacyPlayedReason(Game.Get('reason',''));
  if (Stored='bye') or SameText(Reason,'Bye') then SetState(tgsBye)
  else if (FPlayedResult<>'') and (FPlayedResult<>'*') then SetState(tgsFinished,Reason)
  else if SameText(Reason,'Stopped: tournament closed') then SetState(tgsClosed)
  else if StartsStr('Instance preparation failed: ',Reason) then SetState(tgsInstanceFailure,Reason)
  else if (Stored='pending') or SameText(Reason,'Running') or SameText(Reason,'Stopping') or
    StartsStr('Preparing engine instances',Reason) or StartsStr('Waiting for engine ',Reason) or
    SameText(Reason,'Waiting for a free engine') then SetState(tgsPending)
  else if (Reason<>'') or (Stored='interrupted') or (FPlayedResult='*') then begin
    if Reason='' then Reason:='Interrupted before a result was saved';
    SetState(tgsInterrupted,Reason);
  end else SetState(tgsPending);
end;

// Keep the comparison key in memory. An older game may only have that key.
function OptionsFromJson(Data:TJSONObject;Legacy:Boolean):TRecordedOptions;
var Keys:TStringList;Hashes,Values:TJSONObject;I:Integer;Name,Value:string;
begin
  Result:=Default(TRecordedOptions);
  Keys:=TStringList.Create;
  Hashes:=TJSONObject.Create;Values:=TJSONObject.Create;
  try
    Keys.Sorted:=True;
    for I:=0 to Data.Count-1 do
      if not PrivateOptionName(Data.Names[I]) then Keys.Add(Data.Names[I]);
    for I:=0 to Keys.Count-1 do begin
      Name:=Keys[I];
      Value:=Data.Strings[Name];
      if not Legacy then begin
        Values.Add(Name,Value);
        Value:=SHA1Print(SHA1String(Value));
      end;
      Hashes.Add(Name,Value);
    end;
    Result.Signature:=Hashes.AsJSON;
    if not Legacy then Result.Values:=Values.AsJSON;
  finally Values.Free;Hashes.Free;Keys.Free;end;
end;

function RecordOptions(const Values:string):TRecordedOptions;
var Data:TJSONObject;
begin
  Data:=TJSONObject(GetJSON(Values));
  try Result:=OptionsFromJson(Data,False);finally Data.Free;end;
end;

function LoadOptions(RecordData:TJSONObject;const Side:string):TRecordedOptions;
var Data:TJSONObject;
begin
  if RecordData.Find(Side+'_options',Data) then Exit(OptionsFromJson(Data,False));
  if RecordData.Find(Side+'_option_hashes',Data) then Exit(OptionsFromJson(Data,True));
  Result:=Default(TRecordedOptions);
end;

procedure SaveOptions(Data:TJSONObject;const Side:string;const Options:TRecordedOptions);
begin
  if Options.Values<>'' then Data.Add(Side+'_options',GetJSON(Options.Values))
  else if Options.Signature<>'' then Data.Add(Side+'_option_hashes',GetJSON(Options.Signature));
end;

function ChangedOptions(const Previous,Current:TRecordedOptions):string;
var A,B:TJSONObject; I:Integer; ShowValues:Boolean;
  function DisplayValue(V:TJSONData):string;
  begin
    if V=nil then Exit('(absent)');
    Result:=V.AsString;
    if (Result='') or (Pos(#10,Result)>0) or (Pos(#13,Result)>0) then Result:=V.AsJSON;
  end;
  procedure IncludeName(const Name:string);
  begin
    if Result<>'' then Result+=', ';
    Result+=Name;
    if ShowValues then Result+=' '+DisplayValue(A.Find(Name))+' → '+DisplayValue(B.Find(Name));
  end;
begin
  Result:='';
  if (Previous.Signature='') or (Current.Signature='') or (Previous.Signature=Current.Signature) then Exit;
  ShowValues:=(Previous.Values<>'') and (Current.Values<>'');
  A:=nil;B:=nil;
  try
    if ShowValues then begin
      A:=TJSONObject(GetJSON(Previous.Values));B:=TJSONObject(GetJSON(Current.Values));
    end else begin
      A:=TJSONObject(GetJSON(Previous.Signature));B:=TJSONObject(GetJSON(Current.Signature));
    end;
    for I:=0 to A.Count-1 do
      if (B.Find(A.Names[I])=nil) or (A.Items[I].AsString<>B.Find(A.Names[I]).AsString) then
        IncludeName(A.Names[I]);
    for I:=0 to B.Count-1 do
      if A.Find(B.Names[I])=nil then IncludeName(B.Names[I]);
  finally B.Free;A.Free;end;
end;

constructor TTournamentGameRecord.Create;
begin
  inherited Create;
  FAttempt := 1;
  FHistory := TJSONArray.Create;
end;

destructor TTournamentGameRecord.Destroy;
begin
  FHistory.Free;
  inherited Destroy;
end;

procedure TTournamentGameRecord.RecordInterruption(const Value:TGameInterruption);
begin
  FInterruption:=Value;
  if Value.Kind=ikCrash then FCrashed:=True;
  if Value.Kind=ikRefereeStop then FStoppedByReferee:=True;
end;

function TTournamentGameRecord.Diagnostics:string;
begin
  if FInterruption.Kind=ikCrash then Result:=FInterruption.Diagnostics
  else Result:=FLaunchDiagnostics;
end;

function TTournamentGameRecord.CurrentJson: TJSONObject;
var Info:TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('attempt', FAttempt);
  Result.Add('row_state',TournamentStateNames[FState]);
  Result.Add('played_reason',FPlayedReason);
  if FState=tgsInstanceFailure then Result.Add('status_detail',FStatusDetail);
  Result.Add('white_original_id',WhiteOriginalId);
  Result.Add('black_original_id',BlackOriginalId);
  if LaunchOrder>0 then Result.Add('launch_order',LaunchOrder);
  SaveOptions(Result,'white',WhiteOptions);
  SaveOptions(Result,'black',BlackOptions);
  if FInterruption.Kind<>ikNone then begin
    Info:=TJSONObject.Create;
    Result.Add('interruption',Info);
    Info.Add('kind',InterruptionNames[FInterruption.Kind]);
    if FInterruption.Side<>'' then Info.Add('side',FInterruption.Side);
    if FInterruption.EngineKey<>'' then Info.Add('engine_key',FInterruption.EngineKey);
    if FInterruption.Registration<>'' then Info.Add('registration',FInterruption.Registration);
    if FInterruption.ExitStatus<>'' then Info.Add('exit_status',FInterruption.ExitStatus);
    if FInterruption.Diagnostics<>'' then Info.Add('diagnostics',FInterruption.Diagnostics);
  end;
  case FLaunchRetry of
    lrScheduled: Result.Add('launch_retry','scheduled');
    lrSucceeded: Result.Add('launch_retry','succeeded');
    lrFailed: Result.Add('launch_retry','failed');
  end;
  Result.Add('white_engine_key', FWhiteEngineKey);
  Result.Add('black_engine_key', FBlackEngineKey);
  Result.Add('pdn', FPdn);
  if FStartingFEN<>'' then Result.Add('starting_fen',FStartingFEN);
  if FStartDate<>'' then Result.Add('start_date',FStartDate);
  if FLaunchDiagnostics<>'' then Result.Add('launch_diagnostics',FLaunchDiagnostics);
  if FCaptureError <> '' then Result.Add('capture_error', FCaptureError);
  Result.Add('played_result', FPlayedResult);
  Result.Add('manual_result', FManualResult);
end;

function TTournamentGameRecord.ToJson: TJSONObject;
begin
  Result := CurrentJson;
  { These flags belong to the scheduled game across all attempts. }
  if FCrashed then Result.Add('crashed',True);
  if FStoppedByReferee then Result.Add('stopped_by_referee',True);
  Result.Add('history', FHistory.Clone);
end;

procedure TTournamentGameRecord.LoadFromJson(AGame: TJSONObject);
var
  Data,Info: TJSONObject;
  Kind:TInterruptionKind;
  History: TJSONData;
begin
  FWhiteEngineKey := AGame.Get('white_engine_key', '');
  FBlackEngineKey := AGame.Get('black_engine_key', '');
  FStartingFEN := AGame.Get('starting_fen', '');
  Data := TJSONObject(AGame.Find('record'));
  if Data = nil then
  begin
    FPlayedResult := AGame.Get('result', '*');
    if FPlayedResult = '*' then
      FPlayedResult := '';
    if SameText(AGame.Get('reason', ''), 'Manual result') then
    begin
      FManualResult := AGame.Get('result', '*');
      FPlayedResult := '';
    end;
    LoadState(AGame,nil);
    Exit;
  end;
  WhiteOriginalId:=Data.Get('white_original_id',AGame.Get('white',''));
  BlackOriginalId:=Data.Get('black_original_id',AGame.Get('black',''));
  LaunchOrder:=Data.Get('launch_order',Int64(0));
  WhiteOptions:=LoadOptions(Data,'white');
  BlackOptions:=LoadOptions(Data,'black');
  FWhiteEngineKey := Data.Get('white_engine_key', FWhiteEngineKey);
  FBlackEngineKey := Data.Get('black_engine_key', FBlackEngineKey);
  FCrashed:=Data.Get('crashed',False);
  FStoppedByReferee:=Data.Get('stopped_by_referee',False);
  FInterruption:=Default(TGameInterruption);
  if Data.Find('interruption',Info) then begin
    for Kind in TInterruptionKind do
      if InterruptionNames[Kind]=Info.Get('kind','') then FInterruption.Kind:=Kind;
    FInterruption.Side:=Info.Get('side','');
    FInterruption.EngineKey:=Info.Get('engine_key','');
    FInterruption.Registration:=Info.Get('registration','');
    FInterruption.ExitStatus:=Info.Get('exit_status','');
    FInterruption.Diagnostics:=Info.Get('diagnostics','');
  end;
  FAttempt := Data.Get('attempt', 1);
  case Data.Get('launch_retry','') of
    'scheduled': FLaunchRetry:=lrScheduled;
    'succeeded': FLaunchRetry:=lrSucceeded;
    'failed': FLaunchRetry:=lrFailed;
    else FLaunchRetry:=lrNone;
  end;
  FPdn := Data.Get('pdn', '');FStartDate:=Data.Get('start_date','');
  FStartingFEN:=Data.Get('starting_fen',FStartingFEN);
  FLaunchDiagnostics:=Data.Get('launch_diagnostics','');
  FCaptureError := Data.Get('capture_error', '');
  FPlayedResult := Data.Get('played_result', '');
  FManualResult := Data.Get('manual_result', '');
  LoadState(AGame,Data);
  History := Data.Find('history');
  if History <> nil then
  begin
    FHistory.Free;
    FHistory := TJSONArray(History.Clone);
  end;
end;

procedure TTournamentGameRecord.RecordPlayedGame(const APdn, AResult: string);
begin
  if FState in [tgsPending,tgsRunning,tgsStopping] then
    if AResult='*' then SetState(tgsInterrupted) else SetState(tgsFinished);
  FPdn := APdn;
  FPlayedResult := AResult;
  if FCaptureError = '' then FManualResult := '';
  FCaptureError := '';
end;

procedure TTournamentGameRecord.RecordCaptureFailure(const AResult, AError: string);
begin
  FPlayedResult := AResult;
  FCaptureError := AError;
end;

procedure TTournamentGameRecord.OverrideResult(const AResult: string);
begin
  if Trim(AResult) = '*' then FManualResult := ''
  else FManualResult := AResult;
end;

procedure TTournamentGameRecord.Reschedule;
begin
  if HasRecord then
    FHistory.Add(CurrentJson);
  WhiteOptions:=Default(TRecordedOptions);BlackOptions:=Default(TRecordedOptions);LaunchOrder:=0;
  SetState(tgsPending);
  Inc(FAttempt);
  { A manual replay must neither count as a retry nor erase a past outcome. }
  if FLaunchRetry=lrScheduled then FLaunchRetry:=lrNone;
  PlayEvent:=peNone;
  FInterruption:=Default(TGameInterruption);
  FLaunchDiagnostics:='';
  FCaptureError := '';FStartDate:='';
  FPdn := '';
  FPlayedResult := '';
  FManualResult := '';
end;

function TTournamentGameRecord.HasRecord: Boolean;
begin
  Result := (FPdn <> '') or (FPlayedResult <> '') or (FManualResult <> '') or (FCaptureError <> '');
end;

function TTournamentGameRecord.EffectiveResult: string;
begin
  Result := FManualResult;
  if Result = '' then
    Result := FPlayedResult;
  if Result = '' then
    Result := '*';
end;

function TTournamentGameRecord.RenderGame(AFormat:TGameFileFormat;const ATournamentId,AEvent,ARound,AGameNo,
  AWhite,ABlack,AFen:string):string;
begin
 if AFormat=gffPdn then Exit(RenderPdn(ATournamentId,AEvent,ARound,AGameNo,AWhite,ABlack,AFen));
 Result:='';if not HasRecord then Exit;
 Result:=RenderChessTournamentGame(FPdn,FPlayedResult,EffectiveResult,FManualResult,FCaptureError,
  FStartDate,ATournamentId,AEvent,ARound,AGameNo,IntToStr(FAttempt),AWhite,ABlack,AFen);
end;
function TTournamentGameRecord.RenderPdn(const ATournamentId, AEvent, ARound,
  AGameNo, AWhite, ABlack, AFen: string): string;
var
  Lines, Headers: TStringList;
  Output: TStringStream;
  I, FirstMoveLine: Integer;
  MovesText, OldResult, NewResult: string;

  procedure SetTag(const AName, AValue: string);
  var
    J: Integer;
  begin
    for J := Headers.Count - 1 downto 0 do
      if StartsText('[' + AName + ' ', Trim(Headers[J])) then
        Headers.Delete(J);
    Headers.Add(TournamentPdnTag(AName, AValue));
  end;
begin
  Result := '';
  if not HasRecord then
    Exit;
  Lines := TStringList.Create;
  Headers := TStringList.Create;
  Output := TStringStream.Create('');
  try
    Lines.Text := FPdn;
    FirstMoveLine := 0;
    while (FirstMoveLine < Lines.Count) and
      StartsText('[', Trim(Lines[FirstMoveLine])) do
    begin
      Headers.Add(Lines[FirstMoveLine]);
      Inc(FirstMoveLine);
    end;
    if FPdn = '' then
    begin
      SetTag('White', AWhite);
      SetTag('Black', ABlack);
      SetTag('FEN', AFen);
      SetTag('RecordSource', 'standings');
    end;
    if FCaptureError <> '' then
    begin SetTag('RecordSource', 'capture-failed'); SetTag('CaptureError', FCaptureError); end;
    SetTag('Event', AEvent);
    SetTag('TournamentId', ATournamentId);
    SetTag('Round', ARound);
    SetTag('GameNo', AGameNo);
    SetTag('Attempt', IntToStr(FAttempt));
    NewResult := PdnExportResult(EffectiveResult);
    SetTag('Result', NewResult);
    if FManualResult <> '' then
    begin
      SetTag('ResultSource', 'manual');
      if FPlayedResult <> '' then
        SetTag('PlayedResult', FPlayedResult);
    end
    else if FPdn = '' then
      SetTag('ResultSource', 'standings')
    else
      SetTag('ResultSource', 'played');
    for I := FirstMoveLine to Lines.Count - 1 do
      Output.WriteString(Lines[I] + LineEnding);
    MovesText := Trim(Output.DataString);
    OldResult := PdnExportResult(FPlayedResult);
    // The generated tree export ends with its result token when it is known.
    if (FPlayedResult <> '') and EndsText(OldResult, MovesText) and
      ((Length(MovesText) = Length(OldResult)) or
       (MovesText[Length(MovesText) - Length(OldResult)] in [' ', #9, #10, #13])) then
      MovesText := TrimRight(Copy(MovesText, 1, Length(MovesText) - Length(OldResult)));
    if MovesText <> '' then
      MovesText += ' ';
    MovesText += NewResult;
    Result := Headers.Text + LineEnding + MovesText + LineEnding;
  finally
    Output.Free;
    Headers.Free;
    Lines.Free;
  end;
end;
end.
